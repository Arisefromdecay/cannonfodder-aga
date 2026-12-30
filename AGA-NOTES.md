# Cannon Fodder AGA – Projektnotizen

Ziel: AGA-Variante des Cannon-Fodder-WHDLoad-Slaves (Basis: Wepls `games/CannonFodder/cannonfodder.asm`, Public Domain) mit 256-Farben-Grafik aus der **PC-DOS-CD-Fassung** (`CF_ENG.DAT`, z.B. GOG). Nur Version **en1** (`_plen1`). Spiel-Logik bleibt das Original-Amiga-Exe.

Quelle: `cannonfodder_aga.asm` (Barfly-Syntax, assembliert auch mit vasm). Konverter: `tools/fodder_pc2aga.py` (+ `tools/lzhuf.py`, `tools/rnc.py`). Disassembler: `tools/disasm.py` (capstone) erzeugt `FODDERC_cl.asm` aus `fodderc.bin` (RNC-entpacktes `FODDERC`) + `fodder.rel`; Labels `lbCnnnnnn`/`lbLnnnnnn` = Exe-Offset, passend zu Wepls `CLAUDE.md`. Achtung: der Disassembler hält manche Variablen für Code (z.B. `lbC001492` ist eine Variable).

Alle Adressen unten: Exe-Offsets (Basis $80000 im Original, relocated nach ExpMem) bzw. absolute Chip-Adressen (< $80000 oder AGA-Bereich ≥ $80000 in BaseMem).

## Stand (10.11.2026)

Fertig und vom Nutzer getestet (UAE + Minimig-AGA auf MiSTer):
- Spielbildschirm mit 8 Bitplanes, PC-Tiles in 256 Farben, Scrolling perfekt (kein Flackern, kein Split-Fehler).
- PC-Titelbild (`CFTITLE.AGA`) mit eigener Copperliste.
- Puffer löschen/kopieren/tauschen inkl. Planes 5–8, Einzel-Tile-Zeichner, erster Bildschirm beim Missionsstart.
- PC-Palette folgt der Überblendung des Spiels.

Zuletzt geändert und getestet (WinUAE, 10.11.2026):
- **Positionskarte beim Missionsstart** (`$268CE`, aufgerufen von `$62C2`, wenn `$2A7C` ≠ 0): Analyse des Speicherabzugs vom 10.11.: Das ist **nicht** die Kartenansicht `$26B14`, sondern eine eigene Anzeige. Ablauf: `$610` löschen → `$26896` (Fade 0) → Front-Puffer ↔ Sicherung `$B11FA` tauschen (Karte liegt in der Sicherung) → `$26A34` setzt Pointer (**= `_ptr2`**) → `$2685A` Fade `$10` → Schleife mit blinkendem Marker (HW-Sprite) bis Klick → Fade 0 → zurücktauschen → `$610` setzen → Fade `$10`. Weil `$610` = 0, ruft der Interrupt `$6624` (`_ptr1`) nicht auf.
  - Fehler 1 (Karte schwarz, nur Menü + rotes Kreuz): `_ptr2` schaltete AGA **ein** → 4-Plane-Karte mit PC-Farben 0–15, PC-Palette auf Fade 0 eingefroren. Jetzt: `_ptr2` = AGA aus (Original-Pointer, beide Sätze, Planes 5–8 leer, Spielfarben).
  - Fehler 2 (Landschaft blitzt vor dem Schwarz auf, nur AGA, Original nicht – getestet): erster Versuch `_blackout` an `$26896` half nicht. Ursache allgemeiner: `_ptr1` übernahm `$17C0` jedes Frame sofort, das Spiel schreibt seine Farben aber erst beim Aufruf von `$CDE8` – das Spiel ändert `$17C0` oft vorher (z.B. `$CD50`, `$266D6`). Jetzt: `PL_PS $CDE8,_fadehook` – PC-Palette wird genau dort mit derselben Stufe gebaut; `_ptr1` setzt nur noch AGAPAL ein (Neubau nur nach Palettenladen, Stufe `_gamefade`). `_blackout` entfernt. Getestet (WinUAE, 10.11.): Aufblitzen weg.
  - Die frühere Annahme „`_ptr2` = Missionsstart, Split-Sprung erst ab dem zweiten Frame“ war falsch; die Sonderfälle für `d2` im AGA-Zweig von `_ptrs` sind entfernt.
- Positionskarte jetzt korrekt (getestet in WinUAE, 10.11.). Kartenansicht im Spiel (`$26B14`, `_mapon`): getestet, ok.

Offen:
1. **Stufe 3: Figuren (BOBs)** mit 8 Planes + PC-Grafik. **3a erledigt** (Amiga-Figuren mit Planes 5–8, siehe Analyse unten); offen: **3b** PC-Grafik. **Entscheidung (11.11.): PC-Sprites, nicht 3DO.** 3DO-Bögen (`<terrain>ARMY.LBM`, 320×336, 8 Planes, ~75 Farben, gleiches Frame-Raster wie PC) sehen besser aus, haben aber in den Schwimm-Frames das 3DO-Wasser (blau) eingezeichnet → passt nur zu 3DO-Tiles. PC: 16 Farben = 4 Planes Daten wie bisher, Planes 5–8 nur fester Farbbereich (Maskenblit) → halbe Blitterzeit. Soldaten/Gegner/Explosionen/Schüsse werden noch 4-planig gezeichnet → falsche Farben über Planes 5–8 der Landschaft. Routinen: Sprite-Blit `$22350–$22462` (Shift, A/B/C/D, `dbra d4` über 4 Planes), Cookie-Cut `$237A0–$23812` (Haupt-BOB-Zeichner?), Hintergrund sichern `$1C852–$1C8F6` und zurückschreiben `$1C8F8–$1C9C4`. Sprite-Sheet-Zeiger evtl. über `$1FEA`. PC-Sprites: `<terrain>ARMY.DAT` usw. (4 Bit, s.u.). Geplante Farbaufteilung: BOB-Farben 224–239 (dort landen schon die 16 Amiga-Spielfarben, siehe Palette).
2. Rechteck-Kopien `$22610–$2274E`, `$22764–$228AE` (5 Blits, Aufrufer `$28D2E`, vermutlich Parallax/Heli) – nur 4(+1) Planes, außerhalb der Mission wohl harmlos.
3. Rechteck-Tausch `$6AFA` (mit Stride d3, d2 Zeilen) nicht angepasst.
4. ~~Kosmetik: Titel ohne Ein-/Ausblenden.~~ Erledigt (11.11., getestet): `_buildtpal` baut die 256 Farben der Titelliste mit Fade-Stufe; `_titleon` setzt `_titleact` und startet mit `_gamefade` (schwarz), `_fadehook` baut bei jedem `$CDE8` neu, `_disarm` löscht `_titleact`.
5. ~~Erledigt~~ **Aufblitzen in einer Farbe beim Einblenden nach dem Briefing-Klick**, nur bei der **ersten** Mission (nach Tod/Neustart nicht), nur auf langsamer CPU (MiSTer weiß, WinUAE A1200 cycle-exact rot, schnelles WinUAE nicht).
   - Erster Verdacht Register 128–223 (`EMPTYCOL`, Testbau grün) **widerlegt**: blitzte weiter rot. `EMPTYCOL` bleibt trotzdem (schwarz, harmlos).
   - Jetzige Erklärung: im ersten AGA-Frame schaltet `_ptr1` den Split-Sprung (Planes 5–8) noch für **diesen** Frame scharf, der Vorspann-Wechsel auf AGAPAL wirkt aber erst im **nächsten** → ein Frame mit 8 Planes und Farbregistern 16–127 vom vorigen Bildschirm (Titel: Mohnblume rot / alter Titel weiß). Beim zweiten Mal stehen dort schon die (schwarzen) PC-Farben. Korrektur: Sprung nur, wenn `COP_JMP` schon vor diesem `_ptr1` auf AGAPAL stand. **Getestet (11.11.): weg auf MiSTer und WinUAE.**
6. 3DO-Titelbild (`CFTITLE.AGA` aus `fodder3do_title.py`): in WinUAE noch nicht getestet.
7. **Texte unter den Entwicklerfotos fehlten** ("STARRING … JOOLS as James Dean", "a Sensible Software Game"): keine AGA-Ursache. Mit Option **C2** (Skip `endorsed` screen, vom Nutzer ergänzt, nicht von Wepl) machte `PL_R $1CE08` den Bildschirm komplett weg – nur dieser lädt `FONT.RAW` (Liste `$1D2EE` → `$57F40`, Fonttabelle `$CFCE`). Die Texte sind BOBs (`$22464` → `$2378C`), ohne Font leer. Jetzt `PL_P $1CE08,_skipendorsed`: lädt nur die Liste `$1D2EE` über `$6B24`. Gilt nur für en1 (`_plen1`); `_plen2` u.a. (`PL_R $1CEDE`) nicht angepasst – laut Nutzer zeigen die anderen Sprachversionen den `endorsed`-Bildschirm ohnehin nicht, daher vernachlässigbar. Getestet (11.11.): Texte erscheinen.
8. **PC-Entwicklerfotos** (`1.agp`–`8.agp`, `fodder_pc2aga.py --photos`): PC `1.DAT`–`8.DAT` (Mode X, 64 Graustufen) senkrecht auf die Zeilen der Amiga-Fotos gestreckt (Amiga = PC × ~1,17, PAL; x identisch; Tabelle `PHOTO_ROWS`). Pixel = 128 + Grau (Planes 1–6, Plane 8 = 1), Schwarz = 0. `_agaload`: Ladeziel `$75F40` (= BUFA−32, Amiga-Foto mit 16-Farben-Palette) → `_agaphoto` lädt Planes 1–4 über BUFA, 5–8 nach P58A, Vorspann: Planes 5–8 = P58A, COP2 → PHOTOPAL. Fade über `_fadehook` (`_buildphoto`). Text-BOBs bleiben in Farben 0–15 (Spielpalette). Aus in `_notingame`/`_leave`. Planes 5–8 während des Ladens aus (siehe unten). Getestet (11.11.): Fotos ok, kein Aufblitzen.

## Hubschrauber-Zwischensequenz: Analyse (12.11., Beginn)

- **PC:** `<terrain>P1`–`P5.DAT`, je 320 breit im **Mode-X**-Layout + 768 Byte Palette (bei allen fünf gleich, Indizes bis 111). Dschungel: P1 Blattwerk vorn 45 Zeilen, P2 Büsche 18, P3 Schneeberge 56, P4 Himmel/Wolken 48, P5 Dschungel mit Stämmen 92. `PARAHELI.DAT` (3840 + 768) vermutlich Hubschrauber.
- **Amiga:** Ladeliste `$6BAE` (bei `$276CA`): `<terrain>play.lbm` (320×300, **3 Planes**, 4 Streifen) → Exe `$EF58A`, `<terrain>sky/mid/fgnd/fgn2.pl8` (je 8 Farben) → Exe `$80102/$80112/$80122/$80132`, `<terrain>heli.pal` → `$80142`.
- Ablauf `$27682…$2786C`: Copperliste `$3220` aus `$27514` (24 Worte, alte gesichert in `$1F82`), **`BPLCON0 $6400` = 6 Planes Dual Playfield**, `$1E08` = −1 (BOBs mit 5 Planes), `$2786E` tauscht Grafik in Chip (`$57F60` ↔ Exe `$EF58A`, `$2327` Langworte; `$C92EA` → `$3488A` mit `$6AFA`), Schleife `$277C2` bis `$26E8`, Ende stellt Copperliste/`BPLCON0 $4000` wieder her (`$2785C`, bei uns `_bpl4`). Rechteck-Kopien `$22610`/`$22764` (Aufrufer `$28D2E`, `$28F36`) gehören hierher.
- **Abzug (12.11.):** Spielliste: `BPLCON0 $6600` (6 Planes Dual PF), Modulo `$28` (Zeilen 80 Byte = 640 breit), DIW `$2C91–$2CB1`, DDF `$38–$D0`. PF1 (Planes 1/3/5) Basis `$71000`/`$76000`/`$7B000`, PF2 (2/4/6) `$62000`/`$67000`/`$6C000` (+`$1A`), Plane-Abstand `$5000`. Streifen (WAITs): `$2C` Kopf; `$44` PF1 → `+$660`, Farben 0–7, `BPLCON1 $03`; `$88` PF1 `$72B8C`, Farben 0–7, `$94`; `$C4` PF2 `$64E5A`, Farben 8–15 (`$0190…`), `$93`, `BPLCON2 $24`; `$F8` PF1 `$74EA8`, Farben 0–7, `$73`, `BPLCON2 $44`; END bei `$335C`.
- Pro Frame schreibt das Spiel feste Stellen der Liste: Farben `$27B5A` (Fade-Stufe `$26E4`, Routine `$27C04` = 8 Farben, `d3`=4): `$3136`←`$162`, `$3272`←`$102` (sky), `$3156`←`$112` (mid, PF2-Startfarben), `$32B2`←`$122` (fgnd), `$32F6`←`$132` (fgn2, PF2), `$333A`←`$162`; Scrollwerte `$27C66` → `$3252/$3292/$32D2/$3316/$335A`; Pointer `$27CEC`/`$27DDE`.
- Playfields gefüllt u.a. durch `$27DF6` (Zwischenpuffer `$3FBEA` → PF1 `$71000`/`$751C8` über `$289F8`, PF2 `$62000` gelöscht über `$28A1E`); Weg der `play.lbm`-Streifen (Chip `$57F60` nach Tausch `$2786E`) in die Playfields und der 5-Planes-Hubschrauber-BOB noch **nicht** verfolgt. `$22610`/`$22764` = Rechteck-Kopien auf `$2828`-Puffern (nicht die Playfields).
- **Konzept (vom Nutzer gewählt): AGA Dual Playfield 4+4.** PF1 = Planes 1/3/5/7 (Farben 0–15), PF2 = 2/4/6/8 mit `BPLCON3` PF2OF = 16 (`$1000`) → Farben 16–31; `BPLCON0 $0611`. Jeden Frame aus der Spielliste eine eigene Liste erzeugen (Prolog COP2 → eigene Liste): Pointer Plane 7/8 parallel zu `$E0`/`$E4` (gleicher Versatz in eigenen Puffern, z.B. P58-Bereich, Spielpuffer sind in der Sequenz überschrieben), Farbblöcke ergänzen (PF1: +8 Farben `$0190–$019E`; PF2: Spielwerte `$0190…` → `$01A0…`, +8 Farben `$01B0…`), Zusatzfarben pro `.pl8` aus Konverter (16 Farben), Fade wie `$27C04`. Sprites → `BPLCON4` andere Bank. Planes 7/8 der Streifen: Weg der Grafik klären, dann Konverter (PC P1–P5 → 4 Streifen, je 15 Farben + durchsichtig).

## Hubschrauber-Zwischensequenz: umgesetzt (12./13.11., getestet alle Terrains)

- **Konverter** `fodder_pc2aga.py --play <amiga-data>` → `<terrain>play.agc` (48130 Byte, seit 14.11. 48162 mit Hubschrauberfarben): 4 Planes × 12000 (Raster wie `play.lbm`, Plane-Abstand `$2EE0`), 4 × 16 Farben `$0RGB` (sky, mid, fgnd, fgn2), 1 Wort Modus (unbenutzt). Streifen: Himmel = P4 (gestreckt), **Waldstreifen = P5 ungestreckt unten bündig + Kronenrand P2 darauf (2 Zeilen Überlappung, P5 vorn)**, erste 2 Zeilen leer (Copperliste schaltet dort um, ~27 Befehle → halbe Zeile), Berge = P3 (gestreckt, Lücken ab Streifenzeile 40 mit unterster Himmelszeile gefüllt), Vordergrund = P1. Je 15 Farben + durchsichtig.
- **Slave:** `_playload` (im ILBM-Hook) lädt `.agc`: Planes 1–3 über den Bogen, Plane 4 → `SHEET4` (`$AB000`), Farben → `_cutpal`; `_pl8hook` setzt die ersten 8 Farben der `.pl8` (Exe `$102/$112/$122/$132`); `_cutclr` (`PL_PS $28A3C`) leert `EXT1`/`EXT2`; `_cutstrip` (`PL_P $28A70`) kopiert die Streifen inkl. 4. Plane (`EXT1` = `$A0000` PF1-Plane 7, `EXT2` = `$A5000` PF2-Plane 8); `_cutframe` (`PL_PS $277E2`) baut jeden Frame aus der Spielliste eine eigene Liste (`CUTA`/`CUTB` `$D6400/$D6800`, Prolog COP2): `BPLCON0 $0611`, `BPLCON3 $1000` (PF2-Farben ab 16), `BPLCON4 $00FF` (Hubschrauber-Sprites 240–255, Kopf-Spritefarben über Bank 7), Plane-7/8-Pointer nach `E2`/`E6`, PF2-Farben 8–15 → 16–23, je 8 Zusatzfarben (Fade wie `$27C04`, Stufe `$26E4`).
- **Prioritäten:** `BPLCON2 $24` des Spiels steht vor dem WAIT `$C401`, gilt also ab Zeile 136 (Wald vor Bergen) – nicht ändern! Zusätzlich nach dem PF2-Farbblock des Vordergrunds (`$32F4`) `$64` (Vordergrund vor Wald; PC-Wald hat keine Lücken).
- Fehlversuche: P1 als Blätterdach (falsch – P1 ist der Vordergrund unten, P5 enthält die Kronen, P2 den Kronenrand); `$24`→`$64` an `$32D4` (holte die Berge vor den Wald); P5 auf den ganzen Streifen gestreckt (Wald zu hoch, gerade Kante).
- Alle Terrains vom Nutzer getestet (13.11.).
- **Himmel (13.11.):** PC zeichnet P4 immer ungestreckt ab dem oberen Fensterrand (OpenFodder `Graphics_PC.cpp`, `BackgroundPositions`: P4 ab Zeile 36, Höhe Dschungel 48, Wüste 58, Eis 36, Moor 29, Innen 64; PC-Fenster 160 Zeilen, Amiga ~176). Moor und Eis (`SKY_KEEP`) jetzt ungestreckt, darunter gespiegelt fortgesetzt (Wiederholen der letzten Zeile gibt Streifen); die anderen bleiben gestreckt. Getestet.
- **Berge (14.11.):** oben (bis `MID_FILL` = Zeile 40) ungestreckt, nur der Fuß hinter dem Wald auf den Streifen gestreckt. Vorher lagen im Dschungel (P3 56 → 75 Zeilen) Täler bis Zeile 49 und wurden mit der untersten Himmelszeile gefüllt (falsche Farben zwischen den Gipfeln); jetzt bleiben alle Täler über Zeile 40 durchsichtig (echter Himmel dahinter). Die Füllung (jetzt gespiegelter Himmel) greift nirgends mehr. Getestet.
- **Hubschrauberfarben (14.11.):** beide Fassungen färben ihn pro Terrain (gleiche Indizes): Amiga `<terrain>heli.pal` (32 Byte → Exe `$142`), PC `PARAHELI.DAT` ab `$F00`, 16 Farben je Terrain (jun, des, ice, mor, int). Dschungel identisch, sonst PC: Eis blau, Moor grün, Innen grau (Amiga: grün bzw. braun). `.agc` jetzt **48162 Byte** (+16 Hubschrauberfarben `$0RGB` nach dem Modus-Wort), `_pl8hook` ersetzt damit die geladene `heli.pal` (`_cutheli`); ältere `.agc` (48130) gehen weiter. Getestet.

- **Fehler in 1.0 (30.12.):** schwarze Teile in der Sequenz, wenn die nächste Mission dasselbe Terrain hat (z.B. Mission 1 → 2, beide jun). Das Spiel lädt die Liste `$6BAE` nur bei Terrainwechsel (`$278BA`, Vergleich mit `$172`), `_playload` löschte `_cutok` aber bei jedem ILBM (z.B. `juncopt.lbm`) → 4. Plane und Farben 8–15 fehlten. Jetzt nur noch bei einer neuen `<terrain>play.lbm` (1.1). Vom Nutzer getestet.

## PC-Schriftzüge PHASE/MISSION COMPLETE, TRY AGAIN, GAME OVER (13.11., getestet)

- Die Wörter liegen als fertige Grafik im Bogen `<terrain>copt` (PC und Amiga an derselben Stelle, Frame-Tabelle `$DCDA`, Einträge ab Exe `$FA1A`/`$1001A`/`$1016A`): COMPLETE (0,199) 9×20 Worte×Zeilen, PHASE (112,176) 6×20, MISSION (0,179) 8×20, GAME OVER (128,150) 7×25, TRY (80,238) 5×17, AGAIN (144,238) 7×17. Amiga: Figurenfarben (grau-weiß); PC: neu gezeichnet, **Block 16 der COPT-Palette** (Dunkelbraun–Orange–Beige).
- **Konverter** `--words <amiga-data>` → `<terrain>copt.agw` (16832 Byte): 16 Textfarben `$0RGB` + Zeilen 150–254 des Amiga-Bogens (4 Planes × 4200), in den Wort-Rechtecken die PC-Pixel.
- **Slave:** `_wordload` (ILBM-Hook, nach `copt.lbm` → `COPTW` `$3294A`, Planes `$34A8`) ersetzt die Zeilen; die Masken baut das Spiel erst danach (`$6F4A`). Farben 240–255 (Bank 7, 2. Hälfte) = Textfarben mit Fade (`_textcols`; Figuren landen dort nie, Tiles nur 0–95; HW-Sprites 112–127). `_cookie58` erkennt die 6 Frame-Starts (`_isword`) und setzt dann die Planes 5–8 unter der Maske; ab dem nächsten Frame Modus 1 (Planes 5–8 sichern/zurückschreiben, `_textseen`, bis zum Missionsende bzw. nächsten `copt.lbm`). Im ersten Frame (Planes 5–8 noch nicht gesichert) schreibt `_cookie58` die Planes 1–4 aus der unmittelbar davor gemachten Sicherung zurück (`_lastsave`/`_lastdst`/`_lastsize`/`_lastmod` aus `_save58`; Spiel sichert und zeichnet pro Figur direkt nacheinander, `$2BB64` → `$2BB7E`) → Wort erst ab dem nächsten Frame sichtbar, kein Falschfarben-Aufblitzen (MiSTer). Einmal beobachtet: „PHASE“ in falschen Farben (Ursache offen, evtl. `$610` schon gelöscht, während das Wort noch steht).
- Behoben dabei: seit `1321f73` stand in `_save58` `move.b d0,(a1)` im Kommentar → Plane 8 wurde nie gelöscht, Figuren verfärbten den Hintergrund (Fix `ee2ab42`).

## Amiga-Konverter und Installer (16.11.)

- **FodderAGA** (`tools/amiga/fodderaga.c`, ANSI-C nur stdio, vbcc `+aos68k -cpu=68000 -O2`, ~30 KB): Portierung von `fodder_pc2aga.py` (`--agb --title --photos --hill --play --words`) samt LZHUF, RNC, ILBM. Aufruf `FodderAGA <CF_ENG.DAT> <amiga data> <out> [agb title photos hill play words]`; `FodderAGA CHECK <data>` = Versionsprüfung wie der Slave (CRC16/ARC über die ersten `$2000` Byte der entpackten `fodderc`: en1 `$B157` → rc 0, en2/de/fr/it → 5, sonst 10). Große lokale Felder `static` (AmigaOS-Stack 4 KB).
- **Byte-gleich mit Python:** dafür ersetzt `fodder_pc2aga.py` PIL durch eigene Ganzzahl-Rechnungen: `median_cut()` (Box mit größter Kanalspanne, gewichteter Median, Mittelwert gerundet) und `stretch_rows()` (Fotos, linear). Test: `vamos -m 15000 -H disable FodderAGA ...` (amitools in `tools-ext/amienv`), alle 31 Dateien identisch.
- **Installer** (`install/Install`, nach der WHDLoad-Vorlage): ReadMe, WHDLoad-Prüfung → Quelle (vorhandene Cannon-Fodder-Installation, `data/hills.lbm`) → `FodderAGA CHECK` (nur en1) → `CF_ENG.DAT` → Ziel, Schublade `CannonFodderAGA` (Kopie ohne `.whdl_*`) → FodderAGA in deren `data` → Slave, Icon `install/CannonFodderAGA.info` (OS3.5, Default-Tool WHDLoad, `Slave=`, `PRELOAD`), altes Icon der Kopie gelöscht. Paket: `install/make_package.py` (Icons der Vorlage, `APPNAME=CannonFodderAGA`), Archiv `install/make_lha.py` (LHA Level 2, `-lh0-`, mit 7-Zip geprüft). **Getestet auf dem MiSTer (17.11.): Installation und Spiel laufen.**

## Stufe 3a (neu, 11.11.): Figurenebene Plane 8

Erste Fassung (4 Masken-Blits auf Planes 5–8 mit `%1110` + Sichern/Zurückschreiben der Planes 5–8, 12 Blits/Figur) war **zu langsam** (A1200 cycle-exact; Boot Hill, Schießen). Grund: 8 Planes FMODE 0 belegen im Bild alle DMA-Zyklen, der Blitter verhungert. Jetzt:
- **Tiles 0–95** (`fodder_pc2aga.py --agb` sortiert pro Terrain nach RGB um, alle BLKs eines Terrains gemeinsam; max. 86 Farben, Eis: Basis-/Sub-Paletten vereinheitlicht) → Planes 1–7, **Plane 8 = 0**.
- **AGAPAL:** 0–95 PC (3 Bänke hi+lo), **96–127 Spielfarben** (BPLCON3 `$6C00` am Ende, auch CPU-Farbschreibzugriffe landen dort), **128–255 Figurenfarben** = Spiel-COL00–15 (Quelle Exe `$10`, Fade wie `$CE34`) 8× (nur LOCT=0). BPLCON4 im Spiel **`$0077`** (HW-Sprites = 112–127 = COL16–31).
- **Figuren:** `_cookie58` 1 Blit Plane 8 = A|C unter der Maske; `_rest58` 1 Blit Plane 8 löschen (D only); `_save58` merkt nur pro Sicherungspuffer, ob Plane 8 benutzt wurde. Bedingung `_bobon`: `$610` ≠ 0, `_palok`, kein Foto-Modus.
- Für 3b: PC-Figurenfarben einfach statt der Spiel-COL00–15 in 128–255.
**Getestet (11.11., WinUAE A1200 cycle-exact): schnell, Farben ok.**

**3b zurückgestellt (11.11.):** PC-`<terrain>ARMY.DAT` ist pixelgleich mit dem Amiga-`army.lbm` (nur andere 16er-Palette am Dateiende). PC-`COPT.DAT` (320×337, wie Amiga) hat am Ende eine 256er-Palette, von der mehrere 16er-Blöcke benutzt werden: Block 0 ≈ ARMY, **Block 16 = Explosionen** (auf PC neu gezeichnet, rot), **Block 32 = Hubschrauber/Fahrzeuge** (wie Amiga, leicht andere Farben). Mit nur einem Figurenfarbsatz (Plane 8) nicht originalgetreu machbar; zweiter Satz über Plane 7 kostet wieder Blits. Nutzer: BOBs vorerst lassen. (`CFODDER.EXE` ist PKLITE-gepackt, enthält die Paletten nicht direkt.)

## Boot Hill: Analyse (11.11., Abzug auf Boot Hill)

- Anzeige: normale Spielpuffer (Front `$75F60` = BUFA, hinten BUFB), 4 Planes, kein AGA (`$610` = 0), Spiel-Copperliste wie sonst.
- `hills.lbm` (320×256, 4 Planes) wird ins Exe geladen (`$D13AA` reloziert = ExpMem+`$513AA`), Planes **`$2800`** auseinander (256 Zeilen). Bei Boot Hill per `$6AF2`/`$6AE6` ganz nach Chip **`$3294A`** kopiert/getauscht (`$1CADC`, `$256EE`, `$2ABAE`, `$2ABF6`).
- **Hügel in den Bildschirm:** `$25A7E` CPU-Kopie aus `$32DD2` (Bogen, Zeile 29), 184 Zeilen × 17 Worte ab Byte 6, Quelle `$2800`-Planes → hinterer Puffer `+$3E8` (Zeile 25), Ziel `$2828`-Planes; **löscht dabei die Quelle**.
- **Hintergrund sichern/zurück:** `$25AD6` Bildschirm → `$BE29A` (Exe, 4 Worte verschränkt), `$25B0E` zurück (beide mit `$2800`-Abstand auf dem Bildschirm – in sich konsistent). Aufgerufen pro Frame über `$25A64`.
- `$25B46`: Rechtecke (Liste `$25BC0`) CPU in den Bogen `$3294A` (Quelle `$2800`-Planes).
- Kleinteile (Gräber, Buchstaben, Rekruten, Icons, „HOME 0:0 AWAY“) = BOBs (Tabelle `$D3F6`, Cookie `$2378C`) mit Quelle im Bogen `$3294A` (Plane-Abstand `$2800`, eine Gruppe `$34A8`); `$25C40` zeichnet mit `$1492` = `$3294A` in den Bogen.
- Konverter steht: `tools/fodder3do_hill.py` → `hills.agh` (3DO-Hügel, 90 Farben auf Indizes mit unterem Nibble ≠ 0, Amiga-Disketten `DISK_RECT`).
**Plan:** Bogen außerhalb des Hügelbereichs bleibt Amiga (4 Planes, Kleinteile über die Figurenebene Plane 8 in Amiga-Farben), nur der Hügel 3DO-8-planig; CPU-Kopien `$25A7E`/`$25AD6`/`$25B0E` um Planes 5–8 erweitern (Bogen-Planes 5–8 in eigenem Chip-Bereich, Sicherung `$BE29A` Planes 5–8 eigener Bereich); Boot-Hill-AGA-Modus mit AGAPAL (Hügelpalette 0–95, Spiel 96–127, Figuren 128–255).
**Umgesetzt (11./12.11., getestet in WinUAE):**
- `_ilbmhook` (`PL_PS $6B44` + NOP `$6B4A`): nach dem ILBM-Laden (`$765C`, **zerstört a4** → vorher sichern!) von `hills.lbm` → `hills.agh` laden: Planes 1–4 über den Bogen im Exe, Planes 5–8 → `H58` (`$84000`), Farben → `HILLPAL` (`$D6100`).
- `_map58` kennt Bogen im Exe (→ `H58`) und `$3294A` (→ `W58`, `$8E0A0`): Ganzpuffer-Kopien/Tausch nehmen die Planes 5–8 mit.
- `_hillcopy` (`PL_P $25A7E`): Hügel 8-planig in den Bildschirm, startet `_hillmode` (AGA-Anzeige wie im Spiel, AGAPAL aus `HILLPAL`, `_haspal`/`_palsrc`); Ende in `_disarm` und beim Laden eines Terrains.
- `_hillsave`/`_hillrest` (`PL_PS $25AD6/$25B0E`): Planes 5–8 unter den Rekruten, ausgerollte Schleifen, Sicherung im **ExpMem** (`S58OFS`, `ws_ExpMem` muss Vielfaches von `$1000` sein → `S58LEN = $7000`).
- `_pastew` (`PL_PS $25B9A`): `$25B46` kopiert die Weg-Stücke in den Bogen (Ziel-Planes `$2828` auseinander) → Planes 5–8 in `W58` mitkopieren.
- Cookie auf Boot Hill: Quelle im Bogen mit Plane-Abstand `$2800` oder `$2828` → echte Planes 5–8 aus `W58` (4 Blits); sonst (Abstand `$34A8`) Figurenebene. Figurensicherung (`_save58`/`_rest58`) merkt pro Puffer den Modus: 0 / `$FF` Plane 8 löschen / **1 Planes 5–8 voll sichern** (`SAVE58`, `$98140`).
- `hills.agh`: Index 0–15 = Amiga-Farben (Amiga-Teile egal wie gezeichnet richtig), 3DO-Teile 75 Farben auf Indizes 16–95 mit unterem Nibble ≠ 0, 3DO-Index 0 bleibt 0 (Transparenz der Stücke).
**Entscheidung 12.11.:** Weiterentwicklung mit **PC als Basis** (Titel PC, Boot Hill aus `HILL.DAT`), 3DO nur optional.
**PC-Boot-Hill** (`fodder_pc2aga.py --hill <amiga-data>`): `HILL.DAT` = 320×200 linear + VGA-Palette, Hügel 272×184 links oben (gleiches Raster wie Amiga), rechts drei Weg-Stücke; per Umriss-Vergleich zugeordnet (`HILL_PARTS`): (274,128)-16×13 → (272,14), (274,142)-32×16 → (288,13), (274,161)-31×29 → (288,213), 93–97 % Übereinstimmung. 71 PC-Farben ohne Reduktion auf `HILL_SLOTS`. Gleiches `hills.agh`-Format. ILBM-Lesen jetzt in `tools/ilbm.py`.
  - Weg-Stücke **nicht** aus den PC-Stückgrafiken (lagen 1 Pixel daneben), sondern aus dem eingesetzten PC-Hügel ausgeschnitten: Die Amiga-Stücke sind Pixel für Pixel Hügelausschnitte (`HILL_PIECES`: (272,14)←(303,63), (288,13)←(276,88), (288,213)←(288,125)), Umriss = Amiga-Maske.
  - Tempo: Im Hügel ändert sich pro Frame nur Plane 8 → `_hillsave` leer, `_hillrest` = 1 Blit „Plane 8 löschen“ (186×17 Worte); ExpMem-Sicherung entfernt (`ws_ExpMem` wieder `$8B000`). Figurensicherung auf Boot Hill wie im Spiel Modus `$FF` (Modus 1 ungenutzt).
  - Bei `$156A` (Boot-Hill-Zeichnen pro Frame) haben **alle** BOBs Plane-Abstand `$2828`, auch die Rekruten → echte Planes 5–8 nur für Quellen in Bogenzeilen **168–199** (Weg-Stücke, von `$25B46` dort abgelegt; Rekrutenbilder ab Zeile 200), sonst Figurenebene.
  **Getestet (12.11., WinUAE A1200): Titel PC, Boot Hill PC, Stücke exakt, keine Spuren, Tempo gut.**

## Stufe 3: Analyse Figuren (BOBs), 11.11.

**Zeichenkette im Spiel** (`$2B9B6`, pro Frame): Liste `($16B0)` der Objekte; pro Objekt Grafik über Tabelle `($1FEA)` → Eintrag (16 Byte): `+0` Grafik (4 Planes, Plane-Abstand `+$C` → `$1568`), `+4` Maske, `+8` Breite in Worten (`$1560`), `+$A` Höhe, `+$E/+$F` x/y-Versatz. Dann
1. **Hintergrund sichern** `$1C852`: 4 Blits Bildpuffer (`$1492`, Planes `$2828` auseinander) → Sicherungspuffer, D-Modulo 0, **fortlaufend** (D-Pointer nur vor dem 1. Blit gesetzt). Sicherungspuffer abwechselnd (`$616`) **`$65160` / `$68810`, je 14000 Byte** (Chip, bis `$6BEC0`); Protokoll (Ziel, Quelle, Größe) in `$7822A`/`$78662` (Exe).
2. **Cookie-Cut** `$2378C`: A = Maske (`a0`, Modulo `d6`), B = Grafik (`a1`, +`a3` pro Plane), C = D = Ziel (`a2`, +`$2828`), `BLTCON0 = Shift | $FCA`, AFWM `$FFFF`, ALWM 0; 4 Planes (5, wenn `($1E08)` ≠ 0). Bei Ringpuffer-Überlauf zweiter Teil (`$16B4` Zeilen) mit eigenem Sichern/Zeichnen.
3. **Zurückschreiben** im nächsten Frame `$1C8F8` (aus `$2B98E`): B = Sicherung (fortlaufend), D = Bildpuffer (+`$2828`).
Weitere Aufrufer des Cookie-Cut: `$22464` (Einzel-BOB: Texte, Intro, Menüs, Boot Hill?) → `$2255A`. `$22350`/`$223D0` = deckende Rechteckkopie (`$CC`, ohne Maske), nur von `$26D5E`.

**Farben:** im Spiel (AGAPAL) liegen die Spielfarben COL00–31 in **224–255** (Bank 7). Die Amiga-Figuren benutzen COL00–15 → mit **Planes 5–8 = `1110`** unter der Maske landen sie genau auf 224–239 = ihre Original-Amiga-Farben.

**Plan:**
- **3a** (ohne neue Grafik): Planes 5–8 mitführen. Cookie-Cut: 4 Masken-Blits auf die Planes 5–8 des Zielpuffers (`_p58of`-Abbildung), Bit 1 → `D = A|C` (LF `$FA`), Bit 0 → `D = ~A&C` (LF `$0A`), `BLTCON0 = Shift | $0B00 | LF`. Sichern/Zurückschreiben: 4 zusätzliche Blits, Planes 5–8 in eigenen Sicherungspuffer **`SAVE58 = S − $65160 + $84000`** (28000 Byte, frei bis `$A0000`). Nur für BUFA/BUFB und nicht im Foto-Modus (`_photo`: dort sind Planes 5–8 das Foto). Ergebnis: Figuren in Amiga-Farben ohne Farbfehler über den PC-Tiles. **Umgesetzt und getestet (11.11., WinUAE A1200): Farben stimmen.** Patches: `PL_P $2382C,_cookie58`, `PL_P $1C8F2,_save58`, `PL_P $1C9C0,_rest58`; Abbildung `_bob58`. Blitter-Pointer sind nur beschreibbar → fortlaufende Pointer (Sicherung) nur einmal setzen.
- **3b:** PC-Figurenbögen (`<terrain>ARMY.DAT` usw., 16 Farben) in die Amiga-Grafikbereiche, PC-Figurenpalette in die Spielfarben COL00–15 (Quelle `$10`, beim Laden der Terrain-Palette ersetzen).
- Danach Boot Hill (PC-Hintergrund `HILL.DAT`, Figuren `HILLBITS.DAT`).
Laufzeit beachten: 8 Planes + doppelte Blits auf 14-MHz-68020.

## Speicher (BaseMem, `ws_BaseMemSize = $FD000`, Chip)

| Adresse | Inhalt |
|---|---|
| `$300`, `$3134` | Copperlisten des Spiels (Vorlagen im Exe: `$2CE2` → `$304`, `$2B9A` → `$3134`, kopiert von `$7016`/`$702C`) |
| `$3FBEA` | Amiga-Tiles des Spiels (Basis, Sub ab `+$7800`), 128 Byte/Tile – bleiben, andere Routinen brauchen sie (Kartenübersicht `$2218A`) |
| `$6BEC0` (B), `$75F60` (A) | Bildpuffer des Spiels, je 4 Planes × `$2828` (40 Byte × 257 Zeilen), nicht interleaved |
| `$80000` AGACOP | Copper-Vorspann (COP1LC), 56 Byte |
| `$8000C` AGAP58 | BPL5–8PT-Block im Vorspann (außerhalb der Mission: leere Plane) |
| `$80100` AGABLANK | leere Plane `$2828` (auch als Null-Sprite benutzt) |
| `$82A00` AGASPL | Split-Liste (92 Byte), ersetzt im Spiel das Fragment ab `$3250` |
| `$A0000` / `$B0000` | Planes 5–8 von Puffer B / A (je in einer 64K-Bank!) |
| `$C0000` | `CFTITLE.AGA` (8 × `$2828` + 768 Byte RGB) |
| `$D4800` | Titel-Copperliste (~2300 Byte) |
| `$D5200` AGAPAL | Copper-Palettenliste: PC-Farben 0–127 (4 Bänke), 128–223 fest `EMPTYCOL` (3 Bänke, nur LOCT=0), dann BPLCON3 `$EC00`, Sprung in Spiel-Liste (1468 Byte) |
| `$D5A00` PCPAL | Kopie der PC-Palette (768 Byte) fürs Überblenden (vorher `$D5700`, AGAPAL wurde zu groß) |
| `$D5E00` PHOTOPAL | Copper-Liste Entwicklerfotos: 64 Grautöne in 128–191 (Bank 4/5, hi+lo), BPLCON3 `$0C00`, Sprung in Spiel-Liste (544 Byte) |
| `$D8000` AGATILES | 8-Plane-Tiles, 256 Byte/Tile: 240 Basis + 160 Sub (`$19000`) |
| `$F2000` P58BAK | Planes 5–8 der Bildsicherung des Spiels (Exe `$B11FA` = expmem+`$311FA`) |

## Copper-Architektur

**Vorspann** (`_agacop`, COP1LC = `$80000`, gesetzt über Patch `$5DF0`): FMODE 0, BPLCON3 `$0C00`, BPLCON4 (`+10`: `$0011` normal, `$00FF` in der Mission → HW-Sprites nutzen 240–255), BPL5–8PT (leer), COP2LC (`+46`/`+50`: `$3134` normal, `AGAPAL` in der Mission), COPJMP2.

**In der Mission** springt die Spiel-Liste über die Platzhalter `$3240/$3244/$3248` (Original: `SKIP $FF81,$7FFF` ×4 – Achtung, SKIP mit BFD=0, keine WAITs!) per COP2LC/COPJMP2 in **AGASPL** und kehrt nicht zurück:
`+0` BPL5–8PT oben (direkt nach den BPL1–4PT des Spiels bei `$3220`), `+32` Kopie `$3250` (PAL-Wait/NOP), `+36` Kopie `$3254` (Split-WAIT), `+40` Kopie BPL1–4PT ab `$3258` (nach dem Split), `+72` BPL5–8PT**L** (nur Low-Words, deshalb Planes 5–8 in einer 64K-Bank), `+88` END.
Gesprungen wird nur, wenn bei `$3250` ein WAIT steht (Bit 0) und `$3258` = `$00E0` (Standard-Fragment `$228E2`). Das Spiel kopiert zur Laufzeit Copper-Fragmente nach `$3250` (`$228B0`/`$228B8`/`$228DA`: Standard `$228E2`, Farbverlauf `$2290E`, Parallax `$27544`) – dann kein Sprung.

**Split-WAIT** eine Zeile früher bei hpos `$DA` (nach dem Fetch der Zeile), damit alle Pointer-Moves vor dem nächsten Fetch fertig sind: Patches `$69AA` (`addi #$30` → `#$2F`) und `$69C4` (`ori #1` → `#$DB`). Split-Berechnung `$6994–$69C6`: Zeile = `$100 − ($14AA) + $30`.

**Software-Interrupt:** Die Spiel-Liste schreibt bei `$31F4` `INTREQ=$8004` (Zeile `$24`). Davon hängen Musik und Hauptschleife ab (Handler `$64C2`: `$6956` Split, `$6624` Pufferwechsel). **Jede eigene Copperliste muss das auch tun** (Titel-Liste hat es).

**Palette in der Mission:** AGAPAL setzt PC-Farben 0–127, dann BPLCON3 Bank 7 → die 32 Copper-Farbbefehle des Spiels (`$3136…`) landen in 224–255 inkl. Überblendung. PC-Tiles nutzen nur 0–111 (alle Terrains geprüft). BPLCON0 aller 8-Plane-Bildschirme: `$0211` (ECSENA nötig, sonst ignoriert AGA die Bankwahl in BPLCON3).

**Überblendung:** Fade-Stufe `$17C0` (0–15, Set 1; `$17C4` Set 2), Routine `$CE34` zieht `15−Stufe` von jeder 4-Bit-Komponente ab. `_buildfade` macht dasselbe mit 8-Bit-PC-Farben (`(15−Stufe)×17`), neu gebaut in `_fadehook` (`$CDE8`, gleiche Stufe und gleicher Zeitpunkt wie die Spielfarben), also auch bei `$610` = 0. Nach dem Laden einer `.agb` mit der zuletzt gesehenen Stufe `_gamefade`.

## Zustand „AGA-Modus an/aus“

- An, wenn Mission läuft: `($610) ≠ 0` (gesetzt `$61AE`, `$26A1A`, gelöscht `$268E0` u.a.) **und** Karte zu: `($217A) = 0` (gesetzt `$26BD0`, gelöscht `$26C6A`). Nur `_ptr1` (über den Interrupt, nur bei `$610` ≠ 0) schaltet AGA ein; `_ptr2` (Positionskarte) immer aus.
- Die PC-Palette folgt der Überblendung über `_fadehook` (`$CDE8`), unabhängig von `$610`/`_ptr1`.
- Kartenansicht `$26B14` (aufgerufen von `$608A`) ruft während der Anzeige **keinen** Pufferwechsel auf → AGA wird direkt am Einstieg abgeschaltet (`_mapon`).
- Abschalten (`_notingame`, `_unjump`, `_disarm`): Vorspann auf Spiel-Liste, Planes 5–8 leer, BPLCON3 `$0C00`/BPLCON4 `$0011` **sofort per CPU** (das Spiel schreibt Farben teils per CPU direkt: `$CC4A`, `$CF7C`, `$1F83C` – sonst landen sie in Bank 7).

## Patches in `_plen1` (zusätzlich zu Wepls)

| Offset | Patch | Zweck |
|---|---|---|
| `$5DF0` | `PL_L AGACOP` | COP1LC → Vorspann |
| `$2C64` + Wepls `$4200`-Einträge | `$0211` / `PL_PS _bpl4` | BPLCON0 4→8 Planes (Wepls eigene `$4200`-Patches überschrieben frühere Einträge – darum dort ändern!). `_bpl4` an `$1CCF0`, `$1CD90`, `$1D460`, `$2785C`, `$28DF6` (+ NOP an +6) |
| `$6656` | `PL_P _ptr1` | Pufferwechsel `$6624`: Pointer (d0 = Anzeigeadresse, d1 = vorderer Puffer) |
| `$26A7E` | `PL_P _ptr2` | Positionskarte beim Missionsstart (`$26A34`): Pointer, AGA aus |
| `$CDE8` | `PL_PS _fadehook` | Spielfarben (Set 1) werden geschrieben → PC-Palette mit derselben Fade-Stufe neu bauen |
| `$1D5B4`, `$1D5E4`, `$2768E`, `$27830` | `PL_PS _leave` | andere Bildschirme bauen Copperliste ab `$3220` neu |
| `$1CD46` | `PL_PS _titleon` | Titel: eigene Copperliste, wenn `CFTITLE.AGA` geladen |
| `$235DC` / `$235E8` / `$671E` | `PL_P` | Puffer löschen / hinten→vorne / A→B inkl. Planes 5–8 |
| `$6AE6` / `$6AF2` | `PL_P _swapbuf/_copybuf` | Tauschen/Kopieren; bei d0=`$2827` (ganzer Puffer) auch Planes 5–8 (A, B, Sicherung) |
| `$257E2` | `PL_P _cpyfb` | vorne→hinten, weiter bei `$257F8` |
| `$2B578`, `$2B6D0` | `PL_L AGATILES` | Tile-Basis im Spalten-/Zeilenzeichner (`$2B46A`, `$2B63A`) |
| `$2B5B2`, `$2B5DE`, `$2B6FA`, `$2B73E` | `asl.l #8` (`$E180`) | 256 statt 128 Byte/Tile |
| `$2B39E` | `PL_P _tileblit` | Tile-Liste `$1E22` (Paare Quelle/Ziel, 0-terminiert) mit 8 Planes |
| `$2B76A` | `PL_P _partile` | angeschnittene/einzelne Tiles, 8 Planes; Ausgang wie Original (a0 = Tile+`$60`, a1 = Ziel+3×`$2828`) |
| `$2B100` / `$2B10A` | AGATILES / `asl.l #8` | Einzel-Tile `$2B0FE` (z.B. zerstörte Gebäude) |
| `$1DEBE` / `$1DEBA` | AGATILES / `asl.l #8,d2` (`$E182`) | erster Bildschirm `$1DE96` (vorher `asl.w #7` – mit 256 nicht mehr in .w!) |
| `$69AA`, `$69C4` | s.o. | Split-WAIT früher |
| `$26B14` | `PL_PS _mapon` | Kartenansicht: AGA aus |
| Loader `_loadname` | Hook `_agaload` | nach `.blk`-Load nach `$3FBEA`/`$473EA` die passende `.agb` nach AGATILES laden, sonst Amiga-Tiles mit leeren Planes 5–8 erweitern; Basis-`.agb` liefert die PC-Palette |

Flags: `WHDLF_ReqAGA`. Testbau mit `-DAGATEST=1`: Gitter in Plane 5 beider Puffer, `ws_keydebug` = F10 (Speicherabzug).

## Datenformate

**PC (`CF_ENG.DAT`):** u32 LE Header-Länge, dann Einträge `len, name, u32 offset, u32 size`; Dateien LZHUF-gepackt (4 Byte LE Länge + Okumura-LZHUF, N=4096, F=60).
- `.MAP`: wie Amiga (0x60 Header, Namen Basis/Sub bei 0/0x10, Breite/Höhe BE bei 0x54, Worte, Tile = Wert & `$1FF`). Mission 2 identisch zu Amiga/3DO bis auf 8 Zellen.
- `.BLK`: 320×200 Tile-Sheet, 8 Bit chunky, 20 Tiles/Zeile, danach 768 Byte VGA-Palette (6 Bit). Basis 240, Sub 160 Tiles. Indizes alle < 112.
- `<terrain>ARMY.DAT`: Sprite-Sheet 320×336, 4 Bit (hohes Nibble links), danach 16 Farben VGA. Frames 16×14 im Raster; Laufrichtungen: 8 × 3 Frames ab Frame 0, Reihenfolge runter, runter-links, links, hoch-links, hoch, hoch-rechts, rechts, runter-rechts.
- `CFTITLE.DAT`: 320×200 im **VGA-Mode-X**-Layout (4 Blöcke à 16000 Byte, Block p = Pixel x≡p mod 4) + VGA-Palette.

**Amiga:** `.BLK` RNC-1-gepackt, 128 Byte/Tile (4 Planes nacheinander, je 16 Zeilen × 1 Wort), Palette `<terrain>base.pal` 16 × `$0RGB`. `CFTITLE.RAW` = 64 Byte Palette (32 Farben) + 5 Planes × `$2828`, geladen nach `$736F8`.

**3DO-Titel (`tools/fodder3do_title.py`, seit 10.11.):** `TITLESCR.cel` im Wurzelverzeichnis der CD: Chunks `CCB ` + `PDAT`, 320×224, 16 Bit RGB555 (PRE0 bpp = 6), gepackt (Flag `$200`): pro Zeile 1 Wort Offset (Bits 0–9, Langworte − 2), Pakete MSB-first: 2 Bit Typ (0 Ende, 1 Literal, 2 transparent, 3 Wiederholung) + 6 Bit Anzahl−1. 2510 Farben → 256 (Pillow Median-Cut, ohne Dithering, dunkelste Farbe = Index 0), Bild ab Zeile 16. Ersetzt `CFTITLE.AGA` ohne Slave-Änderung (Titel-Copperliste hat schon 256 Farben). `CanTitle.cel`/`Tit3do.cel` (andere Flags) nicht gebraucht. CHD → BIN: `chdman extractcd`; Dateiliste: `operafs.py --list` (Nutzer-Skript aus dem Chat).

**3DO-Tiles (bisher nicht verwendet, Nutzer nimmt PC):** Opera-FS, `.BLK` 8 Bit „coded“: Bits 0–4 PLUT-Index, Bits 5–7 Helligkeit; AGA-Index = `(p&31)<<3 | p>>5`, Palette = CMAP aus `<terrain>ARMY.LBM`.

**Erzeugte Dateien** (`fodder_pc2aga.py CF_ENG.DAT --agb --title`, ins `data`-Verzeichnis):
- `<name>.agb`: 256 Byte/Tile, Planes 0–7 nacheinander, je 16 Zeilen × 1 Wort (gleiches Layout wie Amiga-Tiles, nur 8 Planes → der Original-Blitter liest Planes 0–3 unverändert). Basis: 240 Tiles + 768 Byte RGB-Palette, Sub: 160 Tiles.
- `CFTITLE.AGA`: 8 Planes × `$2828`, Bild ab Zeile 28, + 768 Byte RGB.
Nicht weitergeben (aus der Kaufversion erzeugt) – jeder erzeugt sie aus seiner eigenen `CF_ENG.DAT`.

## WHDLoad-Dateizugriffe und AGA-Farben

Jeder `resload_*`-Dateizugriff schaltet kurz aufs OS um; danach können die Farbregister **32–255** OS-/Workbench-Farben enthalten (das Spiel setzt nur 0–31 neu). Kehrt der Zugriff mitten im Frame zurück und sind Planes 5–8 an, zeigt der Rest des Frames falsche Farben (gesehen: Aufblitzen nach jedem Foto; sehr wahrscheinlich auch die Ursache des Aufblitzens bei der ersten Mission). Regel: **Planes 5–8 erst einschalten, wenn die eigene Palettenliste (AGAPAL/PHOTOPAL) im selben Vorspann läuft, und während eigener Ladezugriffe aus.**

## Gescheiterte Ansätze (nicht wiederholen)

- **PC-Fade pro Frame aus `$17C0` in `_ptr1`:** `$17C0` ändert sich vor dem Farbschreiben `$CDE8` → PC-Farben zu früh hell (Aufblitzen beim Missionsstart). Fade nur in `$CDE8` mitziehen.

- **AGA in `_ptr2` erzwingen** (für „Missionsstart“): `$26A34` zeigt die Positionskarte (4 Planes, Spielfarben) – mit AGA ist sie schwarz.

- **Eigene BPLCON0-PL_W vor Wepls Einträgen:** Wepls `$4200`-Patches kamen später in der Liste und überschrieben sie.
- **Planes 5–8 nur im Vorspann (Zeile 0):** Das Spiel schreibt seine Pointer im Interrupt ab Zeile `$24`, auf schnellen CPUs noch vor dem Copper → Planes 5–8 ein Frame später → Bäume flackern beim Scrollen.
- **Mid-Liste mit Rücksprung über COP1LC:** Wenn das Spiel ein Fragment nach `$3250` kopiert, fehlt der Tail, COP1LC bleibt auf `$324C`, der Interrupt bei `$31F4` läuft nie mehr → Spiel hängt, Bild Müll.
- **Alle Pointer im Vorspann, `$3220` auf NOOP:** Pointer einen Frame hinter BPLCON1 (`$3202`) und Split → Scrolling ruckelt, Split-Linie.
- **Split-Pointer am Zeilenanfang (hpos 0):** 13 Moves in 56 Takten zu knapp → gelegentliche Linie.
- **Planes 5–8 mit festem Offset `+$40000`:** Bank-Wechsel über den Split → Tail musste High-Words schreiben, zu viele Moves.
- **3DO-Titel/PC-Titel linear gelesen:** PC-Titel ist Mode X (16 Mini-Bilder).

## Build / Test

- vasm: `vasmm68k_mot -m68000 -Fhunkexe -nosym -I<include> -o CannonFodderAGA.Slave cannonfodder_aga.asm` – **nicht** `-devpac` (schaltet PC-relative Optimierung ab → Relocations → WHDLoad: „slave is illegal“). Barfly mit Wepls `BOPT O+` ist ok. Nach dem Bau prüfen: keine `HUNK_RELOC32` ($3EC).
- Wepls `whdload.i` im Repo hat CR-Zeilenenden (für vasm nach LF wandeln).
- Testen: UAE und Minimig-AGA (MiSTer). **WinUAE: JIT aus** (`cachesize=0`) – mit JIT hängen auch Wepls Original-Slave und die normalen AGA-Builds mit schwarzem Bild beim Start (Quit-Taste tot), der Testbau lief zufällig. Bei Fehlern Test-Slave + F10 → `.whdl_memory` (BaseMem), `.whdl_dump` (IFF `WHDD`, Chunk `CUST` = nur CPU-Schreibzugriffe, nicht aussagekräftig für Copper-Werte), `.whdl_register`.
- Speicherabzug auswerten: Vorspann `$80000`, Split-Liste `$82A00`, Spiel-Liste `$3134…$3278`, BPLCON0 bei `$31FE`.
