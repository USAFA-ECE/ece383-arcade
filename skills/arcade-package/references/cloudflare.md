# Cloudflare cover art

Use **Workers AI text-to-image inference**, not Cloudflare Images storage. The documented default is `@cf/black-forest-labs/flux-1-schnell`. REST supplies base64 image data in `result.image`; the helper also accepts raw image responses. It submits `prompt` and `steps`, then makes a centered 800×600 PNG locally and retains the uncropped source. Width/height CLI options control local output, not unsupported model parameters.

Official references, checked 2026-12-05:

- [FLUX.1 schnell model/schema](https://developers.cloudflare.com/workers-ai/models/flux-1-schnell/)
- [Workers AI REST authentication](https://developers.cloudflare.com/workers-ai/get-started/rest-api/)

Consult current official docs if behavior changes. The documented token needs Workers AI Read/Edit on the intended account. Do not silently switch providers.

## Credentials and invocation

Use `CLOUDFLARE_API_TOKEN` from the environment or local vault. Never put its value in skill files, arguments, prompts, manifests, or logs. A vault entry exists locally, but that doesn't prove current API permissions. Prefer configured `CLOUDFLARE_ACCOUNT_ID` or `--account-id`. Otherwise the helper makes a read-only account-list request and selects only a uniquely identified account. If listing is unavailable/ambiguous, find the intended account in existing authorized configuration or ask for its ID/choice. Don't guess from unrelated R2 credentials.

```bash
python3 ~/Projects/secrets/vault.py run -- python3 \
  ~/.codex/skills/arcade-package/scripts/cloudflare_cover.py \
  --prompt-file /path/build/cover-prompt.txt \
  --output /path/build/C26PaytonNunn_FlappyBird.png
```

Requires Python 3 and Pillow. The helper refuses existing outputs, makes one inference POST, sends credentials only to `api.cloudflare.com`, and saves metadata without credentials. Errors fail visibly without placeholder images or automatic billed retries. Inspect existing output after a timeout before retrying. Use a new candidate filename for a revised generation.

## Art direction

Read the game README/source/screenshots first. Describe its actual subject, camera/view, gameplay motifs, palette, and style. Aim for one recognizable subject, strong contrast, and thumbnail readability. Keep important content within the central 4:3 area because square generations may be cropped. Avoid invented features, screenshot claims, tiny text, and unrelated characters.

Default to art without lettering unless a title helps. Check title spelling/readability if included. Retain the original and prompt metadata. View the PNG to check crop/quality; deliberately revise weak results rather than repeating the same request. Cover creation is not a reason to change game logic.

Skill creation itself requires no paid/live generation. Test mocked responses; generate real art when packaging a game.
