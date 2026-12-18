; =====================================================================================
; CRAPTCHA (#28): the login puzzle of the office computer.
; Port of godot/scenes/rooms/HomeOnPlanetEarth/craptcha/craptcha.gd and craptcha_digit.gd.
;
; Three seven-segment digits count down from 888 to "1 - 4 = 9". The player toggles
; exactly two segments; the only solution is 7 - 4 = 3 (light the top of the 1, turn
; off the top left of the 9). Two clicks done: right sets CRAPTCHA_SOLVED, wrong clears
; it; the next click goes back to the office (the room script started us with the
; marker MarkerComputer).
;
; Screen: text rows 0-1 (title) and 18-20 (messages), multicolor bitmap in between.
; Own raster IRQ: text at line 251, bitmap at line 71 (in the empty row 2), text again
; at line 191 (in the empty row 17). Graphics and texts: build/gen/Craptcha.inc
; (tools/craptcha_gfx.py, from the original's segment images).
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.include "sfx_ids.inc"      ; sound effects (#71, MG_SFX)

SCRBM   = $C000
SCRTX   = $C400
COLRAM  = $D800
BLUE    = 6
TITLECOL = 15               ; like the original's status text (light grey)
MSGCOL  = 1
MSGROW  = 18
STEPFR  = 15                ; 0.3 s per step of the intro (craptcha.gd:46)

dig     = MG_ZP_FREE        ; 3: lit segments per digit (bit 0 top ... bit 6 bottom)
tries   = MG_ZP_FREE+3
pm      = MG_ZP_FREE+4      ; piece: AND mask of the current cell
pd      = MG_ZP_FREE+6      ;        its lit pixels
dp      = MG_ZP_FREE+8      ; bitmap address of the cell
cnt     = MG_ZP_FREE+10
lit     = MG_ZP_FREE+11
tmp     = MG_ZP_FREE+12
istate  = MG_ZP_FREE+13
tlo     = MG_ZP_FREE+14     ; hit test: cell address, row in the cell, pixel bits
thi     = MG_ZP_FREE+15
trow    = MG_ZP_FREE+16
tbits   = MG_ZP_FREE+17
piece   = MG_ZP_FREE+18
hx      = MG_ZP_FREE+19     ; hit test position (x word, y)
hxh     = MG_ZP_FREE+20
hy      = MG_ZP_FREE+21
step    = MG_ZP_FREE+22
try     = MG_ZP_FREE+23
pix     = MG_ZP_FREE+24

.segment "HEADER"
        .word mg_end - MG_BASE  ; resident part: all of it

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #BLUE
        sta $d020
        sta $d021
        lda #$0b                ; screen off while it is drawn
        sta $d011
        ; bitmap: empty
        lda #>$e000
        sta dp+1
        ldy #0
        sty dp
        tya
@cb:    sta (dp),y
        iny
        bne @cb
        inc dp+1
        ldx dp+1
        cpx #$ff
        bne @cb
@cb2:   sta $ff00,y             ; $ff00-$ff3f (the vectors at $fffa stay)
        iny
        cpy #$40
        bne @cb2
        ; screens and colours: rows 2-16 bitmap (%01 light blue, %10 dark grey),
        ; the rest spaces (also the bitmap screen, for the rows where the IRQ switches)
        ldx #0
@sc:    lda #$20
        sta SCRBM,x
        sta SCRBM+$100,x
        sta SCRBM+$200,x
        sta SCRBM+$2e8,x
        sta SCRTX,x
        sta SCRTX+$100,x
        sta SCRTX+$200,x
        sta SCRTX+$2e8,x
        lda #MSGCOL
        sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$2e8,x
        inx
        bne @sc
        lda #$eb                ; rows 2-16: 600 bytes from SCRBM+80
@b1:    sta SCRBM+80,x
        sta SCRBM+80+256,x
        inx
        bne @b1
@b2:    sta SCRBM+80+512,x
        inx
        cpx #88
        bne @b2
        ldx #79
@tc:    lda #TITLECOL
        sta COLRAM,x
        dex
        bpl @tc
        ; minus and equals, then 8 8 8
        ldx #21
@sg:    stx piece
        lda #1
        sta lit
        jsr draw_piece
        ldx piece
        inx
        cpx #24
        bne @sg
        lda #$7f
        sta dig
        sta dig+1
        sta dig+2
        jsr draw_all
        lda #<cr_txt_title
        ldx #>cr_txt_title
        ldy #0
        jsr print_row
        ; raster IRQ
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #0
        sta istate
        lda #251
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        cli
        jsr MG_CURSOR_ON

        ; intro: 888 counts down to 1 - 4 = 9 (craptcha.gd:66-73)
        lda #0
        sta step
@in:    ldx step
        lda intro,x
        tay
        lda segs,y
        sta dig
        lda intro+8,x
        tay
        lda segs,y
        sta dig+1
        lda intro+16,x
        tay
        lda segs,y
        sta dig+2
        jsr draw_all
        lda #STEPFR
        sta cnt
@iw:    jsr frame
        dec cnt
        bne @iw
        inc step
        lda step
        cmp #8
        bne @in

        lda #<cr_txt_fix
        ldx #>cr_txt_fix
        jsr print_msg
        lda #0
        sta tries

        ; play: a click on a segment toggles it
@play:  jsr frame
        bcc @play
        jsr hit_test
        bmi @play
        ldx #0                  ; piece -> digit (X) and segment bit (A)
        lda piece
@dv:    cmp #7
        bcc @dd
        sbc #7
        inx
        bne @dv
@dd:    tay
        lda bits,y
        eor dig,x
        sta dig,x
        txa
        jsr draw_digit
        lda #SFX_CLICK          ; craptcha.gd:37
        jsr MG_SFX
        inc tries
        lda tries
        cmp #2
        bcs @done
        lda #<cr_txt_one
        ldx #>cr_txt_one
        jsr print_msg
        jmp @play
@done:  ldy #1                  ; 7 - 4 = 3? (craptcha.gd:25)
        lda dig
        cmp segs+7
        bne @wrong
        lda dig+1
        cmp segs+4
        bne @wrong
        lda dig+2
        cmp segs+3
        bne @wrong
        lda #SFX_CORRECT        ; craptcha.gd:26
        jsr MG_SFX
        ldy #1
        lda #<cr_txt_ok
        ldx #>cr_txt_ok
        bne @res
@wrong: lda #SFX_WRONG          ; craptcha.gd:31
        jsr MG_SFX
        ldy #0
        lda #<cr_txt_wrong
        ldx #>cr_txt_wrong
@res:   sty tmp
        jsr print_msg
        lda tmp
        ldx #FLAG_CRAPTCHA_SOLVED
        jsr MG_SETFLAG
@exit:  jsr frame               ; the next click goes back to the office
        bcc @exit
        sei
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        rts

; One frame: wait, joystick, cursor. C = 1: fire pressed.
frame:
        jsr MG_WAITFRAME
        jsr MG_READJOY
        php
        jsr MG_CURSOR
        plp
        rts

; A/X = message (3 rows) -> rows MSGROW.., Y = row
print_msg:
        ldy #MSGROW
print_row:
        pha
        lda scr_lo,y
        sta MG_ZP_DST
        lda scr_hi,y
        sta MG_ZP_DST+1
        pla
        jmp MG_PRINT

draw_all:
        lda #0
        jsr draw_digit
        lda #1
        jsr draw_digit
        lda #2
        ; fall through
; A = digit: its 7 segments, lit or off as in dig
draw_digit:
        tax
        lda dig,x
        sta tmp
        lda mul7,x
        sta piece
        lda #7
        sta try
@s:     lda #0
        lsr tmp
        rol
        sta lit
        jsr draw_piece
        inc piece
        dec try
        bne @s
        rts

; piece, lit -> the piece drawn: lit pixels, or the dither of an off segment
draw_piece:
        ldx piece
        lda cr_piece_lo,x
        sta pm
        lda cr_piece_hi,x
        sta pm+1
        ldy #0
        lda (pm),y
        sta cnt
        inc pm
        bne @c
        inc pm+1
@c:     ldy #0
        lda (pm),y
        sta dp
        iny
        lda (pm),y
        sta dp+1
        lda pm
        clc
        adc #2
        sta pm
        bcc :+
        inc pm+1
:       lda pm
        clc
        adc #8
        sta pd
        lda pm+1
        adc #0
        sta pd+1
        ldy #0
@r:     lda lit
        bne @l
        lda (pm),y
        eor #$ff
        and dither,y
        jmp @m
@l:     lda (pd),y
@m:     sta pix
        lda (dp),y
        and (pm),y
        ora pix
        sta (dp),y
        iny
        cpy #8
        bne @r
        lda pm
        clc
        adc #16
        sta pm
        bcc :+
        inc pm+1
:       dec cnt
        bne @c
        rts

; The segment (piece 0-20) under the cursor, or one 2 pixels beside it -> piece,
; N = 1: none
hit_test:
        lda #0
        sta try
@t:     ldx try
        lda MG_ZP_CX
        clc
        adc near_x,x
        sta hx
        lda MG_ZP_CX+1
        adc near_xh,x
        sta hxh
        bmi @n                  ; left of the screen
        lda MG_ZP_CY
        clc
        adc near_y,x
        sta hy
        cmp #200
        bcs @n
        jsr hit_at
        bpl @r
@n:     inc try
        lda try
        cmp #5
        bne @t
        lda #$ff
@r:     rts

; hx/hxh, hy -> piece, N = 1: no segment there
hit_at:
        lda hy
        and #7
        sta trow
        lda hy
        lsr
        lsr
        lsr
        tax
        lda hx
        and #$f8
        clc
        adc cr_row_lo,x
        sta tlo
        lda hxh
        adc cr_row_hi,x
        sta thi
        lda hx
        lsr
        and #3
        tax
        lda pixbits,x
        sta tbits
        lda #0
        sta piece
@p:     ldx piece
        lda cr_piece_lo,x
        sta pm
        lda cr_piece_hi,x
        sta pm+1
        ldy #0
        lda (pm),y
        sta cnt
        inc pm
        bne @c
        inc pm+1
@c:     ldy #0
        lda (pm),y
        cmp tlo
        bne @nx
        iny
        lda (pm),y
        cmp thi
        bne @nx
        lda trow                ; the mask of row trow
        clc
        adc #2
        tay
        lda (pm),y
        and tbits
        bne @no                 ; mask bits set: not covered
        lda piece
        rts
@nx:    lda pm                  ; next cell, 18 bytes on
        clc
        adc #18
        sta pm
        bcc :+
        inc pm+1
:       dec cnt
        bne @c
@no:    inc piece
        lda piece
        cmp #21
        bne @p
        lda #$ff
        rts

; The order of the writes keeps the line of the switch blank: to the bitmap, $D018
; first (text with the charset at $E000, which is empty there), then $D011; to text,
; $D011 first (with $D018 still $08), then $D018.
irq:    pha
        txa
        pha
        lda $d019
        sta $d019
        ldx istate
        cpx #1
        bne @tx
        lda #$08
        sta $d018
        lda #$18
        sta $d016
        lda #$3b
        sta $d011
        bne @nx
@tx:    lda #$1b
        sta $d011
        lda #$08
        sta $d016
        lda #$12
        sta $d018
@nx:    lda i_next,x
        sta $d012
        inx
        cpx #3
        bne :+
        ldx #0
:       stx istate
        pla
        tax
        pla
        rti

.segment "RODATA"
; segments of the digits 0-9 (craptcha_digit.gd:13), bit 0 top, 1 top left, 2 top right,
; 3 center, 4 bottom left, 5 bottom right, 6 bottom
segs:   .byte $77, $24, $5d, $6d, $2e, $6b, $7b, $25, $7f, $6f
bits:   .byte $01, $02, $04, $08, $10, $20, $40
mul7:   .byte 0, 7, 14
; intro (craptcha.gd:66): 888 788 688 588 478 368 258 149, digit 1, 2, 3
intro:  .byte 8, 7, 6, 5, 4, 3, 2, 1
        .byte 8, 8, 8, 8, 7, 6, 5, 4
        .byte 8, 8, 8, 8, 8, 8, 8, 9
dither: .byte $88, $22, $88, $22, $88, $22, $88, $22
pixbits: .byte $c0, $30, $0c, $03
near_x:  .byte 0, <-2, 2, 0, 0
near_xh: .byte 0, $ff, 0, 0, 0
near_y:  .byte 0, 0, 0, <-2, 2
scr_lo: .repeat 25, i
        .byte <(SCRTX + i*40)
        .endrepeat
scr_hi: .repeat 25, i
        .byte >(SCRTX + i*40)
        .endrepeat
i_next: .byte 71, 191, 251     ; at line 251: text; 71: bitmap; 191: text

.include "Craptcha.inc"
mg_end:
        .assert mg_end <= MG_END, lderror, "resident part too big"
