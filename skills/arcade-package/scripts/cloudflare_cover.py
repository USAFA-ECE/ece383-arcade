#!/usr/bin/env python3
"""Generate one Cloudflare Workers AI cover, retaining source and safe metadata."""
import argparse
import base64
import hashlib
import io
import json
import os
import re
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from PIL import Image, ImageOps

API = 'https://api.cloudflare.com/client/v4'
MODEL = '@cf/black-forest-labs/flux-1-schnell'
LIMIT = 32 * 1024 * 1024


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ValueError('Unexpected API redirect; no credentials forwarded')


def request(path, token, payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    req = urllib.request.Request(API + path, data=body, headers={
        'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json',
        'User-Agent': 'arcade-package/1',
    })
    try:
        with urllib.request.build_opener(NoRedirect).open(req, timeout=180) as response:
            raw = response.read(LIMIT + 1)
            if len(raw) > LIMIT:
                raise ValueError('API response exceeds 32 MiB')
            return response.headers.get('Content-Type', ''), raw
    except urllib.error.HTTPError as error:
        # Do not log raw API bodies, headers, or credential-bearing Request objects.
        raise ValueError(f'Cloudflare HTTP {error.code}; check account, permissions, quota, and model. No automatic retry.') from None
    except (urllib.error.URLError, TimeoutError):
        raise ValueError('Cloudflare connection failed or timed out. Generation may have been billed; inspect before retrying.') from None


def account_id(token, configured):
    if configured:
        if not re.fullmatch(r'[0-9a-fA-F]{32}', configured):
            raise ValueError('Cloudflare account ID must be 32 hexadecimal characters')
        return configured
    _, raw = request('/accounts?per_page=50', token)
    document = json.loads(raw)
    accounts = document.get('result', [])
    total = document.get('result_info', {}).get('total_count', len(accounts))
    if document.get('success') is not True or len(accounts) != 1 or total != 1:
        raise ValueError('Cannot select a unique Cloudflare account; supply --account-id or CLOUDFLARE_ACCOUNT_ID')
    return account_id(token, accounts[0]['id'])


def decode_image(content_type, raw):
    if content_type.lower().startswith('image/'):
        return raw
    document = json.loads(raw)
    if document.get('success') is False or document.get('errors'):
        raise ValueError('Cloudflare reported an inference error; no image saved')
    result = document.get('result', document)
    encoded = result.get('image') if isinstance(result, dict) else None
    if not isinstance(encoded, str) or not encoded:
        raise ValueError('Cloudflare response contains no image')
    if encoded.startswith('data:image/'):
        encoded = encoded.split(',', 1)[1]
    return base64.b64decode(encoded, validate=True)


def generate(prompt, output, token, account=None, width=800, height=600, steps=4):
    output = Path(output)
    source = output.with_name(output.stem + '.source.png')
    metadata = output.with_suffix('.cover.json')
    if not token:
        raise ValueError('Set CLOUDFLARE_API_TOKEN through the environment or vault')
    if not token.isascii() or any(c.isspace() or ord(c) < 33 or ord(c) == 127 for c in token):
        raise ValueError('API token contains invalid whitespace/control characters')
    if not 1 <= len(prompt.strip()) <= 2048:
        raise ValueError('Prompt must contain 1–2048 characters')
    if not (1 <= steps <= 8 and 1 <= width <= 4096 and 1 <= height <= 4096):
        raise ValueError('Steps must be 1–8; output dimensions must be 1–4096')
    if output.suffix.lower() != '.png':
        raise ValueError('Output filename must end in .png')
    if any(p.exists() for p in (output, source, metadata)):
        raise ValueError('Output/source/metadata exists; choose a new candidate filename')
    output.parent.mkdir(parents=True, exist_ok=True)
    account = account_id(token, account)
    content_type, raw = request(f'/accounts/{account}/ai/run/{MODEL}', token,
                                {'prompt': prompt.strip(), 'steps': steps})
    image_bytes = decode_image(content_type, raw)
    with Image.open(io.BytesIO(image_bytes)) as opened:
        opened.load()
        original = ImageOps.exif_transpose(opened).convert('RGB')
    cover = ImageOps.fit(original, (width, height), method=Image.Resampling.LANCZOS)
    # Exclusive writes protect a concurrent creator's output too.
    with source.open('xb') as handle:
        original.save(handle, format='PNG')
    with output.open('xb') as handle:
        cover.save(handle, format='PNG')
    record = dict(model=MODEL, prompt=prompt.strip(), steps=steps,
                  source_size=list(original.size), output_size=[width, height],
                  crop='centered fit', created_utc=datetime.now(timezone.utc).isoformat(),
                  sha256=hashlib.sha256(output.read_bytes()).hexdigest())
    with metadata.open('x') as handle:
        json.dump(record, handle, indent=2)
        handle.write('\n')
    return dict(output=str(output), source=str(source), metadata=str(metadata),
                width=width, height=height, sha256=record['sha256'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prompt-file', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--account-id', default=os.environ.get('CLOUDFLARE_ACCOUNT_ID'))
    parser.add_argument('--width', type=int, default=800)
    parser.add_argument('--height', type=int, default=600)
    parser.add_argument('--steps', type=int, default=4)
    args = parser.parse_args()
    try:
        result = generate(args.prompt_file.read_text(), args.output,
                          os.environ.get('CLOUDFLARE_API_TOKEN'), args.account_id,
                          args.width, args.height, args.steps)
        print(json.dumps(result, indent=2))
    except (ValueError, OSError, KeyError, TypeError, Image.DecompressionBombError) as error:
        parser.exit(1, f'Cover generation failed: {error}\n')


if __name__ == '__main__':
    main()
