# Cannon Fodder AGA

Download: [CannonFodderAGA.lha](CannonFodderAGA.lha)

Source: slave `cannonfodder_aga.asm`, converters in `tools/`, installer in `install/`. Technical notes (German): [AGA-NOTES.md](AGA-NOTES.md)

Based on the original WHDLoad slave by Wepl, used with his permission.

```
Cannon Fodder AGA
=================

An AGA add-on for the WHDLoad installation of Cannon Fodder (Sensible
Software, 1993): the Amiga game logic with the graphics of the PC-DOS
version in 8 bitplanes / 256 colours.

  - PC title picture and developer photos
  - PC landscape tiles (up to 96 colours per terrain), figures in their
    Amiga colours on a separate figure layer
  - PC Boot Hill
  - helicopter cut scene with the PC parallax layers (AGA dual playfield
    4+4) and the PC helicopter colours per terrain
  - PC "Mission/Phase Complete", "Try Again", "Game Over" lettering

This package contains NO game data. The new graphics are converted on your
Amiga from the PC version by the included tool FodderAGA.


Requirements
------------

  - WHDLoad, and an installed WHDLoad version of Cannon Fodder (English
    version "en1")
  - CF_ENG.DAT of the PC version (PC-CD or GOG release)
  - AGA Amiga, 68020 or better (68030 recommended), or MiSTer
    (Minimig-AGA) / WinUAE
  - memory: 2 MB chip memory (the game uses 1012 KB of it) and at least
    1 MB fast memory (556 KB for the game, plus WHDLoad); recommended
    4-8 MB fast memory, then PRELOAD keeps all data files (3.3 MB) in
    memory and the game never loads from disk during play
  - for the install: about 2 MB free memory, and disk space for a copy
    of the installation plus 1.7 MB for the converted graphics


Installation
------------

  1. Install Cannon Fodder with its WHDLoad install, if not done yet.
  2. Copy CF_ENG.DAT from the PC CD or GOG release to the Amiga.
  3. Start "Install" and select the Cannon Fodder drawer, CF_ENG.DAT and
     where the new drawer should go.

The install checks that the installed game is the English version "en1", 
copies the whole installation to a new
drawer "CannonFodderAGA" (without WHDLoad dump files), converts the PC
graphics into its "data" drawer (new files: *.agb, *.agp, *.agc, *.agw,
hills.agh, CFTITLE.AGA), adds CannonFodderAGA.Slave and turns the icon into
"CannonFodderAGA". The original installation is not changed.

FodderAGA can also be used from the shell:

  FodderAGA <CF_ENG.DAT> <Cannon Fodder data drawer> <output drawer> [parts]
  FodderAGA CHECK <Cannon Fodder data drawer>   (return code 0: en1)

  parts: agb title photos hill play words (default: all)


Greetings
-------

Greetings to Wepl, Jotd, Juen, yelworc, Nils and all the other guys on imp3


Credits
-------

  Cannon Fodder (c) 1993 Sensible Software
  WHDLoad install and slave of Cannon Fodder by Wepl
  Trainer by Arise from Decay
  AGA slave and FodderAGA by Arise from Decay and Claude


History
-------

  1.1  fixed: helicopter cut scene with black parts if the next mission has
       the same terrain (e.g. after mission 1); only the slave changed
  1.0  first release
```
