; =====================================================================================
; Space-Wrex (#44): the lunar lander on the arcade machine of the recreation room.
; Port of godot/scenes/rooms/SpaceStationFloor2/LunarLander/lunarlander.gd.
;
; Land the rocket gently on the catch-arm of the tower. Points for the fuel left and a soft
; landing; SW_MEDAL points win the medal: the program sets WON_NASA_MEDAL and the ENTER event of
; the recreation room hands it out (scripts/station2.py). The hiscore is in WREX_HISCORE_LO/HI.
;
; Joystick (both ports): up or fire = main engine, left/right = steer. RUN/STOP = pause with the
; buttons Retry and Quit; up from there goes back to the flight. Down does nothing in flight: pulled
; by accident while steering, the pause looked like the end of the game (René's test).
;
; Hires bitmap: the original's picture in columns 10-29, rows 0-21; values left and right; the
; message in rows 22-24. Hires sprites on top of each other: 0-2 the catch-arm (its lights, grey,
; black), 3-5 the rocket (white, grey, black), 6 the flame. No IRQ: the loop waits for line 250, writes
; the sprites and the texts below the picture, then reads the joystick and moves the rocket.
;
; All numbers come from src/minigames/spacewrex.tune through tools/spacewrex_gfx.py, which also flies
; every start push in the arithmetic of `move` and checks that the medal can be won.
; ca65 -D WREX_DEBUG: the strongest push and the joystick of that flight; it must end with
; SW_WAY_SCORE points.
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.include "sfx_ids.inc"
.include "SpaceWrexDefs.inc"

M_READY = 0                 ; mode
M_FLY   = 1
M_PAUSE = 2
M_END   = 3
END_WAIT = 25               ; frames after the end in which fire does not count
COL_TITLE = $10
COL_TEXT  = $f0
COL_DIM   = $b0             ; the buttons' labels while they cannot be used
COL_SEL   = $1b
FUEL0     = 100 * 256
PIC_COL   = 10
BTN_COL   = 31
SPR_DX    = 102             ; place in the original's picture -> sprite registers
SPR_DY    = 50 - SW_BIAS

tp      = MG_ZP_FREE        ; bmtext.inc
gl      = MG_ZP_FREE+2
bp      = MG_ZP_FREE+4
sp_     = MG_ZP_FREE+6
col     = MG_ZP_FREE+8
row     = MG_ZP_FREE+9
colour  = MG_ZP_FREE+10
len     = MG_ZP_FREE+11
cnt     = MG_ZP_FREE+12
p       = MG_ZP_FREE+14
q       = MG_ZP_FREE+16
i       = MG_ZP_FREE+18
j       = MG_ZP_FREE+19
; $40-$6f: free too (the engine's zero page is saved)
mode    = $40
back    = $41               ; mode the pause goes back to
sel     = $42               ; button: 0 Retry, 1 Quit
won     = $43               ; 1: the medal was won just now: fire leaves
joy     = $44
jold    = $45
jnew    = $46               ; directions that were not held in the last frame
fire    = $47               ; 1: new press
stop    = $48               ; not 0: RUN/STOP was pressed just now
stopold = $49
deaf    = $4a               ; 1: the stick does not steer until it was centred
wait    = $4b
frame   = $4c
th      = $4d               ; 1: an engine runs
thold   = $4e
px_     = $50               ; place, 3 bytes: 1/65536, 1/256, pixel
py_     = $53               ; (+SW_BIAS)
vx      = $56               ; speed per frame, 3 bytes, signed
vy      = $59
fuel    = $5c               ; 1/256 percent
fshown  = $5e
status  = $5f
stshown = $60
score   = $61
num     = $63
crash   = $65               ; 1: the rocket is a wreck
flamec  = $66
blinkc  = $67
way     = $68               ; WREX_DEBUG: frame of the flight

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d010
        sta $d017
        sta $d01d
        sta $d01c
        sta $d01b
        sta $d020
        sta $d021
        lda #$0b
        sta $d011
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        jsr bm_clear
        ldx #0
@spr:   lda sw_sprites,x
        sta $cc00,x
        lda sw_sprites+$100,x
        sta $cd00,x
        lda sw_sprites+$200,x
        sta $ce00,x
        inx
        bne @spr
        .assert SW_NSPR = 12, error, "three pages of sprites"
        lda #$ff                ; what is held down now does not count
        sta jold
        sta stopold

; ------------------------------------------------------------------ the page -----------
        lda #<sw_page
        sta p
        lda #>sw_page
        sta p+1
        lda #COL_TITLE
        sta colour
@line:  ldy #0
        lda (p),y
        bmi @shown
        sta row
        iny
        lda (p),y
        sta col
        iny
        lda (p),y
        sta len
        lda p
        clc
        adc #3
        sta tp
        lda p+1
        adc #0
        sta tp+1
        lda tp
        clc
        adc len
        sta p
        lda tp+1
        adc #0
        sta p+1
        jsr bm_print
        lda #COL_TEXT
        sta colour
        bne @line
@shown: jsr MG_WAITFRAME
        lda #$3b
        sta $d011
@page:  jsr MG_WAITFRAME
        inc frame
        jsr input
        lda stop
        beq :+
        jmp leave
:       lda fire
        beq @page

; ------------------------------------------------------------------ the machine --------
        lda #$0b
        sta $d011
        jsr MG_WAITFRAME
        jsr bm_clear
        jsr draw_screen
        jsr hw_sprites
        jsr new_game
        jsr MG_WAITFRAME
        jsr show_sprites
        lda #$3b
        sta $d011

loop:   jsr MG_WAITFRAME
        jsr show_sprites        ; at once, below the picture
        jsr show_values
        inc frame
        jsr input
        ldx mode
        lda mode_lo,x
        sta p
        lda mode_hi,x
        sta p+1
        jsr @go
        jmp loop
@go:    jmp (p)

.pushseg
.segment "RODATA"
mode_lo: .byte <m_ready, <m_fly, <m_pause, <m_end
mode_hi: .byte >m_ready, >m_fly, >m_pause, >m_end
.popseg

; Joystick and RUN/STOP -> joy, jnew, fire, stop
input:  jsr MG_READJOY
        sta joy
        lda #0
        rol
        sta fire
        lda jold
        eor #$ff
        and joy
        sta jnew
        lda joy
        sta jold
        lda #$7f                ; the keyboard column of RUN/STOP; its line is no joystick line
        sta $dc00
        lda $dc01
        ldx #$ff
        stx $dc00
        eor #$ff
        and #$80
        tax
        eor stopold
        stx stopold
        and stopold
        sta stop
        rts

; ------------------------------------------------------------------ modes --------------
m_ready:
        jsr want_pause
        bcs @pause
        lda fire
        beq @r
        lda #1                  ; the fire that starts is not the engine
        sta deaf
.ifdef WREX_DEBUG
        lda #0
        sta way
        sta way+1
        lda #63
.else
        lda frame               ; as random as the player's finger
.endif
        and #63
        tax
        lda sw_push_lo,x
        sta vx
        lda sw_push_mi,x
        sta vx+1
        lda sw_push_hi,x
        sta vx+2
        lda #M_FLY
        sta mode
        lda #MSG_NONE
        jmp message
@pause: jmp pause
@r:     rts

m_fly:  jsr want_pause
        bcs @pause
.ifdef WREX_DEBUG
        lda #<sw_way
        clc
        adc way
        sta p
        lda #>sw_way
        adc way+1
        sta p+1
        ldy #0
        lda (p),y
        sta joy
        inc way
        bne :+
        inc way+1
:       jmp move
.else
        lda deaf
        beq @go
        lda joy
        beq @c
        lda #0                  ; still held
        sta joy
        beq @go
@c:     sta deaf
@go:    jmp move
.endif
@pause: ; fall through

; The rocket stops where it is
pause:  lda mode
        sta back
        lda #M_PAUSE
        sta mode
        lda #0
        sta th
        sta sel
        jsr engine_sound
        lda #MSG_PAUSE
        jsr message
        jmp buttons

; C = 1: RUN/STOP
want_pause:
        lda stop
        cmp #1
        rts

m_pause:
        lda stop
        bne leave1
        lda jnew
        lsr
        bcc @menu
        lda sel
        bne @menu
        lda back                ; up from Retry: go on
        sta mode
        lda #1
        sta deaf
        jsr buttons
        ldx back
        lda back_msg,x
        jmp message
@menu:  jmp menu

m_end:  lda wait
        beq @go
        dec wait
        rts
@go:    lda stop
        bne leave1
        lda won
        beq menu
        lda fire
        bne leave1
        rts

; The two buttons
menu:   lda jnew
        lsr
        bcc @d
        lda #0
        beq @s
@d:     lsr
        bcc @f
        lda #1
@s:     cmp sel
        beq @f
        sta sel
        jsr buttons
@f:     lda fire
        beq @r
        lda sel
        bne leave1
        jmp new_game
@r:     rts

leave1: pla                     ; the caller is the loop
        pla
leave:  lda #0
        sta $d015
        rts

.pushseg
.segment "RODATA"
back_msg: .byte MSG_START, MSG_NONE
.popseg

; ------------------------------------------------------------------ the flight ---------
.macro add24 dst, val           ; val: a constant
        lda dst
        clc
        adc #<(val)
        sta dst
        lda dst+1
        adc #>(val)
        sta dst+1
        lda dst+2
        adc #^(val)
        sta dst+2
.endmacro
.macro add24v dst, src
        lda dst
        clc
        adc src
        sta dst
        lda dst+1
        adc src+1
        sta dst+1
        lda dst+2
        adc src+2
        sta dst+2
.endmacro

; One frame, as Model in tools/spacewrex_gfx.py
move:   lda #0
        sta th
        add24 vy, SW_G
        lda joy
        and #$11
        beq @side
        jsr has_fuel
        beq @side
        add24 vy, ($1000000 - SW_UP)
        lda #<SW_FU
        ldx #>SW_FU
        jsr burn
@side:  lda joy
        and #$0c
        beq @fly
        jsr has_fuel
        beq @fly
        lda joy
        and #4
        beq @right
        add24 vx, ($1000000 - SW_SIDE)
        jmp @sb
@right: add24 vx, SW_SIDE
@sb:    lda #<SW_FS
        ldx #>SW_FS
        jsr burn
@fly:   add24v py_, vy
        add24v px_, vx
        ; the borders
        lda px_+2
        cmp #SW_XMIN
        bcs :+
        ldx #SW_XMIN
        jsr side_wall
:       lda px_+2
        cmp #SW_XMAX+1
        bcc :+
        ldx #SW_XMAX
        jsr side_wall
:       lda py_+2
        cmp #SW_YMIN
        bcs :+
        lda #SW_YMIN
        sta py_+2
        lda #0
        sta py_
        sta py_+1
        sta vy
        sta vy+1
        sta vy+2
:       jsr engine_sound
        ; fast or slow
        ldx #STAT_FAST
        lda vy+2
        bne :+                  ; (upwards counts as too fast, as in the original)
        lda vy+1
        cmp #SW_GENTLE
        bcs :+
        ldx #STAT_OK
:       stx status
        ; the catch-arm
        lda py_+2
        cmp #SW_ARM_T
        bcc @r
        cmp #SW_ARM_B
        bcs @ground
        lda px_+2
        cmp #SW_ARM_L
        bcc @r
        cmp #SW_ARM_R
        bcs @r
        cpx #STAT_OK
        beq landed
        lda #MSG_TOOFAST        ; the status stays TOO FAST.
        bne wreck
@ground:
        cmp #SW_GROUND
        bcc @r
        lda #STAT_CRASHED
        sta status
        lda #MSG_CRASHED
        bne wreck
@r:     rts

side_wall:
        stx px_+2
        lda #0
        sta px_
        sta px_+1
        sta vx
        sta vx+1
        sta vx+2
        rts

; Z = 0: there is fuel
has_fuel:
        lda fuel
        ora fuel+1
        rts

; A/X = fuel for one frame
burn:   sta num
        stx num+1
        inc th
        lda fuel
        sec
        sbc num
        sta fuel
        lda fuel+1
        sbc num+1
        sta fuel+1
        bcs @r
        lda #0
        sta fuel
        sta fuel+1
@r:     rts

wreck:  pha
        lda #1
        sta crash
        jsr the_end
        pla
        jsr message
        lda #SFX_CRASH
        jmp MG_SFX

; Down on the arm: points
landed: lda #STAT_LANDED
        sta status
        ldx fuel+1
        ldy vy+1
        lda sw_fp_lo,x
        clc
        adc sw_bo_lo,y
        sta score
        lda sw_fp_hi,x
        adc sw_bo_hi,y
        sta score+1
        lda #SW_LAND_X
        sta px_+2
        lda #SW_LAND_Y
        sta py_+2
        jsr show_score
        ldx #VAR_WREX_HISCORE_LO
        jsr MG_GETVAR
        sta num
        ldx #VAR_WREX_HISCORE_HI
        jsr MG_GETVAR
        sta num+1
        lda num
        cmp score
        lda num+1
        sbc score+1
        bcs @old
        ldx #VAR_WREX_HISCORE_LO
        lda score
        jsr MG_SETVAR
        ldx #VAR_WREX_HISCORE_HI
        lda score+1
        jsr MG_SETVAR
        jsr show_hiscore
@old:   jsr the_end
        lda score
        cmp #<SW_MEDAL
        lda score+1
        sbc #>SW_MEDAL
        lda #MSG_DONE
        bcc @say
        ldx #FLAG_WON_NASA_MEDAL
        jsr MG_GETFLAG
        cmp #0
        bne @again
        lda #1
        sta won
        sta sel                 ; the only way is out
        ldx #FLAG_WON_NASA_MEDAL
        jsr MG_SETFLAG
        jsr buttons
        lda #MSG_WON
        jsr message
        lda #SFX_WINMEDAL
        jmp MG_SFX
@again: lda #MSG_AGAIN
@say:   jsr message
        lda #SFX_LANDED
        jmp MG_SFX

; The flight is over: engine off, buttons on
the_end:
        lda #0
        sta th
        sta sel
        jsr engine_sound
        lda #M_END
        sta mode
        lda #END_WAIT
        sta wait
        jmp buttons

; The engine's noise follows th
engine_sound:
        lda th
        beq @off
        sta thold
        lda SFX_STATE
        bne @r
        lda #SFX_THRUST
        jmp MG_SFX
@off:   lda thold
        beq @r
        lda #0
        sta thold
        jmp SFX_STOP
@r:     rts

; Rocket back to the top, fuel full
new_game:
        ldx #thold-th
        lda #0
@z:     sta th,x
        dex
        bpl @z
        ldx #5
@v:     sta vx,x
        dex
        bpl @v
        sta won
        sta crash
        sta sel
        sta mode                ; M_READY
        .assert M_READY = 0 && STAT_READY = 0, error, "zero"
        sta status
        sta score
        sta score+1
        lda #<FUEL0
        sta fuel
        lda #>FUEL0
        sta fuel+1
        lda #$ff
        sta fshown
        sta stshown
        ldx #2
@p:     lda start_xy,x
        sta px_,x
        lda start_xy+3,x
        sta py_,x
        dex
        bpl @p
        jsr buttons
        lda #<sw_t_zero         ; "0000", as in the original
        ldx #>sw_t_zero
        jsr score_text
        lda #MSG_START
        jmp message

.pushseg
.segment "RODATA"
start_xy: .faraddr SW_X0, SW_Y0
.popseg

; ------------------------------------------------------------------ sprites ------------
hw_sprites:
        ldx #7
@c:     lda spr_col,x
        sta $d027,x
        dex
        bpl @c
        ldx #4
@a:     lda #SW_TOWER_X + SPR_DX
        sta $d000,x
        lda #SW_TOWER_Y + 50
        sta $d001,x
        dex
        dex
        bpl @a
        lda #SPR_ARM
        sta SCRBM+$3f9
        lda #SPR_ARM_B
        sta SCRBM+$3fa
        lda #0
        sta blinkc
        sta flamec
        rts

.pushseg
.segment "RODATA"
spr_col: .byte 1, 15, 0, 1, 15, 0, 1, 0
.popseg

show_sprites:
        lda crash
        bne @wreck
        lda px_+2
        clc
        adc #SPR_DX
        ldx py_+2
        ldy #SPR_ROCKET_W
        bne @set
@wreck: lda px_+2
        clc
        adc #SPR_DX - 7
        ldx #SW_CRASH_Y
        ldy #SPR_CRASH_W
@set:   sta $d006
        sta $d008
        sta $d00a
        sta $d00c
        txa
        clc
        adc #SPR_DY
        sta $d007
        sta $d009
        sta $d00b
        clc
        adc #19
        sta $d00d
        sty SCRBM+$3fb
        iny
        sty SCRBM+$3fc
        iny
        sty SCRBM+$3fd
        lda th                  ; the flame: 5 pictures a second
        cmp #1
        lda #$3f
        bcc :+
        ora #$40
:       sta $d015
        inc flamec
        lda flamec
        cmp #10
        bcc :+
        lda #0
        sta flamec
:       ldx #SPR_FLAME1
        cmp #5
        bcc :+
        inx
:       stx SCRBM+$3fe
        inc blinkc              ; the lights: 2 a second
        lda blinkc
        cmp #50
        bcc :+
        lda #0
        sta blinkc
:       ldx #SPR_LIGHT1
        cmp #25
        bcc :+
        inx
:       stx SCRBM+$3f8
        rts

; ------------------------------------------------------------------ texts --------------
; Fuel and status, when they changed
show_values:
        lda fuel+1
        cmp fshown
        beq @st
        sta fshown
        sta num
        lda #0
        sta num+1
        jsr digits              ; -> five characters, blanks in front
        lda #'%'
        sta numbuf+5
        lda #<(numbuf+2)
        sta tp
        lda #>(numbuf+2)
        sta tp+1
        lda #COL_TEXT
        ldx #2
        ldy #5
        jsr at
        lda #4
        sta len
        jsr bm_print
@st:    ldx status
        cpx stshown
        beq @r
        stx stshown
        lda sw_status_lo,x
        sta tp
        lda sw_status_hi,x
        sta tp+1
        lda sw_status_col,x
        ldx #6
        ldy #0
        jsr at
        lda #ST_WIDTH
        sta len
        jmp bm_print
@r:     rts

; A = colour, X = row, Y = column
at:     sta colour
        stx row
        sty col
        rts

; num -> numbuf: five digits, blanks in front
digits: ldx #0                  ; X: place
        ldy #0                  ; Y: 0 while only zeros came
@d:     lda #'0'
        sta i
@s:     lda num
        sec
        sbc ten_lo,x
        sta j
        lda num+1
        sbc ten_hi,x
        bcc @put
        sta num+1
        lda j
        sta num
        inc i
        bne @s
@put:   lda i
        cmp #'0'
        bne @dig
        cpy #0
        bne @dig
        cpx #4                  ; the last digit always
        beq @dig
        lda #' '
        bne @w
@dig:   iny
@w:     sta numbuf,x
        inx
        cpx #5
        bne @d
        rts

.pushseg
.segment "RODATA"
ten_lo: .byte <10000, <1000, <100, <10, 1
ten_hi: .byte >10000, >1000, >100, >10, 0
.popseg

show_score:
        lda score
        ldx score+1
        jsr left_number
        lda #<numbuf
        ldx #>numbuf
score_text:
        ldy #2
val_text:
        sta tp
        stx tp+1
        tya
        tax
        lda #COL_TEXT
        ldy #BTN_COL
        jsr at
        lda #5
        sta len
        jmp bm_print

show_hiscore:
        ldx #VAR_WREX_HISCORE_HI
        jsr MG_GETVAR
        pha
        ldx #VAR_WREX_HISCORE_LO
        jsr MG_GETVAR
        sta num
        pla
        tax
        lda num
        jsr left_number
        lda #<numbuf
        ldx #>numbuf
        ldy #6
        bne val_text

; A/X = number -> numbuf, left-aligned, blanks behind
left_number:
        sta num
        stx num+1
        jsr digits
@l:     lda numbuf
        cmp #' '
        bne @r
        ldx #0
@m:     lda numbuf+1,x
        sta numbuf,x
        inx
        cpx #4
        bne @m
        lda #' '
        sta numbuf+4
        bne @l
@r:     rts

; A = message -> rows 22-24
message:
        tax
        lda sw_msg_lo,x
        sta tp
        lda sw_msg_hi,x
        sta tp+1
        lda #22
        sta i
@r:     lda #COL_TITLE
        ldx i
        ldy #0
        jsr at
        lda #40
        sta len
        jsr bm_print
        lda tp
        clc
        adc #40
        sta tp
        bcc :+
        inc tp+1
:       inc i
        lda i
        cmp #25
        bne @r
        rts

; The labels of the buttons: the chosen one lit, both dark while they cannot be used
buttons:
        ldx #1
@b:     stx i
        ldy #COL_DIM
        lda mode
        cmp #M_PAUSE
        bcc @c
        ldy #COL_TEXT
        cpx sel
        bne @o
        ldy #COL_SEL
        bne @c
@o:     lda won                 ; after the medal only Quit
        beq @c
        ldy #COL_DIM
@c:     sty colour
        lda btn_row,x
        sta row
        lda #BTN_COL + 4
        sta col
        lda btn_lo,x
        sta tp
        lda btn_hi,x
        sta tp+1
        lda #5
        sta len
        jsr bm_print
        ldx i
        dex
        bpl @b
        rts

.pushseg
.segment "RODATA"
btn_row: .byte 13, 17
btn_lo: .byte <sw_t_retry, <sw_t_quit
btn_hi: .byte >sw_t_retry, >sw_t_quit
.popseg

; ------------------------------------------------------------------ the picture --------
; Copies cells: picture data (8 bytes per cell, row by row) and their colours
draw_screen:
        ldx #0
@pic:   stx i
        lda blk_src,x
        sta p
        lda blk_src+1,x
        sta p+1
        lda blk_scr,x
        sta q
        lda blk_scr+1,x
        sta q+1
        lda blk_pos,x           ; column, row
        sta col
        lda blk_pos+1,x
        sta row
        lda blk_size,x          ; cells per row, rows
        sta len
        lda blk_size+1,x
        sta cnt
        jsr block
        ldx i
        inx
        inx
        cpx #6
        bne @pic
        ldx #0                  ; the four names of the values, RUN/STOP below Quit
@t:     stx i
        lda lab_lo,x
        sta tp
        lda lab_hi,x
        sta tp+1
        lda lab_len,x
        sta len
        lda lab_col,x
        tay
        lda lab_row,x
        tax
        lda #COL_TITLE
        jsr at
        jsr bm_print
        ldx i
        inx
        cpx #5
        bne @t
        jmp show_hiscore

block:  ldx row
        lda scr_lo,x
        clc
        adc col
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        ldy #0
@c:     lda (q),y
        sta (sp_),y
        iny
        cpy len
        bne @c
        tya
        clc
        adc q
        sta q
        bcc :+
        inc q+1
:       lda #0                  ; bitmap = row start + col * 8
        sta bp+1
        lda col
        asl
        asl
        asl
        rol bp+1
        clc
        adc row_lo,x
        sta bp
        lda bp+1
        adc row_hi,x
        sta bp+1
        ldx len
@cell:  ldy #7
@b:     lda (p),y
        sta (bp),y
        dey
        bpl @b
        lda p
        clc
        adc #8
        sta p
        bcc :+
        inc p+1
:       lda bp
        clc
        adc #8
        sta bp
        bcc :+
        inc bp+1
:       dex
        bne @cell
        inc row
        dec cnt
        bne block
        rts

.pushseg
.segment "RODATA"
blk_src:  .word sw_pic_bm, sw_retry_bm, sw_quit_bm
blk_scr:  .word sw_pic_scr, sw_retry_scr, sw_quit_scr
blk_pos:  .byte PIC_COL, 0, BTN_COL, 12, BTN_COL, 16
blk_size: .byte SW_COLS, SW_ROWS, 3, 3, 3, 3
lab_lo:   .byte <sw_t_fuel, <sw_t_status, <sw_t_score, <sw_t_hiscore, <sw_t_stop
lab_hi:   .byte >sw_t_fuel, >sw_t_status, >sw_t_score, >sw_t_hiscore, >sw_t_stop
lab_len:  .byte 4, 6, 5, 7, 8
lab_col:  .byte 5, 3, BTN_COL, BTN_COL, BTN_COL
lab_row:  .byte 1, 5, 1, 5, 19
.include "SpaceWrex.inc"
.popseg

.include "bmtext.inc"

.segment "DATA"
mg_end:

.segment "BSS"
numbuf: .res 6
bss_end:
        .assert bss_end <= MG_INV, lderror, "Space-Wrex: too long"
