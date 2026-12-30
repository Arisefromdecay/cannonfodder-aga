#!/usr/bin/env python3
"""Packs a directory tree into an LHA archive (level 2 headers, files stored
with -lh0-, directories as -lhd-), readable by LhA/lha on the Amiga.

  python3 make_lha.py <archive.lha> <base dir> <entry> [entry ...]

Each entry (file or directory, relative to base dir) is stored with its path."""
import os, struct, sys, time


def crc16(data, crc=0):
    for b in data:
        crc ^= b
        for _ in range(8):
            crc = (crc >> 1) ^ 0xA001 if crc & 1 else crc >> 1
    return crc


def ext(typ, data):
    return struct.pack('<HB', 3 + len(data), typ) + data


def header(method, name, dirparts, data, mtime):
    exts = ext(0x00, b'\0\0')                   # header CRC, filled in below
    if name:
        exts += ext(0x01, name.encode('latin-1'))
    if dirparts:
        exts += ext(0x02, b''.join(p.encode('latin-1') + b'\xff' for p in dirparts))
    exts += b'\0\0'
    base = struct.pack('<H5sIIIBBHB', 0, method, len(data), len(data), int(mtime),
                       0x20, 2, crc16(data), ord('A'))
    h = bytearray(base + exts)
    struct.pack_into('<H', h, 0, len(h))
    struct.pack_into('<H', h, len(base) + 3, crc16(h))
    return bytes(h)


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    arc, base = sys.argv[1], sys.argv[2]
    items = []
    for entry in sys.argv[3:]:
        full = os.path.join(base, entry)
        if os.path.isdir(full):
            for root, dirs, files in os.walk(full):
                dirs.sort()
                rel = os.path.relpath(root, base).replace('\\', '/')
                items.append((rel, None))
                for f in sorted(files):
                    items.append((rel + '/' + f, os.path.join(root, f)))
        else:
            items.append((entry.replace('\\', '/'), full))
    out = bytearray()
    for rel, full in items:
        parts = rel.split('/')
        if full is None:                    # directory
            out += header(b'-lhd-', '', parts, b'', time.time())
        else:
            data = open(full, 'rb').read()
            out += header(b'-lh0-', parts[-1], parts[:-1], data, os.path.getmtime(full)) + data
        print('  %s%s' % (rel, '/' if full is None else ''))
    out += b'\0'
    open(arc, 'wb').write(out)
    print('%s: %d bytes' % (arc, len(out)))


if __name__ == '__main__':
    main()
