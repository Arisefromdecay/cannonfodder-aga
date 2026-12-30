#!/usr/bin/env python3
"""Boot Hill der 3DO-Fassung -> hills.agh fuer den AGA-Slave.

Quellen: HILLS.LBM von der eigenen 3DO-CD (BIN/ISO, siehe fodder3do_title.py)
und hills.lbm der Amiga-Installation, beide 320x256 im gleichen Raster
(Huegel + Buchstaben, Ziffern, Grabsteine, Rekruten, Icons).

3DO-Grafik in AREAS: der Huegel (HILL_RECT, den das Spiel bei $25a7e in den
Bildschirm kopiert) und zwei Huegelstuecke, die das Spiel als Vordergrund
ueber den Weg legt (BOBs). Alles andere bleibt Amiga (Indizes 0-15, Planes
5-8 = 0): Buchstaben, Grabsteine, Rekruten, Pfeil, Disketten.

Farben: 0-15 = die 16 Amiga-Farben von Boot Hill (fuer alle Amiga-Teile, egal
wie das Spiel sie zeichnet), 3DO-Teile auf 75 Farben in 16-95, nur Indizes
mit unterem Nibble != 0: das Spiel rechnet die BOB-Masken aus den Planes 1-4.

hills.agh: 8 Planes x $2800 (40 Bytes x 256 Zeilen, wie der Bogen im
Speicher), danach 768 Bytes RGB (Eintraege 0-95).

Aufruf:  fodder3do_hill.py cf.bin <amiga-data-dir> [--out DIR] [--preview]
"""
import argparse, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fodder3do_title import Opera
from ilbm import ilbm

PLANE = 0x2800
HILL_RECT = (48, 29, 320, 213)         # x0, y0, x1, y1 (exklusiv): $25a7e
AREAS = [HILL_RECT,
         (272, 13, 320, 29),           # Huegelstueck oben rechts (Vordergrund)
         (288, 213, 318, 244)]         # Huegelstueck unten rechts (Vordergrund)
SLOTS = [i for i in range(16, 96) if i & 15]   # 75 Indizes fuer die 3DO-Teile


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('image', help='3DO-CD als BIN oder ISO')
    ap.add_argument('amiga', help='data-Verzeichnis der Amiga-Installation (hills.lbm)')
    ap.add_argument('--out', default='.')
    ap.add_argument('--preview', action='store_true')
    a = ap.parse_args()
    from PIL import Image

    w, h, px3, cm3 = ilbm(Opera(a.image).read('HILLS.LBM'))
    am = [f for f in os.listdir(a.amiga) if f.lower() == 'hills.lbm']
    if not am:
        sys.exit('hills.lbm fehlt in ' + a.amiga)
    wa, ha, pxa, cma = ilbm(open(os.path.join(a.amiga, am[0]), 'rb').read())
    assert (w, h) == (wa, ha) == (320, 256)

    # 3DO-Index 0 (Hintergrund) bleibt 0: in den Stuecken durchsichtig, da die
    # Maske aus den Planes 1-4 gebildet wird
    inside = [px3[i] != 0 and any(ax0 <= i % w < ax1 and ay0 <= i // w < ay1
                                  for ax0, ay0, ax1, ay1 in AREAS) for i in range(w * h)]
    area = [any(ax0 <= i % w < ax1 and ay0 <= i // w < ay1
                for ax0, ay0, ax1, ay1 in AREAS) for i in range(w * h)]
    hill = [tuple(cm3[px3[i] * 3:px3[i] * 3 + 3]) for i in range(w * h) if inside[i]]
    strip = Image.new('RGB', (len(hill), 1))
    strip.putdata(hill)
    q = strip.quantize(len(SLOTS), method=Image.Quantize.MEDIANCUT)
    qidx = q.tobytes()
    qp = q.getpalette()
    pal = bytearray(768)
    pal[0:48] = cma[:48]                # 0-15: Amiga-Farben
    for n, s in enumerate(SLOTS):
        pal[s * 3:s * 3 + 3] = bytes(qp[n * 3:n * 3 + 3])
    idx = bytearray(w * h)
    k = 0
    for i in range(w * h):
        if inside[i]:
            idx[i] = SLOTS[qidx[k]]
            k += 1
        elif area[i]:
            idx[i] = 0                  # 3DO-Hintergrund
        else:
            idx[i] = pxa[i]
    planes = [bytearray(PLANE) for _ in range(8)]
    for y in range(h):
        for xb in range(40):
            for p in range(8):
                v = 0
                for i in range(8):
                    if idx[y * w + xb * 8 + i] >> p & 1:
                        v |= 0x80 >> i
                planes[p][y * 40 + xb] = v
    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, 'hills.agh'), 'wb') as f:
        for pl in planes:
            f.write(pl)
        f.write(pal)
    print('hills.agh geschrieben (%d Bytes), Huegel %d Farben' % (8 * PLANE + 768, len(set(qidx))))
    if a.preview:
        im = Image.frombytes('P', (w, h), bytes(idx))
        im.putpalette(bytes(pal))
        im.convert('RGB').save(os.path.join(a.out, 'hills_agh.png'))


if __name__ == '__main__':
    main()
