#!/usr/bin/env python3
"""
fodder_pc2aga.py - Cannon Fodder PC-DOS-CD -> AGA (Proof of Concept mit Sprites)

Liest nur CF_ENG.DAT (PC-CD- bzw. GOG-Fassung) und erzeugt fuer game.s:

  tiles.bin     400 Tiles (240 Basis + 160 Sub), 8 Bitplanes interleaved, je 256 Bytes
  map.bin       dc.w Breite, Hoehe + Tile-Nummern
  palette.bin   256 x $00RRGGBB  (0..239 Terrain aus dem BLK, 240..255 Sprite-Farben)
  sprites.bin   24 Lauf-Frames des Soldaten (8 Richtungen x 3), je Frame:
                  448 Bytes Grafik + 448 Bytes Maske
                  (14 Zeilen x 8 Planes x 2 Worte, 2. Wort leer fuer den Blitter-Shift,
                   Maske pro Plane wiederholt -> ein Cookie-Cut-Blit fuer alle Planes)

Formate der PC-Fassung:
  * CF_ENG.DAT: Archiv, Dateien LZHUF-gepackt (lzhuf.py)
  * <terrain>BASE/SUBx.BLK: 320x200 Tile-Sheet 8 Bit + 768 Bytes VGA-Palette
  * <terrain>ARMY.DAT: Sprite-Sheet 320x336, 4 Bit (2 Pixel pro Byte, hohes Nibble links),
    danach 16 Farben VGA-Palette; Farbe 0 = transparent; Frames 16x14 im Raster

Zusaetzlich (--title): CFTITLE.AGA fuer den AGA-Slave
  PC-Titel CFTITLE.DAT (320x200 im VGA-Mode-X-Layout, 8 Bit + VGA-Palette) ->
  8 Bitplanes nacheinander, je $2828 Bytes (40 Bytes x 257 Zeilen), Bild ab
  Zeile 28 (in 256 PAL-Zeilen zentriert), danach 768 Bytes Palette (RGB, 8 Bit)
  -> Datei ins data-Verzeichnis der WHDLoad-Installation kopieren

Zusaetzlich (--agb): fuer jede *.BLK-Datei eine <name>.agb fuer den AGA-Slave
  (Tile-Zeichner): 256 Bytes pro Tile, Planes 0..7 nacheinander, je 16 Zeilen
  x 1 Wort (gleiche Anordnung wie die Amiga-Tiles, nur 8 statt 4 Planes);
  Farben je Terrain auf 0..95 umsortiert (Plane 8 bleibt 0: Figurenebene);
  Basis-Sets 240 Tiles + 768 Bytes Palette (RGB 8 Bit, Eintraege 0..95),
  Sub-Sets 160 Tiles -> ins data-Verzeichnis kopieren

Zusaetzlich (--photos): 1.agp .. 8.agp, Entwicklerfotos aus 1.DAT..8.DAT
  (Mode X, 64 Graustufen), senkrecht auf die Zeilen der Amiga-Fotos gestreckt;
  8 Planes x $2828, Pixel = 128 + Grauwert (0..63), Schwarz = 0

Zusaetzlich (--hill AMIGA-DATA): hills.agh, Boot Hill aus HILL.DAT (Huegel +
  Weg-Stuecke, 72 Farben) im Raster des Amiga-hills.lbm, Kleinteile Amiga

Aufruf:  python3 fodder_pc2aga.py CF_ENG.DAT [--mission 2] [--out DIR] [--preview] [--title] [--agb] [--photos] [--hill AMIGA-DATA] [--play AMIGA-DATA] [--words AMIGA-DATA]
"""
import argparse, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lzhuf

SPR_W, SPR_H = 16, 14
SPR_BASE = 240          # AGA-Farbindex fuer Sprite-Farbe 0..15
WALK_FRAMES = 24        # 8 Richtungen x 3 Frames, ab Frame 0 im Sheet


class PCArchive:
    def __init__(self, path):
        self.d = open(path, 'rb').read()
        hdr = struct.unpack('<I', self.d[:4])[0]
        o, self.files = 4, {}
        while o < hdr:
            n = self.d[o]
            name = self.d[o + 1:o + 1 + n].decode('latin-1').upper()
            self.files[name] = struct.unpack('<II', self.d[o + 1 + n:o + 9 + n])
            o += 9 + n

    def read(self, name):
        try:
            off, size = self.files[name.upper()]
        except KeyError:
            sys.exit('Datei fehlt in CF_ENG.DAT: ' + name)
        return lzhuf.decompress(self.d[off:off + size])


def sheet_tiles(blk, count):
    tiles = []
    for t in range(count):
        tx, ty = (t % 20) * 16, (t // 20) * 16
        if ty + 16 > 200:
            tiles.append(bytes(256))
        else:
            tiles.append(b''.join(blk[(ty + y) * 320 + tx:(ty + y) * 320 + tx + 16] for y in range(16)))
    return tiles


def tile_to_planar(t):
    out = bytearray(256)
    for y in range(16):
        for p in range(8):
            w = 0
            for x in range(16):
                if t[y * 16 + x] >> p & 1:
                    w |= 0x8000 >> x
            struct.pack_into('>H', out, (y * 8 + p) * 2, w)
    return out


def sprite_frames(army, count):
    """Sheet 320 breit, 4 Bit -> Liste von 16x14-Frames (Werte 0..15)"""
    px = bytearray(320 * 336)
    for i, b in enumerate(army[:160 * 336]):
        px[i * 2] = b >> 4
        px[i * 2 + 1] = b & 15
    frames = []
    for f in range(count):
        fx, fy = (f % 20) * SPR_W, (f // 20) * SPR_H
        frames.append(bytes(px[(fy + y) * 320 + fx + x] for y in range(SPR_H) for x in range(SPR_W)))
    return frames


def sprite_to_planar(fr):
    data = bytearray(SPR_H * 8 * 4)
    mask = bytearray(SPR_H * 8 * 4)
    for y in range(SPR_H):
        m = 0
        for x in range(SPR_W):
            if fr[y * SPR_W + x]:
                m |= 0x8000 >> x
        for p in range(8):
            w = 0
            for x in range(SPR_W):
                c = fr[y * SPR_W + x]
                if c and (SPR_BASE + c) >> p & 1:
                    w |= 0x8000 >> x
            o = (y * 8 + p) * 4
            struct.pack_into('>HH', data, o, w, 0)
            struct.pack_into('>HH', mask, o, m, 0)
    return data + mask


def tile_planemajor(t):
    """256 Bytes chunky -> 8 Planes nacheinander, je 16 Zeilen x 1 Wort"""
    out = bytearray(256)
    for p in range(8):
        for y in range(16):
            w = 0
            for x in range(16):
                if t[y * 16 + x] >> p & 1:
                    w |= 0x8000 >> x
            struct.pack_into('>H', out, (p * 16 + y) * 2, w)
    return out

AGB_COLOURS = 96     # AGA slave: tile colours 0-95 (planes 1-7), 96-127 game colours,
                     # 128-255 figure colours (plane 8 = figure layer)


def write_agb(pc, out):
    """<name>.agb per BLK. Tile colours are remapped per terrain (all BLKs of
    a terrain share one table, by RGB of each BLK's own palette) to 0..95, so
    plane 8 stays 0 in the landscape. The base .agb carries the palette."""
    os.makedirs(out, exist_ok=True)
    blks = sorted(n for n in pc.files if n.endswith('.BLK'))
    for terrain in sorted({n[:3] for n in blks}):
        names = [n for n in blks if n.startswith(terrain)]
        data = {n: pc.read(n) for n in names}
        rgb2idx, pal = {}, bytearray(768)
        sheets = {}
        for n in names:
            blk = data[n]
            tiles = sheet_tiles(blk, 240 if 'BASE' in n else 160)
            vga = blk[64000:64768]
            remap = {}
            for c in sorted({p for tl in tiles for p in tl}):
                rgb = bytes(vga[c * 3:c * 3 + 3])
                if rgb not in rgb2idx:
                    i = len(rgb2idx)
                    if i >= AGB_COLOURS:
                        sys.exit('%s: mehr als %d Tile-Farben' % (terrain, AGB_COLOURS))
                    rgb2idx[rgb] = i
                    pal[i * 3:i * 3 + 3] = bytes(v * 255 // 63 for v in rgb)
                remap[c] = rgb2idx[rgb]
            sheets[n] = [bytes(remap[p] for p in tl) for tl in tiles]
        for n in names:
            fn = n[:-4].lower() + '.agb'
            with open(os.path.join(out, fn), 'wb') as f:
                for tl in sheets[n]:
                    f.write(tile_planemajor(tl))
                if 'BASE' in n:
                    f.write(pal)
            print('%s: %d Tiles' % (fn, len(sheets[n])))
        print('%s: %d Tile-Farben (0..%d)' % (terrain, len(rgb2idx), len(rgb2idx) - 1))

PLANE = 0x2828      # 40 Bytes x 257 Zeilen, wie die Bildschirme des Spiels
TITLE_TOP = 28

def write_title(pc, out):
    t = pc.read('CFTITLE.DAT')
    vga = t[64000:64768]
    # Titelbild liegt im VGA-"Mode X": 4 Bloecke a 16000 Bytes, Block p enthaelt
    # die Pixel x = 4*i + p (80 Bytes pro Zeile) -> in lineares 320x200 umsortieren
    img = bytearray(64000)
    for p in range(4):
        blk = t[p * 16000:(p + 1) * 16000]
        for y in range(200):
            img[y * 320 + p:y * 320 + 320:4] = blk[y * 80:y * 80 + 80]
    planes = [bytearray(PLANE) for _ in range(8)]
    for y in range(200):
        for xb in range(40):
            row = img[y * 320 + xb * 8:y * 320 + xb * 8 + 8]
            for p in range(8):
                v = 0
                for i, c in enumerate(row):
                    if c >> p & 1:
                        v |= 0x80 >> i
                planes[p][(y + TITLE_TOP) * 40 + xb] = v
    pal = bytes(v * 255 // 63 for v in vga)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'CFTITLE.AGA'), 'wb') as f:
        for pl in planes:
            f.write(pl)
        f.write(pal)
    print('CFTITLE.AGA geschrieben (%d Bytes)' % (8 * PLANE + 768))

# Developer photos 1..8: PC row range of the picture -> Amiga row range of
# the same photo (<n>.RAW, rows with content). The Amiga photos are the PC ones
# stretched ~1.17x vertically (PAL aspect); x positions are identical.
PHOTO_ROWS = {1: ((1, 171), (0, 199)), 2: ((1, 130), (0, 151)), 3: ((7, 136), (8, 159)),
              4: ((7, 129), (8, 150)), 5: ((7, 137), (8, 159)), 6: ((7, 137), (8, 159)),
              7: ((7, 137), (8, 159)), 8: ((0, 158), (0, 183))}


def mode_x(t):
    """VGA mode X (4 blocks of 16000 bytes, block p = pixels x = 4i+p) -> linear 320x200"""
    img = bytearray(64000)
    for p in range(4):
        blk = t[p * 16000:(p + 1) * 16000]
        for y in range(200):
            img[y * 320 + p:y * 320 + 320:4] = blk[y * 80:y * 80 + 80]
    return img


def stretch_rows(src, w, sh, dh):
    """Senkrecht linear von sh auf dh Zeilen (Ganzzahl, wie der Amiga-
    Konverter): Zielzeile j <- Position ((2j+1)*sh - dh) / (2*dh)."""
    out = bytearray(w * dh)
    d2 = 2 * dh
    for j in range(dh):
        num = (2 * j + 1) * sh - dh
        if num < 0:
            num = 0
        y0, f = num // d2, num % d2
        y1 = y0 + 1 if y0 + 1 < sh else y0
        for x in range(w):
            a, b = src[y0 * w + x], src[y1 * w + x]
            out[j * w + x] = (a * (d2 - f) + b * f + dh) // d2
    return out


def median_cut(cols, n):
    """Ganzzahliges Median-Cut (wie der Amiga-Konverter): cols = Liste von
    (r, g, b), 8 Bit. Ergebnis: Palette (bis n Farben) und Index je Farbe in
    cols. Boxen ueber die verschiedenen Farben mit Haeufigkeit; geteilt wird
    die Box mit der groessten Kanalspanne (bei Gleichstand die vordere) am
    gewichteten Median des Kanals."""
    hist = {}
    for c in cols:
        hist[c] = hist.get(c, 0) + 1
    boxes = [sorted(hist)]
    while len(boxes) < n:
        best, bi, bch = 0, -1, 0
        for i, bx in enumerate(boxes):
            if len(bx) < 2:
                continue
            for ch in range(3):
                vs = [c[ch] for c in bx]
                r = max(vs) - min(vs)
                if r > best:
                    best, bi, bch = r, i, ch
        if bi < 0:
            break
        bx = sorted(boxes[bi], key=lambda c: (c[bch], c))
        total = sum(hist[c] for c in bx)
        acc, k = 0, 0
        while k < len(bx) - 1:
            acc += hist[bx[k]]
            k += 1
            if 2 * acc >= total:
                break
        boxes[bi] = bx[:k]
        boxes.append(bx[k:])
    pal, where = [], {}
    for i, bx in enumerate(boxes):
        cnt = sum(hist[c] for c in bx)
        pal.append(tuple((sum(c[ch] * hist[c] for c in bx) + cnt // 2) // cnt for ch in range(3)))
        for c in bx:
            where[c] = i
    return pal, [where[c] for c in cols]


def write_photos(pc, out, preview=False):
    """<n>.agp: 8 planes x $2828 (40 bytes x 257 rows), pixel = 128 + g
    (g = 6-bit grey 0..63 in planes 1-6, plane 8 = 1), black = index 0
    (planes all 0: the game's colour 0 / text BOBs stay untouched)."""
    os.makedirs(out, exist_ok=True)
    for n, ((pt, pb), (at, ab)) in PHOTO_ROWS.items():
        t = pc.read('%d.DAT' % n)
        img, vga = mode_x(t), t[64000:64768]
        grey = bytes(vga[c * 3] * 255 // 63 for c in img[pt * 320:(pb + 1) * 320])
        strip = stretch_rows(grey, 320, pb - pt + 1, ab - at + 1)
        px = bytearray(320 * 257)
        px[at * 320:(ab + 1) * 320] = strip
        planes = [bytearray(PLANE) for _ in range(8)]
        for y in range(257):
            for xb in range(40):
                for i in range(8):
                    g = (px[y * 320 + xb * 8 + i] * 63 + 127) // 255
                    if not g:
                        continue
                    bit = 0x80 >> i
                    for p in range(6):
                        if g >> p & 1:
                            planes[p][y * 40 + xb] |= bit
                    planes[7][y * 40 + xb] |= bit
        with open(os.path.join(out, '%d.agp' % n), 'wb') as f:
            for pl in planes:
                f.write(pl)
        if preview:
            from PIL import Image
            Image.frombytes('L', (320, 257), bytes(px)).save(os.path.join(out, 'photo%d.png' % n))
    print('1.agp .. 8.agp geschrieben (je %d Bytes)' % (8 * PLANE))


# Boot Hill (--hill): PC-HILL.DAT (320x200 linear, 8 Bit + VGA-Palette) =
# derselbe Huegel wie Amiga (272x184 links oben). Ziel: hills.agh fuer den
# Slave im Raster des Amiga-hills.lbm (Planes $2800 auseinander): Huegel ->
# (48, 29), die Weg-Stuecke daraus ausgeschnitten (HILL_PIECES), Rest Amiga.
# Farben: 0-15 Amiga, PC-Farben (72) auf Indizes 16-95 mit unterem Nibble != 0
# (das Spiel rechnet BOB-Masken aus den Planes 1-4); PC-Index 0 -> 0
# (schwarz bzw. in den Stuecken durchsichtig).
HILL_PARTS = [((0, 0, 272, 184), (48, 29))]        # Huegel
# Weg-Stuecke: Ausschnitte des Huegels, die das Spiel ueber die Rekruten legt.
# Im Amiga-Bogen Pixel fuer Pixel gefunden: Stueck (Rechteck im Bogen) <-
# Huegelstelle (im Bogen). Sie werden aus dem eingesetzten PC-Huegel an genau
# dieser Stelle gefuellt, Umriss = Amiga-Maske -> passen exakt.
HILL_PIECES = [((272, 14, 288, 27), (303, 63)),     # oben, klein
               ((288, 13, 320, 29), (276, 88)),     # oben, gross
               ((288, 213, 318, 243), (288, 125))]  # unten
HILL_SLOTS = [i for i in range(16, 96) if i & 15]
HILL_PLANE = 0x2800


def write_hill(pc, amiga_dir, out, preview=False):
    from ilbm import ilbm
    am = [f for f in os.listdir(amiga_dir) if f.lower() == 'hills.lbm']
    if not am:
        sys.exit('hills.lbm fehlt in ' + amiga_dir)
    w, h, idx_amiga, cma = ilbm(open(os.path.join(amiga_dir, am[0]), 'rb').read())
    idx = bytearray(idx_amiga)
    hd = pc.read('HILL.DAT')
    vga = hd[64000:64768]
    remap, pal = {0: 0}, bytearray(768)
    pal[0:48] = cma[:48]
    for (sx0, sy0, sx1, sy1), (dx, dy) in HILL_PARTS:
        for y in range(sy1 - sy0):
            for x in range(sx1 - sx0):
                c = hd[(sy0 + y) * 320 + sx0 + x]
                if c not in remap:
                    if len(remap) > len(HILL_SLOTS):
                        sys.exit('HILL.DAT: mehr als %d Farben' % len(HILL_SLOTS))
                    s = HILL_SLOTS[len(remap) - 1]
                    remap[c] = s
                    pal[s * 3:s * 3 + 3] = bytes(v * 255 // 63 for v in vga[c * 3:c * 3 + 3])
                idx[(dy + y) * w + dx + x] = remap[c]
    amiga = bytes(idx_amiga)
    for (x0, y0, x1, y1), (hx, hy) in HILL_PIECES:
        for y in range(y1 - y0):
            for x in range(x1 - x0):
                i = (y0 + y) * w + x0 + x
                idx[i] = idx[(hy + y) * w + hx + x] if amiga[i] else 0
    planes = [bytearray(HILL_PLANE) for _ in range(8)]
    for y in range(h):
        for xb in range(40):
            for p in range(8):
                v = 0
                for i in range(8):
                    if idx[y * w + xb * 8 + i] >> p & 1:
                        v |= 0x80 >> i
                planes[p][y * 40 + xb] = v
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'hills.agh'), 'wb') as f:
        for pl in planes:
            f.write(pl)
        f.write(pal)
    print('hills.agh geschrieben (%d Bytes), PC-Huegel %d Farben' % (8 * HILL_PLANE + 768, len(remap) - 1))
    if preview:
        from PIL import Image
        im = Image.frombytes('P', (w, h), bytes(idx))
        im.putpalette(bytes(pal))
        im.convert('RGB').save(os.path.join(out, 'hills_agh.png'))


# Hubschrauber-Zwischensequenz (--play AMIGA-DATA): <terrain>play.agc.
# Amiga: <terrain>play.lbm 320x300, 3 Planes, Streifen (Bogenzeilen):
#   0-63 Himmel (PF1, sky.pl8), 64-175 Wald (PF1, fgnd.pl8),
#   176-250 Berge (PF2, mid.pl8), 252-299 Vordergrund (PF2, fgn2.pl8);
# das Spiel kopiert sie bei $28a70 in die Playfields (Dual Playfield).
# PC: <terrain>P1-P5.DAT, 320 breit, Mode X, eine gemeinsame VGA-Palette:
#   P4 Himmel, P5 Wald/Landschaft, P3 Berge, P1 Vordergrund (P2 entfaellt).
# Jede PC-Ebene wird senkrecht auf ihren Amiga-Streifen gestreckt und auf
# 15 Farben (1-15) reduziert, PC-Index 0 -> 0 (durchsichtig).
# Datei: 4 Planes x 12000 (40 Bytes x 300 Zeilen, Plane-Abstand $2ee0 wie
# der Bogen im Speicher), danach 4 x 16 Farben $0RGB (sky, mid, fgnd, fgn2),
# danach 1 Wort Modus (siehe PLAY_CANOPY).
PLAY_BANDS = [('sky', 4, 0, 64), ('fgnd', 5, 64, 176),
              ('mid', 3, 176, 251), ('fgn2', 1, 252, 300)]
# Wie die PC-Fassung (von oben): Himmel P4, Berge P3, Blaetterdach (P2 oben,
# darunter P1), Staemme/Pflanzen P5. Der Waldstreifen (PF1) wird daraus
# zusammengesetzt: P5 unten buendig, Blaetterdach P2+P1 oben darueber;
# der Vordergrundstreifen bleibt leer. Im Slave liegt PF1 ab dem Waldstreifen
# vor PF2, das Blaetterdach verdeckt so den Fuss der Berge.
# Nur fuer Terrains in PLAY_CANOPY (per PC-Bildvergleich bestaetigt); die
# anderen: P5 Wald, P1 Vordergrund (Slave: Vordergrund vor dem Wald).
# Am Dateiende 1 Wort Modus: 1 = Blaetterdach, 0 = Vordergrund.
# Himmel nicht strecken (PC zeichnet P4 immer in Originalhoehe, Moor nur
# 29, Eis 36 Zeilen; gestreckt auf 64 sieht er verschmiert aus)
SKY_KEEP = ('mor', 'ice')
PLAY_CANOPY = ()        # (Versuch verworfen: P5 enthaelt die Kronen selbst,
                        #  P1 ist der Vordergrund unten; P2 entfaellt)
PLAY_PALS = ('sky', 'mid', 'fgnd', 'fgn2')
# Die Berge (PF2) liegen auf den Bildschirmzeilen 96-170 vor dem Wald (PF1 ab
# Zeile 136 = Bergstreifen-Zeile 40). Amiga hat dort einen geschlossenen
# Huegelfuss; die PC-Berge haben Luecken -> dort mit der untersten Zeile des
# PC-Himmels fuellen, sonst schaut das Blaetterdach durch.
MID_FILL = 40
P2_OVERLAP = 2          # Kronenrand P2 ueberlappt die Oberkante von P5
FGND_SKIP = 2


def write_play(pc, amiga_dir, out, preview=False):
    from ilbm import ilbm
    os.makedirs(out, exist_ok=True)
    for terrain in ('jun', 'des', 'ice', 'mor', 'int'):
        lbm = [f for f in os.listdir(amiga_dir) if f.lower() == terrain + 'play.lbm']
        if not lbm:
            print('%splay.lbm fehlt, uebersprungen' % terrain)
            continue
        w, h, idx_a, _ = ilbm(open(os.path.join(amiga_dir, lbm[0]), 'rb').read())
        idx = bytearray(idx_a)                  # Zeile 251 u.a.: Amiga bleibt
        pals = {}
        layers = {}
        for name, layer, y0, y1 in PLAY_BANDS:
            t = pc.read('%sP%d.DAT' % (terrain.upper(), layer))
            px, vga = t[:-768], t[-768:]
            rows = len(px) // 320
            img = bytearray(320 * rows)
            q = len(px) // 4
            for p in range(4):
                blk = px[p * q:(p + 1) * q]
                for y in range(rows):
                    img[y * 320 + p:y * 320 + 320:4] = blk[y * 80:y * 80 + 80]
            layers[name] = (img, rows, vga)
            if name == 'fgnd' and terrain in PLAY_CANOPY:   # + Blaetterdach P2, P1
                cl_rows = {}
                for cl in (2, 1):
                    tc = pc.read('%sP%d.DAT' % (terrain.upper(), cl))
                    cpx = tc[:-768]
                    cr = len(cpx) // 320
                    ci = bytearray(320 * cr)
                    cq = len(cpx) // 4
                    for p in range(4):
                        blk = cpx[p * cq:(p + 1) * cq]
                        for y in range(cr):
                            ci[y * 320 + p:y * 320 + 320:4] = blk[y * 80:y * 80 + 80]
                    cl_rows[cl] = [ci[y * 320:(y + 1) * 320] for y in range(cr)]
                # P1 (vorn) ueberlappt den unteren Teil von P2: sein lueckiger
                # oberer Rand (Blattspitzen) liegt auf P2, sonst bleibt ein Spalt
                p1 = cl_rows[1]
                ov = next((y for y, r in enumerate(p1)
                           if sum(1 for v in r if v) >= 0.9 * 320), 0)
                canopy = [bytearray(r) for r in cl_rows[2]]
                start = max(0, len(canopy) - ov)
                for y, r in enumerate(p1):
                    if start + y >= len(canopy):
                        canopy.append(bytearray(320))
                    row = canopy[start + y]
                    for x in range(320):
                        if r[x]:
                            row[x] = r[x]
                band = y1 - y0
                comp = bytearray(320 * band)
                top = band - rows                   # P5 unten buendig
                for y in range(rows):
                    if 0 <= top + y < band:
                        comp[(top + y) * 320:(top + y + 1) * 320] = img[y * 320:(y + 1) * 320]
                for y, row in enumerate(canopy[:band]):
                    for x in range(320):
                        if row[x]:
                            comp[y * 320 + x] = row[x]
                layers[name] = (comp, band, vga)
            if name == 'fgn2' and terrain in PLAY_CANOPY:   # Vordergrund: leer
                layers[name] = (bytearray(320), 1, vga)
        # Waldstreifen wie die PC-Fassung: P5 unten buendig (ungestreckt),
        # darauf der Kronenrand P2 (helle Kuppen, ragt in die Berge), P5 vorn
        img5, r5, vga5 = layers['fgnd']
        band = 176 - 64
        t2 = pc.read('%sP2.DAT' % terrain.upper())
        px2 = t2[:-768]
        r2 = len(px2) // 320
        img2 = bytearray(320 * r2)
        q2 = len(px2) // 4
        for p in range(4):
            blk = px2[p * q2:(p + 1) * q2]
            for y in range(r2):
                img2[y * 320 + p:y * 320 + 320:4] = blk[y * 80:y * 80 + 80]
        comp = bytearray(320 * band)
        top5 = band - r5
        top2 = top5 - r2 + P2_OVERLAP
        for y in range(r2):
            if 0 <= top2 + y < band:
                for x in range(320):
                    if img2[y * 320 + x]:
                        comp[(top2 + y) * 320 + x] = img2[y * 320 + x]
        for y in range(r5):
            if 0 <= top5 + y < band:
                for x in range(320):
                    if img5[y * 320 + x]:
                        comp[(top5 + y) * 320 + x] = img5[y * 320 + x]
        layers['fgnd'] = (comp, band, vga5)
        sky_img, sky_rows, sky_vga = layers['sky']
        sky_band = PLAY_BANDS[0][3] - PLAY_BANDS[0][2]

        def sky_rgb(j, x):
            # Himmel so, wie er im Himmelsstreifen (Zeile j) erscheint
            if terrain in SKY_KEEP:
                sy = j % (2 * sky_rows)
                if sy >= sky_rows:
                    sy = 2 * sky_rows - 1 - sy
            else:
                sy = j * sky_rows // sky_band
            c = sky_img[sy * 320 + x]
            return tuple(v * 255 // 63 for v in sky_vga[c * 3:c * 3 + 3])
        for name, layer, y0, y1 in PLAY_BANDS:
            img, rows, vga = layers[name]
            band = y1 - y0
            src = []
            for y in range(band):
                if name == 'fgnd':
                    # Wald ungestreckt, unten buendig: oben bleibt Platz, die
                    # Kronen verdecken nur den Fuss der Berge (wie PC)
                    sy = y - (band - rows)
                elif name == 'sky' and terrain in SKY_KEEP:
                    # wie PC: Himmel ungestreckt ab oben; darunter gespiegelt
                    # weiter (keine Streifen wie bei Wiederholen der Zeile)
                    sy = y % (2 * rows)
                    if sy >= rows:
                        sy = 2 * rows - 1 - sy
                elif name == 'mid' and rows < band:
                    # Berge oben ungestreckt (wie PC, Taeler bleiben ueber
                    # MID_FILL -> durchsichtig, Himmel dahinter), nur der
                    # Fuss (hinter dem Wald) wird auf den Streifen gestreckt
                    k = min(MID_FILL, rows)
                    sy = y if y < k else k + (y - k) * (rows - k) // (band - k)
                else:
                    sy = y * rows // band
                for x in range(320):
                    c = img[sy * 320 + x] if 0 <= sy < rows else 0
                    if c:
                        src.append(tuple(v * 255 // 63 for v in vga[c * 3:c * 3 + 3]))
                    elif name == 'mid' and y >= MID_FILL:
                        # Luecken vor dem Wald: Himmel, von unten nach oben
                        # gespiegelt fortgesetzt (vorher nur die unterste
                        # Zeile -> senkrechte Streifen in falschen Farben)
                        src.append(sky_rgb(max(0, sky_band - 1 - (y - MID_FILL)), x))
                    else:
                        src.append(None)
            fg = [c for c in src if c]
            qpal, qi = median_cut(fg or [(0, 0, 0)], 15)
            qp = [v for c in qpal for v in c] + [0] * 48
            k = 0
            for i, c in enumerate(src):
                if c:
                    idx[(y0 + i // 320) * 320 + i % 320] = qi[k] + 1
                    k += 1
                else:
                    idx[(y0 + i // 320) * 320 + i % 320] = 0
            if name == 'fgnd':
                # die Copperliste schaltet bei Zeile 136 auf diesen Streifen um
                # (~27 Befehle): seine ersten Zeilen erscheinen mit halb
                # umgestellten Pointern/Farben -> durchsichtig lassen (Amiga:
                # Inhalt auch erst ab Zeile 1)
                for i in range(FGND_SKIP * 320):
                    idx[y0 * 320 + i] = 0
            cols = [0]
            for n in range(15):
                r, g, b = qp[n * 3:n * 3 + 3]
                cols.append((r + 8) // 17 << 8 | (g + 8) // 17 << 4 | (b + 8) // 17)
            pals[name] = cols
        plane = 40 * h
        planes = [bytearray(plane) for _ in range(4)]
        for y in range(h):
            for xb in range(40):
                for p in range(4):
                    v = 0
                    for i in range(8):
                        if idx[y * w + xb * 8 + i] >> p & 1:
                            v |= 0x80 >> i
                    planes[p][y * 40 + xb] = v
        fn = os.path.join(out, terrain + 'play.agc')
        with open(fn, 'wb') as f:
            for pl in planes:
                f.write(pl)
            for name in PLAY_PALS:
                f.write(struct.pack('>16H', *pals[name]))
            f.write(struct.pack('>H', 1))   # Modus 1: Wald vor Bergen, Vordergrund vor Wald
            # Hubschrauberfarben wie PC: PARAHELI.DAT ab $F00, 16 je Terrain
            # (Reihenfolge jun, des, ice, mor, int), ersetzen <terrain>heli.pal
            ph = pc.read('PARAHELI.DAT')
            o = 0xF00 + 0x30 * ('jun', 'des', 'ice', 'mor', 'int').index(terrain)
            f.write(struct.pack('>16H', *[round(ph[o + 3 * i] * 15 / 63) << 8 |
                                          round(ph[o + 3 * i + 1] * 15 / 63) << 4 |
                                          round(ph[o + 3 * i + 2] * 15 / 63) for i in range(16)]))
        print('%s: %d Bytes' % (os.path.basename(fn), 4 * plane + 162))
        if preview:
            from PIL import Image
            im = Image.new('RGB', (w, h))
            band_of = [None] * h
            for name, _, y0, y1 in PLAY_BANDS:
                for y in range(y0, y1):
                    band_of[y] = name
            data = []
            for y in range(h):
                cols = pals.get(band_of[y]) or [0] * 16
                for x in range(w):
                    c = cols[idx[y * w + x] & 15]
                    data.append(((c >> 8 & 15) * 17, (c >> 4 & 15) * 17, (c & 15) * 17))
            im.putdata(data)
            im.save(os.path.join(out, terrain + 'play_agc.png'))


# Schriftzuege im Bogen <terrain>copt (PC und Amiga an derselben Stelle,
# Frame-Tabelle des Spiels ab $DCDA): x0, x1 (inkl.), y0, y1 (exkl.)
WORDS = [('COMPLETE', 0, 127, 199, 219), ('PHASE', 112, 190, 176, 196),
         ('MISSION', 0, 99, 179, 199), ('GAMEOVER', 128, 222, 150, 175),
         ('TRY', 81, 131, 238, 255), ('AGAIN', 144, 220, 238, 255)]
WORDS_Y0, WORDS_Y1 = 150, 255
COPT_H = 337


def write_words(pc, amiga_dir, out, preview=False):
    """<terrain>copt.agw: 16 Textfarben ($0RGB, PC-Block 16 der COPT-Palette)
    + Zeilen 150-254 des Amiga-Bogens <terrain>copt.lbm (4 Planes x 40 Byte
    x 105 Zeilen), in den Wort-Rechtecken die PC-Pixel."""
    from ilbm import ilbm
    os.makedirs(out, exist_ok=True)
    for terrain in ('jun', 'des', 'ice', 'mor', 'int'):
        lbm = [f for f in os.listdir(amiga_dir) if f.lower() == terrain + 'copt.lbm']
        if not lbm:
            print('%scopt.lbm fehlt, uebersprungen' % terrain)
            continue
        w, h, am, _ = ilbm(open(os.path.join(amiga_dir, lbm[0]), 'rb').read())
        if (w, h) != (320, COPT_H):
            sys.exit('%s: unerwartete Groesse %dx%d' % (lbm[0], w, h))
        d = pc.read(terrain.upper() + 'COPT.DAT')
        px = bytearray()
        for b in d[:160 * COPT_H]:
            px += bytes((b >> 4, b & 15))
        vga = d[160 * COPT_H:160 * COPT_H + 768]
        idx = bytearray(am)
        for _, x0, x1, y0, y1 in WORDS:
            for y in range(y0, y1):
                for x in range(x0, x1 + 1):
                    idx[y * 320 + x] = px[y * 320 + x]
        cols = []
        for i in range(16, 32):
            r, g, b = (round(v * 15 / 63) for v in vga[3 * i:3 * i + 3])
            cols.append(r << 8 | g << 4 | b)
        data = bytearray(struct.pack('>16H', *cols))
        for p in range(4):
            for y in range(WORDS_Y0, WORDS_Y1):
                for xb in range(40):
                    v = 0
                    for x in range(8):
                        if idx[y * 320 + xb * 8 + x] >> p & 1:
                            v |= 0x80 >> x
                    data.append(v)
        fn = os.path.join(out, terrain + 'copt.agw')
        open(fn, 'wb').write(data)
        print('%s: %d Bytes' % (os.path.basename(fn), len(data)))
        if preview:
            from PIL import Image
            im = Image.new('RGB', (320, WORDS_Y1 - WORDS_Y0))
            im.putdata([((cols[c] >> 8) * 17, (cols[c] >> 4 & 15) * 17, (cols[c] & 15) * 17) if c else (0, 0, 0)
                        for y in range(WORDS_Y0, WORDS_Y1) for c in idx[y * 320:y * 320 + 320]])
            im.save(os.path.join(out, terrain + 'copt_agw.png'))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('dat', help='CF_ENG.DAT')
    ap.add_argument('--mission', type=int, default=2)
    ap.add_argument('--out', default='.')
    ap.add_argument('--preview', action='store_true')
    ap.add_argument('--title', action='store_true', help='CFTITLE.AGA fuer den AGA-Slave erzeugen')
    ap.add_argument('--agb', action='store_true', help='<name>.agb Tilesets fuer den AGA-Slave erzeugen')
    ap.add_argument('--photos', action='store_true', help='1.agp..8.agp Entwicklerfotos fuer den AGA-Slave')
    ap.add_argument('--hill', metavar='AMIGA-DATA', help='hills.agh (Boot Hill) fuer den AGA-Slave, braucht das Amiga-hills.lbm')
    ap.add_argument('--play', metavar='AMIGA-DATA', help='<terrain>play.agc (Hubschrauber-Sequenz), braucht die Amiga-<terrain>play.lbm')
    ap.add_argument('--words', metavar='AMIGA-DATA', help='<terrain>copt.agw (Schriftzuege Mission/Phase complete usw.), braucht die Amiga-<terrain>copt.lbm')
    a = ap.parse_args()

    pc = PCArchive(a.dat)
    if a.title:
        write_title(pc, a.out)
    if a.agb:
        write_agb(pc, a.out)
    if a.photos:
        write_photos(pc, a.out, a.preview)
    if a.hill:
        write_hill(pc, a.hill, a.out, a.preview)
    if a.play:
        write_play(pc, a.play, a.out, a.preview)
    if a.words:
        write_words(pc, a.words, a.out, a.preview)
    mp = pc.read('MAPM%d.MAP' % a.mission)
    base_name = mp[0:0x10].split(b'\0')[0].decode().upper()
    sub_name = mp[0x10:0x20].split(b'\0')[0].decode().upper()
    w, h = struct.unpack('>HH', mp[0x54:0x58])
    cells = [v & 0x1ff for v in struct.unpack('>%dH' % (w * h), mp[0x60:0x60 + 2 * w * h])]
    terrain = base_name[:3]
    print('Mission %d: %dx%d Tiles, %s + %s, Sprites %sARMY.DAT' % (a.mission, w, h, base_name, sub_name, terrain))

    b = pc.read(base_name)
    tiles = sheet_tiles(b, 240) + sheet_tiles(pc.read(sub_name), 160)
    vga = bytearray(b[64000:64768])
    used = {p for c in set(cells) for p in tiles[c]}
    if max(used) >= SPR_BASE:
        sys.exit('Terrain benutzt Farbe >= %d, Sprite-Farbbereich kollidiert' % SPR_BASE)

    army = pc.read(terrain + 'ARMY.DAT')
    vga[SPR_BASE * 3:SPR_BASE * 3 + 48] = army[160 * 336:160 * 336 + 48]
    pal = bytes(v * 255 // 63 for v in vga)

    os.makedirs(a.out, exist_ok=True)
    with open(os.path.join(a.out, 'tiles.bin'), 'wb') as f:
        for t in tiles:
            f.write(tile_to_planar(t))
    with open(os.path.join(a.out, 'map.bin'), 'wb') as f:
        f.write(struct.pack('>HH', w, h) + struct.pack('>%dH' % len(cells), *cells))
    with open(os.path.join(a.out, 'palette.bin'), 'wb') as f:
        for i in range(256):
            r, g, bb = pal[i * 3:i * 3 + 3]
            f.write(struct.pack('>I', r << 16 | g << 8 | bb))
    frames = sprite_frames(army, WALK_FRAMES)
    with open(os.path.join(a.out, 'sprites.bin'), 'wb') as f:
        for fr in frames:
            f.write(sprite_to_planar(fr))
    print('geschrieben: tiles.bin, map.bin, palette.bin, sprites.bin (%d Frames)' % len(frames))

    if a.preview:
        from PIL import Image
        img = Image.new('P', (w * 16, h * 16))
        img.putpalette(pal)
        for i, c in enumerate(cells):
            img.paste(Image.frombytes('P', (16, 16), tiles[c]), ((i % w) * 16, (i // w) * 16))
        img.convert('RGB').save(os.path.join(a.out, 'preview.png'))
        sp = Image.new('P', (SPR_W * 3 * 4, SPR_H * 8 * 4))
        sp.putpalette(pal)
        for i, fr in enumerate(frames):
            t = Image.frombytes('P', (SPR_W, SPR_H), bytes(SPR_BASE + c for c in fr))
            sp.paste(t.resize((SPR_W * 4, SPR_H * 4)), ((i % 3) * SPR_W * 4, (i // 3) * SPR_H * 4))
        sp.convert('RGB').save(os.path.join(a.out, 'preview_sprites.png'))
        print('preview.png / preview_sprites.png geschrieben (Zeile = Richtung 0..7)')


if __name__ == '__main__':
    main()
