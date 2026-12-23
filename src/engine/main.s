; =====================================================================================
; CosmoBlue C64 engine (prototype)
;
; Runs from an EasyFlash cartridge (src/engine/boot.s, tools/make_crt.py): the boot
; code copies the engine to $0800. A room block on the cartridge is: descriptor and
; resident part (objects, masks, walk grid, markers, patches, events, scripts), then
; the packed pictures, then the texts. On a room change only the resident part is
; copied to ROOMBUF; the pictures are unpacked through a scratch buffer, and a text is
; copied from the cartridge when it is shown. What every room needs but only now and then
; (item tiles and texts, standard phrases, a few sprite pictures) is in one more block, the
; global store (segment GLOBAL), linked at GLOBSTORE. flash_read is the only routine that
; switches the cartridge on.
;
; Memory:  $0800 engine code + global data
;          $4000 ROOMBUF: resident part of the current room (up to ROOMEND, $5800)
;          $5800 walk map (46 rows x 41)        VIC bank 3:
;          $6000 BFS queue (256-entry ring)     $C000 bitmap colour screen
;          $6200 record of the character        $C400 text screen (bar rows 22-24)
;          $6280 object table (current room)    $C800 charset (copy of ROM set 2)
;          $6560 icon bar colours, $6600 inv.   $CC00 sprites (slots 48..63)
;          $6680 text buffer, $6880 text source $E000 bitmap
;          $6A00 colour buffer
;          $6E00 global game state (STATE, 1 KB): flags, variables, object states
;          $7200 music service (#72, src/music/service.s, MUS_* in mgapi.inc)
;          $7A00 sound effect player and the effects played last (#71, src/sfx/), copied there at
;          boot and after every mini-game (a mini-game without MG_SFX may use it)
;          $8000 PLRSPR: player sprite frames (5 KB, #7), loaded with the next room
;          after a mini-game; $9400 masks and tables, $9700 engine code for the main loop
;          only (HICODE, loaded with the player frames), $A000-$BBFF frames of the room's
;          moving character (#13, npc.inc); $BC00 SNAP: the state on
;          entering the room, for Retry after a death (#11). While flash_read runs,
;          $8000-$BFFF is the cartridge, so nothing the IRQ uses may live there.
;          $4000-$61FF is the scratch buffer for the packed pictures on a room change.
; $01 = $35 (KERNAL + BASIC off), own IRQ at $FFFE.
; =====================================================================================

; ---- hardware / layout -------------------------------------------------------------
SCRBM    = $C000
SCRTX    = $C400
CHARS    = $C800
SPRBASE  = $CC00
BITMAP   = $E000
COLRAM   = $D800
DBGJOY   = $02f0            ; test hook: OR-ed into the joystick bits

EF_BANK  = $de00            ; EasyFlash bank register
EF_CTRL  = $de02            ; EasyFlash control: $04 cartridge off, $07 16K mode

; Walk map: one byte per cell, $ff blocked, 0 free, 1-8 direction of the next step and
; 9 target after a BFS. 46 rows (grid rows 0-43 + a blocked row above and below) of 41
; bytes (40 cells + a blocked column, which is also the left neighbour of the next row),
; after one blocked byte. 2 KB reserved.
WALKMAP  = $5800
MAPW     = 41
QLO      = $6000            ; BFS queue: ring of 256 cell addresses (lo, hi)
QHI      = $6100
NREC     = $6200            ; record of the room's moving character (#13, npc.inc)
OBJTAB   = $6280            ; 23 fields x 32 objects
ICONCOL  = $6560            ; 3 x 40 colour RAM bytes of the icon bar
INV      = $6600
TEXTBUF  = $6680            ; 512: text being shown, names filled in
TXTSRC   = $6880            ; 256: text copied from the cartridge; one without names in it
                            ;      ({item}, {obj}) may run on into NAMEBUF (384 in all)
NAMEBUF  = $6980            ; 128: object name or item tile copied from the cartridge
COLBUF   = $6A00            ; 1000
SCRATCH  = $4000            ; packed pictures during a room change (up to $6200)
SCRATCH_END = $6200
GLOBSTORE = $C000           ; flash_read: addresses from here on are in the global store
; $9400-$BBFF: only the main loop may use it (see flash_read). Filled on every room change
MASKROWS = $9400            ; player's mask (126 bytes), then the character's (NMASK)
NMASK    = MASKROWS+126
EXPHI    = $9500            ; mask byte -> its 4 left / 4 right pixels as pixel pairs, inverted
EXPLO    = $9600
HICODE_AT = $9700           ; engine code that only the main loop runs (segment HICODE), its own
                            ; block, copied there together with PLRSPR
NPCFR    = $A000            ; frames of the room's character, 256 bytes each, up to $BBFF
PLRSPR   = $8000            ; player sprite frames, 256 bytes each (page aligned). Only the
                            ; main loop reads them, never the IRQ (see flash_read)
SNAP     = $BC00            ; 1 KB: game state on entering the room (state_save, #11). Only the
SNAP_INV = SNAP + $3E0      ; main loop uses it; inventory, number of items, room, marker
NSLOTS   = 12               ; item slots in the bar (tiles 1-12, tile 0 is the hand)
HLSPR    = 58               ; sprite slots 58/59: frame around the selected bar tile
DBLCLICK = 25               ; double click window in frames (0.5 s PAL)

O_NAMEL  = OBJTAB + 0*32
O_NAMEH  = OBJTAB + 1*32
O_INSPL  = OBJTAB + 2*32
O_INSPH  = OBJTAB + 3*32
O_VMODE  = OBJTAB + 4*32
O_VFLAG  = OBJTAB + 5*32
O_SORTY  = OBJTAB + 6*32
O_MX     = OBJTAB + 7*32
O_MY     = OBJTAB + 8*32
O_MW     = OBJTAB + 9*32
O_MH     = OBJTAB + 10*32
O_TGX    = OBJTAB + 11*32
O_TGY    = OBJTAB + 12*32
O_MASKL  = OBJTAB + 13*32
O_MASKH  = OBJTAB + 14*32
O_DOOR   = OBJTAB + 15*32
O_DMARK  = OBJTAB + 16*32
O_RB     = OBJTAB + 17*32
O_HITL   = OBJTAB + 18*32
O_HITH   = OBJTAB + 19*32
O_VFLAGH = OBJTAB + 20*32   ; O_VFLAG/O_VFLAGH: visibility condition (see test_cond)
O_GIDL   = OBJTAB + 21*32   ; global object ID
O_GIDH   = OBJTAB + 22*32
OBJREC   = 23

; object state (OSTATE, one byte per global object ID), like SCUMM's object owner
OWNER    = $03              ; owner bits: 0 in its room, 1 the player, 2 gone
OWN_ROOM = 0
OWN_PLAYER = 1
OWN_GONE = 2
ST_INSPECTED = $80          ; reserved ("inspected once"), unused since #77
; condition word (test_cond): a flag number (0-255), COND_OBJ | object ID ("has left its
; room": the player has it or it is gone), or COND_HAS | object ID ("the player has it")
COND_OBJ = $8000
COND_HAS = $c000

EV_ENTER    = 1
EV_ARRIVE   = 2
EV_INSPECT  = 3
EV_INTERACT = 4
EV_USE      = 5
EV_TOUCH    = 6              ; the character has touched the player (#13)

TEXTCOL   = 1
TEXTROWS  = 2               ; text window rows of a message (#76); the status line has 1,
                            ; or 2 for a long one (#95);
                            ; longer texts come in pages, the next one after a click
STATUSCOL = 15
STATMAX   = 80               ; characters of the status line: one row, two if it must be (#95)

; ---- zero page -----------------------------------------------------------------------
t0 = $02
t1 = $03
t2 = $04
t3 = $05
t4 = $06
t5 = $07
t6 = $08
t7 = $09
ptr0 = $0a
ptr1 = $0c
ptr2 = $0e
ptr3 = $10
sp   = $12
lz_src = $14
lz_dst = $16
lz_cpy = $18
cp   = $1a
bp   = $1c
qh   = $1e
qt   = $20
u0 = $22
u1 = $23
u2 = $24
u3 = $25
fp0  = $28
fp1  = $2a
mrow = $2c
fctr = $2e
joy  = $2f
joyprev = $30
fire_edge = $31
hold = $32
jspd = $33
cx_lo = $34
cx_hi = $35
cy   = $36
px   = $37
pxf  = $38
py   = $39
pyf  = $3a
wx   = $3b
wy   = $3c
pgx  = $3d
pgy  = $3e
yspd = $3f
walking = $40
pdir = $41
pphase = $42
pacnt = $43
hover = $44
active = $45
walk_obj = $46
topwin = $47                ; text rows of the window at the top (0, 1 or 2)
status_cur = $48
ev   = $49
ev_a = $4a
ev_b = $4b
say_item = $4c
say_obj = $4d
pend_room = $4e
pend_marker = $4f
cur_room = $50
nobj = $51
in_text = $52
backset = $53
rnd  = $54
v_d011bm = $55
v_d011tx = $56
spr_dirty = $57
irqstate = $58
arrived = $59
ninv = $5a
spr_en = $5b
hx   = $5c
hy   = $5d
best = $5e
besty = $5f
sx_lo = $60                 ; 6
sx_msb = $66
sy   = $67                  ; 6
sptr = $6d                  ; 6
RD   = $a1                  ; room descriptor copy (24 bytes, $a1-$b8)
RD_BM    = RD+0
RD_SCR   = RD+2
RD_COL   = RD+4
RD_NOBJ  = RD+6
RD_OBJS  = RD+7
RD_GRID  = RD+9
RD_NMARK = RD+11
RD_MARK  = RD+12
RD_EVT   = RD+14
RD_PATCH = RD+16
RD_NAME  = RD+18
RD_RESLEN = RD+20           ; size of the resident part (copied to ROOMBUF)
RD_PICLEN = RD+22           ; size of the packed pictures (bm, scr, col)
RDLEN    = 24
stop = $88
ys0  = $89
ye1  = $8a
mc_lo = $8b
mc_hi = $8c
mk   = $8d
msh  = $8e
mb0  = $8f
mb1  = $90
mb2  = $91
mri  = $92
orb  = $93
oi   = $94
anym = $95
t9   = $96
jv   = $97
wincol = $99
wend = $9a
cptr = $9b                  ; -> OSTATE entry (ostate_ptr)
c_lo = $9d                  ; condition changed (patches_update)
c_hi = $9e
vmt  = $9f
itm  = $a0
fl_src = $b9                ; flash_read: address in the room block
fl_dst = $bb
fl_len = $bd                ; byte count, or $ffxx: up to and including a 0 byte
fl_bank = $bf
rb_bank = $c0               ; where the current room block starts on the cartridge
rb_page = $c1
walk_ev = $c2               ; event when the player reaches walk_obj: EV_INSPECT, EV_INTERACT, EV_USE
dbl_timer = $c3             ; frames left in which a 2nd click on dbl_obj is a double click
dbl_obj = $c4
mode = $c5                  ; what a click on an object does (#86): 0 look, 1 hand (use), 2 item
lastf = $c6                 ; fctr at the last frame() (#75)
nfr  = $c7                  ; frames to catch up in this frame()
mkey_x = $c8                ; MASKROWS was built for this px, py (mkey_ok = 0: rebuild)
mkey_y = $c9
mkey_ok = $ca
sel_item = $cb              ; mode 2: the selected item
walk_item = $cc             ; walk_ev = EV_USE: the item to use with walk_obj
hl_en = $cd                 ; sprites 6/7 (frame around the selected tile): enable and x msb
hl_msb = $ce
statlen = $cf               ; length of the text in STATBUF
sobj = $d0                  ; object of the status line: walk_obj while a walk is pending, else hover
click_pend = $d1            ; a click on a tile or an object closed a text: run it next (#86)
txt_skip = $d2              ; ... and the rest of the texts of that event are skipped
lastpg = $d3                ; the page shown is the last one (no more pages, no SAY next)
more_say = $d4              ; op_say: another SAY follows in the script
pend_dlg = $d6              ; dialog to show next (#11, #87): 0 none, DLG_DEATH, DLG_QUIT
dlg_txt = $d7               ; its text (word)
retry_room = $d9            ; DLG_DEATH: Retry goes to this room and marker; marker $ff: back
retry_mark = $da            ;    to the state on entering the current room
stopkey = $db               ; RUN/STOP was pressed in this frame() (bit 7)
stopprev = $dc              ; ... is held down
DLG_DEATH = 1
DLG_QUIT = 2
KEEP_POS = $ff              ; load_room: marker number for "same room, player stays"
;   moving character (#13, npc.inc): in the zero page what outlives a dialog in the room
npc_on = $dd                ; 1: there is one, $80: the room has code of its own instead
npc_x  = $de                ; feet: multicolor x, y, with fractions
npc_xf = $df
npc_y  = $e0
npc_yf = $e1
npc_wx = $e2                ; middle of the cell it walks to
npc_wy = $e3
npc_gx = $e4                ; that cell
npc_gy = $e5
npc_tx = $e6                ; wandering: target cell
npc_ty = $e7
npc_vy = $e8                ; y step (1/256 lines)
npc_mov = $e9               ; on the way to npc_wx, npc_wy
npc_md = $ea                ; mode it is in (follows the variable N_MODE)
npc_det = $eb               ; hunting: cells left to follow the arrows, next number of them
npc_dl = $ec
npc_fr = $ed                ; animation frame, screen frames left
npc_ft = $ee
npc_dirty = $ef
npc_hit = $f0               ; 1: has touched the player, 2: and on_touch has run
npc_wait = $f1
npc_px = $f2                ; GOTO: where the player stood
npc_py = $f3
fq0 = $f4
fq1 = $f6
oc_x = $f8                  ; occlude_at: whom to mask (x, sort y), lines, place in MASKROWS
oc_y = $f9
oc_h = $fa
oc_o = mc_lo
oc_b = mc_hi
MORECHR = $1f               ; screen code of the "more follows" triangle (never in a text)
pend_mg = $d5               ; mini-game to start next (#28), $ff none; pend_marker: where after it

.include "mgapi.inc"
.include "sfx_ids.inc"          ; SFX_<NAME>: effect numbers (tools/sfxc.py, src/sfx/effects.sfx)

; Sound effects (#71): src/sfx/player.s, its own block on the cartridge, copied to
; SFX_BASE (mgapi.inc) at boot and after every mini-game (which may have used that RAM).
; The effects are another block (sfx_data.bin); sfx_start fetches one when it is played.
        .assert MG_ZP_DST = ptr0 && MG_ZP_CX = cx_lo && MG_ZP_CY = cy && MG_ZP_JOY = joy, error, "mgapi.inc"
        .assert MG_ZP_FLSRC = fl_src && MG_ZP_FLDST = fl_dst && MG_ZP_FLLEN = fl_len, error, "mgapi.inc"
        .assert DLG_TEXT = TEXTBUF && MG_SNAP = SNAP && MG_INV = ICONCOL, error, "mgapi.inc"
        .assert MG_STATE = __STATE_RUN__, lderror, "mgapi.inc"
        .assert __STATE_SIZE__ <= SNAP_INV - SNAP, lderror, "state does not fit into SNAP"
        .assert MG_BASE = ROOMBUF && MG_ZPSAVE >= COLBUF && MG_ZPSAVE + $100 <= __STATE_RUN__, error, "mgapi.inc"

.import __STATE_RUN__, __STATE_SIZE__

; =====================================================================================
.segment "CODE"
engine_start:
        jmp start               ; $0800: the boot code jumps here (cartridge off)

; Mini-game API (#28): a fixed jump table at $0803, see src/minigames/mgapi.inc
mg_api: jmp mg_readjoy
        jmp mg_cursor_on
        jmp mg_cursor
        jmp mg_waitframe
        jmp mg_print
        jmp mg_getflag
        jmp mg_setflag
        jmp mg_getvar
        jmp mg_setvar
        jmp flash_read
        jmp mg_sfx
        .assert mg_api = MG_READJOY && * = MG_SFX + 3, lderror, "mini-game jump table moved"

start:
        sei
        cld
        ldx #$ff
        txs
        lda #$35
        sta $01
        ; clear zero page vars, tables
        ldx #2
        lda #0
@zp:    sta $00,x
        inx
        bne @zp
        ; global game state (STATE)
        lda #<__STATE_RUN__
        sta ptr0
        lda #>__STATE_RUN__
        sta ptr0+1
@bss:   lda ptr0
        cmp #<(__STATE_RUN__+__STATE_SIZE__)
        lda ptr0+1
        sbc #>(__STATE_RUN__+__STATE_SIZE__)
        bcs @bssd
        lda #0
        tay
        sta (ptr0),y
        inc ptr0
        bne @bss
        inc ptr0+1
        bne @bss
@bssd:  ldx #NUM_VARS-1         ; start values of the variables
@vi:    lda var_init,x
        sta VARS,x
        dex
        bpl @vi
        ldx start_flags         ; dev build (SKIP_TUTORIAL=1): the tutorial is passed
        beq @sfd
@sf:    ldy start_flags,x
        lda #1
        sta FLAGS,y
        dex
        bne @sf
@sfd:
        lda #0
        ldx #0
        ldx #0
@cl:    sta ICONCOL - <ICONCOL,x  ; icon colours, inventory
        sta ICONCOL - <ICONCOL + $100,x
        inx
        bne @cl
        ; variables
        lda #160
        sta cx_lo
        lda #100
        sta cy
        lda #$ff
        sta pend_room
        sta pend_mg
        sta hover
        sta active
        sta status_cur
        sta walk_obj
        lda #1
        sta rnd
        lda #$2b
        sta v_d011bm
        lda #$0b
        sta v_d011tx

        jsr sfx_load
        jsr hw_init

        ; items the game starts with (only the full-inventory test build has any)
        ldx #0
@stit:  lda start_items,x
        bmi @stdn
        sta INV,x
        inx
        bne @stit
@stdn:  stx ninv
        ; start flow as in the original (docs/ENGINE.md): load screen and intro (#20,
        ; which starts the music, #72), main menu (#17, returns on "Start New Game")
        lda warm
        bne @warm
        lda quickstart          ; test build (make flight): right into the first room
        bne @game
        lda #MG_INTRO
        jsr run_minigame
        jmp @menu
@warm:  jsr read_joy            ; back from a game: a fire button still held is no click
        jsr MUS_START
@menu:  lda #MG_MENU
        jsr run_minigame
        lda mg_result
        beq @game
        lda #MG_CHAPTERCODE     ; "Enter Code" (#10)
        jsr run_minigame
        lda mg_result
        beq @menu               ; back
        jsr MUS_STOP
        jsr load_snap           ; a right code: its state is in SNAP
        jmp mainloop
@game:  jsr MUS_STOP            ; the music ends when the game starts
        lda #START_ROOM
        ldx #START_MARKER
        jsr load_room

        jmp mainloop

; =====================================================================================
; IRQ: line 251 -> sprites, text mode for the window at the top (if any)
;      end of the window -> bitmap mode for the room
; =====================================================================================
        ; The timing loops below must stay inside a page: start at a multiple of 64
        ; (the segment starts at $0800)
        .res (64 - (* - engine_start) .mod 64) .mod 64
irq:
        pha
        txa
        pha
        tya
        pha
irq_body:
        lda $d019
        sta $d019
        lda irqstate
        beq @wend
        cmp #2
        bcc @bottom
        bne @bar
        jsr npc_seam            ; #13
        jmp @done
@bar:   jsr npc_bar
        jmp @done
@wend:
        ; End of the text window (#83). The first line below it (wend+1) is a
        ; badline: from cycle 12 the VIC stops the CPU at its next read. So the
        ; three writes must all land in the horizontal border between line wend
        ; and wend+1: after cycle ~57 of wend, before cycle 12 of wend+1. The poll
        ; loop sees the new line at cycle 0..6, a fixed delay puts the first write
        ; at cycle 57..63 and the last one at cycle 2..8 of the badline. Measured
        ; in VICE: clean from a first write at 54 to a last write at 11. Sprite
        ; DMA at the line end only halts the CPU in between (see docs/ENGINE.md).
        lda wend                ; last line of the window (not a badline)
        cmp $d012
        bcc @late               ; IRQ held up (should not happen): switch at once
@w:     cmp $d012
        bne @w
        ldx #8                  ; 41 cycles
@dl:    dex
        bne @dl
        bit $ea                 ; 3
        .assert >@w = >*, lderror, "IRQ timing loops must not cross a page"
@late:  lda v_d011bm
        ldx #$08
        ldy #$18
        sta $d011
        stx $d018
        sty $d016
        jsr npc_after           ; next: line 251, or the character's seam
        jmp @done
@bottom:
        jsr MUS_TICK            ; the music (#72), if it plays
        jsr SFX_TICK            ; the sound effect (#71), if one plays
        lda npc_on
        beq @plain
        bmi @plain
        jsr npc_irq             ; a room with a moving character (#13)
        jmp @count
@plain: ldx #0
        ldy #0
@sl:    lda sx_lo,x
        sta $d000,y
        lda sy,x
        sta $d001,y
        lda sptr,x
        sta SCRBM+$3f8,x
        sta SCRTX+$3f8,x
        iny
        iny
        inx
        cpx #6
        bne @sl
        lda sx_msb
        ora hl_msb
        sta $d010
        lda spr_en
        ora hl_en
        sta $d015
        lda npc_on
        beq @count
        jsr room_irq            ; the room's own code (#47)
@count: inc fctr
        lda topwin
        beq @bm
        asl
        asl
        asl
        tax
        clc
        adc #48                 ; IRQ two lines before the end of the window
        sta $d012
        txa
        clc
        adc #50                 ; last line of the window
        sta wend
        lda #0
        sta irqstate
        lda v_d011tx
        sta $d011
        lda #$12
        sta $d018
        lda #$08
        sta $d016
        jmp @done
@bm:    lda v_d011bm
        sta $d011
        lda #$08
        sta $d018
        lda #$18
        sta $d016
        jsr npc_after
@done:
        pla
        tay
        pla
        tax
        pla
nmi:    rti

mainloop:                       ; one event per pass, so a kept click comes next
        jsr frame
        jsr update_ui
        lda npc_hit             ; the character has touched the player (#13)
        cmp #1
        bne :+
        jsr npc_touch
        jsr check_pending
        jmp mainloop
:
        lda fire_edge
        ora click_pend
        beq @nofire
        lda #0
        sta click_pend
        sta txt_skip
        jsr click
        jmp mainloop
@nofire:
        lda arrived
        beq @noarr
        lda dbl_timer           ; a 2nd click may still turn inspect into interact
        bne @noarr
        lda #0
        sta arrived
        jsr on_arrived
        jmp mainloop
@noarr:
        lda stopkey             ; RUN/STOP (#87): only here, where no script, text or room
        beq @pend               ; change is running or about to run
        lda pend_room
        and pend_mg
        cmp #$ff
        bne @pend
        lda pend_dlg
        bne @pend
        jsr ask_quit
@pend:  jsr check_pending
        jmp mainloop

; "Quit to main menu?" at the next check_pending
ask_quit:
        lda #<msg_quit
        sta dlg_txt
        lda #>msg_quit
        sta dlg_txt+1
        lda #DLG_QUIT
        sta pend_dlg
        rts

; =====================================================================================
; per-frame work
; =====================================================================================
waitframe:
        lda fctr
@w:     cmp fctr
        beq @w
        rts

; One main-loop pass. Walking, the cursor and the double-click timer advance once per
; frame that has passed since the last call (at most MAXCATCH), so the player keeps his
; speed when a pass takes longer than a frame, e.g. while furniture hides part of him
; (#75). Only the sprites are then redrawn less often.
MAXCATCH = 4
frame:
.ifdef FRAMETIME
        jsr frametime
.endif
@w:     lda fctr
        cmp lastf
        beq @w
        tax
        sec
        sbc lastf
        stx lastf
        cmp #MAXCATCH+1
        bcc :+
        lda #MAXCATCH
:       sta nfr
        jsr read_joy
        jsr read_stop
@f:     lda dbl_timer
        beq :+
        dec dbl_timer
:       jsr move_cursor
        jsr walk_update
        lda npc_on
        beq @n
        bmi @rc
        jsr npc_update
        jmp @n
@rc:    jsr room_frame          ; the room's own code (#47)
@n:     dec nfr
        bne @f
        ldx npc_on              ; two to draw: one per pass, in turns, so that no pass
        dex                     ; takes longer than a frame
        bne @pl
        lda npc_dirty
        beq @pl
        lda spr_dirty
        beq @npc
        lda npc_turn
        eor #1
        sta npc_turn
        bne @pl
@npc:   jsr npc_compose
        jmp cursor_sprite
@pl:    jsr compose_player
        jmp cursor_sprite

.ifdef FRAMETIME                ; CA65FLAGS="-D FRAMETIME" (docs/ENGINE.md): at $9f00 passes
FT = $9f00                      ; that were done in time and too late (16 bits each), at
frametime:                      ; $9f10 how many ended n*4 lines after line 251 (up to 255)
        lda fctr
        cmp lastf
        beq @ok
        inc FT+2
        bne :+
        inc FT+3
:       rts
@ok:    inc FT
        bne :+
        inc FT+1
:       lda $d012
        ldx $d011
        bmi @hi
        cmp #251
        bcs @hi
        lsr
        lsr
        adc #15
        bne @c
@hi:    sbc #250                ; lines 251-311 ($fb-$ff, $00-$37)
        lsr
        lsr
@c:     tax
        inc FT+16,x
        bne :+
        dec FT+16,x
:       rts
.endif

read_joy:
        lda #$ff                ; no keyboard column selected -> both ports read clean
        sta $dc00
        lda $dc00               ; port 2
        and $dc01               ; port 1
        eor #$ff
        ora DBGJOY
        and #$1f
        sta joy
        and #$10
        beq @nf
        lda joyprev
        and #$10
        bne @nf
        lda #1
        bne @sf
@nf:    lda #0
@sf:    sta fire_edge
        lda joy
        sta joyprev
        rts

; RUN/STOP (column 7, row 7) -> stopkey: $80 if it went down since the last call. The
; joysticks do not reach row 7. frame() calls it also while a text is shown, so a key
; pressed there is used up and does nothing later.
read_stop:
        lda #$7f
        sta $dc00
        lda $dc01
        ldx #$ff                ; no column again (read_joy)
        stx $dc00
        and #$80
        eor #$80
        tax
        eor stopprev
        stx stopprev
        and stopprev
        sta stopkey
        rts

; cursor: one frame of movement with acceleration
move_cursor:
        lda joy
        and #$0f
        bne @held
        sta hold
        beq @spd
@held:  lda hold
        cmp #$ff
        beq @spd
        inc hold
@spd:   ldx #1
        lda hold
        cmp #5
        bcc @s1
        inx
        cmp #30
        bcc @s1
        inx
@s1:    stx jspd
        ; up
        lda joy
        and #1
        beq @nu
        lda cy
        sec
        sbc jspd
        bcs @u1
        lda #0
@u1:    sta cy
@nu:    lda joy
        and #2
        beq @nd
        lda cy
        clc
        adc jspd
        cmp #200
        bcc @d1
        lda #199
@d1:    sta cy
@nd:    lda joy
        and #4
        beq @nl
        lda cx_lo
        sec
        sbc jspd
        sta cx_lo
        lda cx_hi
        sbc #0
        sta cx_hi
        bpl @nl
        lda #0
        sta cx_lo
        sta cx_hi
@nl:    lda joy
        and #8
        beq @nr
        lda cx_lo
        clc
        adc jspd
        sta cx_lo
        lda cx_hi
        adc #0
        sta cx_hi
        beq @nr
        lda cx_lo
        cmp #$40
        bcc @nr
        lda #$3f
        sta cx_lo
@nr:    rts

cursor_sprite:
        lda cx_lo
        clc
        adc #17
        sta sx_lo
        sta sx_lo+1
        lda cx_hi
        adc #0
        beq :+
        lda #%000011
:       sta u0
        lda sx_msb
        and #%111100
        ora u0
        sta sx_msb
        lda cy
        clc
        adc #44
        sta sy
        sta sy+1
        rts

; =====================================================================================
; UI: hover, bar mode, clicks
; =====================================================================================
update_ui:
        jsr highlight
        lda cy
        cmp #176
        bcs @bar
        lda cx_hi
        lsr
        lda cx_lo
        ror
        sta hx
        lda cy
        sta hy
        jsr object_at
        sta hover
        cmp #$ff
        beq @white
        lda #7
        bne @col
@white: lda #1
@col:   ldy mode
        beq :+
        lda #10                 ; hand or item selected: light red cursor
:       sta $d027
        lda walk_obj            ; while walking to an object the status line shows
        cmp #$ff                ; the pending action, not the object under the cursor
        bne :+
        lda hover
:       sta sobj
        cmp status_cur
        beq @r
        sta status_cur
        jmp room_status
@r:     rts
@bar:   lda #$ff
        sta hover
        lda #1
        ldy mode
        beq :+
        lda #10
:       sta $d027
        jsr bar_slot
        txa
        ora #$80
        cmp status_cur
        beq @r
        sta status_cur
        cpx #0
        bne :+
        lda #<msg_use           ; the hand tile
        ldy #>msg_use
        jmp @show
:       dex
        cpx ninv
        bcs @none
        lda INV,x
        ldy mode                ; the selected item: a click looks at it
        cpy #2
        bne @name
        cmp sel_item
        bne @name
        lda #0
        sta statlen
        lda #<msg_look_at
        ldy #>msg_look_at
        jsr stat_addp
        jsr sel_name
        jmp stat_last
@name:  tax
        lda item_nl,x
        ldy item_nh,x
@show:  sta ptr0
        sty ptr0+1
        jmp show_status
@none:  lda #0
        ldx #STATUSCOL
        jmp set_topwin

; Status line in the room (#86): what a click does with the object under the cursor.
; Look at <obj> / Use <obj> / Use <item> with <obj>; with no object only the mode.
room_status:
        lda #0
        sta statlen
        lda mode
        bne @m
        lda sobj
        cmp #$ff
        bne @look
        lda #0                  ; nothing selected, no object: no status line
        ldx #STATUSCOL
        jmp set_topwin
@look:  lda #<msg_look_at
        ldy #>msg_look_at
        jsr stat_addp
        jmp @obj
@m:     lda #<msg_use
        ldy #>msg_use
        jsr stat_addp
        lda mode
        cmp #2
        bne @obj
        jsr sel_name
        jsr stat_add
        lda #<msg_with
        ldy #>msg_with
        jsr stat_addp
@obj:   ldx sobj
        cpx #$ff
        beq stat_show
        lda O_NAMEL,x
        sta ptr0
        lda O_NAMEH,x
        sta ptr0+1
        jmp stat_last

; ptr0 = text -> the text alone in the status line
show_status:
        lda #0
        sta statlen
stat_last:                      ; ptr0 = the last part of the line in STATBUF
        jsr stat_add
; STATBUF -> the window: one row, or two when the line is longer than 40 characters (#95),
; broken at the last space that fits (the build checks that the rest fits too). The rows, their
; colours and the text all change in the border between two pictures (set_topwin).
stat_show:
        lda #1
        ldx statlen
        cpx #41
        bcc @brk
        ldx #41
@sp:    dex
        lda STATBUF,x
        cmp #32
        bne @sp
        lda #2
@brk:   stx statbrk             ; length of the first row
        ldx #STATUSCOL
        jsr set_topwin
        bcs :+                  ; the window has just changed: it is empty, still in the border
        jsr waitframe
        ldx #TEXTROWS*40-1
        lda #32
@cl:    sta SCRTX,x
        dex
        bpl @cl
:       lda #40                 ; each row centred
        sec
        sbc statbrk
        lsr
        tay
        ldx #0
@l1:    cpx statbrk
        beq @e1
        lda STATBUF,x
        sta SCRTX,y
        iny
        inx
        bne @l1
@e1:    inx                     ; over the space
        cpx statlen
        bcs @r
        txa                     ; column = (40 - (statlen - x)) / 2
        adc #40                 ; (C = 0)
        sec
        sbc statlen
        lsr
        tay
@l2:    lda STATBUF,x
        sta SCRTX+40,y
        iny
        inx
        cpx statlen
        bne @l2
@r:     rts

; ptr0 = name of the selected item
sel_name:
        lda sel_item
        tax
        lda item_nl,x
        sta ptr0
        lda item_nh,x
        sta ptr0+1
        rts

; A/Y = text -> appended to STATBUF
stat_addp:
        sta ptr0
        sty ptr0+1
; ptr0 = text (may be a room text) -> appended to STATBUF, at most STATMAX characters
stat_add:
        jsr text_in_ram
        ldy #0
        ldx statlen
@l:     cpx #STATMAX
        bcs @e
        lda (ptr0),y
        beq @e
        sta STATBUF,x
        inx
        iny
        bne @l
@e:     stx statlen
        lda #0
        sta STATBUF,x
        rts

; A = mode (0 look, 1 hand, 2 item in sel_item); the status line is rebuilt
set_mode:
        sta mode
        lda #$fe
        sta status_cur
        jmp highlight           ; at once: a text may follow before the next update_ui

; cursor x -> X = bar tile (0 hand, 1-12 items, 13 the free column)
bar_slot:
        lda cx_lo
        sta t0
        lda cx_hi
        sta t1
        ldx #0
@div:   lda t0
        sec
        sbc #24
        tay
        lda t1
        sbc #0
        bcc @r
        sta t1
        sty t0
        inx
        jmp @div
@r:     rts

; Frame around the selected tile: sprites 6 (upper part) and 7 (lower edge), light red.
; The IRQ ORs hl_en and hl_msb into $d015 and $d010.
highlight:
        ldx #0
        lda mode
        beq @set
        ldy #0                  ; hand: tile 0
        cmp #1
        beq @pos
@f:     cpy ninv                ; item: its tile
        bcs @set
        lda INV,y
        cmp sel_item
        beq @fi
        iny
        bne @f
@fi:    iny
@pos:   lda hl_x,y
        sta hl_sx
        lda #0
        cpy #10
        bcc :+
        lda #%11000000
:       sta hl_msb
        ldx #%11000000
        lda npc_on              ; with a character in the room npc_bar sets the sprites
        bne @set
        jsr hl_regs
@set:   stx hl_en
        rts

; Sprites 6/7 to the place in hl_sx (changes A only)
hl_regs:
        lda hl_sx
        sta $d00c
        sta $d00e
        lda #50+176
        sta $d00d
        lda #50+176+3
        sta $d00f
        lda #HLSPR
        sta SCRBM+$3fe
        sta SCRTX+$3fe
        lda #HLSPR+1
        sta SCRBM+$3ff
        sta SCRTX+$3ff
        rts
hl_sx:  .byte 0
npc_turn: .byte 0               ; frame: whose turn it is

; A = rows of the top text window (0 = none), X = text colour. A change waits for the raster IRQ
; at line 251, which reads topwin and sets up the next picture; the colours and the empty
; rows follow at once, long before the window is drawn again, so no picture shows half of a change
; (#95). C = 1: changed, the rows are empty and there is time to fill them; 0: as it was.
set_topwin:
        cmp topwin
        bne @chg
        cpx wincol
        clc
        bne @chg
        rts
@chg:   stx wincol
        sta topwin
        sta t0
        jsr waitframe
        ; colour RAM of the top rows back to the room colours, text rows cleared
        ldx #TEXTROWS*40
@c:     lda COLBUF-1,x
        sta COLRAM-1,x
        lda #32
        sta SCRTX-1,x
        dex
        bne @c
        ; window rows get the text colour
        lda t0
        beq @r
        tay
        lda mul40,y
        tax
        lda wincol
@t:     sta COLRAM-1,x
        dex
        bne @t
@r:     sec
        rts

; Clicks (#86, the order of Maniac Mansion): choose the hand or an item in the bar first,
; then the object. A click on an object walks there; on arrival it is looked at (mode 0),
; interacted with (hand) or the item is used with it. Then the mode is back to 0. A second
; click on the same object within DBLCLICK frames (mode 0) interacts instead.
click:
        lda cy
        cmp #176
        bcs @bar
        lda #$ff
        sta active
        lda hover
        cmp #$ff
        beq @floor
        tax
        ; the same object again within DBLCLICK frames: double click -> interact
        cpx dbl_obj
        bne @new
        lda dbl_timer
        beq @new
        lda #0                  ; as if the hand had been chosen: "Use <obj>"
        sta dbl_timer
        lda #1
        jmp set_mode
@new:   stx dbl_obj
        lda #0
        ldy mode
        bne :+
        lda #DBLCLICK           ; only a plain click can become a double click
:       sta dbl_timer
        lda #$fe                ; the status line shows the new pending action
        sta status_cur
        ldx dbl_obj
        lda O_TGX,x
        sta t0
        lda O_TGY,x
        sta t1
        txa
        jmp walk_to
@floor: lda cx_hi
        lsr
        lda cx_lo
        ror
        lsr
        lsr
        sta t0
        lda cy
        lsr
        lsr
        sta t1
        ldx t0
        ldy t1
        jsr cell_addr
        ldy #0
        lda (cp),y
        cmp #$ff
        beq @r
        lda #0                  ; the floor: walk there, nothing selected any more
        sta dbl_timer
        jsr set_mode
        lda #$ff
        jmp walk_to
@r:     rts
@bar:   jsr bar_slot
        cpx #0
        beq @hnd
        cpx #NSLOTS+1
        bcs @r
        dex
        cpx ninv
        bcs @r
        lda INV,x
        ldy mode
        cpy #2
        bne @sel
        cmp sel_item
        bne @sel
        pha                     ; the selected item again: look at it, nothing selected
        lda #0
        jsr set_mode
        pla
        tax
        lda #EV_USE
        ldy #$fe                ; an item without an object (room.gd:373)
        jmp run_event
@sel:   sta sel_item            ; select it (an item on another item only switches)
        lda #2
        jmp set_mode
@hnd:   ldx #1                  ; hand tile: select it, or deselect it
        lda mode
        cmp #1
        bne :+
        ldx #0
:       txa
        jmp set_mode

; The pending action runs now: the mode decides it (it stays chosen, and shown, while the
; player walks), then nothing is chosen any more.
on_arrived:
        ldy mode
        lda mode_ev,y
        sta walk_ev
        lda sel_item
        sta walk_item
        lda walk_obj
        sta active
        pha
        lda #$ff
        sta walk_obj
        lda #0
        jsr set_mode
        pla
        tax
        lda #EV_ARRIVE
        ldy #$ff
        jmp run_event

check_pending:
        lda pend_dlg
        beq :+
        jmp run_dialog
:       lda pend_mg
        cmp #$ff
        beq @nomg
        ldy #$ff
        sty pend_mg
        jsr run_minigame
        lda cur_room
        ldx pend_marker
        jmp load_room
@nomg:  lda pend_room
        cmp #$ff
        beq @r
        ldx pend_marker
        ldy #$ff
        sty pend_room
        jmp load_room
@r:     rts

; The pending dialog (#11, #87) and what follows from the answer. The dialog uses the
; mini-game frame, so the room is always loaded again.
run_dialog:
        lda pend_dlg
        cmp #DLG_QUIT
        beq @ask
        lda SFX_STATE           ; the sound of the death first (e.g. BUZZ): the frame stops it
        beq @ask
        jsr waitframe
        jmp run_dialog
@ask:   lda dlg_txt
        sta ptr0
        lda dlg_txt+1
        sta ptr0+1
        jsr dialog
        ldx pend_dlg
        ldy #0
        sty pend_dlg
        cpx #DLG_QUIT
        beq @quit
        tax                     ; Retry / Give up
        bne to_menu
        ldx retry_mark
        lda retry_room
        cpx #KEEP_POS
        beq load_snap
@load:  jmp load_room
@quit:  tax                     ; Yes / No
        beq to_menu
        lda cur_room
        ldx #KEEP_POS
        jmp load_room

; As ingame_main.gd load_savegame(): the state in SNAP (on entering the room, or of a
; chapter code), the player at the marker stored there, ENTER runs
load_snap:
        jsr state_restore
        lda SNAP_INV+17
        ldx SNAP_INV+18
        jmp load_room

; To the main menu, without load screen and intro. Everything else as at boot, so
; "Start New Game" starts with a fresh state (and the dev build's start flags).
to_menu:
        lda #1
        sta warm
        jmp start

; ptr0 = dialog text (cbscript.py dialog_text; of this room or global) -> A = 0 first
; answer, 1 second. Afterwards the room must be loaded again (load_room).
dialog: lda ptr0+1
        sta fl_src+1
        lda ptr0
        sta fl_src
        lda #<DLG_TEXT
        sta fl_dst
        lda #>DLG_TEXT
        sta fl_dst+1
        lda #$ff
        sta fl_len+1
        jsr flash_read
        lda #MG_DIALOG
        jsr run_minigame
        lda mg_result
        rts

; Game state on entering a room (#11): STATE, inventory, room, marker -> SNAP. The
; original saves the game there (ingame_main.gd go_to_room) and Retry loads it.
state_save:
        ldx #0
@l:
.repeat 4, i
        lda __STATE_RUN__ + i*256,x
        sta SNAP + i*256,x
.endrepeat
        inx
        bne @l
        ldx #15
@i:     lda INV,x
        sta SNAP_INV,x
        dex
        bpl @i
        lda ninv
        sta SNAP_INV+16
        lda cur_room
        sta SNAP_INV+17
        lda t7
        sta SNAP_INV+18
        rts
state_restore:
        ldx #0
@l:
.repeat 3, i
        lda SNAP + i*256,x
        sta __STATE_RUN__ + i*256,x
.endrepeat
        inx
        bne @l
@l3:    lda SNAP+$300,x         ; the last page holds the inventory at its end
        sta __STATE_RUN__+$300,x
        inx
        cpx #<SNAP_INV
        bne @l3
        ldx #15
@i:     lda SNAP_INV,x
        sta INV,x
        dex
        bpl @i
        lda SNAP_INV+16
        sta ninv
        rts

; X = object -> A = 1 visible / 0 hidden (uses Y)
; Hidden: objects that left the room (owner), O_VMODE 3 (not in the scene), or
; O_VMODE 1/2 with the condition O_VFLAG/O_VFLAGH false/true.
obj_visible:
        lda O_GIDL,x
        ldy O_GIDH,x
        jsr ostate_ptr
        lda (cptr),y
        and #OWNER
        bne @no
        lda O_VMODE,x
        beq @yes
        cmp #3
        beq @no
        sta vmt
        lda O_VFLAG,x
        ldy O_VFLAGH,x
        jsr test_cond
        beq @false
        lda vmt
        cmp #1
        beq @yes
        bne @no
@false: lda vmt
        cmp #2
        beq @yes
@no:    lda #0
        rts
@yes:   lda #1
        rts

; A = condition lo, Y = hi -> A = 0 (Z set) false, else true. Keeps X.
; Below COND_OBJ a flag number; COND_OBJ | ID: "the object has left its room";
; COND_HAS | ID: "the player has it".
test_cond:
        cpy #>COND_OBJ
        bcs @obj
        tay
        lda FLAGS,y
        rts
@obj:   cpy #>COND_HAS
        bcs @has
        jsr ostate_ptr
        lda (cptr),y
        and #OWNER
        rts
@has:   jsr ostate_ptr
        lda (cptr),y
        and #OWNER
        cmp #OWN_PLAYER
        beq @y
        lda #0
        rts
@y:     lda #1
        rts

; A = object ID lo, Y = hi (bits 6-7 ignored) -> cptr = its OSTATE byte, Y = 0. Keeps X.
ostate_ptr:
        clc
        adc #<OSTATE
        sta cptr
        tya
        and #$3f
        adc #>OSTATE
        sta cptr+1
        ldy #0
        rts

; hx (MC x), hy -> A = frontmost object under the point or $ff
object_at:
        lda #$ff
        sta best
        lda #0
        sta besty
        ldx #0
@l:     cpx nobj
        beq @done
        lda O_MASKH,x
        beq @n
        lda hx
        sec
        sbc O_MX,x
        bcc @n
        cmp O_MW,x
        bcs @n
        sta t0
        lda hy
        sec
        sbc O_MY,x
        bcc @n
        cmp O_MH,x
        bcs @n
        sta t1
        jsr obj_visible         ; (after the cheap tests)
        beq @n
        lda O_HITL,x
        sta ptr2
        lda O_HITH,x
        sta ptr2+1
        ldy t1
        beq @m
@row:   lda ptr2
        clc
        adc O_RB,x
        sta ptr2
        bcc :+
        inc ptr2+1
:       dey
        bne @row
@m:     lda t0
        lsr
        lsr
        lsr
        tay
        lda (ptr2),y
        sta t2
        lda t0
        and #7
        tay
        lda t2
        and bitmask,y
        beq @n
        lda O_SORTY,x
        cmp besty
        bcc @n
        sta besty
        stx best
@n:     inx
        jmp @l
@done:  lda best
        rts

; =====================================================================================
; walking
; =====================================================================================
; X = gx, Y = gy (0..45) -> cp = walk map cell address
cell_addr:
        txa
        clc
        adc maprow_lo,y
        sta cp
        lda maprow_hi,y
        adc #0
        sta cp+1
        rts

; BFS from target cell (cp) over the whole walk map -> carry set if target blocked.
; Clears the directions of the last search, then writes into every reachable cell
; the direction of its next step towards the target. qh/qt index the queue ring;
; the build checks that no room needs more than 255 entries (build_game.py).
bfs:
        ldx #0
@c:
.repeat 8, i
        lda WALKMAP + i*256, x
        bmi :+
        lda #0
        sta WALKMAP + i*256, x
:
.endrepeat
        inx
        bne @c
        ldy #0
        lda (cp),y
        beq @ok
        sec
        rts
@ok:    lda #9
        sta (cp),y
        lda cp
        sta QLO
        lda cp+1
        sta QHI
        sty qh
        iny
        sty qt
@loop:  ldx qh
        cpx qt
        bne @pop
        clc
        rts
@pop:   lda QLO,x
        sec
        sbc #MAPW+1
        sta bp
        lda QHI,x
        sbc #0
        sta bp+1
        inc qh
        ldx #7
@nb:    ldy nb_off,x
        lda (bp),y
        bne @skip
        lda nb_code,x
        sta (bp),y
        tya
        clc
        adc bp
        ldy qt
        sta QLO,y
        lda bp+1
        adc #0
        sta QHI,y
        inc qt
@skip:  dex
        bpl @nb
        jmp @loop

; t0 = target gx, t1 = target gy, A = object ($ff = none)
walk_to:
        sta walk_obj
        lda #0
        sta walking
        sta arrived
        ldx t0
        ldy t1
        jsr cell_addr
        lda npc_md              ; a character that uses the way map has to search again (#13)
        cmp #NPC_GOTO
        bne :+
        sta npc_det
:       jsr bfs
        bcs @fail
        lda px
        lsr
        lsr
        sta pgx
        lda py
        lsr
        lsr
        sta pgy
        ldx pgx
        ldy pgy
        jsr cell_addr
        ldy #0
        lda (cp),y
        beq @near
        cmp #$ff
        bne @go
@near:  lda cp
        sec
        sbc #MAPW+1
        sta bp
        lda cp+1
        sbc #0
        sta bp+1
        ldx #7
@s:     ldy nb_off,x
        lda (bp),y
        beq @sn
        cmp #$ff
        beq @sn
        lda pgx
        clc
        adc nb_dx,x
        sta pgx
        lda pgy
        clc
        adc nb_dy,x
        sta pgy
        jmp @go
@sn:    dex
        bpl @s
@fail:  lda walk_obj            ; no way there: never act from a distance (#94), the
        cmp #$ff                ; pending action is dropped
        beq @r
        lda #$ff
        sta walk_obj
        lda #0
        sta dbl_timer
        jmp set_mode
@r:     rts
@go:    jsr set_waypoint
        lda #1
        sta walking
        sta spr_dirty
        rts

set_waypoint:
        lda pgx
        asl
        asl
        ora #2
        sta wx
        lda pgy
        asl
        asl
        ora #2
        sta wy
        lda #96
        sta yspd
        lda wx
        cmp px
        beq @vert
        bcc @west
        lda #3
        sta pdir
        rts
@west:  lda #2
        sta pdir
        rts
@vert:  lda #192
        sta yspd
        lda wy
        cmp py
        beq @r
        bcc @north
        lda #0
        sta pdir
        rts
@north: lda #1
        sta pdir
@r:     rts

walk_update:
        lda walking
        bne @go
        rts
@go:    inc pacnt
        lda pacnt
        cmp #7
        bcc @mv
        lda #0
        sta pacnt
        lda pphase
        clc
        adc #1
        and #3
        sta pphase
        cmp #1                  ; a footstep once per walk cycle (player.gd:83), unless
        bne @mv                 ; another effect is playing
        lda SFX_STATE
        bne @mv
        lda #SFX_STEP
        jsr sfx_start
@mv:    lda #1
        sta spr_dirty
        ; x
        lda px
        cmp wx
        beq @y
        bcc @xr
        lda pxf
        sec
        sbc #96
        sta pxf
        lda px
        sbc #0
        sta px
        cmp wx
        bcs @y
        lda wx
        sta px
        lda #0
        sta pxf
        jmp @y
@xr:    lda pxf
        clc
        adc #96
        sta pxf
        lda px
        adc #0
        sta px
        cmp wx
        bcc @y
        lda wx
        sta px
        lda #0
        sta pxf
@y:     lda py
        cmp wy
        beq @chk
        bcc @dn
        lda pyf
        sec
        sbc yspd
        sta pyf
        lda py
        sbc #0
        sta py
        cmp wy
        bcs @chk
        lda wy
        sta py
        lda #0
        sta pyf
        jmp @chk
@dn:    lda pyf
        clc
        adc yspd
        sta pyf
        lda py
        adc #0
        sta py
        cmp wy
        bcc @chk
        lda wy
        sta py
        lda #0
        sta pyf
@chk:   lda px
        cmp wx
        bne @r
        lda py
        cmp wy
        bne @r
        ldx pgx
        ldy pgy
        jsr cell_addr
        ldy #0
        lda (cp),y
        cmp #9
        beq @arrive
        tax
        lda pgx
        clc
        adc step_dx,x
        sta pgx
        lda pgy
        clc
        adc step_dy,x
        sta pgy
        jmp set_waypoint
@r:     rts
@arrive:
        lda #0
        sta walking
        sta pphase
        lda walk_obj
        cmp #$ff
        beq @r
        lda #1
        sta arrived
        rts

; =====================================================================================
; player sprites (4 per frame) with occlusion
; =====================================================================================
compose_player:
        lda spr_dirty
        bne @go
        rts
@go:    lda #0
        sta spr_dirty
        lda pdir
        asl
        asl
        clc
        adc pdir
        sta u0
        lda walking
        beq @st
        lda u0
        sec                     ; +1
        adc pphase
        sta u0
@st:    lda #0
        sta fp0
        lda u0
        clc
        adc #>PLRSPR
        sta fp0+1
        ldx backset
        lda set_lo,x
        sta fp1
        lda set_hi,x
        sta fp1+1
        jsr occlude
        lda anym
        bne @msk
        ldy #0                  ; nothing in front: plain copy
@cp:    lda (fp0),y
        sta (fp1),y
        iny
        bne @cp
        jmp @done
@msk:   ; copy and mask in one pass (#75). MASKROWS holds the inverted mask: 63 bytes
        ; for the upper sprites (outline at +0, body at +128), 63 for the lower ones
        ; (+64, +192). Byte 63 of each sprite is never shown.
        ldy #62
@m0:    lda (fp0),y
        and MASKROWS,y
        sta (fp1),y
        dey
        bpl @m0
        ldy #128+62
@m2:    lda (fp0),y
        and MASKROWS-128,y
        sta (fp1),y
        dey
        bmi @m2
        ldy #64+62
@m1:    lda (fp0),y
        and MASKROWS+63-64,y
        sta (fp1),y
        dey
        cpy #63
        bne @m1
        ldy #192+62
@m3:    lda (fp0),y
        and MASKROWS+63-192,y
        sta (fp1),y
        dey
        cpy #191
        bne @m3
@done:  ; X = 2*px + 12
        lda px
        asl
        sta u0
        lda #0
        rol
        tay
        lda u0
        clc
        adc #12
        sta u0
        bcc :+
        iny
:       sty u1
        lda py
        clc
        adc #12
        sta u2
        ldx backset
        ldy set_slot,x
        txa
        eor #1
        sta backset
        jsr npc_order           ; X = 0/2, only used with a character
        stx npc_ord
        sty sptr+4
        iny
        sty sptr+5
        iny
        sty sptr+2
        iny
        sty sptr+3
        lda u0
        sta sx_lo+2
        sta sx_lo+3
        sta sx_lo+4
        sta sx_lo+5
        lda u2
        sta sy+2
        sta sy+4
        clc
        adc #21
        sta sy+3
        sta sy+5
        lda sx_msb
        and #%000011
        ldx u1
        beq :+
        ora #%111100
:       sta sx_msb
        rts

; mask the sprite set at fp1 with all objects in front of the player
; MASKROWS: inverted mask (0 = hidden), anym = 1 if any object is in front. It only
; depends on px, py and which objects are visible, so it is kept until one of them
; changes (mkey_ok = 0 after a room change or a script, #75).
occlude:
        lda mkey_ok
        beq @new
        lda px
        cmp mkey_x
        bne @new
        lda py
        cmp mkey_y
        bne @new
        rts
@new:   lda px
        sta mkey_x
        sta oc_x
        lda py
        sta mkey_y
        sta oc_y
        sec
        sbc #39
        sta stop
        lda #42
        sta oc_h
        lda #0
        sta oc_o
        lda #1
        sta mkey_ok
        jmp occlude_at

.segment "HICODE"
; Mask of a sprite pair 24 pixels wide: oc_x = its middle (MC), stop = its first line, oc_h =
; lines, cut by the objects whose sort y is greater than oc_y -> MASKROWS+oc_o, 3 bytes
; per line, inverted (0 = hidden); anym = 1 if anything is hidden.
occlude_at:
        lda oc_h
        asl
        adc oc_h
        tay
        ldx oc_o
        lda #$ff
@clr:   sta MASKROWS,x
        inx
        dey
        bne @clr
        sty anym
        lda bgcol               ; fog (moonsteam.inc): the dots of the background go out of the player too,
        beq @clear              ; in lines 1, 5, 9 ... and 3, 7, 11 ... of the figure. No room with fog has
        inc anym                ; a moving character, so oc_o is 0 and oc_h 42
        ldx #41*3
        lda #%11001100
@fog:   sta MASKROWS,x
        sta MASKROWS+1,x
        sta MASKROWS+2,x
        eor #$ff
        tay
        txa
        sec
        sbc #6
        tax
        tya
        bcs @fog
@clear:
        lda stop
        clc
        adc oc_h
        sta oc_b
        ldx nobj
oc_obj:   dex                     ; the cheap tests first, most objects fail one of them
        bpl @o1
        rts
@o1:    lda oc_y
        cmp O_SORTY,x
        bcs oc_obj
        lda O_MASKH,x
        beq oc_obj
        lda oc_x                ; left edge of the object >= right edge of the sprite?
        clc
        adc #5
        cmp O_MX,x
        bcc oc_obj
        lda O_MX,x              ; right edge of the object <= left edge?
        clc
        adc O_MW,x
        adc #6
        sbc oc_x                ; (C = 0: one less) ox + w + 6 - oc_x - 1 >= 0?
        bcc oc_obj
        ; vertical overlap: ys0 = max(stop, oy), ye1 = min(stop+h, oy+h)
        lda O_MY,x
        cmp stop
        bcs :+
        lda stop
:       sta ys0
        lda O_MY,x
        clc
        adc O_MH,x
        cmp oc_b
        bcc :+
        lda oc_b
:       sta ye1
        lda ys0
        cmp ye1
        bcs oc_obj
        jsr obj_visible
        beq oc_obj
        stx oi
        lda #1
        sta anym
        ; first column of the sprite in the object: (oc_x - 6) - ox = 8 * mk + msh
        lda oc_x
        clc
        adc #10                 ; + 16, so that it is positive
        sec
        sbc O_MX,x
        tay
        and #7
        sta msh
        tya
        lsr
        lsr
        lsr
        sec
        sbc #2
        sta oc_col+1            ; the code below is set for this object: a column outside
        tay                     ; its mask is read as LDA #0
        lda O_RB,x
        sta orb
.macro  oc_read at
        .local @no, @s
        cpy orb
        bcs @no
        lda #$b1                ; LDA (mrow),Y
        sta at
        lda #mrow
        bcc @s
@no:    lda #$a9                ; LDA #0
        sta at
        lda #0
@s:     sta at+1
        iny
.endmacro
        oc_read oc_rd0
        oc_read oc_rd1
        oc_read oc_rd2
        ldy msh
        lda oc_shlo,y
        sta oc_jmp+1
        lda oc_shhi,y
        sta oc_jmp+2
        lda oc_shlo+8,y         ; (5-7: how far to the right)
        sta oc_jmr+1
        lda oc_shhi+8,y
        sta oc_jmr+2
        ; mrow = mask + (ys0 - oy) * rb
        lda ys0
        sec
        sbc O_MY,x
        sta u0
        lda #0
        sta mrow+1
        ldy #8
@mul:   asl
        rol mrow+1
        asl u0
        bcc :+
        clc
        adc orb
        bcc :+
        inc mrow+1
:       dey
        bne @mul
        clc
        adc O_MASKL,x
        sta mrow
        lda mrow+1
        adc O_MASKH,x
        sta mrow+1
        ; mri = first byte in MASKROWS, ye1 = number of lines
        lda ys0
        sec
        sbc stop
        sta u0
        asl
        adc u0
        adc oc_o
        sta mri
        lda ye1
        sec
        sbc ys0
        sta ye1
        ; one line: 12 mask bits from bit msh of the three bytes on -> X, mb2
oc_row:
oc_col: ldy #0
oc_rd0: lda (mrow),y
        sta mb0
        iny
oc_rd1: lda (mrow),y
oc_jmp: jmp oc_s0
oc_s4:  asl                     ; msh 0-4: two bytes, to the left
        rol mb0
oc_s3:  asl
        rol mb0
oc_s2:  asl
        rol mb0
oc_s1:  asl
        rol mb0
oc_s0:  sta mb2
        ldx mb0
oc_put: ldy mri
        lda EXPHI,x
        and MASKROWS,y
        sta MASKROWS,y
        lda EXPLO,x
        and MASKROWS+1,y
        sta MASKROWS+1,y
        ldx mb2
        lda EXPHI,x
        and MASKROWS+2,y
        sta MASKROWS+2,y
        iny
        iny
        iny
        sty mri
        lda mrow
        clc
        adc orb
        sta mrow
        bcc :+
        inc mrow+1
:       dec ye1
        bne oc_row
        ldx oi
        jmp oc_obj
oc_r:   sta mb1                 ; msh 5-7: three bytes, to the right by 8 - msh
        iny
oc_rd2: lda (mrow),y
oc_jmr: jmp oc_r1
oc_r3:  lsr mb0
        ror mb1
        ror
oc_r2:  lsr mb0
        ror mb1
        ror
oc_r1:  lsr mb0
        ror mb1
        ror
        sta mb2
        ldx mb1
        jmp oc_put
oc_shlo: .byte <oc_s0, <oc_s1, <oc_s2, <oc_s3, <oc_s4, <oc_r, <oc_r, <oc_r
        .byte 0, 0, 0, 0, 0, <oc_r3, <oc_r2, <oc_r1
oc_shhi: .byte >oc_s0, >oc_s1, >oc_s2, >oc_s3, >oc_s4, >oc_r, >oc_r, >oc_r
        .byte 0, 0, 0, 0, 0, >oc_r3, >oc_r2, >oc_r1

; The tables EXPHI/EXPLO (load_room: a mini-game may have used that RAM)
exp_init:
        ldy #0
@l:     tya
        and #$0f
        tax
        lda expandinv,x
        sta EXPLO,y
        tya
        lsr
        lsr
        lsr
        lsr
        tax
        lda expandinv,x
        sta EXPHI,y
        iny
        bne @l
        rts

.include "npc.inc"

.segment "CODE"
; =====================================================================================
; rooms
; =====================================================================================
; A = room, X = marker, or KEEP_POS: the player stays where he is, the ENTER event does not
; run and the state for Retry is not saved again (after the quit dialog, #87)
load_room:
        sta cur_room
        stx t7
        lda #$2b
        sta v_d011bm
        lda #$0b
        sta v_d011tx
        lda #0
        sta room_dark
        sta spr_en
        sta walking
        sta arrived
        sta mode                ; a new room: nothing selected (#86)
        sta hl_en
        sta topwin
        jsr waitframe
        jsr waitframe
        lda #0
        sta npc_on              ; ROOMBUF changes: no room code in the IRQ any more
        sta bgcol
        sta $d021
        lda player_ok           ; first room, or a mini-game ran: the player frames again
        beq @pl
        lda plr_set             ; the second set (player_look): back to the first one, which
        beq :+                  ; player_swap needs; patches_update below loads it again
@pl:    jsr player_load
        lda #10                 ; as they come from the cartridge (player_swap)
        sta body_top
:       lda t7
        cmp #KEEP_POS
        beq :+
        jsr state_save
:       lda #$80                ; RUN/STOP held during the room change: does nothing
        sta stopprev
        ; where the block is on the cartridge (room_dir: bank, page)
        lda cur_room
        asl
        tax
        lda room_dir,x
        sta rb_bank
        lda room_dir+1,x
        sta rb_page
        ; descriptor -> RD
        lda #<RD
        ldx #>RD
        ldy #RDLEN
        jsr fl_from_block
        ; packed pictures -> SCRATCH, unpacked from there
        lda RD_BM
        sta fl_src
        lda RD_BM+1
        sta fl_src+1
        lda #<SCRATCH
        sta fl_dst
        lda #>SCRATCH
        sta fl_dst+1
        lda RD_PICLEN
        sta fl_len
        lda RD_PICLEN+1
        sta fl_len+1
        jsr flash_read
        ldx #RD_BM-RD
        jsr pic_src
        lda #<BITMAP
        sta lz_dst
        lda #>BITMAP
        sta lz_dst+1
        jsr unlz
        ldx #RD_SCR-RD
        jsr pic_src
        lda #<SCRBM
        sta lz_dst
        lda #>SCRBM
        sta lz_dst+1
        jsr unlz
        ldx #RD_COL-RD
        jsr pic_src
        lda #<COLBUF
        sta lz_dst
        lda #>COLBUF
        sta lz_dst+1
        jsr unlz
        ldx #0
@col:   lda COLBUF,x
        sta COLRAM,x
        lda COLBUF+$100,x
        sta COLRAM+$100,x
        lda COLBUF+$200,x
        sta COLRAM+$200,x
        inx
        bne @col
@col2:  lda COLBUF+$300,x
        sta COLRAM+$300,x
        inx
        cpx #(880-$300)
        bne @col2
        ; resident part -> ROOMBUF (overwrites the scratch buffer)
        lda #<ROOMBUF
        sta fl_src
        sta fl_dst
        lda #>ROOMBUF
        sta fl_src+1
        sta fl_dst+1
        lda RD_RESLEN
        sta fl_len
        lda RD_RESLEN+1
        sta fl_len+1
        jsr flash_read
        jsr exp_init
        jsr npc_load            ; its moving character (#13)
        ; objects -> OBJTAB
        lda RD_NOBJ
        sta nobj
        lda RD_OBJS
        sta ptr0
        lda RD_OBJS+1
        sta ptr0+1
        ldx #0
@o:     cpx nobj
        beq @odone
        txa
        clc
        adc #<OBJTAB
        sta ptr1
        lda #>OBJTAB
        adc #0
        sta ptr1+1
        ldy #0
@f:     lda (ptr0),y
        sty t0
        ldy #0
        sta (ptr1),y
        lda ptr1
        clc
        adc #32
        sta ptr1
        bcc :+
        inc ptr1+1
:       ldy t0
        iny
        cpy #OBJREC
        bne @f
        lda ptr0
        clc
        adc #OBJREC
        sta ptr0
        bcc :+
        inc ptr0+1
:       inx
        jmp @o
@odone:
        ; walk grid -> WALKMAP ($00 walkable, $ff blocked)
        lda #$ff
        ldx #0
@wf:
.repeat 8, i
        sta WALKMAP + i*256, x
.endrepeat
        inx
        bne @wf
        lda RD_GRID
        sta ptr0
        lda RD_GRID+1
        sta ptr0+1
        lda #<(WALKMAP+1+MAPW)
        sta ptr1
        lda #>(WALKMAP+1+MAPW)
        sta ptr1+1
        lda #44
        sta t1
@gr:    lda #0
        sta t2
@gx:    lda t2
        lsr
        lsr
        lsr
        tay
        lda (ptr0),y
        sta t3
        lda t2
        and #7
        tay
        lda t3
        and bitmask,y
        beq @blk
        lda #0
        ldy t2
        sta (ptr1),y
@blk:   inc t2
        lda t2
        cmp #40
        bne @gx
        lda ptr0
        clc
        adc #5
        sta ptr0
        bcc :+
        inc ptr0+1
:       lda ptr1
        clc
        adc #MAPW
        sta ptr1
        bcc :+
        inc ptr1+1
:       dec t1
        bne @gr
        ; object state patches, bar
        lda #$ff
        tax
        jsr patches_update
        jsr draw_bar
        ; player at marker
        lda t7
        cmp #KEEP_POS
        beq @keep
        asl
        tay
        lda (RD_MARK),y
        sta px
        iny
        lda (RD_MARK),y
        sta py
        lda #0
        sta pxf
        sta pyf
        sta pdir
@keep:  lda #0
        sta pphase
        lda #$ff
        sta active
        sta hover
        sta walk_obj
        sta status_cur
        lda #1
        sta spr_dirty
        jsr compose_player
        ldx npc_on
        dex
        bne :+
        jsr npc_compose
:       inc room_dark           ; 0 -> 1: the ENTER event runs before the room is shown
        lda t7
        cmp #KEEP_POS
        beq show_room
        lda #EV_ENTER
        ldx #$ff
        ldy #$ff
        jsr run_event
        lda pend_dlg            ; ENTER goes on to somewhere else (death dialog, mini-game,
        bne @r                  ; room): this room stays dark
        lda pend_mg
        and pend_room
        cmp #$ff
        beq show_room
@r:     rts

; Switch the picture on after load_room; the first text of ENTER does it too (say)
show_room:
        lda room_dark
        beq @r
        lda #0
        sta room_dark
        jsr waitframe
        lda #$3b
        sta v_d011bm
        lda #$1b
        sta v_d011tx
        lda #%111111
        sta spr_en
@r:     rts

; X = offset of a picture pointer in RD -> lz_src = that picture in SCRATCH
pic_src:
        lda RD,x
        sec
        sbc RD_BM
        sta lz_src
        lda RD+1,x
        sbc RD_BM+1
        sta lz_src+1
        lda lz_src
        clc
        adc #<SCRATCH
        sta lz_src
        lda lz_src+1
        adc #>SCRATCH
        sta lz_src+1
        rts

; A/X = destination, Y = byte count: copy from the start of the room block
fl_from_block:
        sta fl_dst
        stx fl_dst+1
        sty fl_len
        lda #<ROOMBUF
        sta fl_src
        lda #>ROOMBUF
        sta fl_src+1
        lda #0
        sta fl_len+1
        ; fall through

; Copy from the current room's block on the cartridge to RAM. The only routine that
; switches the cartridge on.
;   fl_src = address inside the block (as linked, ROOMBUF = first byte of the block), or
;            from GLOBSTORE up: in the global store, whatever the current block is
;   fl_dst = destination in RAM (may be anywhere: writes always go to RAM)
;   fl_len = byte count (1-$7fff), or $ff in the high byte: up to and including a 0
; The block starts at rb_bank/rb_page and may run on into the next banks.
; 16K mode with $01 = $37: the bank is at $8000-$bfff, the KERNAL at $e000. Interrupts
; stay on: the KERNAL's IRQ entry saves the registers and jumps through ($0314) to
; irq_body, so the raster splits keep their timing. Nothing the IRQ uses is in
; $8000-$bfff.
flash_read:
        lda fl_src+1
        cmp #>GLOBSTORE
        bcs @glob
        sbc #>ROOMBUF-1         ; C = 0
        clc
        adc rb_page
        ldx rb_bank
        bne @b                  ; (always: bank 0 is the boot code)
@glob:  sbc #>GLOBSTORE
        clc
        adc glob_dir+1
        ldx glob_dir
@b:     cmp #$c0
        bcc @in
        sbc #$40
        inx
        bne @b
@in:    sta fl_src+1
        stx fl_bank
        lda #$37
        sta $01
        stx EF_BANK
        lda #$07
        sta EF_CTRL
        ldy #0
@l:     lda (fl_src),y
        sta (fl_dst),y
        tax
        inc fl_dst
        bne :+
        inc fl_dst+1
:       inc fl_src
        bne @n
        inc fl_src+1
        lda fl_src+1
        cmp #$c0
        bne @n
        lda #$80
        sta fl_src+1
        inc fl_bank
        lda fl_bank
        sta EF_BANK
@n:     lda fl_len+1
        bmi @txt
        lda fl_len
        bne :+
        dec fl_len+1
:       dec fl_len
        lda fl_len
        ora fl_len+1
        bne @l
        beq @done
@txt:   txa
        bne @l
@done:  lda #$04
        sta EF_CTRL
        lda #$35
        sta $01
        rts

; ptr0 = text -> ptr0 = the text in RAM: a text of the room block (address from
; ROOMBUF up) or of the global store is copied from the cartridge to TXTSRC.
text_in_ram:
        lda ptr0+1
        cmp #>ROOMBUF
        bcc @r
        sta fl_src+1
        lda ptr0
        sta fl_src
        lda #<TXTSRC
        sta fl_dst
        sta ptr0
        lda #>TXTSRC
        sta fl_dst+1
        sta ptr0+1
        lda #$ff
        sta fl_len+1
        jmp flash_read
@r:     rts

; A/X = condition (lo/hi) that changed, or $ff/$ff = apply all true ones (room load)
; Patch table: condition word, patch address; ends with $ffff.
patches_update:
        ldy #0                  ; visibility may have changed: rebuild the mask
        sty mkey_ok
        sty nkey_ok
        sta c_lo
        stx c_hi
        lda RD_PATCH
        sta ptr0
        lda RD_PATCH+1
        sta ptr0+1
@p:     ldy #0
        lda (ptr0),y
        sta t5
        iny
        and (ptr0),y
        cmp #$ff
        beq @end
        lda (ptr0),y
        sta t6
        lda c_lo
        and c_hi
        cmp #$ff
        beq @do
        lda c_lo
        cmp t5
        bne @next
        lda c_hi
        cmp t6
        bne @next
@do:    iny
        lda (ptr0),y
        sta ptr1
        iny
        lda (ptr0),y
        sta ptr1+1
        lda t5
        ldy t6
        jsr test_cond
        bne @var
        lda c_lo
        and c_hi
        cmp #$ff
        beq @next
        lda #10
        bne @app
@var:   lda #0
@app:   jsr apply_patch
@next:  lda ptr0
        clc
        adc #4
        sta ptr0
        bcc @p
        inc ptr0+1
        bne @p
@end:   lda #1
        sta spr_dirty
        sta npc_dirty
        jmp player_look

; ptr1 = patch, A = 0 (variant) / 10 (base state)
apply_patch:
        sta t4
        ldy #0
        lda (ptr1),y
        sta t3
        inc ptr1
        bne :+
        inc ptr1+1
:       lda t3
        bne @cell
        jmp @walk
@cell:  ldy #0
        lda (ptr1),y
        sta t1
        iny
        lda (ptr1),y
        sta t2
        lda #0
        sta ptr2+1
        lda t2
        asl
        rol ptr2+1
        asl
        rol ptr2+1
        asl
        rol ptr2+1
        ldx t1
        clc
        adc bmrow_lo,x
        sta ptr2
        lda ptr2+1
        adc bmrow_hi,x
        sta ptr2+1
        lda t4
        clc
        adc #2
        sta t0
        lda ptr2
        sec
        sbc t0
        sta ptr2
        lda ptr2+1
        sbc #0
        sta ptr2+1
        ldy t0
        ldx #8
@b:     lda (ptr1),y
        sta (ptr2),y
        iny
        dex
        bne @b
        lda (ptr1),y
        sta t5x
        iny
        lda (ptr1),y
        sta t6x
        ldx t1
        lda scrrow_lo,x
        clc
        adc t2
        sta ptr2
        lda scrrow_hi,x
        adc #0
        sta t0
        clc
        adc #>SCRBM
        sta ptr2+1
        ldy #0
        lda t5x
        sta (ptr2),y
        lda ptr2
        clc
        adc #<COLBUF
        sta lz_cpy
        lda t0
        adc #>COLBUF
        sta lz_cpy+1
        lda t6x
        sta (lz_cpy),y
        lda t1
        cmp topwin
        bcc :+
        lda t0
        clc
        adc #>COLRAM
        sta ptr2+1
        lda t6x
        sta (ptr2),y
:
        lda ptr1
        clc
        adc #22
        sta ptr1
        bcc :+
        inc ptr1+1
:       dec t3
        beq @walk
        jmp @cell
        ; walk map: the cells the change blocks, then those it opens (the other way round
        ; when the base state comes back)
@walk:  lda #$ff
        ldx t4
        beq :+
        lda #0
:       jsr @cells
        eor #$ff
@cells: sta t5
        ldy #0
        lda (ptr1),y
        tax
        inc ptr1
        bne @c1
        inc ptr1+1
@c1:    dex
        bmi @cr
        ldy #0
        lda (ptr1),y
        sta ptr2
        iny
        lda (ptr1),y
        sta ptr2+1
        dey
        lda t5
        sta (ptr2),y
        lda ptr1
        clc
        adc #2
        sta ptr1
        bcc @c1
        inc ptr1+1
        bne @c1
@cr:    lda t5
        rts
t5x:    .byte 0
t6x:    .byte 0

; ---- inventory bar --------------------------------------------------------------------
; The tiles are in the global store: one after the other through NAMEBUF. All 13 take
; about 5 frames, so add_item and remove_item only draw what changes (draw_tiles).
draw_bar:
        ldx #0
        lda #13
; X = first tile, A = the one after the last (0 hand, 1-12 items)
draw_tiles:
        sta t8x
@s:     stx t7x
        cpx #0
        bne :+
        lda #<tile_interact
        ldy #>tile_interact
        jmp @d
:       dex
        txa
        cmp ninv
        bcs @empty
        tax
        lda INV,x
        tax
        lda item_tl,x
        ldy item_th,x
        jmp @d
@empty: lda #<tile_empty
        ldy #>tile_empty
@d:     sta fl_src
        sty fl_src+1
        lda #<NAMEBUF
        ldy #>NAMEBUF
        sta fl_dst
        sty fl_dst+1
        sta ptr0
        sty ptr0+1
        lda #TILE_BYTES
        sta fl_len
        lda #0
        sta fl_len+1
        jsr flash_read
        jsr draw_tile
        ldx t7x
        inx
        cpx t8x
        bne @s
        ; column 39 empty
        ldx #2
@c39:   lda bmrow_lo+22,x
        clc
        adc #<(39*8)
        sta ptr2
        lda bmrow_hi+22,x
        adc #>(39*8)
        sta ptr2+1
        ldy #7
        lda #0
:       sta (ptr2),y
        dey
        bpl :-
        lda scrrow_lo+22,x
        clc
        adc #39
        sta ptr2
        lda scrrow_hi+22,x
        adc #>SCRBM
        sta ptr2+1
        lda #0
        tay
        sta (ptr2),y
        ldy mul40,x
        sta ICONCOL+39,y
        dex
        bpl @c39
        ldx #119
@ic:    lda ICONCOL,x
        sta COLRAM+880,x
        dex
        bpl @ic
@r:     rts
t7x:    .byte 0
t8x:    .byte 0
STATBUF: .res STATMAX+1         ; status line being built (#86, #95)
statbrk: .byte 0                ; length of its first row

; ptr0 = tile, t7x = slot
draw_tile:
        lda t7x
        asl
        adc t7x
        sta t6
        lda #0
        sta t5
@cy:    lda #0
        sta t4
@cx:    lda t5
        asl
        adc t5
        adc t4
        sta t3
        lda t6
        clc
        adc t4
        sta t2
        lda #0
        sta ptr2+1
        lda t2
        asl
        rol ptr2+1
        asl
        rol ptr2+1
        asl
        rol ptr2+1
        ldx t5
        clc
        adc bmrow_lo+22,x
        sta ptr2
        lda ptr2+1
        adc bmrow_hi+22,x
        sta ptr2+1
        lda t3
        asl
        asl
        asl
        sta t1
        lda ptr2
        sec
        sbc t1
        sta ptr2
        lda ptr2+1
        sbc #0
        sta ptr2+1
        ldy t1
        ldx #8
:       lda (ptr0),y
        sta (ptr2),y
        iny
        dex
        bne :-
        lda t3
        clc
        adc #72
        tay
        lda (ptr0),y
        pha
        ldx t5
        lda scrrow_lo+22,x
        clc
        adc t2
        sta ptr2
        lda scrrow_hi+22,x
        adc #>SCRBM
        sta ptr2+1
        pla
        ldy #0
        sta (ptr2),y
        lda t3
        clc
        adc #81
        tay
        lda (ptr0),y
        pha
        ldx t5
        lda mul40,x
        clc
        adc t2
        tax
        pla
        sta ICONCOL,x
        inc t4
        lda t4
        cmp #3
        beq :+
        jmp @cx
:       inc t5
        lda t5
        cmp #3
        beq :+
        jmp @cy
:       rts

; A = item
add_item:
        ldx ninv
        sta INV,x
        inc ninv
        inx                     ; its tile
        txa
        clc
        adc #1
        jmp draw_tiles

remove_item:
        ldx #0
@f:     cpx ninv
        beq @r
        cmp INV,x
        beq @rm
        inx
        bne @f
@rm:    stx t8x
@mv:    lda INV+1,x
        sta INV,x
        inx
        cpx ninv
        bne @mv
        dec ninv
        inx                     ; from its tile to the one that is empty now
        txa
        ldx t8x
        inx
        jmp draw_tiles
@r:     rts

; =====================================================================================
; LZ decompressor (format: tools/lz.py)
; =====================================================================================
unlz:
        ldy #0
@loop:  lda (lz_src),y
        inc lz_src
        bne :+
        inc lz_src+1
:       cmp #$80
        bcs @match
        tax
        inx
@lit:   lda (lz_src),y
        sta (lz_dst),y
        inc lz_src
        bne :+
        inc lz_src+1
:       inc lz_dst
        bne :+
        inc lz_dst+1
:       dex
        bne @lit
        beq @loop
@match: and #$7f
        clc
        adc #2
        tax
        lda (lz_src),y
        sta t0
        iny
        lda (lz_src),y
        sta t1
        dey
        lda lz_src
        clc
        adc #2
        sta lz_src
        bcc :+
        inc lz_src+1
:       lda t0
        ora t1
        beq @end
        lda lz_dst
        sec
        sbc t0
        sta lz_cpy
        lda lz_dst+1
        sbc t1
        sta lz_cpy+1
@m:     lda (lz_cpy),y
        sta (lz_dst),y
        iny
        dex
        bne @m
        tya
        clc
        adc lz_dst
        sta lz_dst
        bcc :+
        inc lz_dst+1
:       ldy #0
        jmp @loop
@end:   rts

; =====================================================================================
; text output
; =====================================================================================
; ptr0 = text (screen codes, 0-terminated, $f0 = item name, $f1 = object name)
say:
        lda txt_skip            ; a click on a tile or an object closed the text
        beq :+
        rts
:       jsr show_room
        jsr text_in_ram
        lda #1
        sta in_text
        lda #TEXTROWS
        ldx #TEXTCOL
        jsr set_topwin
        lda #<TEXTBUF
        sta ptr1
        lda #>TEXTBUF
        sta ptr1+1
@ex:    ldy #0
        lda (ptr0),y
        inc ptr0                ; (a text may be longer than 256 bytes)
        bne :+
        inc ptr0+1
:       cmp #$f0
        beq @item
        cmp #$f1
        beq @obj
        sta (ptr1),y
        inc ptr1
        bne :+
        inc ptr1+1
:       cmp #0
        bne @ex
        jmp @wrap
@item:  lda say_item
        tax
        lda item_nl,x
        ldy item_nh,x
        jmp @name
@obj:   ldx say_obj
        lda O_NAMEL,x
        ldy O_NAMEH,x
@name:  sta fl_src              ; copy the name from the cartridge
        sty fl_src+1
        lda #<NAMEBUF
        sta fl_dst
        sta ptr2
        lda #>NAMEBUF
        sta fl_dst+1
        sta ptr2+1
        lda #$ff
        sta fl_len+1
        jsr flash_read
        ldy #0
@cn:    lda (ptr2),y
        beq @ex
        sty t4
        ldy #0
        sta (ptr1),y
        inc ptr1
        bne :+
        inc ptr1+1
:       ldy t4
        iny
        bne @cn
@wrap:  lda #<TEXTBUF
        sta ptr0
        lda #>TEXTBUF
        sta ptr0+1
@page:  jsr skip_spaces
        bne :+
        jmp @finish
:       lda #32
        ldx #TEXTROWS*40-1
:       sta SCRTX,x
        dex
        bpl :-
        lda #0
        sta t4
@line:  jsr skip_spaces
        beq @wait
        ldy #0
        sty t5                  ; last space in the line (0 = none)
@sc:    lda (ptr0),y
        beq @eol
        cmp #32
        bne :+
        sty t5
:       iny
        cpy #40
        bne @sc
        ldx t4
        lda (ptr0),y            ; 40 characters: does a word end right here?
        beq @e40
        cmp #32
        bne @brk
        cpx #TEXTROWS-1         ; yes, but the last column of the last row belongs to the
        bne @full               ; triangle, if more follows
        beq @brk
@e40:   cpx #TEXTROWS-1
        bne @full
        lda more_say
        beq @full
@brk:   lda t5                  ; no: break at the last space
        bne :+
@full:  lda #40                 ; (a word of 40 characters is cut)
:       sta t6
        jmp @out
@eol:   sty t6
@out:   ldx t4
        lda scrrow_lo,x
        clc
        adc #<SCRTX
        sta ptr1
        lda scrrow_hi,x
        adc #>SCRTX
        sta ptr1+1
        ldy #0
@pr:    cpy t6
        beq @adv
        lda (ptr0),y
        sta (ptr1),y
        iny
        bne @pr
@adv:   lda ptr0
        clc
        adc t6
        sta ptr0
        bcc :+
        inc ptr0+1
:       inc t4
        lda t4
        cmp #TEXTROWS
        bne @line
@wait:  ldx #0                  ; last page: no more pages and no SAY next in the script
        jsr skip_spaces
        bne @more
        lda more_say
        bne @more
        inx
        lda say_hold            ; op_busy: leave the text there, no click
        beq @last
        rts
@more:  lda #MORECHR            ; more follows: a triangle in the last column
        sta SCRTX+TEXTROWS*40-1
@last:  stx lastpg
        jsr wait_fire
        lda txt_skip
        bne @finish
        jmp @page
@finish:
say_close:
        lda #0
        sta in_text
        lda #$fe
        sta status_cur
        lda #0
        ldx #STATUSCOL
        jmp set_topwin

; advance ptr0 over spaces; Z set if at end of text
skip_spaces:
        ldy #0
@l:     lda (ptr0),y
        cmp #32
        bne @r
        inc ptr0
        bne @l
        inc ptr0+1
        bne @l
@r:     cmp #0
        rts

; Wait for a click that turns the page. A click in the room only turns the page or, on the last
; one, closes the text: the player must not walk off by it, in the crew bathroom right into a
; water jet (René's test; before, it was carried out as well, #86). Two clicks are kept for
; the main loop, which runs them next, and further texts of the running event are skipped:
; the 2nd click on the same object within DBLCLICK frames, always the double click, on any
; page; and on the last page (lastpg) a click on the bar, which moves nobody.
wait_fire:
:       jsr frame
        lda npc_hit             ; the moving character has touched the player (#13): no more
        cmp #1                  ; texts, the main loop does the rest
        bne @w
        sta txt_skip
        rts
@w:     lda fire_edge
        beq :-
        lda topwin              ; a click on the text window only turns the page / closes it
        asl
        asl
        asl
        sta t0
        lda cy
        cmp t0
        bcc @r
        cmp #176
        bcs @bar
        lda ptr0                ; in the room: which object was clicked?
        pha
        lda ptr0+1
        pha
        lda cx_hi
        lsr
        lda cx_lo
        ror
        sta hx
        lda cy
        sta hy
        jsr object_at
        sta t0
        pla
        sta ptr0+1
        pla
        sta ptr0
        lda dbl_timer           ; 2nd click on the same object within DBLCLICK frames:
        beq @nodbl              ; always the double click (interact), on any page;
        lda t0                  ; the look text is dropped
        cmp dbl_obj
        beq @keep
@nodbl: rts                     ; else it closes the text, and nobody walks off
@bar:   lda lastpg
        beq @r
@keep:  lda #1
        sta click_pend
        sta txt_skip
@r:     rts

; Sprites 4/5 (the player's body): multicolor, skin (or the hat, player_look) and trousers
player_colors:
        lda #%00110000
        sta $d01c
        lda body_top
        sta $d02b
        lda #11
        sta $d02c
        rts

; Hardware set-up: vectors, VIC bank 3, charset, sprites, raster IRQ. At start and after
; a mini-game (which may have changed all of it). Called with interrupts off; ends
; with CLI. Changes no game state.
hw_init:
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #<nmi               ; RESTORE while flash_read has the KERNAL in: KERNAL NMI -> ($0318)
        sta $0318
        lda #>nmi
        sta $0319
        lda #<irq_body          ; raster IRQ while flash_read has the KERNAL in:
        sta $0314               ; KERNAL saves A/X/Y like irq does, then jmp ($0314)
        lda #>irq_body
        sta $0315
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        sta $d015
        sta $d020
        sta $d021
        lda #$0b
        sta $d011

        ; charset 2 (upper/lower case) from ROM
        lda #$33
        sta $01
        ldx #0
@cc:
.repeat 8, i
        lda $d800 + i*256, x
        sta CHARS + i*256, x
.endrepeat
        inx
        bne @cc
        lda #$35
        sta $01
        ldx #7                  ; screen code MORECHR becomes a small down triangle
@mc:    lda more_glyph,x
        sta CHARS+MORECHR*8,x
        lda own_glyphs,x        ; and two that the C64 has not (to_screen in cbscript.py)
        sta CHARS+$1b*8,x
        lda own_glyphs+8,x
        sta CHARS+$1c*8,x
        dex
        bpl @mc

        ; VIC bank 3
        lda $dd02
        ora #3
        sta $dd02
        lda $dd00
        and #$fc
        sta $dd00

        ; text screen: spaces
        lda #32
        ldx #0
@ts:    sta SCRTX,x
        sta SCRTX+$100,x
        sta SCRTX+$200,x
        sta SCRTX+$2e8,x
        inx
        bne @ts

        ; sprites
        jsr player_colors
        lda #5
        sta $d025
        lda #8
        sta $d026
        lda #1
        sta $d027
        lda #0
        sta $d028
        sta $d029
        sta $d02a
        sta $d017
        sta $d01d
        sta $d01b
        ldx #0                  ; cursor, its outline, frame of the bar tile
@pic:   ldy #0
@pc:    lda hw_pics,x
        sta fl_src,y
        inx
        iny
        cpy #6
        bne @pc
        txa
        pha
        jsr flash_read
        pla
        tax
        cpx #3*6
        bne @pic
        lda #48
        sta sptr
        lda #57
        sta sptr+1
        lda #10
        sta $d02d
        sta $d02e

        ; raster IRQ
        lda #1
        sta irqstate
        lda #251
        sta $d012
        lda #$0b
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        cli
        rts

; =====================================================================================
; Mini-games (#28, docs/ENGINE.md, src/minigames/mgapi.inc)
; =====================================================================================
; A = mini-game number. Engine IRQ and sprites off, zero page saved, the block's
; resident part to MG_BASE, JSR MG_ENTRY; then zero page and hardware back.
run_minigame:
        pha
        lda #0
        sta spr_en
        sta hl_en
        sta topwin
        jsr waitframe           ; the IRQ turns the sprites off
        sei
        lda #0
        sta npc_on              ; the block goes to ROOMBUF
        sta bgcol
        sta $d021
        sta $d015
        lda #$0b                ; screen off while the block is copied
        sta $d011
        jsr MUS_IRQ_ON          ; only the music's IRQ (#72): it plays on meanwhile
        pla
        sta mg_cur
        asl
        tax
        lda mg_dir,x            ; the block on the cartridge (bank, page)
        sta rb_bank
        lda mg_dir+1,x
        sta rb_page
        lda #<MG_BASE           ; its first word: length of the resident part
        ldx #>MG_BASE
        ldy #2
        jsr fl_from_block
        lda MG_BASE
        sta fl_len
        lda MG_BASE+1
        sta fl_len+1
        lda #<MG_BASE
        sta fl_src
        sta fl_dst
        lda #>MG_BASE
        sta fl_src+1
        sta fl_dst+1
        jsr flash_read
        jsr SFX_CLEAR           ; the mini-game may use SFX_BASE (if it plays no effects);
        ldx #0                  ; the effects it plays are put into the buffer now, because
@fx:    lda mg_fx,x             ; it cannot fetch them itself: its own IRQ may be running
        bmi @fxd
        cmp mg_cur
        bne @fn
        txa
        pha
        lda mg_fx+1,x
        jsr sfx_fetch
        pla
        tax
@fn:    inx
        inx
        bne @fx
@fxd:
        lda #0
        sta sfx_on
        sta player_ok           ; ... and PLRSPR: load_room loads the frames again
        ldx #2                  ; save the zero page (rb_bank/rb_page of the mini-game)
@sv:    lda $00,x
        sta MG_ZPSAVE,x
        inx
        bne @sv
        sei
        jsr MG_ENTRY
        sei
        cld
        sta mg_result
        lda #$35
        sta $01
        ldx #2
@rs:    lda MG_ZPSAVE,x
        sta $00,x
        inx
        bne @rs
        jsr sfx_load            ; (the mini-game may have used that RAM: no SFX_STOP)
        jsr hw_init
        jsr read_joy            ; a fire button still held is no new click
        lda #0
        sta fire_edge
        rts

mg_readjoy:
        jsr read_joy
        lda fire_edge
        lsr
        lda joy
        rts

mg_cursor_on:
        lda #48
        sta SCRBM+$3f8
        sta SCRTX+$3f8
        lda #57
        sta SCRBM+$3f9
        sta SCRTX+$3f9
        lda #1
        sta $d027
        lda #0
        sta $d028
        sta $d01c
        sta $d017
        sta $d01d
        sta $d01b
        lda #3
        sta $d015
        ; fall through
mg_cursor:
        jsr move_cursor
        lda cx_lo
        clc
        adc #17
        sta $d000
        sta $d002
        lda cx_hi
        adc #0
        beq :+
        lda #3
:       eor $d010               ; x bit 8 of sprites 0 and 1, the others kept
        and #3
        eor $d010
        sta $d010
        lda cy
        clc
        adc #44
        sta $d001
        sta $d003
        rts

mg_waitframe:
@a:     jsr @low                ; leave the lower border, then wait until it comes
        bcs @a
@b:     jsr @low
        bcc @b
        lda sfx_on              ; sound effects, if the mini-game uses MG_SFX
        beq @r
        txa
        pha
        tya
        pha
        jsr SFX_TICK
        pla
        tay
        pla
        tax
@r:     rts

@low:   lda $d011               ; C = 1: raster line 250 or below the screen
        bmi @y
        lda $d012
        cmp #250
        rts
@y:     sec
        rts

mg_sfx: ldx #1                  ; A = effect (#71); from now on MG_WAITFRAME plays it
        stx sfx_on
        jmp SFX_PLAY

; Copy the player sprite frames from the cartridge to PLRSPR (#7), about 0.3 s. Called by
; load_room, not right after a mini-game: the menu follows the intro without the wait.
player_load:
        ldx #player_dir-sfx_dir
        ldy #>PLRSPR
        jsr load_block
        ldx #hi_dir-sfx_dir     ; and the engine code above them
        ldy #>HICODE_AT
        jsr load_block
        lda #0
        sta plr_set
        lda #1
        sta player_ok
        rts

; The player's second set of frames (#64: the tin foil hat, build/player_hat.spr) while the flag
; PLAYER2_FLAG is set, else the first one. From patches_update, so on every SET and CLR and
; on entering a room. In the second set the shared colour is the skin (light red) and the upper body's own
; one the hat (tools/playerspr.py). Not in a room with a moving character: its colours are fixed there.
player_look:
        lda a:FLAGS+PLAYER2_FLAG
        cmp plr_set
        beq @r
        sta plr_set
        ldx rb_bank             ; load_block changes the place of the current room's block
        stx fx_rb
        ldx rb_page
        stx fx_rb+1
        ldx #player_dir-sfx_dir
        tay
        beq :+
        ldx #player2_dir-sfx_dir
:       ldy #>PLRSPR
        jsr load_block
        lda fx_rb
        sta rb_bank
        lda fx_rb+1
        sta rb_page
        jsr compose_player      ; new picture and new colours in the same frame
        jsr waitframe
        ldx plr_set
        lda plr_shared,x
        sta $d026
        lda plr_top,x
        sta body_top
        jmp player_colors
@r:     rts
plr_shared: .byte 8, 10
plr_top: .byte 10, 14

; A = sound effect (#71): start it, cut off the one playing; it is fetched from the
; cartridge first if it is not in the player's buffer. Only for the main loop.
sfx_start:
        sta fx_num
        jsr SFX_PLAY
        bcc @r
        lda fx_num
        jsr sfx_fetch
        lda fx_num
        jmp SFX_PLAY
@r:     rts

; A = sound effect -> its byte code in the player's buffer. The block (sfx_data.bin,
; tools/sfxc.py) begins with the offset of every effect and of the end, words. A short
; effect takes 2000 cycles, the longest one (DISK) about half a frame.
sfx_fetch:
        sta fx_num
        ldx rb_bank             ; flash_read works on the current room's or mini-game's block
        stx fx_rb
        ldx rb_page
        stx fx_rb+1
        ldx fx_dir
        stx rb_bank
        ldx fx_dir+1
        stx rb_page
        asl                     ; at most 127 effects (sfxc.py)
        sec
        sbc #2
        sta fl_src
        lda #>ROOMBUF
        sta fl_src+1
        lda #<fx_ent
        sta fl_dst
        lda #>fx_ent
        sta fl_dst+1
        lda #4
        sta fl_len
        lda #0
        sta fl_len+1
        jsr flash_read
        lda fx_ent+2            ; length
        sec
        sbc fx_ent
        sta fl_len
        tax
        lda fx_ent+3
        sbc fx_ent+1
        sta fl_len+1
        tay
        lda fx_num
        jsr SFX_ADD
        sta fl_dst
        stx fl_dst+1
        lda fx_ent
        sta fl_src
        lda fx_ent+1
        clc
        adc #>ROOMBUF
        sta fl_src+1
        jsr flash_read
        lda fx_rb
        sta rb_bank
        lda fx_rb+1
        sta rb_page
        rts
        .assert <ROOMBUF = 0, error, "sfx_fetch: ROOMBUF page aligned"
        .assert MG_FX_BYTES < SFX_END - SFX_BUF && MG_FX_COUNT <= 8, error, "a mini-game plays more effects than the buffer holds"

; Copy the sound effect player (src/sfx/player.s) from the cartridge to SFX_BASE; its
; buffer is empty then.
sfx_load:
        ldx #0
        ldy #>SFX_BASE
        jsr load_block
        lda #1
        sta sfx_on
        rts

; X = offset of a block's entry from sfx_dir, Y = page in RAM: copy the block there.
; Changes rb_bank/rb_page: only before a room or mini-game is loaded.
load_block:
        sty fl_dst+1
        lda sfx_dir,x           ; bank, page, length (make_crt.py)
        sta rb_bank
        lda sfx_dir+1,x
        sta rb_page
        lda sfx_dir+2,x
        sta fl_len
        lda sfx_dir+3,x
        sta fl_len+1
        lda #<ROOMBUF
        sta fl_src
        lda #>ROOMBUF
        sta fl_src+1
        lda #0
        sta fl_dst
        jmp flash_read
        .assert <SFX_BASE = 0 && <PLRSPR = 0, error, "load_block: page aligned"

mg_print:
        sta ptr1
        stx ptr1+1
        ldy #0
@l:     lda (ptr1),y
        beq @e
        sta (ptr0),y
        iny
        bne @l
@e:     ldy #0
        rts

mg_getflag:
        lda FLAGS,x
        rts
mg_setflag:
        sta FLAGS,x
        rts
mg_getvar:
        lda VARS,x
        rts
mg_setvar:
        sta VARS,x
        rts

; =====================================================================================
; script VM
; =====================================================================================
; A = event, X = a (object / item), Y = b (object for USE)
run_event:
        sta t0
        stx t1
        sty t2
        lda ev
        pha
        lda ev_a
        pha
        lda ev_b
        pha
        lda sp
        pha
        lda sp+1
        pha
        lda t0
        sta ev
        lda t1
        sta ev_a
        lda t2
        sta ev_b
        jsr set_sayvars
        jsr find_event
        bcs @def
        jsr vm_run
        jmp @r
@def:   jsr do_default
@r:     pla
        sta sp+1
        pla
        sta sp
        pla
        sta ev_b
        pla
        sta ev_a
        pla
        sta ev
set_sayvars:
        lda ev
        cmp #EV_USE
        bne @nu
        lda ev_a
        sta say_item
        lda ev_b
        sta say_obj
        rts
@nu:    lda ev_a
        sta say_obj
        rts

find_event:
        lda RD_EVT
        sta ptr3
        lda RD_EVT+1
        sta ptr3+1
@l:     ldy #0
        lda (ptr3),y
        beq @nf
        cmp ev
        bne @n
        iny
        lda (ptr3),y
        cmp #$ff
        beq :+
        cmp ev_a
        bne @n
:       iny
        lda (ptr3),y
        cmp #$ff
        beq :+
        cmp ev_b
        bne @n
:       iny
        lda (ptr3),y
        sta sp
        iny
        lda (ptr3),y
        sta sp+1
        clc
        rts
@n:     lda ptr3
        clc
        adc #5
        sta ptr3
        bcc @l
        inc ptr3+1
        bne @l
@nf:    sec
        rts

fetch:  ldy #0
        lda (sp),y
        inc sp
        bne :+
        inc sp+1
:       rts

fetchw: jsr fetch
        sta ptr0
        jsr fetch
        sta ptr0+1
        rts

vm_run:
@next:  jsr fetch
        asl
        tax
        lda optab,x
        sta jv
        lda optab+1,x
        sta jv+1
        jsr @call
        bcc @next
        rts
@call:  jmp (jv)

optab:  .word op_end, op_say, op_say, op_set, op_clr, op_jmpf, op_jmpnf, op_jmp
        .word op_goroom, op_give, op_take, op_default, op_active, op_let, op_add
        .word op_jmpv, op_halt, op_minigame, op_sfx, op_die, op_busy, op_clrinv, op_act, op_menu
        .word op_put, op_shake, op_music

op_end: sec
        rts
.segment "HICODE"
op_shake:                       ; SHAKE n: the bitmap moves to and fro for n frames (#59)
        jsr fetch
        sta t9
@f:     jsr waitframe           ; the IRQ at line 251 has just set $d016
        lda t9
        and #2
        asl
        ora #$18                ; 0 or 4 pixels, multicolor, 40 columns
        sta $d016
        dec t9
        bne @f
        clc                     ; the next IRQ puts it back
        rts
.segment "CODE"
op_sfx: jsr fetch               ; SFX n (#71): start sound effect n
        jsr sfx_start
        clc
        rts
op_say: jsr fetchw
        ldy #0                  ; another SAY next: this text is not the last one
        lda (sp),y
        cmp #1
        beq :+
        cmp #2
        beq :+
        tya
:       sta more_say
        jsr say
        lda #0
        sta more_say
        clc
        rts
op_set: jsr fetch
        tax
        lda #1
        sta FLAGS,x
        txa
        ldx #0
        jsr patches_update
        clc
        rts
op_clr: jsr fetch
        tax
        lda #0
        sta FLAGS,x
        txa
        ldx #0
        jsr patches_update
        clc
        rts
; JMPF / JMPNF condition.w label.w
op_jmpf:
        jsr cond_arg
        jsr fetchw
        lda t9
        beq @no
        jmp op_jmp2
@no:    clc
        rts
op_jmpnf:
        jsr cond_arg
        jsr fetchw
        lda t9
        bne @no
        jmp op_jmp2
@no:    clc
        rts
cond_arg:
        jsr fetch
        pha
        jsr fetch
        tay
        pla
        jsr test_cond
        sta t9
        rts
op_jmp: jsr fetchw
op_jmp2:
        lda ptr0
        sta sp
        lda ptr0+1
        sta sp+1
        clc
        rts
op_goroom:
        jsr fetch
        sta pend_room
        jsr fetch
        sta pend_marker
        clc
        rts
; GIVE item: the item's object goes to the player (into the bar if not there yet)
op_give:
        jsr fetch
        sta itm
        ldx ninv
        cpx #NSLOTS
        bcc @room
@inbar: dex                     ; bar full: fine if the item is already in it
        bmi @full
        cmp INV,x
        bne @inbar
        beq @had
@room:  lda #OWN_PLAYER
        jsr set_owner
        cmp #OWN_PLAYER
        beq @had
        lda itm
        jsr add_item
@had:   clc
        rts
@full:  lda #<msg_pockets_full  ; the bar is full: say so and end the script,
        sta ptr0                ; so the object stays where it is
        lda #>msg_pockets_full
        sta ptr0+1
        jsr say
        sec
        rts
; PUT item: out of the bar, the object is back in its room (ChompChampVR.gd:18)
op_put: lda #OWN_ROOM
        beq op_take1
; TAKE item: out of the bar, the object is gone
op_take:
        lda #OWN_GONE
op_take1:
        pha
        jsr fetch
        sta itm
        pla
        jsr set_owner
        lda itm
        jsr remove_item
        clc
        rts

; CLRINV: everything in the bar is gone, as TAKE for each item (spaceflight.gd:107)
op_clrinv:
        lda ninv
        beq @r
        lda INV
        sta itm
        lda #OWN_GONE
        jsr set_owner
        lda itm
        jsr remove_item
        jmp op_clrinv
@r:     clc
        rts

; itm = item, A = new owner -> owner of the item's object set, patches updated;
; A = old owner
set_owner:
        sta t9
        lda itm
        tax
        lda item_oh,x
        pha
        tay
        lda item_ol,x
        pha
        jsr ostate_ptr
        lda (cptr),y
        tax
        and #<~OWNER
        ora t9
        sta (cptr),y
        txa
        and #OWNER
        sta t9
        pla
        tay
        pla
        ora #>COND_OBJ
        tax
        tya
        jsr patches_update
        lda t9
        rts
; ACT: the event the click asked for (inspect, interact, use), also when the object is a
; door: in an ARRIVE event, for a door that is no way yet (main_aisle_floor2.gd:11)
op_act: ldx ev_a
        jsr do_action
        clc
        rts
op_default:
        jsr do_default
        clc
        rts
; LET var value: VARS[var] = value
op_let: jsr fetch
        tax
        jsr fetch
        sta VARS,x
        clc
        rts
; ADD var delta: VARS[var] += delta (mod 256; 255 counts down)
op_add: jsr fetch
        tax
        jsr fetch
        clc
        adc VARS,x
        sta VARS,x
        clc
        rts
; JMPV var cmp value label.w: jump unless VARS[var] <cmp> value holds.
; cmp: 0 =, 1 <>, 2 < , 3 >= (unsigned)
op_jmpv:
        jsr fetch
        tax
        lda VARS,x
        sta t9
        jsr fetch
        sta t5
        jsr fetch
        sta t6
        jsr fetchw
        ldx t5
        lda t9
        cpx #2
        bcs @ord
        cmp t6                  ; = or <>
        beq @e
        txa                     ; not equal: holds for <>
        bne @hold
        beq @jump
@e:     txa                     ; equal: holds for =
        beq @hold
        bne @jump
@ord:   cmp t6                  ; < or >=: C = var >= value
        bcs @ge
        cpx #2
        beq @hold
        bne @jump
@ge:    cpx #3
        beq @hold
@jump:  jmp op_jmp2
@hold:  clc
        rts
; HALT text.w: the text in the one-line window, then nothing more happens (the end of
; what is ported so far) but RUN/STOP: "Quit to main menu?"; No: back into the room. The IRQ keeps the screen up. If the room is not
; shown yet (in ENTER, before any text), its picture stays black: only text and bar.
op_halt:
        jsr fetchw
        lda room_dark
        beq @lit
        lda #0
        tax
@blk:   sta SCRBM,x             ; rows 0-21: all colours black
        sta SCRBM+$100,x
        sta SCRBM+$200,x
        sta SCRBM+$270,x
        sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$270,x
        inx
        bne @blk
        jsr show_room
        lda #0
        sta spr_en
@lit:
        jsr show_status
@h:     jsr waitframe
        jsr read_stop
        lda stopkey
        beq @h
        jsr ask_quit
        jmp op_end
; MENU: the player is gone; when the sound is over, back to the main menu (the end of the
; game, scripts/theend.py)
op_menu:
        lda #0
        sta spr_en
@w:     jsr waitframe
        lda npc_on
        bpl :+
        jsr room_frame          ; an animated object goes on
:       lda SFX_STATE
        bne @w
        jmp to_menu
; MUSIC: the title theme from the start (#68: the kitchen of the ending)
op_music:
        jsr MUS_START
        clc
        rts
; MINIGAME game marker: run mini-game `game` when the script has ended, then reload
; this room with the player at `marker` (#28)
op_minigame:
        jsr fetch
        sta pend_mg
        jsr fetch
        sta pend_marker
        clc
        rts
; DIE text.w room marker: the death dialog (#11) when the script has ended; the script ends
; here. Retry: marker $ff = back to the state on entering this room, else room and marker.
; BUSY text.w frames x y: the text and, in the player's four sprites, the label for that
; many frames; clicks do nothing (bathroom.gd, "Toilet")
op_busy:
        jsr fetchw
        lda #1
        sta say_hold
        jsr say
        lda #0
        sta say_hold
        jsr waitframe
        ldx backset             ; the label into the hidden sprite set
        lda set_lo,x
        sta fl_dst
        lda set_hi,x
        sta fl_dst+1
        lda #<label_spr
        sta fl_src
        lda #>label_spr
        sta fl_src+1
        lda #0                  ; 256 bytes
        sta fl_len
        lda #1
        sta fl_len+1
        jsr flash_read
        jsr fetch
        sta t9
        jsr fetch
        sta u0
        jsr fetch
        sta u1
        jsr waitframe           ; the IRQ has just run: all of it before the next one
        ldx backset
        lda set_slot,x
        sta sptr+2
        clc
        adc #1
        sta sptr+3
        adc #1
        sta sptr+4
        adc #1
        sta sptr+5
        txa
        eor #1
        sta backset             ; compose_player draws into the other set again
        lda u0
        sta sx_lo+2
        sta sx_lo+4
        clc
        adc #24                 ; (x + 24 at most 255: build)
        sta sx_lo+3
        sta sx_lo+5
        lda sx_msb
        and #%000011
        sta sx_msb
        lda u1
        sta sy+2
        sta sy+3
        clc
        adc #17
        sta sy+4
        sta sy+5
        lda #0
        sta spr_dirty           ; frame does not draw the player
        sta $d01c               ; all sprites hires, black
        sta $d02b
        sta $d02c
@w:     lda t9
        pha
        jsr frame
        pla
        sta t9
        dec t9
        bne @w
        lda #0
        sta fire_edge
        jsr waitframe           ; the player again
        lda #1
        sta spr_dirty
        jsr compose_player
        jsr player_colors
        jsr say_close
        clc
        rts
op_die: jsr fetchw
        lda ptr0
        sta dlg_txt
        lda ptr0+1
        sta dlg_txt+1
        jsr fetch
        sta retry_room
        jsr fetch
        sta retry_mark
        lda #0                  ; the click that closed the last text does nothing else
        sta click_pend
        sta txt_skip            ; (Retry runs ENTER again: its texts are shown)
        lda #DLG_DEATH
        sta pend_dlg
        sec
        rts
op_active:
        jsr fetch
        sta active
        clc
        rts

; X = object the player has arrived at: look, interact (double click / hand) or use an item
do_action:
        lda walk_ev
        ldy #$ff
        cmp #EV_USE
        bne :+
        txa
        tay
        ldx walk_item
        lda #EV_USE
:       jmp run_event

do_default:
        lda ev
        cmp #EV_ARRIVE
        beq @arr
        cmp #EV_INSPECT
        beq @insp
        cmp #EV_INTERACT
        beq @int
        cmp #EV_USE
        bne @r
        jmp @use
@r:     rts
@arr:   ldx ev_a
        lda O_DOOR,x
        cmp #$ff
        beq @nodoor
        cmp #$fe
        bne @go
        lda #<msg_no_room
        sta ptr0
        lda #>msg_no_room
        sta ptr0+1
        jmp say
@go:    sta pend_room
        lda O_DMARK,x
        sta pend_marker
        lda #SFX_DOOR           ; every door of the house (room.gd:98)
        jmp sfx_start
@nodoor:
        jmp do_action
@insp:  ldx ev_a
        lda O_INSPH,x
        beq @name
        sta ptr0+1
        lda O_INSPL,x
        sta ptr0
        jmp say
@name:  lda O_NAMEL,x
        sta ptr0
        lda O_NAMEH,x
        sta ptr0+1
        jmp say
@int:   lda #PHR_INTERACT_N
        jsr random_mod
        asl
        tax
        lda phr_interact,x
        sta ptr0
        lda phr_interact+1,x
        sta ptr0+1
        jmp say
@use:   lda ev_b
        cmp #$fe
        bne @comb
        lda ev_a
        tax
        lda item_dl,x
        sta ptr0
        lda item_dh,x
        sta ptr0+1
        jmp say
@comb:  lda #PHR_COMBINE_N
        jsr random_mod
        asl
        tax
        lda phr_combine,x
        sta ptr0
        lda phr_combine+1,x
        sta ptr0+1
        jmp say

; A = n -> A = random 0..n-1
random_mod:
        sta t0
        lda rnd
        asl
        asl
        clc
        adc rnd
        clc
        adc #17
        eor $d012
        sta rnd
@m:     cmp t0
        bcc @r
        sec
        sbc t0
        jmp @m
@r:     rts

; =====================================================================================
; tables
; =====================================================================================
.segment "RODATA"
more_glyph: .byte $00, $7e, $7e, $3c, $3c, $18, $18, $00
own_glyphs: .byte $66, $00, $66, $66, $66, $66, $3e, $00   ; small u with two dots
        .byte $f5, $57, $55, $00, $00, $00, $00, $00       ; TM
mode_ev: .byte EV_INSPECT, EV_INTERACT, EV_USE     ; walk_ev per mode
hl_x:                           ; sprite x of bar tile 0-12 (low byte)
.repeat 13, I
        .byte <(24 + 24*I)
.endrepeat
bitmask: .byte $80, $40, $20, $10, $08, $04, $02, $01
nb_off:  .byte 0, 1, 2, MAPW, MAPW+2, 2*MAPW, 2*MAPW+1, 2*MAPW+2   ; from cell-MAPW-1
nb_code: .byte 1, 2, 3, 4, 5, 6, 7, 8
nb_dx:   .byte $ff, 0, 1, $ff, 1, $ff, 0, 1
nb_dy:   .byte $ff, $ff, $ff, 0, 0, 1, 1, 1
step_dx: .byte 0, 1, 0, $ff, 1, $ff, 1, 0, $ff, 0
step_dy: .byte 0, 1, 1, 1, 0, 0, $ff, $ff, $ff, 0
set_lo:  .byte <(SPRBASE+64), <(SPRBASE+5*64)
set_hi:  .byte >(SPRBASE+64), >(SPRBASE+5*64)
set_slot: .byte 49, 53
mul40:   .byte 0, 40, 80, 120, 160
maprow_lo:
.repeat 46, r
        .byte <(WALKMAP + 1 + (r+1)*MAPW)
.endrepeat
maprow_hi:
.repeat 46, r
        .byte >(WALKMAP + 1 + (r+1)*MAPW)
.endrepeat
expandinv:                      ; 4 mask bits -> 4 pixel pairs, inverted
.repeat 16, n
        .byte <~(((n & 8) * 24) | ((n & 4) * 12) | ((n & 2) * 6) | ((n & 1) * 3))
.endrepeat
bmrow_lo:
.repeat 25, r
        .byte <(BITMAP + r*320)
.endrepeat
bmrow_hi:
.repeat 25, r
        .byte >(BITMAP + r*320)
.endrepeat
scrrow_lo:
.repeat 25, r
        .byte <(r*40)
.endrepeat
scrrow_hi:
.repeat 25, r
        .byte >(r*40)
.endrepeat
hw_pics:                        ; hw_init: source, destination, length for flash_read
        .word cursor_data, SPRBASE, 64
        .word cursor_outline, SPRBASE+9*64, 64
        .word hl_spr, SPRBASE+(HLSPR-48)*64, 128
        .assert fl_dst = fl_src+2 && fl_len = fl_src+4, error, "hw_pics"

; Global store (flash_read, GLOBSTORE): stays on the cartridge; the item tiles and the
; global texts from tools/build_game.py follow
.segment "GLOBAL"
; "Please be patient" (op_busy): 2x2 hires sprites, 256 bytes (tools/build_game.py)
label_spr:
        .include "label_spr.inc"
hl_spr:                         ; frame: upper part (rows 0-20), lower part (from row 3)
        .byte $ff, $ff, $ff, $ff, $ff, $ff
.repeat 19
        .byte $c0, $00, $03
.endrepeat
        .byte 0
.repeat 19
        .byte $c0, $00, $03
.endrepeat
        .byte $ff, $ff, $ff, $ff, $ff, $ff
cursor_data:
        .byte $00, $00, $00, $01, $80, $00, $01, $80, $00, $01, $80, $00, $01, $80, $00, $01
        .byte $80, $00, $00, $00, $00, $7c, $3e, $00, $7c, $3e, $00, $00, $00, $00, $01, $80
        .byte $00, $01, $80, $00, $01, $80, $00, $01, $80, $00, $01, $80, $00, $00, $00, $00
        .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
cursor_outline:
        .byte $03, $c0, $00, $03, $c0, $00, $03, $c0, $00, $03, $c0, $00, $03, $c0, $00, $03
        .byte $c0, $00, $ff, $ff, $00, $fe, $7f, $00, $fe, $7f, $00, $ff, $ff, $00, $03, $c0
        .byte $00, $03, $c0, $00, $03, $c0, $00, $03, $c0, $00, $03, $c0, $00, $03, $c0, $00
        .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
.segment "RODATA"

.include "game_data.s"
room_dir: .res NUM_ROOMS*2, 0   ; bank, page ($80-$bf) per room; patched by tools/make_crt.py
mg_dir:  .res NUM_MINIGAMES*2, 0 ; the same per mini-game (#28)
sfx_dir: .res 4, 0              ; the sound effect block (#71): bank, page, length
player_dir: .res 4, 0           ; the player sprite frames (#7): the same
player2_dir: .res 4, 0          ; the second set (#64)
fx_dir:  .res 4, 0              ; the byte code of all sound effects (#71): the same
hi_dir:  .res 4, 0              ; the engine code at HICODE_AT: the same
glob_dir: .res 4, 0             ; the global store: the same
fx_ent:  .res 4, 0              ; sfx_fetch: offsets of the effect and of the next one,
fx_rb:   .res 2, 0              ;    rb_bank/rb_page meanwhile,
fx_num:  .byte 0                ;    the effect
mg_cur:  .byte 0                ; the mini-game that is started
plr_set: .byte 0                ; the set of frames at PLRSPR (player_look)
player_ok: .byte 0              ; the frames are at PLRSPR (0 at boot and after a mini-game)
warm:    .byte 0                ; 1: `start` runs again for the main menu (to_menu)
say_hold: .byte 0               ; say: return with the text shown (op_busy)
mg_result: .byte 0              ; A at the end of the last mini-game (the dialog's answer)
room_dark: .byte 0              ; 1: the room is loaded but not shown yet (show_room)
sfx_on:  .byte 0                ; the block is at SFX_BASE (0 while a mini-game runs)

; Global game state (#9): one fixed 1 KB block at $6E00, not in the cartridge image,
; cleared at start. Everything a room script can change lives here, nothing per room.
; The build declares the names (scripts/state.py) and writes build/gen/state.txt.
.segment "STATE"
FLAGS:  .res NUM_FLAGS              ; one byte per flag, 0 or 1
VARS:   .res NUM_VARS               ; one byte per variable (states, counters)
OSTATE: .res NUM_OBJECT_IDS         ; per global object ID: owner bits + ST_INSPECTED
