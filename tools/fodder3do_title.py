#!/usr/bin/env python3
"""Titelbild der 3DO-Fassung -> CFTITLE.AGA fuer den AGA-Slave.

Liest das Titelbild (Standard CanTitle.cel, Mohnblume) von der eigenen 3DO-CD (BIN MODE1/2352 oder ISO/2048, aus
einem CHD z.B. per `chdman extractcd -i cf.chd -o cf.cue -ob cf.bin`).

Cels: Chunks 'CCB ' + 'PDAT', 320x224, 16 Bit RGB555 (PRE0 bpp = 6). Ohne
CCB-Flag CCBPRE ($400000) stehen PRE0 (gepackt) bzw. PRE0/PRE1 am Anfang von
PDAT. Gepackt (CCB-Flag PACKED $200): pro Zeile 1 Wort Offset zur naechsten Zeile
(Bits 0-9, in Langworten minus 2), dann Pakete MSB-first: 2 Bit Typ
(0 Zeilenende, 1 Literal, 2 transparent, 3 Wiederholung) + 6 Bit Anzahl-1.

Ergebnis (gleiches Format wie fodder_pc2aga.py --title): 8 Bitplanes
nacheinander, je $2828 Bytes (40 x 257 Zeilen), Bild ab Zeile 16 (224 Zeilen
in 256 PAL-Zeilen zentriert), danach 768 Bytes RGB. Mehr als 256 Farben
werden reduziert (Pillow Median-Cut), Farbe 0 = Schwarz (Rand).

Aufruf:  fodder3do_title.py cf.bin [--cel NAME] [--out DIR] [--dither] [--preview]
  --cel TITLESCR.cel: Titel mit Logo und Szenen statt der Mohnblume
"""
import argparse, os, struct, sys

RAW, DATA = 2352, 2048
PLANE = 0x2828
TITLE_TOP = 16


class Opera:
    """3DO-Opera-Dateisystem, nur Wurzelverzeichnis"""
    def __init__(self, path):
        self.f = open(path, 'rb')
        size = os.path.getsize(path)
        for self.sect, self.ofs in ((RAW, 16), (DATA, 0)):
            if size % self.sect == 0 and self.block(0)[1:6] == b'\x5a' * 5:
                break
        else:
            sys.exit('Kein 3DO-Opera-Dateisystem (BIN 2352 oder ISO 2048 erwartet).')
        vh = self.block(0)
        nblocks, root = struct.unpack('>I', vh[88:92])[0], struct.unpack('>I', vh[100:104])[0]
        self.files = {}
        for b in range(nblocks):
            blk = self.block(root + b)
            off = struct.unpack('>I', blk[16:20])[0]
            while off < DATA - 72:
                eflags = struct.unpack('>I', blk[off:off + 4])[0]
                size = struct.unpack('>I', blk[off + 16:off + 20])[0]
                name = blk[off + 32:off + 64].split(b'\0')[0].decode('latin-1')
                last, first = struct.unpack('>II', blk[off + 64:off + 72])
                self.files[name.upper()] = (first, size)
                off += 68 + 4 * (last + 1)
                if eflags & 0xC0000000:
                    break
            if eflags & 0x80000000:
                break

    def block(self, n, count=1):
        out = bytearray()
        for i in range(count):
            self.f.seek((n + i) * self.sect + self.ofs)
            out += self.f.read(DATA)
        return bytes(out)

    def read(self, name):
        if name.upper() not in self.files:
            sys.exit('Datei fehlt auf der CD: ' + name)
        blk, size = self.files[name.upper()]
        return self.block(blk, (size + DATA - 1) // DATA)[:size]


def decode_cel16(d):
    """16-Bit-Cel -> (w, h, Zeilen mit RGB555-Werten, None = transparent)"""
    o, ccb, pdat = 0, None, None
    while o < len(d):
        tag, ln = d[o:o + 4], struct.unpack('>I', d[o + 4:o + 8])[0]
        if tag == b'CCB ':
            ccb = struct.unpack('>%dI' % ((ln - 8) // 4), d[o + 8:o + ln])
        elif tag == b'PDAT':
            pdat = d[o + 8:o + ln]
        o += ln
    flags, pre0, w, h = ccb[1], ccb[14], ccb[16], ccb[17]
    if not flags & 0x400000:            # CCBPRE = 0: preamble words lead PDAT
        n = 1 if flags & 0x200 else 2   #   (packed: PRE0 only)
        pre0 = struct.unpack('>I', pdat[:4])[0]
        pdat = pdat[4 * n:]
    if pre0 & 7 != 6:
        sys.exit('Nur 16-Bit-Cels unterstuetzt')
    px = [[None] * w for _ in range(h)]
    if not flags & 0x200:
        for y in range(h):
            px[y] = list(struct.unpack('>%dH' % w, pdat[y * w * 2:(y + 1) * w * 2]))
        return w, h, px
    o = 0
    for y in range(h):
        nxt = struct.unpack('>H', pdat[o:o + 2])[0] & 0x3ff
        row = pdat[o + 2:o + (nxt + 2) * 4]
        o += (nxt + 2) * 4
        bits, nb, p, x = int.from_bytes(row, 'big'), len(row) * 8, 0, 0

        def rd(n):
            nonlocal p
            p += n
            return (bits >> (nb - p)) & ((1 << n) - 1)
        while x < w and p + 8 <= nb:
            t, c = rd(2), rd(6) + 1
            if t == 0:
                break
            if t == 1:
                for _ in range(c):
                    v = rd(16)
                    if x < w:
                        px[y][x] = v
                    x += 1
            elif t == 2:
                x += c
            else:
                v = rd(16)
                for _ in range(c):
                    if x < w:
                        px[y][x] = v
                    x += 1
    return w, h, px


def rgb555(v):
    return ((v >> 10 & 31) * 255 // 31, (v >> 5 & 31) * 255 // 31, (v & 31) * 255 // 31)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('image', help='3DO-CD als BIN oder ISO')
    ap.add_argument('--cel', default='CanTitle.cel', help='Bild auf der CD (Standard: CanTitle.cel)')
    ap.add_argument('--out', default='.')
    ap.add_argument('--dither', action='store_true', help='Floyd-Steinberg beim Reduzieren')
    ap.add_argument('--preview', action='store_true', help='CFTITLE3DO.png schreiben')
    a = ap.parse_args()
    from PIL import Image

    w, h, px = decode_cel16(Opera(a.image).read(a.cel))
    src = Image.new('RGB', (w, h))
    src.putdata([(0, 0, 0) if v is None else rgb555(v) for r in px for v in r])
    q = src.quantize(256, method=Image.Quantize.MEDIANCUT)
    if a.dither:            # Pillow dithers only when mapping to a given palette
        q = src.quantize(palette=q, dither=Image.Dither.FLOYDSTEINBERG)
    pal = bytearray(bytes(q.getpalette()[:768]).ljust(768, b'\0'))
    idx = bytearray(q.tobytes())
    # darkest colour -> index 0 (border above/below the picture)
    dark = min(range(256), key=lambda i: sum(pal[i * 3:i * 3 + 3]))
    if dark:
        pal[0:3], pal[dark * 3:dark * 3 + 3] = pal[dark * 3:dark * 3 + 3], pal[0:3]
        idx = bytearray(dark if c == 0 else 0 if c == dark else c for c in idx)

    planes = [bytearray(PLANE) for _ in range(8)]
    for y in range(h):
        for xb in range(w // 8):
            row = idx[y * w + xb * 8:y * w + xb * 8 + 8]
            for p in range(8):
                v = 0
                for i, c in enumerate(row):
                    if c >> p & 1:
                        v |= 0x80 >> i
                planes[p][(y + TITLE_TOP) * 40 + xb] = v
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, 'CFTITLE.AGA'), 'wb') as f:
        for pl in planes:
            f.write(pl)
        f.write(pal)
    print('CFTITLE.AGA geschrieben (%d Bytes), %s %dx%d, %d Farben -> 256%s'
          % (8 * PLANE + 768, a.cel, w, h, len(set(src.getdata())), ', gedithert' if a.dither else ''))
    if a.preview:
        im = Image.frombytes('P', (w, h), bytes(idx))
        im.putpalette(bytes(pal))
        im.convert('RGB').save(os.path.join(a.out, 'CFTITLE3DO.png'))


if __name__ == '__main__':
    main()
