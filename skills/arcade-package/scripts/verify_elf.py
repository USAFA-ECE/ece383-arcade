#!/usr/bin/env python3
"""Check ELF load/runtime ranges against one processor in a Vivado MMI."""
import argparse
import json
import struct
import xml.etree.ElementTree as ET
from pathlib import Path


def verify(elf_path, mmi_path, processor=None):
    data = Path(elf_path).read_bytes()
    if len(data) < 16 or data[:4] != b'\x7fELF' or data[4] not in (1, 2) or data[5] not in (1, 2):
        raise ValueError('Not a supported ELF32/ELF64 file')
    order = '<' if data[5] == 1 else '>'
    elf64 = data[4] == 2
    header = struct.unpack_from(order + ('HHIQQQIHHHHHH' if elf64 else 'HHIIIIIHHHHHH'), data, 16)
    if header[0] != 2:
        raise ValueError('Expected a linked executable ELF, not a relocatable/shared object')
    entry, phoff, phsize, phcount = header[3], header[4], header[8], header[9]
    fmt = order + ('IIQQQQQQ' if elf64 else 'IIIIIIII')
    if phcount in (0, 0xffff) or phsize < struct.calcsize(fmt) or phoff + phsize * phcount > len(data):
        raise ValueError('Missing, extended, or malformed ELF program headers')
    processors = ET.parse(mmi_path).getroot().findall('.//Processor')
    matches = [p for p in processors if processor is None or p.get('InstPath') == processor]
    if len(matches) != 1:
        raise ValueError('Select exactly one MMI processor with --processor')
    proc = matches[0]
    endian = 'Little' if order == '<' else 'Big'
    if proc.get('Endianness', '').lower() != endian.lower():
        raise ValueError('ELF and MMI endianness differ')
    ranges = sorted((int(s.attrib['Begin'], 0), int(s.attrib['End'], 0) + 1)
                    for s in proc.findall('AddressSpace'))
    merged = []
    for lo, hi in ranges:
        if lo >= hi:
            raise ValueError('Invalid MMI address range')
        if merged and lo <= merged[-1][1]:
            merged[-1][1] = max(hi, merged[-1][1])
        else:
            merged.append([lo, hi])

    def covered(lo, size):
        return any(start <= lo and lo + size <= end for start, end in merged)

    if not covered(entry, 1):
        raise ValueError(f'Entry point 0x{entry:x} is outside mapped memory')
    segments = []
    entry_backed = False
    for i in range(phcount):
        ph = struct.unpack_from(fmt, data, phoff + i * phsize)
        if ph[0] != 1:
            continue
        if elf64:
            _, flags, offset, virtual, physical, filesz, memsz, align = ph
        else:
            _, offset, virtual, physical, filesz, memsz, flags, align = ph
        if filesz > memsz or offset + filesz > len(data):
            raise ValueError(f'Malformed PT_LOAD segment {i}')
        if memsz and (not covered(physical, memsz) or not covered(virtual, memsz)):
            raise ValueError(f'PT_LOAD {i} does not fit MMI: physical=0x{physical:x}, virtual=0x{virtual:x}, size=0x{memsz:x}')
        entry_backed |= bool(flags & 1 and virtual <= entry < virtual + filesz)
        segments.append(dict(physical=physical, virtual=virtual, file_bytes=filesz, memory_bytes=memsz))
    if not segments:
        raise ValueError('No PT_LOAD segments')
    if not entry_backed:
        raise ValueError('Entry point is not backed by executable bytes in a PT_LOAD segment')
    return dict(processor=proc.get('InstPath'), elf_machine=header[1], endianness=endian,
                entry=entry, memory_ranges=merged, segments=segments, range_check='passed')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('elf', type=Path)
    parser.add_argument('mmi', type=Path)
    parser.add_argument('--processor')
    args = parser.parse_args()
    try:
        print(json.dumps(verify(args.elf, args.mmi, args.processor), indent=2))
    except (ValueError, OSError, ET.ParseError, struct.error, KeyError) as error:
        parser.exit(1, f'ELF range check failed: {error}\n')


if __name__ == '__main__':
    main()
