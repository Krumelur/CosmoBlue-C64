; =====================================================================================
; Teleporter calibration (#56, #103): the console in the station's teleporter room.
; Port of godot/scenes/rooms/Moon/TeleporterMiniGame/teleporter_mini_game.gd.
;
; Keep the sluggish crosshair on the Moon until the target lock is at 100 %, within 30 seconds. Sets
; SPACE_STATION_TELEPORTER_STATUS to SUCCESS or FAILED; leaving early does not change it. The ENTER
; event of the teleporter room does the rest, and the console starts a new attempt
; (scripts/station3.py).
;
; Joystick (both ports): pushes the crosshair in 8 directions. Fire twice or RUN/STOP = Quit.
;
; Hires bitmap: the star field in columns 12-31, rows 1-20; values and control pad left of it, the
; Quit button right, the message in rows 22-24. The Moon wobbles in the bitmap: 6 x 6 cells, one picture
; per place. The crosshair is all 8 sprites, multicolor: 0-3 the horizontal line (x-expanded), 4-7 the
; vertical one (y-expanded). No IRQ: the loop waits for line 250, writes sprites and pictures
; before the beam is there, then reads the joystick and moves the crosshair.
;
; All numbers come from src/minigames/calibration.tune through tools/calibration_gfx.py, which plays
; every start in the arithmetic of `play` and checks that it can be won.
; ca65 -D CALIB_DEBUG: start 0 with the joystick of that attempt; it must be won after
; CA_WAY_FRAMES frames (`frames`).
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.include "sfx_ids.inc"
.include "CalibrationDefs.inc"

M_INTRO = 0                 ; mode
M_PLAY  = 1
M_END   = 2
ST_FAILED  = 1              ; values of SPACE_STATION_TELEPORTER_STATUS (scripts/state.py)
ST_SUCCESS = 2
END_WAIT  = 25              ; frames in which fire does not count: at the start and after the end
SURE_WAIT = 100             ; frames in which a second fire leaves
COL_TITLE = $10
COL_TEXT  = $f0
COL_DIM   = $b0
COL_SEL   = $1b
FIELD_COL = 12
FIELD_ROW = 1
PAD_COL   = 3
PAD_ROW   = 14
BTN_COL   = 34
BTN_ROW   = 16
CENTRE_X  = 24 + FIELD_COL*8 + 80       ; the field's centre in sprite registers
CENTRE_Y  = 50 + FIELD_ROW*8 + 80
SPRITE0   = 48
CA_HI     = $8000           ; the pictures from the cartridge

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
i       = MG_ZP_FREE+16
; $40-$7f: free too (the engine's zero page is saved)
mode    = $40
page    = $41
joy     = $42
fire    = $43               ; 1: new press
stop    = $44               ; 1: RUN/STOP was pressed just now
stopold = $45
wait    = $46
sure    = $47               ; frames left for the second fire
seed    = $48
rnd     = $49               ; word
vx      = $4b               ; speed, 1/32768 pixel per frame, word
vy      = $4d
px_     = $4f               ; place from the centre: 1/65536, 1/256, pixel (signed)
py_     = $52
nx      = $55               ; the next place
ny      = $58
jt      = $5b               ; frames until the next push
inside  = $5c               ; 1: on the Moon
lock    = $5d               ; 1/256 percent, word
left    = $5f               ; frames left, word
secf    = $61               ; frames left of the second that is shown
secs    = $62
tshown  = $63
lshown  = $64
pshown  = $65               ; picture of the knob
mpos    = $66               ; place in ca_path, frames left there
mleft   = $67
mshown  = $68
tone    = $69               ; 1: the tracking sound runs
ma      = $6a               ; mul, scale
mb      = $6b
mr      = $6c               ; word
sgn     = $6e
dot     = $6f               ; word
t       = $71               ; word
frames  = $73               ; frames played, word
mnow    = $75               ; picture of the Moon
numbuf  = $76               ; 6 bytes

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d01b
        sta $d020
        sta $d021
        lda #$0b
        sta $d011
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        lda #<ca_big            ; the pictures of the Moon and the knob
        sta MG_ZP_FLSRC
        lda #>ca_big
        sta MG_ZP_FLSRC+1
        lda #<CA_HI
        sta MG_ZP_FLDST
        lda #>CA_HI
        sta MG_ZP_FLDST+1
        lda #<CA_BIG
        sta MG_ZP_FLLEN
        lda #>CA_BIG
        sta MG_ZP_FLLEN+1
        jsr MG_FLASH_READ
        ldx #0
@spr:   lda ca_sprites,x
        sta $c000 + SPRITE0*64,x
        lda ca_sprites+$100,x
        sta $c100 + SPRITE0*64,x
        inx
        bne @spr
        jsr bm_clear
        jsr draw_screen
        jsr hw_sprites
        ldx #frames+1-mode
        lda #0
@z:     sta mode,x              ; M_INTRO, page 0, ...
        dex
        bpl @z
        .assert M_INTRO = 0, error, "zero"
        lda #$ff                ; what is held down now does not count
        sta stopold
        sta tshown
        sta lshown
        sta pshown
        sta mshown
        lda #END_WAIT
        sta wait
        lda #1
        sta mleft
        lda #CA_X0
        sta px_+2
        lda #CA_Y0
        sta py_+2
        lda #CA_TIME
        sta secs
        lda #0
        jsr message
        jsr move_moon
        jsr MG_WAITFRAME
        jsr show_crosshair
        jsr show_moon
        jsr show_pad
        jsr show_values
        jsr MG_WAITFRAME
        lda #$ff
        sta $d015
        lda #$3b
        sta $d011

loop:   jsr MG_WAITFRAME
        jsr show_crosshair      ; at once, below the picture; the rest before the beam gets there:
        lda mnow                ; the Moon and the knob each take about 80 lines, so the knob
        eor mshown              ; waits a frame when the Moon moves
        pha
        jsr show_moon
        jsr show_values
        pla
        bne :+
        jsr show_pad
:
        jsr move_moon
        inc seed
        jsr input
        lda stop
        bne leave
        ldx mode
        beq @intro
        dex
        beq @play
        jsr m_end
        jmp loop
@intro: jsr m_intro
        jmp loop
@play:  jsr m_play
        jmp loop

leave1: pla                     ; the caller is the loop
        pla
leave:  lda #0
        sta $d015
        rts

; Joystick and RUN/STOP -> joy, fire, stop
input:  jsr MG_READJOY
        sta joy
        lda #0
        rol
        sta fire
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
        lda wait                ; fire does not count yet
        beq @r
        dec wait
        lda #0
        sta fire
@r:     rts

; ------------------------------------------------------------------ modes --------------
m_intro:
        lda #0                  ; the knob stands still
        sta joy
        lda fire
        beq @r
        inc page
        lda page
        cmp #CA_PAGES
        beq new_game
        jmp message
@r:     rts

new_game:
.ifdef CALIB_DEBUG
        lda #0
.else
        lda seed                ; as random as the player's finger
        and #CA_STARTS-1
.endif
        sta rnd
        lda #$a5
        sta rnd+1
        jsr random
        and #63
        tax
        lda ca_push_lo,x
        sta vx
        lda ca_push_hi,x
        sta vx+1
        jsr random
        and #63
        tax
        lda ca_push_lo,x
        sta vy
        lda ca_push_hi,x
        sta vy+1
        jsr random
        and #63
        tax
        lda ca_every,x
        sta jt
        lda #$80                ; the middle of the pixel
        sta px_+1
        sta py_+1
        lda #<CA_FRAMES
        sta left
        lda #>CA_FRAMES
        sta left+1
        lda #1
        sta secf
        lda #M_PLAY
        sta mode
        lda #MSG_PLAY
        jmp message

m_end:  lda #0
        sta joy
        lda fire
        beq :+
        jmp leave1
:       rts

m_play: lda sure                ; the Quit button: a second fire while it is lit
        beq @no
        lda fire
        beq :+
        jmp leave1
:       dec sure
        bne @go
        lda #MSG_PLAY
        bne @btn
@no:    lda fire
        beq @go
        lda #SURE_WAIT
        sta sure
        lda #MSG_SURE
@btn:   jsr message
        jsr button
@go:
.ifdef CALIB_DEBUG
        lda #<ca_way
        clc
        adc frames
        sta p
        lda #>ca_way
        adc frames+1
        sta p+1
        ldy #0
        lda (p),y
        sta joy
.endif
        jsr play
        inc frames
        bne :+
        inc frames+1
:       dec secf                ; whole seconds, rounded down as in the original
        bne @t
        lda #50
        sta secf
        dec secs
@t:     lda left
        bne :+
        dec left+1
:       dec left
        lda lock+1
        cmp #100
        bcs @won
        lda left
        ora left+1
        beq @lost
        rts
@won:   jsr the_end
        ldx #VAR_SPACE_STATION_TELEPORTER_STATUS
        lda #ST_SUCCESS
        jsr MG_SETVAR
        lda #MSG_WON
        jsr message
        lda #SFX_CORRECT
        jmp MG_SFX
@lost:  jsr the_end
        ldx #VAR_SPACE_STATION_TELEPORTER_STATUS
        lda #ST_FAILED
        jsr MG_SETVAR
        lda #0
        sta lock
        sta lock+1
        sta secs
        lda #MSG_LOST
        jmp message

the_end:
        lda #M_END
        sta mode
        lda #END_WAIT
        sta wait
        lda #0
        sta sure
        sta joy
        jsr button
        jmp tone_off

; ------------------------------------------------------------------ one frame ----------
; As Play.step in tools/calibration_gfx.py
play:   dec jt
        bne @stick
        jsr random              ; a push
        and #63
        tax
        lda vx
        clc
        adc ca_jx_lo,x
        sta vx
        lda vx+1
        adc ca_jx_hi,x
        sta vx+1
        lda vy
        clc
        adc ca_jy_lo,x
        sta vy
        lda vy+1
        adc ca_jy_hi,x
        sta vy+1
        jsr random
        and #63
        tax
        lda ca_every,x
        sta jt
@stick: ldx #vy
        lda joy
        lsr
        bcc :+
        jsr thrust_neg
:       lsr
        bcc :+
        jsr thrust_pos
:       ldx #vx
        lsr
        bcc :+
        jsr thrust_neg
:       lsr
        bcc @cap
        jsr thrust_pos
@cap:   lda vy+1                ; not too fast: |v| down in small steps
        ldy vy
        jsr absval
        tay
        lda vx+1
        ldx vx
        jsr absval_x
        tax
        jsr squares
        lda t
        cmp #<(CA_CAP2+1)
        lda t+1
        sbc #>(CA_CAP2+1)
        bcc @move
        lda #240
        jsr scale_both
        jmp @cap
@move:  ldx #0                  ; nx, ny = place + 2 * speed
        ldy #0
@add:   lda vx,y
        asl
        sta t
        lda vx+1,y
        rol
        sta t+1
        lda #0
        bcc :+
        lda #$ff
:       sta sgn
        lda px_,x
        clc
        adc t
        sta nx,x
        lda px_+1,x
        adc t+1
        sta nx+1,x
        lda px_+2,x
        adc sgn
        sta nx+2,x
        inx
        inx
        inx
        iny
        iny
        cpy #4
        bne @add
        lda ny+2
        jsr absb
        tay
        lda nx+2
        jsr absb
        tax
        jsr squares
        lda t
        cmp #<(CA_LIMIT2+1)
        lda t+1
        sbc #>(CA_LIMIT2+1)
        bcs @rim
        ldx #5
@take:  lda nx,x
        sta px_,x
        dex
        bpl @take
        bmi @lock
@rim:   jsr bounce
@lock:  lda py_+2
        jsr absb
        tay
        lda px_+2
        jsr absb
        tax
        jsr squares
        ldx #0
        lda t
        cmp #<(CA_LOCK2+1)
        lda t+1
        sbc #>(CA_LOCK2+1)
        bcs :+
        inx
:       stx inside
        txa
        beq @off
        lda lock
        clc
        adc #<CA_GAIN
        sta lock
        lda lock+1
        adc #>CA_GAIN
        sta lock+1
        cmp #100
        bcc @tone
        lda #100
        sta lock+1
        lda #0
        sta lock
@tone:  lda SFX_STATE           ; a steady signal while the beam is on the Moon
        bne play_r
        lda #1
        sta tone
        lda #SFX_TRACKING
        jmp MG_SFX
@off:   lda lock
        sec
        sbc #<CA_LOSS
        sta lock
        lda lock+1
        sbc #>CA_LOSS
        sta lock+1
        bcs tone_off
        lda #0
        sta lock
        sta lock+1
tone_off:
        lda tone
        beq @r
        lda #0
        sta tone
        jmp SFX_STOP
@r:
play_r: rts

; X = zero page address of a speed; A is kept
thrust_neg:
        pha
        lda $00,x
        sec
        sbc #<CA_THRUST
        sta $00,x
        lda $01,x
        sbc #>CA_THRUST
        sta $01,x
        pla
        rts
thrust_pos:
        pha
        lda $00,x
        clc
        adc #<CA_THRUST
        sta $00,x
        lda $01,x
        adc #>CA_THRUST
        sta $01,x
        pla
        rts

; A = high byte, Y (absval) or X (absval_x) = low byte of a speed -> A = high byte of its amount
absval_x:
        cmp #0
        bpl absr
        eor #$ff
        cpx #0
        beq absi
        rts
absval: cmp #0
        bpl absr
        eor #$ff
        cpy #0
        bne absr
absi:   clc
        adc #1
absr:   rts

; A = signed -> its amount
absb:   cmp #0
        bpl absr
        eor #$ff
        bcs absi                ; (always: C = 1 from cmp #0)

; t = X * X + Y * Y (0-127)
squares:
        lda ca_sq_lo,x
        clc
        adc ca_sq_lo,y
        sta t
        lda ca_sq_hi,x
        adc ca_sq_hi,y
        sta t+1
        rts

; The rim: the place stays, the speed is mirrored and gets smaller
bounce: lda vx+1                ; dot = v / 256 * place (both signed)
        ldx px_+2
        jsr smul
        lda mr
        sta dot
        lda mr+1
        sta dot+1
        lda vy+1
        ldx py_+2
        jsr smul
        lda dot
        clc
        adc mr
        sta dot
        lda dot+1
        adc mr+1
        bmi @slow               ; on the way back already
        lsr                     ; / 8
        ror dot
        lsr
        ror dot
        lsr
        ror dot
        .assert CA_LIMIT2 < 1024, error, "dot / 8 is a byte"
        ldx px_+2
        ldy #0
        jsr @mirror
        ldx py_+2
        ldy #2
        jsr @mirror
@slow:  lda #CA_BOUNCE
        jmp scale_both
; v(Y) -= dot * ca_mirror[|X|], with the sign of X
@mirror:
        stx sgn
        txa
        jsr absb
        tax
        lda ca_mirror,x
        ldx dot
        jsr mul
        bit sgn
        bmi @plus
        lda vx,y
        sec
        sbc mr
        sta vx,y
        lda vx+1,y
        sbc mr+1
        sta vx+1,y
        rts
@plus:  lda vx,y
        clc
        adc mr
        sta vx,y
        lda vx+1,y
        adc mr+1
        sta vx+1,y
        rts

; mr = A * X, unsigned (Y kept)
mul:    sta ma
        stx mb
        lda #0
        sta mr
        ldx #8
@l:     lsr ma
        bcc :+
        clc
        adc mb
:       ror
        ror mr
        dex
        bne @l
        sta mr+1
        rts

; mr = A * X, signed
smul:   sta sgn
        jsr absb
        sta ma
        txa
        eor sgn
        sta sgn
        txa
        jsr absb
        tax
        lda ma
        jsr mul
        bit sgn
        bpl @r
        lda #0
        sec
        sbc mr
        sta mr
        lda #0
        sbc mr+1
        sta mr+1
@r:     rts

; vx, vy = v * A / 256, towards 0
scale_both:
        sta i
        ldy #0
        jsr scale
        ldy #2
scale:  lda vx+1,y
        sta sgn
        bpl @pos
        jsr @neg
@pos:   lda vx,y
        ldx i
        jsr mul
        lda mr+1
        sta t
        lda vx+1,y
        ldx i
        jsr mul
        lda mr
        clc
        adc t
        sta vx,y
        lda mr+1
        adc #0
        sta vx+1,y
        bit sgn
        bmi @neg
        rts
@neg:   lda #0
        sec
        sbc vx,y
        sta vx,y
        lda #0
        sbc vx+1,y
        sta vx+1,y
        rts

; -> A: 8 steps of a 16-bit shift register
random: ldx #8
@l:     lsr rnd+1
        ror rnd
        bcc :+
        lda rnd+1
        eor #$b4
        sta rnd+1
:       dex
        bne @l
        lda rnd
        rts

; ------------------------------------------------------------------ the picture --------
hw_sprites:
        ldx #7
@c:     lda #1
        sta $d027,x
        txa
        clc
        adc #SPRITE0
        sta SCRBM+$3f8,x
        dex
        bpl @c
        lda #$ff
        sta $d01c
        lda #$0f
        sta $d01d
        lda #$f0
        sta $d017
        lda #%00001000          ; the last piece of the horizontal line
        sta $d010
        ldx #3
@p:     txa
        asl
        tay
        lda line_x,x
        sta $d000,y
        lda line_y,x
        sta $d009,y
        dex
        bpl @p
        rts

.pushseg
.segment "RODATA"
line_x: .byte CENTRE_X-80, CENTRE_X-80+48, CENTRE_X-80+96, <(CENTRE_X-80+144)
line_y: .byte CENTRE_Y-80, CENTRE_Y-80+42, CENTRE_Y-80+84, CENTRE_Y-80+126
        .assert CENTRE_X-80+96 < 256 && CENTRE_X-80+144 > 255, error, "$d010"
.popseg

show_crosshair:
        lda py_+2
        clc
        adc #CENTRE_Y
        sta $d001
        sta $d003
        sta $d005
        sta $d007
        lda px_+2
        clc
        adc #CENTRE_X
        sta $d008
        sta $d00a
        sta $d00c
        sta $d00e
        ldx #14                 ; the lines are green on the Moon
        lda inside
        beq :+
        ldx #5
:       stx $d025
        rts

; The Moon's wobble: the next frame of ca_path
move_moon:
        dec mleft
        bne @r
        ldx mpos
        lda ca_path,x
        bne @n
        tax                     ; around again
        lda ca_path
@n:     sta mleft
        lda ca_path+1,x
        sta mnow
        inx
        inx
        stx mpos
@r:     rts

show_moon:
        ldx mnow
        cpx mshown
        beq @r
        stx mshown
        lda ca_moonat_lo,x
        sta p
        lda ca_moonat_hi,x
        sta p+1
        lda #FIELD_COL + CA_MOON_COL
        ldx #FIELD_ROW + CA_MOON_COL
        jmp block6
@r:     rts

; The knob where the stick is
show_pad:
        lda joy
        and #15
        tax
        lda ca_knob_of,x
        cmp pshown
        beq @r
        sta pshown
        tax
        lda ca_knobat_lo,x
        sta p
        lda ca_knobat_hi,x
        sta p+1
        lda #PAD_COL
        ldx #PAD_ROW
        jsr block6
        ldx #PAD_ROW            ; and its colours, behind the cells
@c:     lda scr_lo,x
        clc
        adc #PAD_COL
        sta bp
        lda scr_hi,x
        adc #0
        sta bp+1
        ldy #5
@b:     lda (p),y
        sta (bp),y
        dey
        bpl @b
        lda p
        clc
        adc #6
        sta p
        bcc :+
        inc p+1
:       inx
        cpx #PAD_ROW+6
        bne @c
@r:     rts

; 6 x 6 cells from p to column A, row X
block6: stx row
        asl                     ; column * 8
        asl
        asl
        sta t
        lda #0
        rol
        sta t+1
        lda #6
        sta cnt
@row:   ldx row
        lda row_lo,x
        clc
        adc t
        sta bp
        lda row_hi,x
        adc t+1
        sta bp+1
        ldy #47
@b:     lda (p),y
        sta (bp),y
        dey
        bpl @b
        lda p
        clc
        adc #48
        sta p
        bcc :+
        inc p+1
:       inc row
        dec cnt
        bne @row
        rts

; Time and lock, when they changed
show_values:
        lda secs
        cmp tshown
        beq @l
        sta tshown
        jsr digits
        lda #'0'
        sta numbuf
        lda #':'
        sta numbuf+1
        lda numbuf+3            ; "0:07"
        ora #'0'
        sta numbuf+2
        lda numbuf+4
        sta numbuf+3
        ldx #3
        jsr value
@l:     ldx lock+1
        lda lock                ; rounded
        bpl :+
        inx
:       cpx lshown
        bne :+
        rts
:       stx lshown
        txa
        jsr digits
        lda numbuf+2
        sta numbuf
        lda numbuf+3
        sta numbuf+1
        lda numbuf+4
        sta numbuf+2
        lda #'%'
        sta numbuf+3
        ldx #7
value:  lda #<numbuf            ; row X, right-aligned under the names
        sta tp
        lda #>numbuf
        sta tp+1
        lda #4
        sta len
        lda #COL_TEXT
        ldy #CA_L_LOCK - 4
        jsr at
        jmp bm_print

; A = 0-100 -> numbuf+2..4, blanks in front
digits: ldx #' '
        stx numbuf+2
        stx numbuf+3
        cmp #100
        bcc @t
        sbc #100
        ldx #'1'
        stx numbuf+2
        ldx #'0'
        stx numbuf+3
@t:     ldx #'0'
@s:     cmp #10
        bcc @o
        sbc #10                 ; (C = 1)
        inx
        bne @s
@o:     cpx #'0'
        beq :+
        stx numbuf+3
:       ora #'0'
        sta numbuf+4
        rts

; A = colour, X = row, Y = column
at:     sta colour
        stx row
        sty col
        rts

; A = message -> rows 22-24; the pages of the introduction with the triangle "more follows"
message:
        sta i
        tax
        lda ca_msg_lo,x
        sta tp
        lda ca_msg_hi,x
        sta tp+1
        ldx #22
@r:     ldy #COL_DIM            ; what the buttons do: dark, it is there all the time
        lda i
        cmp #MSG_PLAY
        beq :+
        ldy #COL_TITLE
:       tya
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
:       ldx row
        inx
        cpx #25
        bne @r
        lda i
        cmp #CA_PAGES-1
        bcs @e
        lda #<more
        sta tp
        lda #>more
        sta tp+1
        lda #1
        sta len
        lda #COL_TITLE
        ldx #24
        ldy #39
        jsr at
        jmp bm_print
@e:     rts

; The label of the Quit button: lit while the second fire leaves
button: ldx #COL_TEXT
        lda sure
        beq :+
        ldx #COL_SEL
:       stx colour
        lda #<ca_t_quit
        sta tp
        lda #>ca_t_quit
        sta tp+1
        lda #CA_L_QUIT
        sta len
        lda colour
        ldx #BTN_ROW + 3
        ldy #BTN_COL
        jsr at
        jmp bm_print

draw_screen:
        ldx #0                  ; the field: white on black
@fr:    stx i
        lda scr_lo + FIELD_ROW,x
        clc
        adc #FIELD_COL
        sta sp_
        lda scr_hi + FIELD_ROW,x
        adc #0
        sta sp_+1
        lda #$10
        ldy #CA_FIELD-1
@fc:    sta (sp_),y
        dey
        bpl @fc
        lda row_lo + FIELD_ROW,x
        clc
        adc #FIELD_COL*8
        sta bp
        lda row_hi + FIELD_ROW,x
        adc #0
        sta bp+1
        lda field_lo,x
        sta p
        lda field_hi,x
        sta p+1
        ldy #CA_FIELD*8-1
@fb:    lda (p),y
        sta (bp),y
        dey
        cpy #$ff
        bne @fb
        ldx i
        inx
        cpx #CA_FIELD
        bne @fr
        ldy #23                 ; the button
@b:     lda ca_quit_bm,y
        sta BITMAP + BTN_ROW*320 + BTN_COL*8,y
        lda ca_quit_bm+24,y
        sta BITMAP + (BTN_ROW+1)*320 + BTN_COL*8,y
        lda ca_quit_bm+48,y
        sta BITMAP + (BTN_ROW+2)*320 + BTN_COL*8,y
        dey
        bpl @b
        ldy #2
@c:     lda ca_quit_scr,y
        sta SCRBM + BTN_ROW*40 + BTN_COL,y
        lda ca_quit_scr+3,y
        sta SCRBM + (BTN_ROW+1)*40 + BTN_COL,y
        lda ca_quit_scr+6,y
        sta SCRBM + (BTN_ROW+2)*40 + BTN_COL,y
        dey
        bpl @c
        lda #0
        sta sure
        jsr button
        lda #<ca_t_time         ; the names of the values, right-aligned
        sta tp
        lda #>ca_t_time
        sta tp+1
        lda #CA_L_TIME
        sta len
        lda #COL_TITLE
        ldx #2
        ldy #CA_L_LOCK - CA_L_TIME
        jsr at
        jsr bm_print
        lda #<ca_t_lock
        sta tp
        lda #>ca_t_lock
        sta tp+1
        lda #CA_L_LOCK
        sta len
        lda #COL_TITLE
        ldx #6
        ldy #0
        jsr at
        jmp bm_print

.pushseg
.segment "RODATA"
more:     .byte $1f             ; the engine's triangle
field_lo: .repeat CA_FIELD, r
        .byte <(ca_field + r*CA_FIELD*8)
        .endrepeat
field_hi: .repeat CA_FIELD, r
        .byte >(ca_field + r*CA_FIELD*8)
        .endrepeat
.include "Calibration.inc"
.popseg

.include "bmtext.inc"

.segment "DATA"
mg_end:

        .assert mg_end <= MG_INV, lderror, "calibration: too long"
