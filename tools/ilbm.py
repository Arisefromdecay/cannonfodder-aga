#!/usr/bin/env python3
"""IFF ILBM lesen (auch RNC-gepackt, wie die Amiga-Fassung sie hat)."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rnc


def ilbm(d):
    """IFF ILBM -> (w, h, Pixelindizes, CMAP)"""
    if d[:3] == b'RNC':
        d = rnc.unpack(d)
    o, cmap = 12, b''
    while o < len(d):
        tag, ln = d[o:o + 4], struct.unpack('>I', d[o + 4:o + 8])[0]
        c = d[o + 8:o + 8 + ln]
        if tag == b'BMHD':
            w, h = struct.unpack('>HH', c[:4])
            npl, comp = c[8], c[10]
        elif tag == b'CMAP':
            cmap = c
        elif tag == b'BODY':
            body = c
        o += 8 + ln + (ln & 1)
    rb = ((w + 15) // 16) * 2
    if comp == 1:
        raw, i = bytearray(), 0
        while i < len(body):
            n = body[i]
            i += 1
            if n < 128:
                raw += body[i:i + n + 1]
                i += n + 1
            elif n > 128:
                raw += bytes([body[i]]) * (257 - n)
                i += 1
    else:
        raw = body
    px = bytearray(w * h)
    for y in range(h):
        for p in range(npl):
            row = raw[(y * npl + p) * rb:(y * npl + p + 1) * rb]
            bit = 1 << p
            for x in range(w):
                if row[x >> 3] >> (7 - (x & 7)) & 1:
                    px[y * w + x] |= bit
    return w, h, px, cmap
