;*---------------------------------------------------------------------------
;  :Program.	cannonfodder_aga.asm  (AGA-Experiment, Stufe 3a, nur en1)
;  :Contents.	Slave for "Cannon Fodder"
;  :Author.	Wepl
;  :Originals.	en1 sps-860
;		en2
;		de
;		fr
;		it
;  :History.	25.03.18 derrived from cannonfoddercd.asm
;		17.05.18 access fault fix improved
;			 support for en2/de added
;		12.06.18 support for fr added
;		17.06.18 support for it added
;		02.03.26 Trainer added by Arise from Decay
;		19.04.26 move exe to expmem
;		23.06.26 removed redundant _random2 patch (bound now in fodder.rel)
;		27.06.26 added _diag patch to find handler trashing A0 in lbC0153B4
;			 fixed _af0/_af1 clobbering A0 (object pointer); use A1 instead
;		28.06.26 fixed _hill: recruit-hill display overflowed name table
;			 added _af2: guard empty/invalid team order list deref
;			 fixed _loadgame: restore casualty-list cursors to list end
;			 (graves were lost on the first death after loading)
;		29.06.26 investigated the missing pre-mission heli in de/fr/it: the
;			 localizers reused its glyph-table slots + sprite buffer for the
;			 bigger fonts, so it cannot be re-enabled cleanly (left disabled)
;		21.07.26 added trainer for en2 version
;		31.07.26 added start mission selector, skip first screen on en versions,
;			 disabled timer on final phase
;		15.08.26 made ingame keys selectable from splash, trainer for timer on last
;			 phase changed so that the map is accessible
;		08.11.26 AGA stage 1 (en1 only): 8-plane display, planes 5-8 blank,
;			 copper prologue at AGACOP chains to the game list via COP2
;		08.11.26 AGA stage 2a: own planes 5-8 per screen buffer (+PLANE58),
;			 pointer routines $6624/$26a7e write 8 planes, copper tail
;			 for the ring-buffer split; AGATEST = grid in plane 5
;		09.11.26 2a fixes: BPLCON0 via Wepl's $4200 entries (-> $0210),
;			 planes 5-8 of a buffer within one 64K bank (tail only
;			 rewrites low words -> in time before the split line's
;			 fetch), 4-plane screens reset planes 5-8 to blank
;		09.11.26 AGA title: data/CFTITLE.AGA (PC title, 8 planes + 256
;			 colours, made by fodder_pc2aga.py --title) is shown with an
;			 own copper list instead of CFTITLE.RAW; missing file ->
;			 original title
;		09.11.26 AGA stage 2b: buffer clear/copy routines ($235dc, $235e8,
;			 $671e) also clear/copy planes 5-8
;		09.11.26 AGA stage 2c: edge tile renderer ($2b46a/$2b63a + blits
;			 $2b39e/$2b76a) draws 8-plane tiles from AGATILES; loaded
;			 from data/<name>.agb next to every .blk (fallback: Amiga
;			 tiles expanded with empty planes 5-8)
;		09.11.26 AGA stage 2d: in-game palette: PC colours 0-127 from the
;			 base .agb via copper list AGAPAL, the game's 32 colours
;			 go to bank 7 (224-255), sprites use 240-255 (BPLCON4)
;		09.11.26 split wait one line earlier at hpos $da (after the fetch
;			 of that line): 13 copper moves fit before the next fetch
;		09.11.26 in-game the standard split fragment at $3250 is replaced
;			 by our own split list AGASPL (jump via $3240, COP2):
;			 BPL5-8PT right after the game's BPL1-4PT, copies of the
;			 game's split waits, BPL1-4PT + BPL5-8PTL at the split, END.
;			 All pointers change in the same frame as BPLCON1/split.
;			 (prologue-only pointers made scrolling jerky, COP1LC
;			 tricks hung when the game reinstalled fragments at $3250)
;		09.11.26 single tile draw ($2b0fe) uses the 8-plane tiles; full
;			 buffer copy/swap ($6ae6, $6af2, $257e2) incl. planes 5-8
;			 (screen buffers A/B and the backup at exe+$311fa)
;		09.11.26 initial full screen draw ($1de96) uses the 8-plane tiles;
;			 AGA in-game mode (PC palette, planes 5-8, split list) only
;			 while the game's mission flag ($610) is set or at mission
;			 start - briefing, Boot Hill and the map view stay 4-plane
;		09.11.26 map view: own flag $217a (set/cleared by $26b14)
;		09.11.26 PC palette follows the game's fade level ($17c0, 0-15:
;			 every component minus (15-level)*17, like $ce34 does)
;		09.11.26 map view entry ($26b14) switches AGA mode off at once
;			 (no buffer swap while the map is shown); mission start
;			 begins with a black PC palette
;		09.11.26 leaving AGA mode also sets BPLCON3/4 at once by CPU (the
;			 game writes colours by CPU, they went to bank 7); mission
;			 start arms the split list jump only from the next frame
;		10.11.26 squad position map at mission start ($268ce/$26a34 =
;			 _ptr2): AGA off there; PC palette follows the game's colour
;			 writes ($cde8 hook _fadehook) instead of $17c0 per frame
;		11.11.26 split jump (planes 5-8) only after AGAPAL has run once
;			 (OS colours left by file loads flashed for a frame);
;			 AGAPAL also sets 128-223; PCPAL moved to $d5a00
;		11.11.26 3DO title (CanTitle.cel, fodder3do_title.py) with fade
;			 (_buildtpal via _fadehook)
;		11.11.26 C2 (skip endorsed screen) still loads FONT.RAW, credits
;			 under the developer photos were missing
;		11.11.26 PC developer photos (<n>.agp, 64 greys, own palette
;			 PHOTOPAL with fade, planes 5-8 off while loading)
;		11.11.26 AGA stage 3a: figure layer in plane 8: PC tile colours
;			 remapped to 0-95 (planes 1-7), game colours 96-127,
;			 figure colours 128-255 (16 x 8); one blit sets plane 8
;			 under each BOB, the restore clears it (was 12 blits/BOB)
;		12.11.26 Boot Hill: data/hills.agh (fodder3do_hill.py) with own hill
;			 colours; CPU copies $25a7e/$25ad6/$25b0e/$25b46 and the
;			 sheet BOBs carry planes 5-8, Boot Hill AGA mode
;		12.11.26 Boot Hill from the PC version (fodder_pc2aga.py --hill);
;			 restore only clears plane 8 (one blit), real planes 5-8
;			 only for the road pieces (sheet rows 168-199)
;		13.11.26 helicopter cut scene with the PC layers (<terrain>play.agc,
;			 fodder_pc2aga.py --play): dual playfield 4+4 planes,
;			 own copper list per frame, 16 colours per band
;		13.11.26 fix: _save58 noted no mode any more (instruction slipped
;			 into a comment in 1321f73) -> plane 8 never cleared,
;			 figures left discoloured background
;		13.11.26 PC words PHASE/MISSION COMPLETE, TRY AGAIN, GAME OVER
;			 (<terrain>copt.agw, fodder_pc2aga.py --words) in the
;			 text colours 240-255, planes 5-8 saved while shown
;			 (first frame: word taken out again, no wrong colours)
;		14.11.26 cut scene: mountains unstretched at the top; PC helicopter
;			 colours per terrain (.agc +32 bytes, replace heli.pal)
;		06.09.26 disable _s1 patch to fix music problems, probably sound module is in
;			 chip memory and range check must be changed to basemem, seems to
;			 work without for now (issue #7014)
;  :Requires.	-
;  :Copyright.	Public Domain
;  :Language.	68000 Assembler
;  :Translator.	Barfly V2.9
;  :To Do.	made working with full caches (loading ice level)
;---------------------------------------------------------------------------*

	INCDIR	Includes:
	INCLUDE	whdload.i
	INCLUDE	whdmacros.i

	IFD	BARFLY
	OUTPUT	"Hd2:util/dev/whdload/CannonFodder/CannonFodderAGA.Slave"
	BOPT	O+				;enable optimizing
	BOPT	OG+				;enable optimizing
	BOPT	ODd-				;disable mul optimizing
	BOPT	ODe-				;disable mul optimizing
	BOPT	w4-				;disable 64k warnings
	BOPT	wo-
	SUPER
	ENDC

	STRUCTURE	globals,$100
		LONG	_resload
		LONG	_picmem
		LONG	_team

EXELEN = $80000		;relocated executable
PICLEN = $b000		;relocate/picture/savegame buffer
SAVEBASE = $626		;exe offset the savegame snapshot ('savegamedata') starts at

; AGA: extra chip memory above the original $80000 BaseMem
;
; The game has two screen buffers ($6bec0 and $75f60, table $148a), each
; 4 planes of $2828 bytes. Planes 5-8 of a buffer live in one 64K bank
; (so the BPLxPTH words never change at the ring-buffer split), again
; $2828 apart:  $6bec0 -> $a0000..$aa09f, $75f60 -> $b0000..$ba09f
AGACOP	= $80000		;copper prologue: FMODE/BPLCON3/4, BPL5-8PT (top), jump to game list
AGAP58	= AGACOP+12		;  BPL5-8PT block inside the prologue (same layout as game $3220)
AGASPL	= $82a00		;in-game split list (see _agaspl), 92 bytes
P58BAK	= $f2000		;planes 5-8 of the game's screen backup (exe+$311fa)
EXEBAK	= $311fa		;exe offset of the game's screen backup ($b11fa)
AGABLANK = $80100		;empty bitplane ($2828 bytes, cleared by WHDLF_ClearMem)
BUFA	= $75f60		;game screen buffer A
BUFB	= $6bec0		;game screen buffer B
P58A	= $b0000		;planes 5-8 of buffer A
P58B	= $a0000		;planes 5-8 of buffer B
AGATITLE = $c0000		;CFTITLE.AGA: 8 planes x $2828 + 768 bytes RGB palette
AGATCOP	= $d4800		;own copper list for the title (~$900 bytes, room up to $d8000)
AGATILES = $d8000		;8-plane tiles, 256 bytes each: 240 base + 160 sub ($19000)
AMITILES = $3fbea		;the game's 4-plane tiles (base, sub at +$7800)
BOBSAVE	= $65160		;the game's two BOB save buffers ($65160, $68810, 14000 each)
BOBSAVEEND = $6bec0
H58	= $84000		;Boot Hill: planes 5-8 of the sheet in the exe ($a0a0)
W58	= $8e0a0		;Boot Hill: planes 5-8 of the sheet copy at $3294a ($a0a0)
HILLW	= $3294a		;Boot Hill sheet in chip (planes $2800 apart)
HILLEXE	= $513aa		;exe offset of the Boot Hill sheet (hills.lbm)
COPTW	= $3294a		;in-game sheet <terrain>copt.lbm (same place as the hill sheet)
COPTPL	= $34a8			;its plane distance (320x337)
WORDROW0 = 150			;rows of the words replaced from <terrain>copt.agw
WORDROWS = 105
SAVE58	= $98140		;Boot Hill: planes 5-8 of the game's BOB saves (2 x 14000)
EXT1	= $a0000		;cut scene: 4th plane of PF1 (plane 7), $5000
EXT2	= $a5000		;cut scene: 4th plane of PF2 (plane 8), $5000
SHEET4	= $ab000		;cut scene: 4th plane of <terrain>play.lbm (12000)
CUTA	= $d6400		;cut scene copper lists (built per frame, < $400 each)
CUTB	= $d6800
HILLPAL	= $d6100		;Boot Hill colours 0-95 (768 bytes RGB, from hills.agh)
PHOTOPAL = $d5e00		;copper list: 64 photo greys at 128-191, jump to game list (544 bytes)
AGAPAL	= $d5200		;copper list, in-game colours (3*264+4*132+16 = 1336 bytes):
				;    0- 95 PC tile colours (.agb, planes 1-7)
				;   96-127 game COL00-31 (BPLCON3 bank 3 at the end; HW
				;          sprites COL16-31 = 112-127 via BPLCON4 $0077)
				;  128-255 figure colours: game COL00-15 eight times
				;          (plane 8 = figure layer, planes 5-7 don't care)
PCPALCOLS = 3			;banks of 32 colours from the PC palette (0-95)
PCPAL	= $d5a00		;copy of the PC palette (768 bytes RGB) for fading
; fields inside the prologue (see _agacop), changed by the CPU
COP_BPLCON4 = AGACOP+10		;$0011 normal, $00ff in-game (sprites 240-255)
COP_JMPHI = AGACOP+46		;COP2LC: game list, or AGAPAL in-game
COP_JMPLO = AGACOP+50
GAMECOP	= $3134			;game's own copper list (COP1LC in the original)
GCOP_P14 = $3220		;game list: BPL1-4PT (top)
GCOP_FREE = $3240		;game list: 4 placeholders (SKIP $ff81,$7fff); in-game the
				;first three jump to AGASPL (COP2LC, COPJMP2)
GCOP_FRAG = $3250		;game list: fragment installed by the game ($228b0...)
GCOP_P14B = $3258		;game list: BPL1-4PT after the split

;AGATEST	= 1		;uncomment: draw a 16x16 grid into plane 5 of both buffers

;============================================================================

_base		SLAVE_HEADER			;ws_Security + ws_ID
		dc.w	17			;ws_Version
		dc.w	WHDLF_NoError|WHDLF_ClearMem|WHDLF_ReqAGA	;ws_flags
		dc.l	$fd000			;ws_BaseMemSize (+500K: AGA copper, planes 5-8, title, tiles)
		dc.l	0			;ws_ExecInstall
		dc.w	_start-_base		;ws_GameLoader
		dc.w	_data-_base		;ws_CurrentDir
		dc.w	0			;ws_DontCache
	IFD AGATEST
_keydebug	dc.b	$59			;ws_keydebug = F10 (AGATEST: dump)
	ELSE
_keydebug	dc.b	0			;ws_keydebug
	ENDC
_keyexit	dc.b	$46			;ws_keyexit = Del
_expmem		dc.l	EXELEN+PICLEN		;ws_ExpMem
		dc.w	_name-_base		;ws_name
		dc.w	_copy-_base		;ws_copy
		dc.w	_info-_base		;ws_info
		dc.w	0			;ws_kickname
		dc.l	0			;ws_kicksize
		dc.w	0			;ws_crc
		dc.w	_config-_base		;ws_config

;============================================================================

	IFD BARFLY
	DOSCMD	"WDate  >T:date"
	ENDC

_name		dc.b	"Cannon Fodder",0
_copy		dc.b	"1993 Sensible Software",0
_info		dc.b	"Original slave by Wepl",10
		dc.b	"Version 1.1 "
	IFD BARFLY
		INCBIN	"T:date"
	ENDC
		dc.b	10
		dc.b	"AGA version by Arise from Decay and Claude",10
		dc.b	0
_config		dc.b	"C1:X:Infinite Recruits:0;"
		dc.b	"C1:X:Infinite Grenades:1;"
		dc.b	"C1:X:Infinite Bazookas:2;"
		dc.b	"C1:X:Troops Invulnerable:3;"
		dc.b	"C1:X:No timer but map on final phase:4;"
		dc.b	"C2:B:Skip `endorsed` screen on english versions;"
		dc.b	"C4:B:Key `N` to skip phase;"
		dc.b	"C3:L:Startmission:Mission 1,Mission 2,Mission 3,Mission 4,Mission 5,Mission 6,"
		dc.b	"Mission 7,Mission 8,Mission 9,Mission 10,Mission 11,Mission 12,Mission 13,"
		dc.b	"Mission 14,Mission 15,Mission 16,Mission 17,Mission 18,Mission 19,Mission 20,"
		dc.b	"Mission 21,Mission 22,Mission 23,Mission 24"
		dc.b	0

_data		dc.b	"data",0
_game		dc.b	"fodderc",0
_rel		dc.b	"fodder.rel",0
_d1		dc.b	"DISK1",0
_d2		dc.b	"disk2",0
_d3		dc.b	"DISK3",0
_savepath	dc.b	"save",0
	EVEN

;============================================================================
_start	;	A0 = resident loader
;============================================================================

		move.l	a0,(_resload)			;save for later using
		move.l	a0,a2				;A2 = resload

		lea	tags(pc),a0			;query start mission (Custom3)
		jsr	(resload_Control,a2)

	;enable cache
	;currently only exp/slave
		move.l	#WCPUF_Base_NC|WCPUF_Exp_CB|WCPUF_Slave_CB|WCPUF_IC|WCPUF_DC|WCPUF_BC|WCPUF_SS|WCPUF_SB,d0
		move.l	#WCPUF_All,d1
		jsr	(resload_SetCPU,a2)
		
	;set stack and variables
		move.l	#EXELEN+PICLEN-8,a7
		move.l	(_expmem),a3			;A3 = main
		add.l	a3,a7				;stack in fastmem
		move.l	a3,a4
		add.l	#EXELEN,a4			;A4 = picmem
		move.l	a4,(_picmem)
		lea	($1556,a3),a0
		move.l	a0,(_team)

	;load main
		lea	_game,a0
		move.l	a3,a1
		jsr	(resload_LoadFileDecrunch,a2)

	;check version
		move.l	#$2000,d0
		move.l	a3,a0
		jsr	(resload_CRC16,a2)
		lea	_plen1,a5
		cmp.w	#$b157,d0
		beq	.versionok
		lea	_plen2,a5
		cmp.w	#$a1c0,d0
		beq	.versionok
		lea	_plde,a5
		cmp.w	#$7b22,d0
		beq	.versionok
		lea	_plfr,a5
		cmp.w	#$c3ce,d0
		beq	.versionok
		lea	_plit,a5
		cmp.w	#$5723,d0
		beq	.versionok
		pea	TDREASON_WRONGVER
		jmp	(resload_Abort,a2)
.versionok

	;relocate
		lea	_rel,a0
		move.l	a4,a1				;picmem
		jsr	(resload_LoadFileDecrunch,a2)
		move.l	a3,d1
		sub.l	#$80000,d1			;exe is "org $80000"
.loop		move.l	(a4)+,d2
		add.l	d1,(a3,d2.l)
		sub.l	#4,d0
		bne	.loop

	;patch
		move.l	a5,a0
		move.l	a3,a1
		jsr	(resload_Patch,a2)

	;AGA: build copper prologue + tail (only used by en1, see _plen1)
		lea	AGACOP,a0
		lea	_agacop(pc),a1
		moveq	#(_agacop_end-_agacop)/2-1,d0
.cop		move.w	(a1)+,(a0)+
		dbf	d0,.cop
		lea	AGASPL,a0
		lea	_agaspl(pc),a1
		moveq	#(_agaspl_end-_agaspl)/2-1,d0
.spl		move.w	(a1)+,(a0)+
		dbf	d0,.spl

	;AGA title: load data/CFTITLE.AGA if present, build its copper list
		lea	_titlename(pc),a0
		jsr	(resload_GetFileSize,a2)
		cmp.l	#8*$2828+768,d0
		bne.b	.notitle
		lea	_titlename(pc),a0
		lea	AGATITLE,a1
		jsr	(resload_LoadFile,a2)
		movem.l	d2-d7/a2-a6,-(a7)
		bsr	_buildtcop
		movem.l	(a7)+,d2-d7/a2-a6
		lea	_titleok(pc),a0
		st	(a0)
.notitle

	IFD AGATEST
	;grid in plane 5 of both buffers: line every 16 rows, dot column every 16 px
		move.l	#P58B,a0
		bsr	_agagrid
		move.l	#P58A,a0
		bsr	_agagrid
	ENDC

;		move.w	#$4e71,$9e208
;		move.w	#$4e71,$9e20a
;		move.w	#$4e71,$9e20c

		lea	(_custom),a6
		jmp	(a3)

_plen1		PL_START
	;--- AGA stage 1: 8-plane display, planes 5-8 point to an empty plane
		PL_L	$5df0,AGACOP		;COP1LC $3134 -> AGA prologue
	;BPLCON0 for the 4-plane screens: see the $4200 entries below, now $0210
	;--- AGA stage 2a: 8 bitplane pointers per screen buffer
		PL_P	$6656,_ptr1		;per-frame buffer swap: plane pointers
		PL_P	$26a7e,_ptr2		;squad position map (mission start): pointers, no AGA
		PL_PS	$cde8,_fadehook		;game colours written: PC palette follows
		PL_PS	$1cd46,_titleon		;title: own copper list if CFTITLE.AGA loaded
	;--- AGA stage 2b: buffer clear/copy incl. planes 5-8
		PL_P	$235dc,_clrbuf		;clear screen buffer a0
		PL_P	$235e8,_cpybuf		;copy back buffer -> front buffer
		PL_P	$671e,_cpyab		;copy buffer A -> B, then continue at $6734
	;--- AGA stage 2c: edge tile renderer uses 8-plane tiles (256 bytes)
		PL_L	$2b578,AGATILES		;lea $3fbea,a2 (columns)
		PL_L	$2b6d0,AGATILES		;lea $3fbea,a2 (rows)
		PL_W	$2b5b2,$e180		;asl.l #7,d0 -> asl.l #8,d0
		PL_W	$2b5de,$e180
		PL_W	$2b6fa,$e180
		PL_W	$2b73e,$e180
		PL_P	$2b39e,_tileblit	;blit tile list $1e22: 8 planes
		PL_P	$2b76a,_partile		;blit partial tile: 8 planes
		PL_L	$2b100,AGATILES		;single tile draw: lea $3fbea,a1
		PL_W	$2b10a,$e180		;  asl.l #7,d0 -> asl.l #8,d0
		PL_W	$1deba,$e182		;initial screen draw: asl.w #7,d2 -> asl.l #8,d2
		PL_L	$1debe,AGATILES		;  lea $3fbea,a0
		PL_P	$6ae6,_swapbuf		;swap d0+1 longs a0<->a1 (+ planes 5-8)
		PL_P	$6af2,_copybuf		;copy d0+1 longs a0->a1 (+ planes 5-8)
		PL_P	$257e2,_cpyfb		;copy front -> back buffer, continue $257f8
	;--- AGA stage 3a: BOBs (figures) on planes 5-8 too
		PL_P	$2382c,_cookie58	;cookie-cut $2378c: + planes 5-8 = %1110 under mask
		PL_P	$1c8f2,_save58		;save background $1c852: + planes 5-8
		PL_P	$1c9c0,_rest58		;restore background $1c8f8: + planes 5-8
	;--- Boot Hill: 3DO hill (hills.agh), planes 5-8 through the CPU copies
		PL_PS	$6b44,_ilbmhook		;ILBM loads ($765c): hills.lbm -> hills.agh
		PL_W	$6b4a,$4e71
		PL_P	$25a7e,_hillcopy	;hill sheet -> screen (8 planes), Boot Hill mode on
		PL_PS	$25ad6,_hillsave	;background save: + planes 5-8
		PL_PS	$25b0e,_hillrest	;background restore: + planes 5-8
		PL_PS	$25b9a,_pastew		;$25b46 pastes the road pieces: + planes 5-8
	;--- helicopter cut scene: PC layers (<terrain>play.agc), dual playfield 4+4
		PL_PS	$28a3c,_cutclr		;playfields cleared: 4th planes too
		PL_P	$28a70,_cutstrip	;strip sheet -> playfield, + 4th plane
		PL_PS	$277e2,_cutframe	;per frame: own copper list (8 planes, 16+16 colours)
		PL_PS	$26b14,_mapon		;map view: AGA mode off
	;--- ring-buffer split: WAIT line-1, hpos $da instead of line, hpos 0
		PL_W	$69aa,$002f		;addi.w #$30,d1 -> #$2f
		PL_W	$69c4,$00db		;ori.w #1,d1 -> #$db
		PL_PS	$1d5b4,_leave		;other screens rebuild the copper list:
		PL_PS	$1d5e4,_leave		;  remove our tail jump first
		PL_PS	$2768e,_leave
		PL_PS	$27830,_leave
		PL_W	$2c64,$0211		;bplcon0: AGA 8 planes + COLOR + ECSENA (orig $4200)
		PL_S	$5d92,$5dc2-$5d92	;skip init stuff
		PL_PS	$5eb0,_missionselect
	;	PL_I	$7a14			;copylock
	;	PL_I	$7aaa			;copylock
		PL_P	$a2f8,_keyboard		;keyboard int umleiten
		PL_R	$a6a8			;copylock
		PL_P	$b3e8,_loader
		PL_P	$bd2e,_gettmp
	;	PL_I	$c3c6			;smc
		PL_W	$cc52,$1e		;htotal
		PL_W	$cf96,$200		;bplcon0
	;	PL_PS	$153d2,_diag		;DIAG: catch handler trashing A0
	;	PL_PS	$163c2,_af3
		PL_PS	$16d7c,_af0
	;	PL_PS	$1a83a,_af4
	;	PL_B	$1a882,$6f		;beq -> ble
		PL_PS	$1ccf0,_bpl4		;move.w #$4000,$31fe -> AGA 8 planes, planes 5-8 blank
		PL_W	$1ccf6,$4e71
		PL_PS	$1cd90,_bpl4		;move.w #$4000,$31fe -> AGA 8 planes, planes 5-8 blank
		PL_W	$1cd96,$4e71
		PL_W	$1cda6,$5200		;bplcon0
		PL_R	$1d370			;skip disk2 check
		PL_W	$1d3a2,$5200		;bplcon0
		PL_PS	$1d460,_bpl4		;move.w #$4000,$31fe -> AGA 8 planes, planes 5-8 blank
		PL_W	$1d466,$4e71
	;	PL_I	$1d810			;random
		PL_PS	$1eb36,_af1
		PL_PS	$1eb44,_af2		;guard empty/invalid team order list
	;	PL_I	$1fc92			;copylock
		PL_B	$24304,$6f		;beq -> ble
	;	PL_PS	$243ee,_s1
		PL_PS	$25e08,_hill		;cap recruit-hill draw (name table overflow)
		PL_W	$276a8,$6600		;bplcon0
		PL_PS	$2785c,_bpl4		;move.w #$4000,$31fe -> AGA 8 planes, planes 5-8 blank
		PL_W	$27862,$4e71
		PL_W	$28b52,$5200		;bplcon0
		PL_PS	$28df6,_bpl4		;move.w #$4000,$31fe -> AGA 8 planes, planes 5-8 blank
		PL_W	$28dfc,$4e71
		PL_W	$29e7c,$2a4d4-$29e7c	;load/save game
		PL_S	$29e8a,6		;skip check "CFSDISK"
		PL_S	$29ea4,$e2-$a4		;skip file "CFSDISK"
		PL_PS	$29ffe,_loadgame
		PL_S	$2a130,4		;load/save game
		PL_W	$2a13c,$23a-$13c	;load/save game
		PL_S	$2a29e,10		;load/save game
		PL_PS	$2a2c8,_savegame
		PL_R	$2acfe			;"insert disk 3"
	;	PL_I	$2c044			;copylock
		PL_IFC1X 0
		PL_NOPS	$1e208,3		;Trainer Soldiers
		PL_ENDIF
		PL_IFC1X 1
		PL_NOPS	$17e14,2		;Trainer Grenades
		PL_ENDIF
		PL_IFC1X 2
		PL_NOPS	$1b584,2		;Trainer Bazookas
		PL_ENDIF
		PL_IFC1X 3
		PL_NOPS	$1dc8a,1		;Trainer Invulnerability
		PL_ENDIF
		PL_IFC1X 4
		PL_NOP	$845c,2			;Enable map on last mission
		PL_B	$84e6,$60		;Trainer stop timer
		PL_ENDIF
		PL_IFC2
		PL_P	$1ce08,_skipendorsed	;Skip `This game is not in any way...` screen
		PL_ENDIF
		PL_END

; C2 on en1: skip the 'endorsed' screen ($1ce08), but still load FONT.RAW
; (list $1d2ee) - only that screen loads it, the credits under the developer
; photos ($1cef6) need it (was PL_R: all credit texts missing)
_skipendorsed	move.l	(_expmem,pc),a0
		move.l	a0,a3
		add.l	#$1d2ee,a3		;(> 32K: no d16 addressing)
		jmp	($6b24,a0)		;load list, returns to our caller

	IFEQ 1
_af3		move	($22,a0),d0
		cmp	#1,d0			;possible values 0..1
		bhi	.fail
		asl	#2,d0
		rts
.fail		moveq	#0,d0			;forcing 0
		rts

_af4		move.l	($6a,a0),a1		;faulted values: c0000, 50ffff
		cmp.l	_expmem,a1
		blo	.fail
		cmp.l	_picmem,a1
		bhi	.fail
		tst	(a1)
		rts
.fail		add	#4,a7
		rts
	ENDC

;----------------------------------------------------------------------------
; Diagnostic: the object dispatcher lbC0153B4 walks the object array (stride
; $76) and calls a handler per object via the jumptable lbL014608, requiring
; each handler to preserve A0 (the object pointer). The relocation crash is an
; A0 that has wandered out of the array; this wrapper traps the first handler
; that returns without preserving A0.
;
; replaces at $153d2:	movea.l	(a1,d1.w),a1	;fetch handler from jumptable
;			jsr	(a1)		;call handler
; returns to $153d8:	lea	($76,a0),a0
;
; On trap (illegal) the registers tell the culprit:
;	D1 = handler offset (= address in FODDERC.asm)
;	D0 = original (correct) object pointer
;	A0 = trashed object pointer the handler left behind
;	A1 = handler address (absolute)
;_diag		movea.l	(a1,d1.w),a1		;original: get handler
;		move.l	a0,-(a7)		;save object pointer
;		move.l	a1,-(a7)		;save handler address
;		jsr	(a1)			;call object handler
;		move.l	(a7)+,d1		;D1 = handler address (abs)
;		move.l	(a7)+,d0		;D0 = original object pointer
;		cmp.l	a0,d0			;handler preserved A0?
;		beq	.ok
;		sub.l	(_expmem),d1		;D1 = handler offset (FODDERC addr)
;		illegal				;-> register dump, read D1
;.ok		rts				;-> $153d8 lea ($76,a0),a0

_plcommon	PL_START
		PL_W	$2c68,$4200		;bplcon0
		PL_S	$5d96,$5dc2-$5d92	;skip init stuff
		PL_PS	$5eb4,_missionselect
		PL_P	$a32a,_keyboard		;keyboard int umleiten
		PL_R	$a6da			;copylock
		PL_P	$b41a,_loader
		PL_P	$bd62,_gettmp
		PL_W	$cc86,$1e		;htotal
		PL_W	$cfca,$200		;bplcon0
		PL_IFC1X 4
		PL_NOP	$848e,2			;Enable map on final phase
		PL_B	$8518,$60		;Trainer stop timer
		PL_ENDIF
		PL_END

_plen2		PL_START
		PL_PS	$16e52,_af0
		PL_W	$1cdc8,$4200		;bplcon0
		PL_W	$1ce68,$4200		;bplcon0
		PL_W	$1ce7c,$5200		;bplcon0
		PL_R	$1d44a			;skip disk2 check
		PL_W	$1d47c,$5200		;bplcon0
		PL_W	$1d53c,$4200		;bplcon0
		PL_PS	$1ec10,_af1
		PL_PS	$1ec1e,_af2		;guard empty/invalid team order list
		PL_B	$243de,$6f		;beq -> ble
	;	PL_PS	$244c8,_s1
		PL_PS	$25eea,_hill		;cap recruit-hill draw (name table overflow)
		PL_W	$277da,$6600		;bplcon0
		PL_W	$27998,$4200		;bplcon0
		PL_W	$28c8c,$5200		;bplcon0
		PL_W	$28f32,$4200		;bplcon0
		PL_W	$2a04e,$2a4d4-$29e7c	;load/save game
		PL_S	$2a05c,6		;skip check "CFSDISK"
		PL_S	$2a076,$e2-$a4		;skip file "CFSDISK"
		PL_PS	$2a1d0,_loadgame
		PL_S	$2a302,4		;load/save game
		PL_W	$2a30e,$23a-$13c	;load/save game
		PL_S	$2a470,10		;load/save game
		PL_PS	$2a49a,_savegame
		PL_R	$2aec0			;"insert disk 3"
		PL_IFC1X 0
		PL_NOPS	$1e2e2,3		;Trainer Soldiers
		PL_ENDIF
		PL_IFC1X 1
		PL_NOPS	$17eea,2		;Trainer Grenades
		PL_ENDIF
		PL_IFC1X 2
		PL_NOPS	$1b65a,2		;Trainer Bazookas
		PL_ENDIF
		PL_IFC1X 3
		PL_NOPS	$1dd64,1		;Trainer Invulnerability
		PL_ENDIF
		PL_IFC2
		PL_R	$1cede			;Skip `This game is not in any way...` screen
		PL_ENDIF
		PL_NEXT	_plcommon

_plde		PL_START
		PL_PS	$16f30,_af0
		PL_W	$1cea6,$4200		;bplcon0
		PL_W	$1cf46,$4200		;bplcon0
		PL_W	$1cf5a,$5200		;bplcon0
		PL_R	$1d554			;skip disk2 check
		PL_W	$1d586,$5200		;bplcon0
		PL_W	$1d646,$4200		;bplcon0
		PL_PS	$1ed1a,_af1
		PL_PS	$1ed28,_af2		;guard empty/invalid team order list
		PL_B	$244e8,$6f		;beq -> ble
	;	PL_PS	$245d2,_s1
		PL_PS	$26036,_hill		;cap recruit-hill draw (name table overflow)
		PL_W	$27baa,$6600		;bplcon0
		PL_W	$27d92,$4200		;bplcon0
		PL_PA	$284ea,.mit
		PL_PA	$28510,.soldaten
		PL_PA	$2851e,.soldat
		PL_PA	$28598,.rekrut
		PL_STR	$28627,<EI>
		PL_STR	$2863c,<EI>
		PL_W	$290fa,$5200		;bplcon0
		PL_W	$293a0,$4200		;bplcon0
		PL_W	$2a5bc,$2ac4a-$2a5bc	;load/save game
		PL_S	$2a5ca,6		;skip check "CFSDISK"
		PL_S	$2a5e4,$e2-$a4		;skip file "CFSDISK"
		PL_PA	$2a63c,.datei
		PL_PS	$2a73e,_loadgame
		PL_STR	$2a765,< SPIEL>
		PL_S	$2a87c,4		;load/save game
		PL_W	$2a888,$98a-$888	;load/save game
		PL_S	$2a9ee,10		;load/save game
		PL_PS	$2aa18,_savegame
		PL_STR	$2aad0,<IB EINEN DATEI>
		PL_R	$2b37a			;"insert disk 3"
		PL_IFC1X 0
		PL_NOPS	$1e3ec,3		;Trainer Soldiers
		PL_ENDIF
		PL_IFC1X 1
		PL_NOPS	$17fc8,2		;Trainer Grenades
		PL_ENDIF
		PL_IFC1X 2
		PL_NOPS	$1b738,2		;Trainer Bazookas
		PL_ENDIF
		PL_IFC1X 3
		PL_NOPS	$1de6e,1		;Trainer Invulnerability
		PL_ENDIF
		PL_NEXT	_plcommon

.mit		dc.b	"MIT ",-1
.soldaten	dc.b	" SOLDATEN MUSST DU",-1
.soldat		dc.b	" SOLDAT MUSST DU",-1
.rekrut		dc.b	" REKRUT VERBLEIBT",-1
.datei		dc.b	"W",$84,"HLE EINE DATEI",-1
	EVEN

_plfrit		PL_START
		PL_PS	$16f32,_af0
		PL_W	$1cea8,$4200		;bplcon0
		PL_W	$1cf48,$4200		;bplcon0
		PL_W	$1cf5c,$5200		;bplcon0
		PL_NEXT	_plcommon

_plfr		PL_START
		PL_R	$1d59a			;skip disk2 check
		PL_W	$1d5cc,$5200		;bplcon0
		PL_W	$1d68c,$4200		;bplcon0
		PL_PS	$1ed60,_af1
		PL_PS	$1ed6e,_af2		;guard empty/invalid team order list
		PL_B	$2452e,$6f		;beq -> ble
	;	PL_PS	$24618,_s1
		PL_PS	$26064,_hill		;cap recruit-hill draw (name table overflow)
		PL_W	$27bd0,$6600		;bplcon0
		PL_W	$27db8,$4200		;bplcon0
	;heli stays disabled in fr/de/it: the localizers reused its glyph-table
	;slots ($CB-$CF) and sprite buffer for the bigger fonts, so re-enabling it
	;cleanly is not feasible without breaking the localized text (see CLAUDE.md)
		PL_W	$290ca,$5200		;bplcon0
		PL_W	$29370,$4200		;bplcon0
		PL_W	$2a58c,$2ac0e-$2a58c	;load/save game
		PL_S	$2a59a,6		;skip check "CFSDISK"
		PL_S	$2a5b4,$e2-$a4		;skip file "CFSDISK"
		PL_PS	$2a70e,_loadgame
		PL_S	$2a84a,4		;load/save game
		PL_W	$2a856,$960-$856	;load/save game
		PL_S	$2a9c4,10		;load/save game
		PL_PS	$2a9ee,_savegame
		PL_R	$2b452			;"insert disk 3"
		PL_IFC1X 0
		PL_NOPS	$1e432,3		;Trainer Soldiers
		PL_ENDIF
		PL_IFC1X 1
		PL_NOPS	$17fca,2		;Trainer Grenades
		PL_ENDIF
		PL_IFC1X 2
		PL_NOPS	$1b73a,2		;Trainer Bazookas
		PL_ENDIF
		PL_IFC1X 3
		PL_NOPS	$1deb4,1		;Trainer Invulnerability
		PL_ENDIF
		PL_NEXT	_plfrit

_plit		PL_START
		PL_R	$1d54c			;skip disk2 check
		PL_W	$1d57e,$5200		;bplcon0
		PL_W	$1d63e,$4200		;bplcon0
		PL_PS	$1ed12,_af1
		PL_PS	$1ed20,_af2		;guard empty/invalid team order list
		PL_B	$244e0,$6f		;beq -> ble
	;	PL_PS	$245ca,_s1
		PL_PS	$2601c,_hill		;cap recruit-hill draw (name table overflow)
		PL_W	$27b88,$6600		;bplcon0
		PL_W	$27d70,$4200		;bplcon0
		PL_W	$290d8,$5200		;bplcon0
		PL_W	$2937e,$4200		;bplcon0
		PL_W	$2a59a,$2ac2a-$2a59a	;load/save game
		PL_S	$2a5a8,6		;skip check "CFSDISK"
		PL_S	$2a5c2,$e2-$a4		;skip file "CFSDISK"
		PL_PS	$2a71c,_loadgame
		PL_S	$2a854,4		;load/save game
		PL_W	$2a860,$96a-$860	;load/save game
		PL_S	$2a9ce,10		;load/save game
		PL_PS	$2a9f8,_savegame
		PL_R	$2b472			;"insert disk 3"
		PL_IFC1X 0
		PL_NOPS	$1e3e4,3		;Trainer Soldiers
		PL_ENDIF
		PL_IFC1X 1
		PL_NOPS	$17fca,2		;Trainer Grenades
		PL_ENDIF
		PL_IFC1X 2
		PL_NOPS	$1b73a,2		;Trainer Bazookas
		PL_ENDIF
		PL_IFC1X 3
		PL_NOPS	$1de66,1		;Trainer Invulnerability
		PL_ENDIF
		PL_NEXT	_plfrit

_missionselect	move.l	_expmem,a0
		add	#SAVEBASE,a0		;offset $632, next mission
		clr	(a0)			;original
		move.l	startmiss,d0		;selected mission
		beq	.done			;0 = Mission 1 (default) -> leave untouched
		cmp	#24,d0			;boundary check, 23 is max so 24 is invalid
		bhs	.done
		move	d0,($c,a0)		;offset $632, next mission
		move.b	(_phasecnt-1,pc,d0.w),(1,a0)	;offset $626, phase counter
.done		rts

	;table (game has its phase table at $24c1e for en1)
_phasecnt	dc.b	$01,$03,$04,$08,$0b,$0d,$10,$14,$16,$1b,$1e,$24
		dc.b	$25,$28,$2b,$2d,$2e,$33,$34,$38,$39,$3d,$42
	EVEN

_loader		movem.l	d2-d6/a1-a3/a5-a6,-(a7)
		pea	.ret
		tst.w	d0
		beq	.rts
		cmp.w	#8,d0
		beq	_loadname
		cmp.w	#$10,d0
		beq	_listfiles
		cmp.w	#$18,d0
		beq	_loadscatter
		cmp.w	#$20,d0
		beq	.rts
		illegal
.ret		movem.l	(a7)+,_MOVEMREGS
.rts		rts

; a0=name a1=dest
_loadname
		lea	_d1,a2		;"DISK1"
		bsr	.cmp
		beq	.ok
		lea	_d2,a2		;"DISK2"
		bsr	.cmp
		beq	.ok
		lea	_d3,a2		;"DISK3"
		bsr	.cmp
		beq	.ok

		move.l	a0,a5				;AGA: keep name/dest
		move.l	a1,a6
		move.l	_resload,a2
		jsr	(resload_LoadFileDecrunch,a2)
		exg	d0,d1				;size/success=0
		movem.l	d0-d1,-(a7)
		bsr	_agaload
		movem.l	(a7)+,d0-d1
		rts

.ok		moveq	#0,d0
		rts

.cmp		move.l	a0,a3
.lp		move.b	(a2)+,d0
		beq	.cmpok
		cmp.b	(a3)+,d0
		beq	.lp
		moveq	#-1,d0
.cmpok		rts

; in:  a0=name
; out: Z=1=success d7=data-in-buffer a4=data
_loadscatter	move.l	(_picmem),a1
		move.l	_resload,a2
		jsr	(resload_LoadFileDecrunch,a2)
		move.l	(_picmem),a4
		move.l	d0,d7				;length
		moveq	#0,d0				;success
		rts

_gettmp		move.l	(_picmem),a4
		move.l	(a4)+,d7
		cmp.w	d0,d0				;set Z flag
		rts

_listfiles	lea	(_savepath),a0
		move.l	(_picmem),a1
		move.l	a1,a3				;A3 = buffer in
		move.l	#$2000,d0			;buffer length
		lea	(a3,d0.l),a4			;A4 = buffer out
		move.l	(_resload),a2
		jsr	(resload_ListFiles,a2)
		move.l	d0,d7				;d7 = how many entries

		move.l	a4,a0
		bra	.next

.loop		move.l	a0,a1
.copy		move.b	(a3)+,(a1)+
		bne	.copy
		
.next		add.w	#$20,a0
		subq.l	#1,d7
		bcc	.loop
		clr.b	(a0)				;end of table
		clr.b	($20,a0)			;end of table
		clr.b	($40,a0)			;end of table
		clr.b	($60,a0)			;end of table
		clr.b	($80,a0)			;end of table

		move.l	a4,a0
		rts

; a0=name a1=dest
_loadgame	move.l	_picmem,a2
		lea	_savepath,a3
.copypath	move.b	(a3)+,(a2)+
		bne	.copypath
		move.b	#"/",(-1,a2)
.copyname	move.b	(a0)+,(a2)+
		bne	.copyname
		move.l	_picmem,a0
		moveq	#8,d0
		move.l	a1,-(a7)
		bsr	_loader
		move.l	(a7)+,a1
	;Savegames embed absolute pointers into the relocated exe: A0E/A12 ($3e8/$3ec)
	; = the write+read cursors of the persistent $73c casualty list (-> the graves
	; on the recruit hill, which lbC025CC4 rebuilds by walking that list), CE8
	; ($6c2) = the cursor of the per-mission $a16 list. Both lists hold 2-byte
	; entries and end with a $FFFF word. The old fix reset all three to the list
	; START; that loaded the list DATA fine (graves looked correct after loading)
	; but the next death appended at the start and truncated the list to just the
	; in-mission casualties. Instead point each cursor at the END of its loaded
	; list (walk to the $FFFF terminator) so appends continue after the saved
	; entries. (a1 = loaded savegame buffer, layout based at SAVEBASE.)
		move.l	_expmem,a2
		lea	($73c-SAVEBASE,a1),a0		;$73c list inside the loaded buffer
		bsr	.findend
		move.l	a0,($3e8,a1)			;A0E = end of casualty list
		move.l	a0,($3ec,a1)			;A12 (game re-sets A12:=A0E each mission)
		lea	($a16-SAVEBASE,a1),a0		;$a16 list inside the loaded buffer
		bsr	.findend
		move.l	a0,($6c2,a1)			;CE8 = end of per-mission list
		rts
; in:  a0 = $FFFF-terminated 2-byte-entry list inside the buffer, a1 = buffer base,
;      a2 = expmem.  out: a0 = relocated exe address of the terminator
.findend	cmp.w	#$FFFF,(a0)
		beq	.fe1
		addq.l	#2,a0
		bra	.findend
.fe1		sub.l	a1,a0				;buffer offset of terminator
		add.l	#SAVEBASE,a0			;-> exe-image offset
		add.l	a2,a0				;-> relocated exe address
		rts

; a0=name a1=src d1=length
_savegame	move.l	_picmem,a2
		lea	_savepath,a3
.copypath	move.b	(a3)+,(a2)+
		bne	.copypath
		move.b	#"/",(-1,a2)
.copyname	move.b	(a0)+,(a2)+
		bne	.copyname
		move.l	_picmem,a0
		move.l	d1,d0				;length
		move.l	_resload,a2
		jsr	(resload_SaveFile,a2)
		moveq	#0,d0
		rts

; use A1 as scratch (not A0): A0 is the object pointer and must survive;
; the original code overwrites A1 next (lea team_table,a1), so no save needed
_af0		move.l	(_team),a1
		move.w	(a1),d0				;actual player/team (0-5)
		bpl	.ok
		add.l	#$16dde-$16d82,(a7)
.ok		rts

_af1		move.l	(_team),a1
		move.w	(a1),d0				;actual player/team (0-5)
		bpl	.ok
		add.l	#$1eb52-$1eb3c,(a7)
.ok		rts

; lbC01EB36-family: reads the current team's order list and derefs its first
; entry as an object pointer (movea.l (a1),a1 ; tst.b ($6e,a1)). With the
; relocation-altered RNG the active player's team can reach a state where its
; order list is empty (first word = the $ffff terminator) -> first long is a
; garbage pointer ($ffffxxxx) -> access fault at the tst.b. _af1 only guards a
; negative team (a different state); this guards the empty list.
; Patched over the two derefs (movea.l (a1,d0.w),a1 ; movea.l (a1),a1); on entry
; a1 = order table base (from the preceding lea), d0 = team*4 (from the asl).
; The empty-list terminator is $ffff -> first long $ffffxxxx is negative, while a
; real object pointer is in ExpMem (low memory) and always positive. So a sign
; test distinguishes them: if negative, skip the tst.b/bne.w (return+8) to the
; same "no order" fall-through _af1 uses. A0 (object pointer) must survive; d0 is
; dead after the index deref, so it is reused as scratch for the sign test.

_af2		movea.l	(a1,d0.w),a1			;a1 = team's order list
		movea.l	(a1),a1				;a1 = first entry (object pointer)
		move.l	a1,d0				;d0 dead here; sets N from pointer sign
		bmi	.bad				;empty list -> $ffffxxxx terminator
		rts					;valid -> original tst.b ($6e,a1) runs
.bad		add.l	#$1eb52-$1eb4a,(a7)		;skip tst.b+bne.w -> fall-through
		rts

	IFEQ 1
_s1		cmp.l	_expmem,d0
		bls	.ret
		cmp.l	_picmem,d0
		bhs	.ret
		move.l	d0,a1				;original
		move.l	($20,a0),d0			;original
		rts
.ret		addq.l	#4,a7
		rts
	ENDC

; The recruit-hill display lbC025DC4 draws (lbW000638) recruits into the buffer
; lbL012FC8 ($12fc8), writing downward (d1 from $660, -$18 per recruit) with no
; lower bound. The read-only soldier name table sits right below it ($117e0..
; $12488). With many recruits (270 at mission 23) the loop overruns the buffer
; and corrupts the names -> later crash in the name renderer.
; Guard the per-slot write at $25e08: skip drawing once the destination would
; reach the name table. A1=lbL012FC8 (fixed), dest = A1+4+d1; name table top =
; $12488 -> stop when d1 < $12488-($12fc8+4) = -$b44. Loop runs on unchanged
; (just no write), so post-loop register state stays as the game expects.

_hill		cmp	#-$b44,d1
		blt	.skip
		move	(a3,d2.w),(4,a1,d1.w)		;original draw
.skip		rts

;============================================================================

_keyboard	movem.l	d0-d2/a0-a3,-(a7)
		lea	_ciaa,a0
		lea	_custom,a2
		move.l	(_expmem),a3		;A3 = exe
		btst	#CIAICRB_SP,(ciaicr,a0)
		beq	.end
		lea	($14e5,a3),a1		;lastkeycode
		move.b	(ciasdr,a0),d0
		or.b	#CIACRAF_SPMODE,(ciacra,a0)
		ror.b	#1,d0
		not.b	d0
		bpl	.down
		move.b	(a1),d1
		eor.b	d0,d1
		and.b	#$7f,d1
		bne	.down
		moveq	#0,d0
.down		move.b	d0,(a1)

		cmp.b	(_keyexit),d0
		beq	.exit
		move.l	keys(pc),d2
		beq	.wait
		cmp.b	#$36,d0			;`N` ?
		beq	.skiplv
		cmp.b	#$5f,d0			;HELP?
		beq	.help
		bra	.wait

.help
		move.w	($1556,a3),d0		;aktuelles team
		lea	($21c0,a3),a1
		st	(a1,d0.w)
		lea	($21c6,a3),a1
		st	(a1,d0.w)
		lea	($1f4c,a3),a1
		add.w	d0,a1
		add.w	d0,a1
		move.w	#42,(a1)		;grenades
		move.w	#42,(6,a1)		;bazookas
		bra	.wait

.skiplv		move.w	#$ffff,($1dcc,a3) 	;win phase/mission
		bra	.wait

.wait		moveq	#3-1,d1
.wait1		move.b	(vhposr,a2),d0
.wait2		cmp.b	(vhposr,a2),d0
		beq	.wait2
		dbf	d1,.wait1

.end		and.b	#~(CIACRAF_SPMODE),(ciacra,a0)
		move.w	#INTF_PORTS,(intreq,a2)
		tst.w	(intreqr,a2)
		movem.l	(a7)+,_MOVEMREGS
		rte

.exit		pea	TDREASON_OK
		move.l	(_resload),-(a7)
		add.l	#resload_Abort,(a7)
		rts


tags		dc.l	WHDLTAG_CUSTOM3_GET
startmiss	dc.l	0
			dc.l	WHDLTAG_CUSTOM4_GET
keys		dc.l	0
			dc.l	0


;============================================================================

;============================================================================
; AGA stage 2a: bitplane pointers
;
; _ptr1 replaces $6656..$66f2 (end of the per-frame swap routine $6624)
;   in: d0 = display address (front + scroll), d1 = front buffer
; _ptr2 replaces $26a7e..$26b12 (in $26a34: squad position map shown at
;   mission start by $268ce, $610 = 0), same registers, second set always
;   written, AGA mode off (4-plane picture in the game's colours)

_ptr1		movem.l	d2/a1,-(a7)
		moveq	#0,d2			;second set only if ($274e)==0
		bra.b	_ptrs
_ptr2		movem.l	d2/a1,-(a7)
		moveq	#1,d2

_ptrs		move.l	(_expmem,pc),a1
		tst.w	d2			;$26a34 = squad position map at mission
		bne.b	.noaga			;  start ($268ce, $610 = 0): never AGA
		lea	(_hillmode,pc),a0	;Boot Hill with the 3DO hill: AGA too
		tst.b	(a0)
		bne.b	.aga
		tst.w	($610,a1)		;the game's 'mission running' flag
		beq.b	.noaga
		tst.w	($217a,a1)		;map view open ($26b14)?
		beq.b	.aga
.noaga
	;--- not in a mission (briefing, Boot Hill, map view): original pointers,
	;    planes 5-8 empty, game colours, no split list
		lea	GCOP_P14.w,a0
		bsr	_wr4
		tst.w	d2			;$26a34: always both sets (as original)
		bne.b	.n1
		tst.w	($274e,a1)
		bne.b	.n2
.n1		move.l	d1,d0
		add.l	($14a2,a1),d0
		lea	GCOP_P14B.w,a0
		bsr	_wr4
.n2		bsr	_unjump
		bsr	_notingame
		move.l	#AGABLANK,d0
		lea	AGAP58,a0
		move.l	d1,-(a7)
		bsr	_wr4b
		move.l	(a7)+,d1
		movem.l	(a7)+,d2/a1
		rts

.aga		move.l	d0,-(a7)
		lea	GCOP_P14.w,a0
		bsr	_wr4			;planes 1-4 -> game list (as the original)
		move.l	(a7)+,d0
		bsr	_to58
		lea	AGASPL,a0
		bsr	_wr4			;planes 5-8 -> split list, right after it

		move.l	(_expmem,pc),a1
		tst.w	($274e,a1)
		bne.b	.copy
		move.l	d1,d0
		add.l	($14a2,a1),d0
		move.l	d0,-(a7)
		lea	GCOP_P14B.w,a0
		bsr	_wr4			;planes 1-4 after split -> game list
		move.l	(a7)+,d0
		bsr	_to58
		lea	AGASPL+72,a0
		bsr	_wr4lo			;planes 5-8 low words after split
.copy		lea	AGASPL+32,a0		;copy the game's split waits + set 1-4
		lea	GCOP_FRAG.w,a1
		moveq	#10-1,d0		;$3250,$3254, 8 moves from $3258
.cp		move.l	(a1)+,(a0)+
		dbf	d0,.cp

	;in-game palette (if a PC palette is loaded; fade level: _fadehook)
		bsr	_haspal
		beq.b	.nopal
		move.w	(_gamefade,pc),d0
		lea	(_fadelast,pc),a0
		cmp.w	(a0),d0
		beq.b	.f2
		bsr	_buildfade		;only after a palette load
.f2		moveq	#0,d2			;d2 = AGAPAL ran from the top of this frame
		cmp.w	#AGAPAL&$ffff,COP_JMPLO
		bne.b	.f3
		cmp.w	#AGAPAL>>16,COP_JMPHI
		bne.b	.f3
		moveq	#1,d2
.f3		move.w	#$0077,COP_BPLCON4	;HW sprites: 112-127 = game COL16-31
		move.w	#AGAPAL>>16,COP_JMPHI
		move.w	#AGAPAL&$ffff,COP_JMPLO
	;first AGA frame: the prologue switch takes effect only next frame, so
	;colour registers 16-127 still hold the previous screen's colours (title,
	;briefing) - planes 5-8 now would show them for a frame (first mission
	;only, seen on slow CPUs). Keep 4 planes until AGAPAL has run once.
		tst.w	d2
		beq.b	.nojump
.nopal
	;jump into our split list only if the standard fragment is installed
		btst	#0,GCOP_FRAG+1.w	;$3250 must be a WAIT (parallax: MOVE)
		beq.b	.nojump
		cmp.w	#$00e0,GCOP_P14B.w	;$3258 must be BPL1PTH
		bne.b	.nojump
		move.l	#$00840000+(AGASPL>>16),GCOP_FREE.w
		move.l	#$00860000+(AGASPL&$ffff),GCOP_FREE+4.w
		move.l	#$008a0000,GCOP_FREE+8.w
		bra.b	.end
.nojump		bsr	_unjump
.end		movem.l	(a7)+,d2/a1
		rts

; convert an address inside the front buffer (d1) to the same offset in its
; planes 5-8 area: d0 = d0 - d1 + (d1 == BUFA ? P58A : P58B)
_to58		sub.l	d1,d0
		cmp.l	#BUFA,d1
		beq.b	.a
		add.l	#P58B,d0
		rts
.a		add.l	#P58A,d0
		rts

; write 4 low words of plane pointers (layout: reg,lo per plane)
_wr4lo		move.w	d0,2(a0)
		add.l	#$2828,d0
		move.w	d0,6(a0)
		add.l	#$2828,d0
		move.w	d0,10(a0)
		add.l	#$2828,d0
		move.w	d0,14(a0)
		rts

; 4-plane screen set up (title of 'move.w #$4000,$31fe'): AGA 8 planes,
; planes 5-8 blank, no tail jump (in-game _ptr1/_ptr2 re-arm it every frame)
_bpl4		move.w	#$0211,$31fe.w		;8 planes + COLOR + ECSENA
		bsr	_disarm			;(also COP1LC back from the title list)
		bsr	_notingame
		movem.l	d0-d1/a0,-(a7)
		move.l	#AGABLANK,d0
		lea	AGAP58,a0
		bsr	_wr4b
		movem.l	(a7)+,d0-d1/a0
		rts

;============================================================================
; AGA stage 2b: CPU clear/copy of whole screen buffers incl. planes 5-8

; a0 = screen buffer -> a0 = its planes 5-8 area, Z set if a0 is no game buffer
_p58of		cmp.l	#BUFA,a0
		bne.b	.b
		move.l	#P58A,a0
		bra.b	.t
.b		cmp.l	#BUFB,a0
		bne.b	.none
		move.l	#P58B,a0
		bra.b	.t
.none		sub.l	a0,a0
.t		cmp.w	#0,a0			;movea/suba leave the flags alone
		rts

; $235dc: clear 4 planes at a0 (+ planes 5-8 if a game buffer)
_clrbuf	bsr	_bwait			;a BOB planes 5-8 blit may still run
		move.l	a0,-(a7)
		move.w	#$2827,d0
.c1		clr.l	(a0)+
		dbf	d0,.c1
		move.l	(a7),a0
		bsr	_p58of
		beq.b	.end
		move.w	#$2827,d0
.c2		clr.l	(a0)+
		dbf	d0,.c2
.end		move.l	(a7)+,a0
		add.l	#$a0a0,a0		;like the original: a0 = end of buffer
		rts

; $235e8: copy ($1492) back buffer -> ($1496) front buffer
_cpybuf	bsr	_bwait			;a BOB planes 5-8 blit may still run
		movem.l	d1/a2-a3,-(a7)
		move.l	(_expmem,pc),a2
		move.l	($1492,a2),a0
		move.l	($1496,a2),a1
		movem.l	a0-a1,-(a7)
		move.w	#$2827,d0
.c1		move.l	(a0)+,(a1)+
		dbf	d0,.c1
		movem.l	(a7)+,a0-a1
		bsr	_p58of
		beq.b	.end
		move.l	a0,a3
		move.l	a1,a0
		bsr	_p58of
		beq.b	.end
		exg	a0,a3			;a0 = planes 5-8 back, a3 = front
		move.w	#$2827,d0
.c2		move.l	(a0)+,(a3)+
		dbf	d0,.c2
.end		movem.l	(a7)+,d1/a2-a3
		rts

; planes 5-8 area for a full-buffer address in d1 -> d1, Z set if none
_map58		movem.l	a0,-(a7)
		move.l	d1,a0
		bsr	_p58of
		bne.b	.found
		move.l	(_expmem,pc),a0
		add.l	#EXEBAK,a0
		cmp.l	a0,d1
		bne.b	.sheet
		move.l	#P58BAK,a0
		bra.b	.found
.sheet		move.l	(_expmem,pc),a0		;Boot Hill sheet in the exe / in chip
		add.l	#HILLEXE,a0
		cmp.l	a0,d1
		bne.b	.chip
		move.l	#H58,a0
		bra.b	.found
.chip		cmp.l	#HILLW,d1
		bne.b	.none
		move.l	#W58,a0
.found		move.l	a0,d1
		movem.l	(a7)+,a0
		tst.l	d1
		rts
.none		moveq	#0,d1
		movem.l	(a7)+,a0
		rts

; $6ae6: swap d0+1 longs between a0 and a1; for a whole buffer ($2827) the
; planes 5-8 too (or cleared, if only one side is a known buffer)
_swapbuf	bsr	_bwait			;a BOB planes 5-8 blit may still run
		movem.l	d2-d4/a2-a3,-(a7)
		move.w	d0,d4
		move.l	a0,d2
		move.l	a1,d3
.l		move.l	(a0),d1
		move.l	(a1),(a0)+
		move.l	d1,(a1)+
		dbf	d0,.l
		cmp.w	#$2827,d4
		bne.b	.end
		move.l	d2,d1
		bsr	_map58
		move.l	d1,a2
		move.l	d3,d1
		bsr	_map58
		move.l	d1,a3
		move.w	#$2827,d4
		cmp.l	#0,a2
		beq.b	.only3
		cmp.l	#0,a3
		beq.b	.clr2
.s		move.l	(a2),d1
		move.l	(a3),(a2)+
		move.l	d1,(a3)+
		dbf	d4,.s
		bra.b	.end
.only3		cmp.l	#0,a3
		beq.b	.end
		move.l	a3,a2
.clr2		clr.l	(a2)+
		dbf	d4,.clr2
.end		moveq	#-1,d0
		movem.l	(a7)+,d2-d4/a2-a3
		rts

; $6af2: copy d0+1 longs a0 -> a1; whole buffer: planes 5-8 copied (or the
; destination's cleared if the source is no known buffer)
_copybuf	bsr	_bwait			;a BOB planes 5-8 blit may still run
		movem.l	d1-d4/a2-a3,-(a7)	;(original keeps d1)
		move.w	d0,d4
		move.l	a0,d2
		move.l	a1,d3
.l		move.l	(a0)+,(a1)+
		dbf	d0,.l
		cmp.w	#$2827,d4
		bne.b	.end
		move.l	d3,d1
		bsr	_map58
		beq.b	.end			;destination no buffer: nothing to do
		move.l	d1,a3
		move.l	d2,d1
		bsr	_map58
		move.l	d1,a2
		move.w	#$2827,d4
		cmp.l	#0,a2
		beq.b	.clr
.c		move.l	(a2)+,(a3)+
		dbf	d4,.c
		bra.b	.end
.clr		clr.l	(a3)+
		dbf	d4,.clr
.end		moveq	#-1,d0
		movem.l	(a7)+,d1-d4/a2-a3
		rts

; $26b14 (map view): AGA mode off, then the replaced 'move.l ($1496),-(a7)'
_mapon		movem.l	d0-d1/a0,-(a7)
		bsr	_unjump
		bsr	_notingame
		move.l	#AGABLANK,d0
		lea	AGAP58,a0
		bsr	_wr4b
		movem.l	(a7)+,d0-d1/a0
		move.l	(a7)+,a0		;our return address (a0/a1 are set
		move.l	(_expmem,pc),a1		;  again by $26b14 before use)
		move.l	($1496,a1),-(a7)
		jmp	(a0)

; $cde8: the game writes its colours (set 1) into the copper list at fade
; level ($17c0), replaced 'lea $10,a0'. The PC palette follows here, at the
; same moment and level - not per frame from $17c0 (the game often changes
; $17c0 without calling $cde8 yet -> PC colours were bright too early)
_fadehook	movem.l	d0/a0,-(a7)
		move.l	(_expmem,pc),a0
		move.w	($17c0,a0),d0
		bpl.b	.f0
		moveq	#0,d0
.f0		cmp.w	#15,d0
		ble.b	.f1
		moveq	#15,d0
.f1		lea	(_gamefade,pc),a0
		move.w	d0,(a0)
		lea	(_photo,pc),a0		;developer photos: grey palette
		tst.b	(a0)
		beq.b	.nophoto
		bsr	_buildphoto
.nophoto	lea	(_titleact,pc),a0	;own title list: its palette too
		tst.b	(a0)
		beq.b	.notitle
		bsr	_buildtpal
.notitle
		bsr	_haspal
		beq.b	.no
		lea	(_fadelast,pc),a0
		cmp.w	(a0),d0
		beq.b	.no
		bsr	_buildfade
.no		movem.l	(a7)+,d0/a0
		move.l	(_expmem,pc),a0
		lea	($10,a0),a0		;original: lea $10.l,a0 (relocated)
		rts

; $257e2: copy front ($1496) -> back ($1492) buffer, continue at $257f8
_cpyfb	bsr	_bwait			;a BOB planes 5-8 blit may still run
		move.l	(_expmem,pc),a1
		move.l	($1496,a1),a0
		move.l	($1492,a1),a1
		move.w	#$2827,d0
		bsr	_copybuf
		move.l	(_expmem,pc),-(a7)
		add.l	#$257f8,(a7)
		rts

; $671e: copy buffer A -> buffer B (4 planes + planes 5-8), continue at $6734
_cpyab	bsr	_bwait			;a BOB planes 5-8 blit may still run
		lea	BUFA,a1
		lea	BUFB,a2
		move.w	#$2827,d0
.c1		move.l	(a1)+,(a2)+
		dbf	d0,.c1
		lea	P58A,a1
		lea	P58B,a2
		move.w	#$2827,d0
.c2		move.l	(a1)+,(a2)+
		dbf	d0,.c2
		move.l	(_expmem,pc),-(a7)
		add.l	#$6734,(a7)
		rts

;============================================================================
; AGA stage 2c: 8-plane tiles

; called after every game file load, a5 = name, a6 = dest
; tilesets: base -> AMITILES, sub -> AMITILES+$7800; then load <name>.agb
; into AGATILES (base +0, sub +240*256), else expand the Amiga tiles
_agaload	bsr	_pl8hook		;cut scene band palettes
		cmp.l	#BUFA-32,a6		;developer photo <n>.RAW ($1cef6)?
		beq	_agaphoto
		moveq	#0,d3			;tile offset
		move.w	#240,d4			;tiles
		cmp.l	#AMITILES,a6
		beq.b	.set
		cmp.l	#AMITILES+$7800,a6
		bne	.rts
		move.l	#240*256,d3
		move.w	#160,d4
.set		lea	(_agbname,pc),a0	;name.blk -> name.agb
		move.l	a5,a1
.cp		move.b	(a1)+,d0
		move.b	d0,(a0)+
		beq.b	.cpend
		cmp.b	#'.',d0
		bne.b	.cp
		move.b	#'a',(a0)+
		move.b	#'g',(a0)+
		move.b	#'b',(a0)+
		clr.b	(a0)
.cpend		lea	(_agbname,pc),a0
		move.l	_resload,a2
		jsr	(resload_GetFileSize,a2)
		move.w	d4,d1
		ext.l	d1
		lsl.l	#8,d1			;tiles * 256
		tst.l	d3
		bne.b	.sub
		add.l	#768,d1			;base: + PC palette
.sub		cmp.l	d1,d0
		bne.b	.expand
		lea	(_agbname,pc),a0
		lea	AGATILES,a1
		add.l	d3,a1
		jsr	(resload_LoadFile,a2)
		tst.l	d3
		bne.b	.rts
		lea	AGATILES+240*256,a0	;base: palette behind the tiles (the sub
		lea	PCPAL,a1		;  set overwrites it later) -> keep a copy
		move.w	#768/4-1,d0
.pc		move.l	(a0)+,(a1)+
		dbf	d0,.pc
		lea	(_hillmode,pc),a0	;a mission's terrain: Boot Hill is over
		sf	(a0)
		move.w	(_gamefade,pc),d0	;level of the game's colours right now
		bsr	_buildfade
		lea	(_palok,pc),a0
		st	(a0)
.rts		rts
.expand		tst.l	d3
		bne.b	.exp
		lea	(_palok,pc),a0		;no PC base set -> no PC palette
		sf	(a0)
.exp		move.l	a6,a0			;Amiga tile: 128 bytes, then 128 empty
		lea	AGATILES,a1
		add.l	d3,a1
		subq.w	#1,d4
.t		moveq	#31,d0
.d		move.l	(a0)+,(a1)+
		dbf	d0,.d
		moveq	#31,d0
.z		clr.l	(a1)+
		dbf	d0,.z
		dbf	d4,.t
		rts

;============================================================================
; developer photos ($1cef6): PC photos 1.DAT-8.DAT with 64 greys instead of
; the Amiga's 16. <n>.agp (fodder_pc2aga.py --photos): 8 planes x $2828,
; pixel = 128 + grey (planes 1-6 = grey, plane 8 = 1), black = 0. Planes 1-4
; go over the loaded Amiga photo in buffer A (the text BOBs are drawn there
; afterwards, below the photo, in the game's colours 0-15), planes 5-8 into
; P58A; the prologue shows P58A as planes 5-8 and runs PHOTOPAL (greys at
; 128-191, follows the game's fade in _fadehook). Off again in _notingame /
; _leave (next screen), planes 5-8 of A are cleared with the buffer.

_agaphoto	cmp.b	#'.',(1,a5)		;"<digit>.RAW"
		bne	.rts
		lea	(_agbname,pc),a0
		move.b	(a5),(a0)+
		move.b	#'.',(a0)+
		move.b	#'a',(a0)+
		move.b	#'g',(a0)+
		move.b	#'p',(a0)+
		clr.b	(a0)
		lea	(_agbname,pc),a0
		move.l	_resload,a2
		jsr	(resload_GetFileSize,a2)
		cmp.l	#8*$2828,d0
		bne	.rts			;no PC photo: keep the Amiga one
	;planes 5-8 off while loading: a WHDLoad file access swaps to the OS,
	;which may leave its colours in registers 32-255. If the load returns
	;mid-frame with planes 5-8 on, the rest of that frame shows the photo
	;in those colours (flash after every photo). Switched on below, which
	;takes effect next frame, together with PHOTOPAL.
		move.l	#AGABLANK,d0
		lea	AGAP58,a0
		bsr	_wr4b
		lea	(_agbname,pc),a0
		move.l	_resload,a2
		move.l	#4*$2828,d0		;planes 1-4 -> buffer A
		moveq	#0,d1
		lea	(_agbname,pc),a0
		lea	BUFA,a1
		jsr	(resload_LoadFileOffset,a2)
		move.l	#4*$2828,d0		;planes 5-8 -> P58A
		move.l	d0,d1
		lea	(_agbname,pc),a0
		lea	P58A,a1
		jsr	(resload_LoadFileOffset,a2)
		lea	(_photo,pc),a0
		st	(a0)
		move.w	(_gamefade,pc),d0
		bsr	_buildphoto
		move.l	#P58A,d0
		lea	AGAP58,a0
		bsr	_wr4			;prologue: planes 5-8 = P58A
		move.w	#PHOTOPAL>>16,COP_JMPHI
		move.w	#PHOTOPAL&$ffff,COP_JMPLO
.rts		rts

; build PHOTOPAL for fade level d0 (0-15): colours 128-191 = 64 greys
; (6 bit g -> 8 bit (g<<2)|(g>>4), minus (15-level)*17 like _buildfade)
_buildphoto	movem.l	d0-d6/a0,-(a7)
		moveq	#15,d6
		sub.w	d0,d6
		mulu	#17,d6			;d6 = subtract
		lea	PHOTOPAL,a0
		moveq	#0,d5			;grey 0..63
		move.w	#$8c00,d4		;BPLCON3: bank 4, PF2OF 3
.bank		moveq	#0,d3			;0 = high nibbles, $200 = LOCT
.half		move.w	#$0106,(a0)+
		move.w	d4,d0
		or.w	d3,d0
		move.w	d0,(a0)+
		move.w	#$0180,d1
		moveq	#31,d2
.col		move.w	d5,d0
		lsl.w	#2,d0
		move.w	d5,-(a7)
		lsr.w	#4,d5
		or.w	d5,d0
		move.w	(a7)+,d5
		sub.w	d6,d0
		bpl.b	.pos
		moveq	#0,d0
.pos		tst.w	d3
		bne.b	.lo
		lsr.w	#4,d0
		bra.b	.mix
.lo		and.w	#$0f,d0
.mix		mulu	#$111,d0		;r = g = b
		move.w	d1,(a0)+
		move.w	d0,(a0)+
		addq.w	#2,d1
		addq.w	#1,d5
		dbf	d2,.col
		sub.w	#32,d5			;same 32 greys again for the low nibbles
		tst.w	d3
		bne.b	.next
		move.w	#$0200,d3
		bra.b	.half
.next		add.w	#32,d5
		add.w	#$2000,d4		;next bank
		cmp.w	#$ac00+$2000,d4
		blo.b	.bank
		move.l	#$01060c00,(a0)+	;BPLCON3: bank 0 for the game list
		move.l	#$00840000+(GAMECOP>>16),(a0)+
		move.l	#$00860000+(GAMECOP&$ffff),(a0)+
		move.l	#$008a0000,(a0)+
		movem.l	(a7)+,d0-d6/a0
		rts

_photo		dc.b	0
		even

;============================================================================
; AGA stage 3a: figure layer in plane 8
;
; The figures (BOBs) are drawn 4-plane by the cookie-cut $2378c into the back
; buffer (planes $2828 apart). In-game the PC tiles use colours 0-95 only
; (planes 1-7, plane 8 = 0), colours 128-255 hold the 16 figure colours eight
; times (AGAPAL). So one extra blit sets plane 8 under the BOB mask, and the
; figure shows its own colours whatever planes 5-7 hold. The background
; restore ($1c8f8) clears plane 8 in the same rectangle (no save needed: the
; landscape's plane 8 is always 0). 2 small blits per figure instead of 12.
;
; Only while a mission runs (($610) set) with the PC palette loaded, not in
; photo mode. Restore must match the draw: _save58 notes per save buffer (two,
; alternating per frame) whether plane 8 was used, _rest58 follows that note
; ($610 is cleared before the last restores).

; a0 = address in a game buffer -> a0 = same offset in its planes 5-8,
; Z set if none
_bobmap		move.l	d0,-(a7)
		move.l	a0,d0
		sub.l	#BUFA,d0
		bcs.b	.b
		cmp.l	#$2828,d0
		bhs.b	.b
		add.l	#P58A,d0
		bra.b	.ok
.b		move.l	a0,d0
		sub.l	#BUFB,d0
		bcs.b	.none
		cmp.l	#$2828,d0
		bhs.b	.none
		add.l	#P58B,d0
.ok		move.l	d0,a0
		move.l	(a7)+,d0
		cmp.w	#0,a0			;Z clear (a0 is never 0 here)
		rts
.none		move.l	(a7)+,d0
		sub.l	a0,a0
		cmp.w	#0,a0
		rts

; Z clear if BOBs use plane 8 now: mission running, PC palette, no photos
_bobon		movem.l	d0/a0,-(a7)
		moveq	#0,d0
		lea	(_photo,pc),a0
		tst.b	(a0)
		bne.b	.r
		bsr	_haspal
		beq.b	.r
		lea	(_hillmode,pc),a0	;Boot Hill: figures in plane 8 too
		tst.b	(a0)
		sne	d0
		bne.b	.r
		move.l	(_expmem,pc),a0
		tst.w	($610,a0)
		sne	d0
.r		tst.b	d0
		movem.l	(a7)+,d0/a0
		rts

; wait for the blitter (callers set BLTPRI around their blits, like the
; game). No wait after the last blit: every game blit waits before it starts.
_bwait		btst	#6,$dff002
.w		btst	#6,$dff002
		bne.b	.w
		rts

; $2382c: end of the cookie-cut plane loop ('dbra d4,$237ee', rts)
; regs: a0 = mask, a2 = dest + 4*$2828, d2 = BLTSIZE, d3 = dest modulo,
; d6 = mask modulo, d7 = shift<<12 | $fca; modulos/masks still set
_cookie58	dbf	d4,.loop
		movem.l	d0-d1/a0-a1/a3-a4,-(a7)
		bsr	_bobon
		beq	.end
		move.l	(_expmem,pc),a4
		tst.w	($1e08,a4)		;5-plane BOBs: leave alone
		bne	.end
		move.l	a0,a4			;a4 = mask
		move.l	a2,a0
		sub.l	#4*$2828,a0		;first plane of the destination
		bsr	_bobmap
		beq	.end
		move.w	#$8400,$dff096		;BLTPRI
	;Boot Hill: BOBs out of the sheet get its real planes 5-8 (W58: the
	;3DO hill pieces; zero for the Amiga parts -> colours 0-15)
		lea	(_hillmode,pc),a1
		tst.b	(a1)
		beq.b	.fig
		cmp.w	#$2800,a3		;only parts of the hill sheet: stride
		beq.b	.hs			;  $2800, or $2828 for the pieces
		cmp.w	#$2828,a3		;  pasted by $25b46 (other Boot Hill
		bne.b	.fig			;  BOBs: stride $34a8)
.hs
		move.l	(3*4,a7),a1		;a1 at entry (d0,d1,a0,a1,...) = source + 4 planes
		move.l	a3,d0			;plane stride (word, sign-extended)
		lsl.l	#2,d0
		sub.l	d0,a1			;source plane 1
		sub.l	#HILLW,a1
		cmp.l	#168*40,a1		;only the road pieces ($25b46 pastes them
		blo.b	.fig			;  to rows 168-199; the recruit frames from
		cmp.l	#200*40,a1		;  row 200 on use the figure layer: the
		bhs.b	.fig			;  restore only clears plane 8)
		add.l	#W58,a1
		moveq	#3,d1
.hp		bsr	_bwait			;BLTCON0/1, modulos, masks: as the game
		move.w	d7,$dff040		;  set them for its own 4 planes
		move.l	a4,$dff050
		move.l	a1,$dff04c
		move.l	a0,$dff048
		move.l	a0,$dff054
		move.w	d2,$dff058
		add.l	a3,a1			;W58 has the sheet's layout
		add.l	#$2828,a0
		dbf	d1,.hp
		bra	.done
.fig	;PC words (PHASE COMPLETE...): planes 5-8 set -> colours 240-255
	;(text colours), only in frames that save/restore planes 5-8 (mode 1)
		lea	(_textok,pc),a1
		tst.b	(a1)
		beq.b	.f8
		cmp.w	#COPTPL,a3
		bne.b	.f8
		move.l	(3*4,a7),d0		;a1 at entry = source + 4 planes
		sub.l	#4*COPTPL+COPTW,d0
		cmp.l	#COPTPL,d0		;inside plane 1 of the sheet?
		bhs.b	.f8
		bsr	_isword
		beq.b	.f8
		lea	(_textseen,pc),a1	;from the next frame on: mode 1
		st	(a1)
		lea	(_curmode,pc),a1
		cmp.b	#1,(a1)
		bne	.hide
		move.w	d7,d0
		and.w	#$f000,d0		;A shift
		or.w	#$0bfa,d0
		moveq	#3,d1
.tp		bsr	_bwait
		move.w	d0,$dff040
		move.l	a4,$dff050
		move.l	a0,$dff048
		move.l	a0,$dff054
		move.w	d2,$dff058
		add.l	#$2828,a0
		dbf	d1,.tp
		bra	.done
.f8		add.l	#3*$2828,a0		;figure layer: plane 8 = A | C
		bra.b	.p8
	;first frame of a word (planes 5-8 not saved yet): take it out again -
	;planes 1-4 back from the save the game made just before (same rect,
	;$2bb64 -> $2bb7e), it appears from the next frame in its colours
.hide		move.l	a2,d0
		sub.l	#4*$2828,d0		;dest plane 1
		cmp.l	(_lastdst,pc),d0
		bne.b	.f8
		move.l	d0,a1
		bsr	_bwait
		move.w	#$05cc,$dff040		;D = B
		clr.w	$dff042
		clr.w	$dff062
		move.w	(_lastmod,pc),$dff066
		move.l	(_lastsave,pc),$dff04c	;B runs on over the 4 planes
		move.w	(_lastsize,pc),d1
		moveq	#3,d0
.hl		bsr	_bwait
		move.l	a1,$dff054
		move.w	d1,$dff058
		add.l	#$2828,a1
		dbf	d0,.hl
		bra.b	.done
.p8
		bsr	_bwait
		move.w	d7,d0
		and.w	#$f000,d0		;A shift
		or.w	#$0bfa,d0
		move.w	d0,$dff040
		move.l	a4,$dff050
		move.l	a0,$dff048
		move.l	a0,$dff054
		move.w	d2,$dff058
.done		move.w	#$0400,$dff096
.end		movem.l	(a7)+,d0-d1/a0-a1/a3-a4
		rts
.loop		move.l	(_expmem,pc),-(a7)
		add.l	#$237ee,(a7)
		rts

; save buffer address d0 -> a1 = its note byte (Z set if none)
_s58note	cmp.l	#BOBSAVE,d0
		blo.b	.none
		cmp.l	#BOBSAVEEND,d0
		bhs.b	.none
		lea	(_s58flags,pc),a1
		cmp.l	#BOBSAVE+14000,d0
		blo.b	.ok
		addq.l	#1,a1
.ok		cmp.w	#0,a1
		rts
.none		sub.l	a1,a1
		cmp.w	#0,a1
		rts

; $1c8f2: end of the background save ('lea $2828(a0),a0', rts): only note
; at the first save of a frame whether this frame's BOBs use plane 8
_save58		lea	($2828,a0),a0
		movem.l	d0-d1/a0-a2,-(a7)
		lea	(_lastsave,pc),a2	;for _cookie58 (.hide)
		move.l	a1,(a2)+		;save start
		move.l	a0,d0
		sub.l	#4*$2828,d0
		move.l	d0,(a2)+		;source plane 1
		move.w	d1,(a2)+		;BLTSIZE
		move.w	d2,(a2)			;modulo
		move.l	a1,a2			;a2 = save address
		move.l	a1,d0
		bsr	_s58note
		beq	.end
		cmp.l	#BOBSAVE,a2		;first save of a frame: note the mode
		beq.b	.first
		cmp.l	#BOBSAVE+14000,a2
		bne.b	.chk
.first		moveq	#0,d0			;0: nothing
		move.l	a0,-(a7)
		lea	(_textseen,pc),a0
		bsr	_bobon
		bne.b	.on
		sf	(a0)			;no mission: forget the words
		bra.b	.set0
.on		moveq	#-1,d0			;$ff: figure layer (plane 8)
		tst.b	(a0)
		beq.b	.set0
		moveq	#1,d0			;1: planes 5-8 saved/restored (PC words)
.set0		lea	(_curmode,pc),a0
		move.b	d0,(a0)
		move.l	(a7)+,a0
.set		move.b	d0,(a1)
.chk		cmp.b	#1,(a1)
		bne.b	.end
	;Boot Hill: save planes 5-8 like 1-4 (B -> D, game's BLTCON/modulos)
		sub.l	#4*$2828,a0		;source plane 1
		bsr	_bobmap
		beq.b	.end
		move.l	a2,d0
		sub.l	#BOBSAVE,d0
		add.l	#SAVE58,d0
		move.w	#$8400,$dff096		;BLTPRI
		lea	$dff000,a1
		bsr	_bwait
		move.l	d0,($54,a1)		;D runs on over the 4 planes
		moveq	#3,d0
.p		bsr	_bwait
		move.l	a0,($4c,a1)
		move.w	d1,($58,a1)
		add.l	#$2828,a0
		dbf	d0,.p
		move.w	#$0400,$dff096
.end		movem.l	(a7)+,d0-d1/a0-a2
		rts

; $1c9c0: last plane of the background restore ('move.l a1,$54(a6)',
; 'move.w d1,$58(a6)', rts); a0 = save buffer start, a1 = dest + 3*$2828,
; d1 = BLTSIZE, d2 = dest modulo. Figure layer: clear plane 8 in the same
; rectangle; Boot Hill: restore planes 5-8 from SAVE58.
_rest58		move.l	a1,($54,a6)
		move.w	d1,($58,a6)
		movem.l	d0/a0-a2,-(a7)
		move.l	a1,a2			;a2 = dest plane 4
		move.l	a0,d0
		bsr	_s58note
		beq.b	.end
		move.b	(a1),d0			;mode of this buffer's frame
		beq.b	.end
		move.l	a0,a1			;a1 = save start
		move.l	a2,a0
		sub.l	#3*$2828,a0
		bsr	_bobmap
		beq.b	.end
		move.w	#$8400,$dff096		;BLTPRI
		bsr	_bwait			;(the game's 4th plane)
		cmp.b	#1,d0
		beq.b	.full
		add.l	#3*$2828,a0		;plane 8
		move.w	#$0100,($40,a6)		;D only, all 0
		clr.w	($42,a6)
		move.w	d2,($66,a6)
		move.l	a0,($54,a6)
		move.w	d1,($58,a6)
		bra.b	.done
.full		sub.l	#BOBSAVE,a1		;B (save) set once, runs on
		add.l	#SAVE58,a1		;  (BLTCON0 $5cc, modulos: the game's)
		move.l	a1,($4c,a6)
		moveq	#3,d0
.p		bsr	_bwait
		move.l	a0,($54,a6)
		move.w	d1,($58,a6)
		add.l	#$2828,a0
		dbf	d0,.p
.done		move.w	#$0400,$dff096
.end		movem.l	(a7)+,d0/a0-a2
		rts

_bobcols	ds.w	16			;figure colours for AGAPAL (faded)
_textcols	ds.w	16			;text colours 240-255 (faded), must follow
_textsrc	ds.w	16			;PC text colours $0RGB (<terrain>copt.agw)
_textok		dc.b	0			;words loaded
_textseen	dc.b	0			;a word was drawn: frames use mode 1
_curmode	dc.b	0			;mode of the current frame (see _s58flags)
		even
_lastsave	dc.l	0			;last BOB background save (_save58):
_lastdst	dc.l	0			;  save address, screen plane 1,
_lastsize	dc.w	0			;  BLTSIZE, screen modulo
_lastmod	dc.w	0
_s58flags	dc.b	0,0			;per save buffer ($65160 / $68810): 0, $ff plane 8, 1 planes 5-8
		even

;============================================================================
; Boot Hill with the 3DO hill (hills.agh, fodder3do_hill.py)
;
; hills.lbm (320x256, 4 planes $2800 apart) is decoded into the exe at
; HILLEXE and copied/swapped whole to chip HILLW ($6af2/$6ae6, planes 5-8
; follow via _map58: H58 / W58). hills.agh = 8 planes x $2800 + 768 bytes RGB:
; the hill area (x 48-319, y 29-212) in 3DO colours 0-95, the rest the Amiga
; sheet (0-15, planes 5-8 empty) - the small parts are BOBs and use the figure
; layer (plane 8). $25a7e copies the hill into the screen (CPU), $25ad6/$25b0e
; save/restore the hill background under the walking recruits (CPU).
; Boot Hill mode (_hillmode): AGA display like in-game, AGAPAL from HILLPAL.

; Z clear if a PC palette is there for AGAPAL (mission terrain or Boot Hill)
_haspal		move.l	a0,-(a7)
		lea	(_hillmode,pc),a0
		tst.b	(a0)
		bne.b	.r
		lea	(_palok,pc),a0
		tst.b	(a0)
.r		movem.l	(a7)+,a0		;(movem keeps the flags)
		rts

; a1 = RGB source for AGAPAL colours 0-95
_palsrc		move.l	a0,-(a7)
		lea	PCPAL,a1
		lea	(_hillmode,pc),a0
		tst.b	(a0)
		beq.b	.r
		lea	HILLPAL,a1
.r		move.l	(a7)+,a0
		rts

; $6b44 in the load list loop $6b24: 'movea.l 4(a4),a2; bsr $765c' (ILBM)
; a4 = list entry (+0 dest, +9 name)
_ilbmhook	move.l	(4,a4),a2
		move.l	(_expmem,pc),a3		;a3 is restored by the caller
		add.l	#$765c,a3
		move.l	a4,-(a7)		;$765c trashes a4 (the caller reloads it)
		jsr	(a3)
		move.l	(a7)+,a4
		movem.l	d0-d7/a0-a6,-(a7)
		bsr	_playload		;<terrain>play.lbm -> .agc
		bsr	_wordload		;<terrain>copt.lbm -> PC words (.agw)
		lea	(9,a4),a0
		lea	(_hilllbm,pc),a1
.cmp		move.b	(a0)+,d0
		move.b	(a1)+,d1
		beq.b	.end0
		or.b	#$20,d0
		cmp.b	d1,d0
		beq.b	.cmp
		bra.b	.end
.end0		tst.b	d0
		bne.b	.end
		lea	(_hillagh,pc),a0
		move.l	_resload,a2
		jsr	(resload_GetFileSize,a2)
		cmp.l	#8*$2800+768,d0
		bne.b	.end
		move.l	#4*$2800,d0		;planes 1-4 over the decoded sheet
		moveq	#0,d1
		lea	(_hillagh,pc),a0
		move.l	(a4),a1
		jsr	(resload_LoadFileOffset,a2)
		move.l	#4*$2800,d0		;planes 5-8
		move.l	d0,d1
		lea	(_hillagh,pc),a0
		lea	H58,a1
		jsr	(resload_LoadFileOffset,a2)
		move.l	#768,d0			;hill colours
		move.l	#8*$2800,d1
		lea	(_hillagh,pc),a0
		lea	HILLPAL,a1
		jsr	(resload_LoadFileOffset,a2)
		lea	(_hillok,pc),a0
		st	(a0)
.end		movem.l	(a7)+,d0-d7/a0-a6
		rts

; $25a7e (whole routine): hill from the sheet ($32dd2, planes $2800 apart)
; into the back buffer (+$3e8, planes $2828 apart), source cleared;
; 184 rows x 17 words from byte 6. With hills.agh: planes 5-8 too, and the
; Boot Hill mode starts.
_hillcopy	move.l	(_expmem,pc),a0
		add.l	#$2622e,a0
		jsr	(a0)			;original 'bsr $2622e'
		movem.l	d0-d3/a0-a4,-(a7)
		move.l	(_expmem,pc),a4
		move.l	($1492,a4),a4		;back buffer
		lea	$32dd2,a0
		lea	($3e8,a4),a1
		bsr.b	.planes
		lea	(_hillok,pc),a0
		tst.b	(a0)
		beq.b	.end
		move.l	a4,a0
		bsr	_bobmap
		beq.b	.end
		lea	($3e8,a0),a1
		lea	W58+$32dd2-HILLW,a0
		bsr.b	.planes
		lea	(_hillmode,pc),a0
		st	(a0)
		lea	(_fadelast,pc),a0	;AGAPAL from HILLPAL now
		move.w	#-1,(a0)
.end		movem.l	(a7)+,d0-d3/a0-a4
		rts
.planes		moveq	#3,d3
.p		movem.l	a0-a1,-(a7)
		move.w	#$b7,d1
.r		lea	(6,a0),a2
		lea	(6,a1),a3
		moveq	#$10,d0
.w		move.w	(a2),(a3)+
		clr.w	(a2)+
		dbf	d0,.w
		lea	($28,a0),a0
		lea	($28,a1),a1
		dbf	d1,.r
		movem.l	(a7)+,a0-a1
		add.l	#$2800,a0
		add.l	#$2828,a1
		dbf	d3,.p
		rts

; $25ad6 / $25b0e: 'movea.l ($1492),a0' of the background save/restore
; (186 rows x 17 words from back buffer +$3e8+6). Planes 5-8 into/from S58.
; Within the hill only plane 8 changes from frame to frame: the recruits are
; drawn on the figure layer, the road pieces are cut-outs of the hill itself
; (same planes 5-8 values), and the hill's plane 8 is always 0. So the save
; needs nothing for planes 5-8, and the restore just clears plane 8 of the
; region with one blit (was: CPU copy of 4 planes, too slow).
_hillsave	move.l	(_expmem,pc),a0
		move.l	($1492,a0),a0
		rts

_hillrest	movem.l	d0/a1,-(a7)
		lea	(_hillmode,pc),a0
		tst.b	(a0)
		beq.b	.end
		move.l	(_expmem,pc),a0
		move.l	($1492,a0),a0
		bsr	_bobmap
		beq.b	.end
		lea	(3*$2828+$3e8+6,a0),a0	;plane 8, row 25, byte 6
		lea	$dff000,a1
		move.w	#$8400,($96,a1)		;BLTPRI
		bsr	_bwait
		move.w	#$0100,($40,a1)		;D only, all 0
		clr.w	($42,a1)
		move.w	#$28-34,($66,a1)
		move.l	a0,($54,a1)
		move.w	#186<<6|17,($58,a1)
		move.w	#$0400,($96,a1)
.end		movem.l	(a7)+,d0/a1
		move.l	(_expmem,pc),a0
		move.l	($1492,a0),a0
		rts

;$25b9a in $25b46 (pastes parts into the sheet at HILLW, e.g. the road
; pieces the game blits over the recruits; source planes $2800, dest $2828
; apart): 'move.w $7800(a4),$7878(a5)' + the same word of planes 5-8 in the
; planes 5-8 mirror W58 (same offsets and strides as planes 1-4)
_pastew		move.w	($7800,a4),($7878,a5)
		movem.l	d0/a0-a1,-(a7)
		lea	(_hillmode,pc),a0
		tst.b	(a0)
		beq.b	.end
		move.l	a4,a0
		sub.l	#HILLW,a0
		cmp.l	#4*$2800,a0
		bhs.b	.end
		move.l	a5,a1
		sub.l	#HILLW,a1
		cmp.l	#4*$2800,a1
		bhs.b	.end
		add.l	#W58,a0
		add.l	#W58,a1
		move.w	(a0),(a1)
		move.w	($2800,a0),($2828,a1)
		move.w	($5000,a0),($5050,a1)
		move.w	($7800,a0),($7878,a1)
.end		movem.l	(a7)+,d0/a0-a1
		rts

;============================================================================
; helicopter cut scene with the PC layers (<terrain>play.agc, fodder_pc2aga.py
; --play): AGA dual playfield 4+4 planes
;
; The game shows the scene in dual playfield 3+3 (BPLCON0 $6600): PF1 planes
; 1/3/5 at $71000 (+$5000 each), PF2 planes 2/4/6 at $62000; the copper list
; re-points PF1/PF2 per band and loads 8 colours per band (PF1 0-7, PF2 8-15);
; the helicopter is made of hardware sprites (COL16-31). The strips come from
; <terrain>play.lbm (320x300, 3 planes $2ee0 apart, decoded into the exe,
; swapped to chip $57f60) and are copied by $28a70 into the playfields.
; Here: a 4th plane per playfield (PF1 plane 7 in EXT1, PF2 plane 8 in EXT2,
; same offsets), PF2 colours at 16-31 (BPLCON3 PF2OF 16), 16 colours per band
; (8 more from the .agc), sprites at 240-255. Every frame a copy of the game
; list with these additions is built (two buffers), the prologue jumps to it.

; .agc loaded? ILBM hook: <terrain>play.lbm -> <terrain>play.agc
; (the game loads the list only if the terrain changed ($278ba): _cutok must
; survive the other ILBM loads of a mission, the sheet is used again then)
_playload	movem.l	d0-d2/a0-a3,-(a7)
		lea	(_agbname,pc),a1
		lea	(9,a4),a0
		move.b	(a0)+,(a1)+		;terrain: 3 letters
		move.b	(a0)+,(a1)+
		move.b	(a0)+,(a1)+
		lea	(_playlbm,pc),a2	;rest must be "play.lbm"
.cmp		move.b	(a0)+,d0
		move.b	(a2)+,d1
		beq.b	.ok0
		or.b	#$20,d0
		cmp.b	d1,d0
		beq.b	.cmp
		bra	.end
.ok0		tst.b	d0
		bne	.end
		lea	(_cutok,pc),a0		;a new sheet
		sf	(a0)
		lea	(_playagc,pc),a2	;"play.agc"
.cp		move.b	(a2)+,(a1)+
		bne.b	.cp
		lea	(_agbname,pc),a0
		move.l	_resload,a2
		jsr	(resload_GetFileSize,a2)
		lea	(_cutheliok,pc),a0
		sf	(a0)
		cmp.l	#4*12000+162,d0		;with the PC helicopter colours
		beq.b	.heli
		cmp.l	#4*12000+130,d0
		bne	.end
		moveq	#0,d2
		bra.b	.ld
.heli		st	(a0)
		moveq	#32,d2
.ld		move.l	#3*12000,d0		;planes 1-3 over the decoded sheet
		moveq	#0,d1
		lea	(_agbname,pc),a0
		move.l	(a4),a1
		jsr	(resload_LoadFileOffset,a2)
		move.l	#12000,d0		;plane 4
		move.l	#3*12000,d1
		lea	(_agbname,pc),a0
		lea	SHEET4,a1
		jsr	(resload_LoadFileOffset,a2)
		move.l	#130,d0			;4 bands x 16 colours + mode
		add.l	d2,d0			;  + 16 helicopter colours
		move.l	#4*12000,d1
		lea	(_agbname,pc),a0
		lea	(_cutpal,pc),a1
		jsr	(resload_LoadFileOffset,a2)
		lea	(_cutok,pc),a0
		st	(a0)
.end		movem.l	(a7)+,d0-d2/a0-a3
		rts

; <terrain>copt.lbm (sheet at (a4), planes COPTPL apart): the words PHASE,
; MISSION, COMPLETE, GAME OVER, TRY AGAIN from the PC (<terrain>copt.agw,
; fodder_pc2aga.py --words): 16 text colours $0RGB + rows 150-254 of the
; 4 planes. Loaded before the game builds the masks ($6f4a).
_wordload	movem.l	d0-d3/a0-a3,-(a7)
		lea	(_agbname,pc),a1
		lea	(9,a4),a0
		move.b	(a0)+,(a1)+		;terrain: 3 letters
		move.b	(a0)+,(a1)+
		move.b	(a0)+,(a1)+
		lea	(_coptlbm,pc),a2	;rest must be "copt.lbm"
.cmp		move.b	(a0)+,d0
		move.b	(a2)+,d1
		beq.b	.ok0
		or.b	#$20,d0
		cmp.b	d1,d0
		beq.b	.cmp
		bra.b	.end
.ok0		tst.b	d0
		bne.b	.end
		lea	(_textok,pc),a0		;new mission: no words seen yet
		sf	(a0)
		lea	(_textseen,pc),a0
		sf	(a0)
		lea	(_coptagw,pc),a2	;"copt.agw"
.cp		move.b	(a2)+,(a1)+
		bne.b	.cp
		lea	(_agbname,pc),a0
		move.l	_resload,a2
		jsr	(resload_GetFileSize,a2)
		cmp.l	#32+4*WORDROWS*40,d0
		bne.b	.end
		moveq	#32,d0			;text colours
		moveq	#0,d1
		lea	(_agbname,pc),a0
		lea	(_textsrc,pc),a1
		jsr	(resload_LoadFileOffset,a2)
		moveq	#32,d1
		move.l	(a4),a3
		add.l	#WORDROW0*40,a3
		moveq	#3,d3
.pl		move.l	#WORDROWS*40,d0
		lea	(_agbname,pc),a0
		move.l	a3,a1
		move.l	d1,-(a7)
		jsr	(resload_LoadFileOffset,a2)
		move.l	(a7)+,d1
		add.l	#WORDROWS*40,d1
		add.l	#COPTPL,a3
		dbf	d3,.pl
		lea	(_textok,pc),a0
		st	(a0)
.end		movem.l	(a7)+,d0-d3/a0-a3
		rts

; Z clear if d0 (source plane 1 - COPTW) is the start of one of the words
_isword		movem.l	d1/a0,-(a7)
		lea	(_wordofs,pc),a0
		moveq	#5,d1
.w		cmp.w	(a0)+,d0
		beq.b	.y
		dbf	d1,.w
		moveq	#0,d1			;Z set
		bra.b	.r
.y		moveq	#1,d1			;Z clear
.r		movem.l	(a7)+,d1/a0
		rts
	;frame starts (table $dcda): COMPLETE, PHASE, MISSION, GAME OVER, TRY, AGAIN
_wordofs	dc.w	199*40+0,176*40+14,179*40+0,150*40+16,238*40+10,238*40+18

; after a raw load (a6 = dest): the band palettes sky/mid/fgnd/fgn2.pl8
; (exe $102/$112/$122/$132) get the PC colours 0-7 of their band
_pl8hook	movem.l	d0/a0-a1,-(a7)
		lea	(_cutok,pc),a0
		tst.b	(a0)
		beq.b	.end
		move.l	a6,d0
		sub.l	(_expmem,pc),d0
		sub.l	#$102,d0
		bcs.b	.end
		cmp.l	#$40,d0
		beq.b	.heli
		bhs.b	.end
		and.w	#$f,d0
		bne.b	.end
		move.l	a6,d0
		sub.l	(_expmem,pc),d0
		sub.l	#$102,d0
		add.l	d0,d0			;band * 32 bytes
		lea	(_cutpal,pc),a0
		add.l	d0,a0
		move.l	a6,a1
		moveq	#7,d0
.c		move.w	(a0)+,(a1)+
		dbf	d0,.c
.end		movem.l	(a7)+,d0/a0-a1
		rts
	;<terrain>heli.pal (exe $142): the PC helicopter colours of the terrain
.heli		lea	(_cutheliok,pc),a0
		tst.b	(a0)
		beq.b	.end
		lea	(_cutheli,pc),a0
		move.l	a6,a1
		moveq	#15,d0
.h		move.w	(a0)+,(a1)+
		dbf	d0,.h
		bra.b	.end

; $28a3c 'lea $62000,a0' (the scene clears its playfields): clear EXT1/2 too
_cutclr		movem.l	d0/a0,-(a7)
		lea	EXT1,a0
		move.w	#2*$5000/4-1,d0
.c		clr.l	(a0)+
		dbf	d0,.c
		movem.l	(a7)+,d0/a0
		lea	$62000,a0
		rts

; $28a70 (whole routine): copy a strip of the sheet ($57f60, planes $2ee0
; apart) into a playfield, every row twice (640 wide), a0 = table entry
; (+0 dest, +4 sheet row, +6 rows, +8 dest row); + plane 4
_cutstrip	movem.l	d0-d2/a0-a5,-(a7)
		move.l	(a0),a2
		moveq	#0,d0
		move.w	(8,a0),d0
		mulu	#80,d0
		add.l	d0,a2			;dest row
		lea	$57f60,a1
		moveq	#0,d0
		move.w	(4,a0),d0
		mulu	#40,d0
		add.l	d0,a1			;sheet row
		lea	SHEET4,a4		;plane 4 of the sheet row
		add.l	d0,a4
		sub.l	a5,a5			;plane 4 destination (0: none)
		lea	(_cutok,pc),a3
		tst.b	(a3)
		beq.b	.go
		move.l	a2,d0
		sub.l	#$71000,d0
		bcs.b	.pf2
		cmp.l	#$5000,d0
		bhs.b	.pf2
		lea	EXT1,a5
		add.l	d0,a5
		bra.b	.go
.pf2		move.l	a2,d0
		sub.l	#$62000,d0
		bcs.b	.go
		cmp.l	#$5000,d0
		bhs.b	.go
		lea	EXT2,a5
		add.l	d0,a5
.go		move.w	(6,a0),d1
		subq.w	#1,d1
.r		moveq	#9,d0
.w		move.l	(a1),($28,a2)
		move.l	($2ee0,a1),($5000,a2)
		move.l	($2ee0,a1),($5028,a2)
		lea	(a2),a3
		add.l	#$a000,a3
		move.l	($5dc0,a1),(a3)
		move.l	($5dc0,a1),($28,a3)
		move.l	(a1)+,(a2)+
		cmp.w	#0,a5
		beq.b	.n4
		move.l	(a4),($28,a5)
		move.l	(a4)+,(a5)+
.n4		dbf	d0,.w
		lea	($28,a2),a2
		cmp.w	#0,a5
		beq.b	.n5
		lea	($28,a5),a5
.n5		dbf	d1,.r
		movem.l	(a7)+,d0-d2/a0-a5
		rts

; $277e2 'jsr $1c78a' in the scene's frame loop, after the game has updated
; its copper list (colours $27b5a, scroll $27c66, pointers $27cec): build our
; list, let the prologue jump to it; then the original call
_cutframe	movem.l	d0-d7/a0-a4,-(a7)
		lea	(_cutok,pc),a0
		tst.b	(a0)
		beq	.orig
		lea	(_cutbuf,pc),a0		;the buffer not shown now
		not.b	(a0)
		lea	CUTA,a1
		tst.b	(a0)
		beq.b	.b
		lea	CUTB,a1
.b		move.l	a1,a3			;a3 = start of the new list
	;fade level for the extra colours, like $27c04
		move.l	(_expmem,pc),a0
		move.w	($26e4,a0),d5
		bpl.b	.f0
		moveq	#0,d5
.f0		cmp.w	#15,d5
		ble.b	.f1
		moveq	#15,d5
.f1		eor.w	#15,d5			;d5 = subtract, 15 = black
		lea	GAMECOP,a0
.l		move.w	(a0)+,d0
		move.w	(a0)+,d1
		cmp.w	#$ffff,d0
		bne.b	.nend
		cmp.w	#$fffe,d1
		beq	.done
.nend		btst	#0,d0			;WAIT/SKIP
		bne	.copy
		cmp.w	#$0100,d0
		bne.b	.n100
		move.l	#$01000611,(a1)+	;8 planes, dual playfield, COLOR, ECSENA
		move.l	#$01061000,(a1)+	;BPLCON3: PF2 colours from 16
		move.l	#$010c00ff,(a1)+	;BPLCON4: sprites 240-255
		bra	.l
.n100		cmp.w	#$00e0,d0
		bne.b	.ne0
		move.w	d1,d6
		bra	.copy
.ne0		cmp.w	#$00e4,d0
		bne.b	.ne4
		move.w	d1,d7
		bra	.copy
.ne4		cmp.w	#$00e2,d0
		bne.b	.ne2
		move.w	d0,(a1)+
		move.w	d1,(a1)+
		swap	d6
		move.w	d1,d6
		move.l	d6,d2
		swap	d6
		sub.l	#$71000,d2
		bcs.b	.b1
		cmp.l	#$5000,d2
		bhs.b	.b1
		add.l	#EXT1,d2
		bra.b	.p7
.b1		move.l	#AGABLANK,d2
.p7		move.w	#$00f8,(a1)+
		swap	d2
		move.w	d2,(a1)+
		move.w	#$00fa,(a1)+
		swap	d2
		move.w	d2,(a1)+
		bra	.l
.ne2		cmp.w	#$00e6,d0
		bne.b	.ne6
		move.w	d0,(a1)+
		move.w	d1,(a1)+
		swap	d7
		move.w	d1,d7
		move.l	d7,d2
		swap	d7
		sub.l	#$62000,d2
		bcs.b	.b2
		cmp.l	#$5000,d2
		bhs.b	.b2
		add.l	#EXT2,d2
		bra.b	.p8
.b2		move.l	#AGABLANK,d2
.p8		move.w	#$00fc,(a1)+
		swap	d2
		move.w	d2,(a1)+
		move.w	#$00fe,(a1)+
		swap	d2
		move.w	d2,(a1)+
		bra	.l
.ne6		cmp.w	#$0180,d0
		blo	.copy
		cmp.w	#$01be,d0
		bhi	.copy
		cmp.w	#$0190,d0
		bhs.b	.pf2c
	;PF1 colours 0-7 as the game writes them, + 8-15 after the 8th
		move.w	d0,(a1)+
		move.w	d1,(a1)+
		cmp.w	#$018e,d0
		bne	.l
		move.w	#$0190,d3
		bsr	.extra
		bra	.l
.pf2c		cmp.w	#$01a0,d0
		bhs.b	.spr
	;PF2 colours (game: 8-15) -> 16-23, + 24-31 after the 8th
		add.w	#$10,d0
		move.w	d0,(a1)+
		move.w	d1,(a1)+
		cmp.w	#$01ae,d0
		bne	.l
		move.w	#$01b0,d3
		bsr	.extra
		bra	.l
	;sprite colours COL16-31 -> bank 7 (240-255)
.spr		cmp.w	#$01a0,d0
		bne.b	.s1
		move.l	#$0106f000,(a1)+	;bank 7, PF2OF 16
.s1		move.w	d0,(a1)+
		move.w	d1,(a1)+
		cmp.w	#$01be,d0
		bne	.l
		move.l	#$01061000,(a1)+
		bra	.l
.copy		move.w	d0,(a1)+
		move.w	d1,(a1)+
		bra	.l
.done		move.l	#$fffffffe,(a1)
		move.w	a3,COP_JMPLO		;CUTA/CUTB in one 64K bank
		move.w	#CUTA>>16,COP_JMPHI
		lea	(_cutmode,pc),a0
		st	(a0)
.orig		movem.l	(a7)+,d0-d7/a0-a4
		move.l	(_expmem,pc),-(a7)
		add.l	#$1c78a,(a7)
		rts				;-> $1c78a, returns to $277e8

; the 8 extra colours of a band block: d3 = first register; the block's
; first move is at a0-32 in the game list -> band (or none: leave them)
.extra		move.l	a0,d2
		sub.l	#32,d2
		lea	(_cutbands,pc),a2
.x		move.w	(a2)+,d4
		beq.b	.xn
		move.w	(a2)+,d0
		cmp.w	d2,d4
		bne.b	.x
		move.w	d0,-(a7)		;band
		lea	(_cutpal,pc),a2
		lsl.w	#5,d0			;band * 32 bytes
		lea	(16,a2,d0.w),a2		;colours 8-15
		moveq	#7,d4
.xc		move.w	(a2)+,d0
		cmp.w	#15,d5
		bne.b	.xf
		moveq	#0,d0
		bra.b	.xw
.xf		move.w	d0,d1			;like $27c04: every component - d5
		and.w	#$f,d1
		sub.w	d5,d1
		bpl.b	.xb
		moveq	#0,d1
.xb		move.w	d0,d2
		lsr.w	#4,d2
		and.w	#$f,d2
		sub.w	d5,d2
		bpl.b	.xg
		moveq	#0,d2
.xg		lsr.w	#8,d0
		and.w	#$f,d0
		sub.w	d5,d0
		bpl.b	.xr
		moveq	#0,d0
.xr		lsl.w	#8,d0
		lsl.w	#4,d2
		or.w	d2,d0
		or.w	d1,d0
.xw		move.w	d3,(a1)+
		move.w	d0,(a1)+
		addq.w	#2,d3
		dbf	d4,.xc
		move.w	(a7)+,d0
	;priorities: from line 136 (wood band) the game itself puts PF1 (wood)
	;in front of PF2 (BPLCON2 $24, before the WAIT $c401). For the PC
	;foreground (front-most layer, the PC wood has no gaps) PF2 goes in
	;front from the foreground band (line $c4) on: $64 = $24 + PF2PRI
		cmp.w	#3,d0			;foreground band (PF2 block after $c401)
		bne.b	.xn
		move.l	#$01040064,(a1)+
.xn		rts

; game list address of a band's first colour move -> band in _cutpal
; (0 sky, 1 mid, 2 fgnd, 3 fgn2); the text bands ($3134, $3338) get none
_cutbands	dc.w	$3154,1, $3270,0, $32b0,2, $32f4,3, 0
_cutpal		ds.w	4*16			;sky, mid, fgnd, fgn2 (.agc)
_cutmodew	dc.w	0			;(.agc) mode word, currently unused
_cutheli	ds.w	16			;(.agc) PC helicopter colours (replace <terrain>heli.pal)
_cutheliok	dc.b	0
		even
_playlbm	dc.b	"play.lbm",0
_playagc	dc.b	"play.agc",0
_coptlbm	dc.b	"copt.lbm",0
_coptagw	dc.b	"copt.agw",0
_cutok		dc.b	0			;<terrain>play.agc loaded
_cutmode	dc.b	0			;own list shown
_cutbuf		dc.b	0
		even

_hilllbm	dc.b	"hills.lbm",0
_hillagh	dc.b	"hills.agh",0
_hillok		dc.b	0			;hills.agh loaded
_hillmode	dc.b	0			;Boot Hill shown with the 3DO hill
		even

; d0 = offset back buffer -> its planes 5-8 area, minus 3 planes
; (added to a destination pointer after the 4th plane); d0 = 0: none
_tileoff58	movem.l	a0/a3,-(a7)
		move.l	(_expmem,pc),a3
		move.l	($1492,a3),a0
		move.l	a0,d0
		bsr	_p58of
		beq.b	.no
		sub.l	a0,d0
		neg.l	d0
		sub.l	#3*$2828,d0
		bra.b	.end
.no		moveq	#0,d0
.end		movem.l	(a7)+,a0/a3
		rts

_bw		btst	#6,$dff002
.w		btst	#6,$dff002
		bne.b	.w
		rts

; replaces $2b39e: blit the tile list ($1e22: src,dst pairs, 0-terminated),
; tile = 8 planes x 32 bytes, B continues through the planes
_tileblit	movem.l	d2-d3/a3,-(a7)
		bsr	_tileoff58
		move.l	d0,d3
		lea	$dff000,a6
		move.w	#$8400,$96(a6)
		bsr	_bw
		move.w	#$5cc,$40(a6)
		move.w	#$26,$66(a6)
		moveq	#0,d0
		move.w	d0,$62(a6)
		move.w	d0,$42(a6)
		move.w	#$401,d0
		move.l	(_expmem,pc),a2
		add.l	#$1e22,a2
.list		tst.l	(a2)
		beq.b	.end
		move.l	(a2)+,a0
		move.l	(a2)+,a1
		bsr	_bw
		move.l	a0,$4c(a6)
		moveq	#3,d2
.p14		bsr	_bw
		move.l	a1,$54(a6)
		move.w	d0,$58(a6)
		lea	($2828,a1),a1
		dbf	d2,.p14
		tst.l	d3
		beq.b	.list
		add.l	d3,a1			;-> planes 5-8
		lea	(-$2828,a1),a1
		moveq	#3,d2
.p58		bsr	_bw
		move.l	a1,$54(a6)
		move.w	d0,$58(a6)
		lea	($2828,a1),a1
		dbf	d2,.p58
		bra.b	.list
.end		move.w	#$400,$96(a6)
		movem.l	(a7)+,d2-d3/a3
		rts

; replaces $2b76a: a0 = tile, a1 = dest, d1 = lines; 8 planes
; out like the original: a0 = tile+$60, a1 = dest+3*$2828, d0/d1 = blit values
_partile	movem.l	d2-d3/a2,-(a7)
		bsr	_tileoff58
		move.l	d0,d3
		lea	$dff000,a6
		moveq	#$26,d0
		asl.w	#6,d1
		or.w	#1,d1
		move.l	a0,a2
		bsr	_bw
		move.w	#$5cc,$40(a6)
		move.w	d0,$66(a6)
		clr.w	$62(a6)
		clr.w	$42(a6)
		moveq	#3,d2
.p14		bsr	_bw
		move.l	a2,$4c(a6)
		move.l	a1,$54(a6)
		move.w	d1,$58(a6)
		lea	($20,a2),a2
		lea	($2828,a1),a1
		dbf	d2,.p14
		lea	(-$2828,a1),a1		;original end value
		tst.l	d3
		beq.b	.end
		move.l	a1,-(a7)
		add.l	d3,a1			;dest+3*$2828 + (off58-3*$2828) = planes 5-8
		moveq	#3,d2
.p58		bsr	_bw
		move.l	a2,$4c(a6)
		move.l	a1,$54(a6)
		move.w	d1,$58(a6)
		lea	($20,a2),a2
		lea	($2828,a1),a1
		dbf	d2,.p58
		move.l	(a7)+,a1
.end		lea	($60,a0),a0
		movem.l	(a7)+,d2-d3/a2
		rts

_agbname	ds.b	32
_palok		dc.b	0
		even
_fadelast	dc.w	-1
_gamefade	dc.w	0			;fade level of the last $cde8 call (0-15)
_fadesub	dc.w	0

; rebuild AGAPAL from PCPAL for fade level d0 (0-15)
_buildfade	movem.l	d0-d1/a0-a1,-(a7)
		lea	(_fadelast,pc),a0
		move.w	d0,(a0)
		moveq	#15,d1
		sub.w	d0,d1
		mulu	#17,d1
		lea	(_fadesub,pc),a0
		move.w	d1,(a0)
		bsr	_palsrc			;PCPAL or (Boot Hill) HILLPAL
		bsr	_buildpal
		movem.l	(a7)+,d0-d1/a0-a1
		rts

; not in-game: prologue back to the game's own colours; BPLCON3/4 at once
; (CPU colour writes of the game must not land in bank 7)
_notingame	move.l	a0,-(a7)
		lea	(_photo,pc),a0
		sf	(a0)			;developer photos off
		move.l	(a7)+,a0
		move.w	#$0011,COP_BPLCON4
		move.w	#GAMECOP>>16,COP_JMPHI
		move.w	#GAMECOP&$ffff,COP_JMPLO
		move.w	#$0c00,$dff106
		move.w	#$0011,$dff10c
		rts

; remove the jump into our split list (placeholders back)
_unjump		move.l	#$ff817fff,GCOP_FREE.w
		move.l	#$ff817fff,GCOP_FREE+4.w
		move.l	#$ff817fff,GCOP_FREE+8.w
		rts

; leaving the game screen: no split list, COP1LC back to the prologue
; (from the title list)
_disarm		bsr.b	_unjump
		move.l	a0,-(a7)
		lea	(_titleact,pc),a0
		sf	(a0)
		lea	(_hillmode,pc),a0	;another screen: Boot Hill is over
		sf	(a0)
		move.l	(a7)+,a0
		move.l	#AGACOP,$dff080
		rts

; build AGAPAL from a1 = RGB bytes: PCPALCOLS banks (hi + lo nibbles),
; then BPLCON3 bank 7 for the game's COL00-31 writes, jump to the game list
_buildpal	movem.l	d2-d7/a2-a3,-(a7)
		move.w	(_fadesub,pc),a3	;fade: subtract from every component
		lea	AGAPAL,a0
		moveq	#0,d7
.bank		move.w	d7,d6
		ror.w	#3,d6
		or.w	#$0c00,d6
		moveq	#0,d5
.half		move.w	#$0106,(a0)+
		move.w	d6,d0
		or.w	d5,d0
		move.w	d0,(a0)+
		move.l	a1,a2
		move.w	#$0180,d1
		moveq	#31,d2
.col		moveq	#0,d3
		moveq	#0,d4
		move.b	(a2)+,d3
		move.b	(a2)+,d4
		moveq	#0,d0
		move.b	(a2)+,d0
		sub.w	a3,d3
		bpl.b	.r
		moveq	#0,d3
.r		sub.w	a3,d4
		bpl.b	.g
		moveq	#0,d4
.g		sub.w	a3,d0
		bpl.b	.b
		moveq	#0,d0
.b		tst.w	d5
		bne.b	.lo
		and.w	#$f0,d3
		lsl.w	#4,d3
		and.w	#$f0,d4
		lsr.w	#4,d0
		bra.b	.mix
.lo		and.w	#$0f,d3
		lsl.w	#8,d3
		and.w	#$0f,d4
		lsl.w	#4,d4
		and.w	#$0f,d0
.mix		or.w	d3,d0
		or.w	d4,d0
		move.w	d1,(a0)+
		move.w	d0,(a0)+
		addq.w	#2,d1
		dbf	d2,.col
		tst.w	d5
		bne.b	.next
		move.w	#$0200,d5
		bra.b	.half
.next		lea	(32*3,a1),a1
		addq.w	#1,d7
		cmp.w	#PCPALCOLS,d7
		blo.b	.bank
	;banks 4-7 (128-255): figure colours = game COL00-15 (source $10, 4 bit
	;like $ce34 uses it) with the same fade, 8 copies; 12-bit values, so
	;one LOCT=0 pass (it sets the low nibbles too)
		move.l	(_expmem,pc),a2
		lea	($10,a2),a2
		lea	(_bobcols,pc),a1	;then _textcols
		moveq	#31,d2
.bc		cmp.w	#15,d2			;second 16: text colours (PC words)
		bne.b	.bc1
		sub.w	#32,a2			;  or the figure colours again
		move.b	(_textok,pc),d5
		beq.b	.bc1
		lea	(_textsrc,pc),a2
.bc1		move.w	(a2)+,d3
		moveq	#0,d0
		moveq	#8,d4			;r, g, b: shift 8, 4, 0
.comp		move.w	d3,d1
		lsr.w	d4,d1
		and.w	#$f,d1
		mulu	#17,d1
		sub.w	a3,d1
		bpl.b	.cp
		moveq	#0,d1
.cp		lsr.w	#4,d1
		lsl.w	d4,d1
		or.w	d1,d0
		subq.w	#4,d4
		bpl.b	.comp
		move.w	d0,(a1)+
		dbf	d2,.bc
		moveq	#4,d7
.fill		move.w	d7,d6
		ror.w	#3,d6
		or.w	#$0c00,d6
		move.w	#$0106,(a0)+
		move.w	d6,(a0)+
		move.w	#$0180,d1
		lea	(_bobcols,pc),a1
		moveq	#31,d2
.fc		move.w	d1,(a0)+
		move.w	(a1)+,(a0)+
		cmp.w	#16,d2			;after 16: the same 16 again
		bne.b	.fc2
		cmp.w	#7,d7			;  (bank 7: 240-255 = _textcols)
		beq.b	.fc2
		lea	(_bobcols,pc),a1
.fc2		addq.w	#2,d1
		dbf	d2,.fc
		addq.w	#1,d7
		cmp.w	#8,d7
		blo.b	.fill
		move.l	#$01066c00,(a0)+	;BPLCON3: bank 3 -> game colours = 96-127
		move.l	#$00840000+(GAMECOP>>16),(a0)+
		move.l	#$00860000+(GAMECOP&$ffff),(a0)+
		move.l	#$008a0000,(a0)+
		movem.l	(a7)+,d2-d7/a2-a3
		rts

; title ($1cd46 'jsr load picture'): switch to our copper list (active from
; the next frame, so loading/fading the Amiga picture stays invisible), then
; continue into the original load routine; _bpl4 at $1cd90 switches back
_titleon	move.l	a0,-(a7)
		lea	(_titleok,pc),a0
		tst.b	(a0)
		beq.b	.orig
		lea	(_titleact,pc),a0	;fade from here on via _fadehook
		st	(a0)
		move.l	d0,-(a7)
		move.w	(_gamefade,pc),d0	;start at the game's current level
		bsr	_buildtpal		;  (black after the previous fade-out)
		move.l	(a7)+,d0
		move.l	#AGATCOP,$dff080
.orig		move.l	(a7)+,a0
		move.l	(_expmem,pc),-(a7)
		add.l	#$6b24,(a7)
		rts				;-> jsr lbC006B24 (returns to $1cd4c)

; build the title copper list at AGATCOP
_buildtcop	lea	AGATCOP,a0
		lea	(_tcophead,pc),a1
		moveq	#(_tcophead_end-_tcophead)/2-1,d0
.h		move.w	(a1)+,(a0)+
		dbf	d0,.h
		move.l	#AGATITLE,d0		;BPL1-8PT
		move.w	#$00e0,d1
		moveq	#7,d2
.p		bsr	.ptr
		add.l	#$2828,d0
		dbf	d2,.p
		move.l	#AGABLANK,d0		;SPR0-7PT -> empty (no sprites)
		move.w	#$0120,d1
		moveq	#7,d2
.s		bsr	.ptr
		dbf	d2,.s
		lea	(_tpalpos,pc),a1	;palette + end: _buildtpal (fade)
		move.l	a0,(a1)
		moveq	#15,d0
		bra	_buildtpal
; copper move pair for pointer d0 at register d1 (hi), d1+2 (lo); d1 += 4
.ptr		move.w	d1,(a0)+
		swap	d0
		move.w	d0,(a0)+
		swap	d0
		addq.w	#2,d1
		move.w	d1,(a0)+
		move.w	d0,(a0)+
		addq.w	#2,d1
		rts

; title palette for fade level d0 (0-15) into AGATCOP at _tpalpos: 8 banks,
; every component minus (15-level)*17 like _buildfade; then BPLCON3, END.
; Called from _fadehook while the title list is shown (_titleact).
_buildtpal	movem.l	d0-d7/a0-a3,-(a7)
		moveq	#15,d1
		sub.w	d0,d1
		mulu	#17,d1
		move.w	d1,a3
		move.l	(_tpalpos,pc),a0
		lea	AGATITLE+8*$2828,a1	;palette: 8 banks x 32, hi + lo nibbles
		moveq	#0,d7
.bank		move.w	d7,d6
		ror.w	#3,d6
		or.w	#$0c00,d6
		moveq	#0,d5			;0 = high nibbles, $200 = LOCT low nibbles
.half		move.w	#$0106,(a0)+
		move.w	d6,d0
		or.w	d5,d0
		move.w	d0,(a0)+
		move.l	a1,a2
		move.w	#$0180,d1
		moveq	#31,d2
.col		moveq	#0,d3
		moveq	#0,d4
		move.b	(a2)+,d3		;r
		move.b	(a2)+,d4		;g
		moveq	#0,d0
		move.b	(a2)+,d0		;b
		sub.w	a3,d3			;fade
		bpl.b	.r
		moveq	#0,d3
.r		sub.w	a3,d4
		bpl.b	.g
		moveq	#0,d4
.g		sub.w	a3,d0
		bpl.b	.bl
		moveq	#0,d0
.bl
		tst.w	d5
		bne.b	.lo
		and.w	#$f0,d3
		lsl.w	#4,d3
		and.w	#$f0,d4
		lsr.w	#4,d0
		bra.b	.mix
.lo		and.w	#$0f,d3
		lsl.w	#8,d3
		and.w	#$0f,d4
		lsl.w	#4,d4
		and.w	#$0f,d0
.mix		or.w	d3,d0
		or.w	d4,d0
		move.w	d1,(a0)+
		move.w	d0,(a0)+
		addq.w	#2,d1
		dbf	d2,.col
		tst.w	d5
		bne.b	.nextbank
		move.w	#$0200,d5
		bra.b	.half
.nextbank	lea	32*3(a1),a1
		addq.w	#1,d7
		cmp.w	#8,d7
		blo.b	.bank
		move.l	#$01060c00,(a0)+	;BPLCON3 default
		move.l	#$fffffffe,(a0)+
		movem.l	(a7)+,d0-d7/a0-a3
		rts

_tpalpos	dc.l	0
_titleact	dc.b	0			;title list shown (COP1LC = AGATCOP)
		even

_tcophead	dc.w	$009c,$8004		;INTREQ SOFTINT like the game list ($31f4):
					;drives music and the main loop - must be there!
		dc.w	$01fc,$0000		;FMODE
		dc.w	$010c,$0011		;BPLCON4
		dc.w	$008e,$2c81,$0090,$2cc1	;DIWSTRT/STOP 320x256 PAL
		dc.w	$0092,$0038,$0094,$00d0	;DDFSTRT/STOP
		dc.w	$0100,$0211		;BPLCON0 8 planes + COLOR + ECSENA (BPLCON3 banks)
		dc.w	$0102,$0000,$0104,$0024	;BPLCON1/2
		dc.w	$0108,$0000,$010a,$0000	;BPL1MOD/BPL2MOD
_tcophead_end

_titlename	dc.b	"CFTITLE.AGA",0
_titleok	dc.b	0
		even

; write 4 plane pointers, d0 = plane address, a0 = copper block
; (reg,hi,reg,lo per plane), planes $2828 apart; destroys d0
_wr4		move.w	d0,6(a0)
		swap	d0
		move.w	d0,2(a0)
		swap	d0
		add.l	#$2828,d0
		move.w	d0,14(a0)
		swap	d0
		move.w	d0,10(a0)
		swap	d0
		add.l	#$2828,d0
		move.w	d0,22(a0)
		swap	d0
		move.w	d0,18(a0)
		swap	d0
		add.l	#$2828,d0
		move.w	d0,30(a0)
		swap	d0
		move.w	d0,26(a0)
		rts

; another screen rebuilds the copper list from $3220: remove the tail jump,
; planes 5-8 back to the empty plane; then the replaced instruction
_leave		bsr	_disarm
		bsr	_notingame
		movem.l	d0-d1/a0,-(a7)
		move.l	#AGABLANK,d0
		lea	AGAP58,a0
		bsr.b	_wr4b
		movem.l	(a7)+,d0-d1/a0
		lea	GCOP_P14.w,a1		;original: lea $3220.l,a1
		rts

; like _wr4 but all 4 planes get the same address
_wr4b		moveq	#3,d1
.l		move.w	d0,6(a0)
		swap	d0
		move.w	d0,2(a0)
		swap	d0
		addq.l	#8,a0
		dbf	d1,.l
		rts

	IFD AGATEST
; grid into one plane ($2828 bytes, 40 bytes/line): every 16th line solid,
; other lines one pixel every 16 px
_agagrid	moveq	#0,d1			;line
.line		moveq	#19,d0
		move.w	d1,d2
		and.w	#15,d2
		beq.b	.solid
.dots		move.w	#$8000,(a0)+
		dbf	d0,.dots
		bra.b	.next
.solid		move.w	#$ffff,(a0)+
		dbf	d0,.solid
.next		addq.w	#1,d1
		cmp.w	#257,d1
		blo.b	.line
		rts
	ENDC

;============================================================================
; AGA copper prologue, copied to AGACOP (chip) in _start.
; Runs at the top of every frame, then jumps into the game's own list.
; 5/6-plane screens (menus, parallax) set their own BPL5/6PT later in the
; game list, so they are unaffected.

_agacop		dc.w	$01fc,$0000		;FMODE: 16 bit fetch (game pointers are only word aligned)
		dc.w	$0106,$0c00		;BPLCON3 default
		dc.w	$010c,$0011		;BPLCON4 default (sprites use colours 16-31)
		dc.w	$00f0,AGABLANK>>16,$00f2,AGABLANK&$ffff	;BPL5PT
		dc.w	$00f4,AGABLANK>>16,$00f6,AGABLANK&$ffff	;BPL6PT
		dc.w	$00f8,AGABLANK>>16,$00fa,AGABLANK&$ffff	;BPL7PT
		dc.w	$00fc,AGABLANK>>16,$00fe,AGABLANK&$ffff	;BPL8PT
		dc.w	$0084,GAMECOP>>16,$0086,GAMECOP&$ffff	;COP2LC = game list
		dc.w	$008a,$0000		;COPJMP2
_agacop_end

; AGA split list, copied to AGASPL. In-game the game list jumps here from
; $3240 (right after its BPL1-4PT at $3220) and never returns: this list
; replaces the standard fragment at $3250 (waits + BPL1-4PT after the split).
_agaspl		dc.w	$00f0,AGABLANK>>16,$00f2,AGABLANK&$ffff	;+0  BPL5PT (top)
		dc.w	$00f4,AGABLANK>>16,$00f6,AGABLANK&$ffff	;    BPL6PT
		dc.w	$00f8,AGABLANK>>16,$00fa,AGABLANK&$ffff	;    BPL7PT
		dc.w	$00fc,AGABLANK>>16,$00fe,AGABLANK&$ffff	;    BPL8PT
		dc.w	$0001,$ff00		;+32 copy of $3250 (PAL wait or NOP)
		dc.w	$0001,$ff00		;+36 copy of $3254 (split wait)
		dc.w	$00e0,0,$00e2,0		;+40 copy of $3258.. BPL1-4PT after split
		dc.w	$00e4,0,$00e6,0
		dc.w	$00e8,0,$00ea,0
		dc.w	$00ec,0,$00ee,0
		dc.w	$00f2,AGABLANK&$ffff	;+72 BPL5-8PTL after split
		dc.w	$00f6,AGABLANK&$ffff
		dc.w	$00fa,AGABLANK&$ffff
		dc.w	$00fe,AGABLANK&$ffff
		dc.w	$ffff,$fffe		;+88
_agaspl_end


	END
