; =====================================================================================
; Text in a hires bitmap with the C64 font, cell by cell: the look of the full-screen pages
; (src/minigames/dialog.s, chaptercode.s). Included in the CODE segment by a program that
; defines these zero page addresses: tp, gl, bp, sp_ (words), col, row, colour, len, cnt.
;   bm_clear   bitmap and colour cells cleared
;   bm_centre  text at tp (0 at the end) centred in row `row`, in the `cnt` columns from `col`
;   bm_print   text at tp, `len` characters, at col, row
; Tables: row_lo/hi (bitmap address of a row), scr_lo/hi (colour cells of a row).
; =====================================================================================
SCRBM   = $C000             ; colours of the bitmap; sprite pointers at $C3F8
CHARS   = $C800             ; the engine's copy of the C64 font
BITMAP  = $E000

bm_centre:
        ldy #0
@l:     lda (tp),y
        beq @e
        iny
        bne @l
@e:     sty len
        lda cnt
        sec
        sbc len
        lsr
        clc
        adc col
        sta col
        ; fall through

; tp, len = text -> bitmap and colour cells at col, row; colour = colour byte
bm_print:
        ldx row
        lda col
        clc
        adc scr_lo,x
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        lda #0                  ; bitmap = row start + col * 8
        sta bp+1
        lda col
        asl
        asl
        asl
        rol bp+1                ; col < 40: only the last shift can carry
        clc
        adc row_lo,x
        sta bp
        lda bp+1
        adc row_hi,x
        sta bp+1
        lda #0
        sta cnt
@ch:    ldy cnt
        cpy len
        beq @r
        lda colour
        sta (sp_),y
        lda #0
        sta gl+1
        lda (tp),y              ; glyph = CHARS + code * 8
        asl
        rol gl+1
        asl
        rol gl+1
        asl
        rol gl+1
        sta gl
        lda gl+1
        adc #>CHARS             ; C = 0: codes are below 128
        sta gl+1
        ldy #7
@g:     lda (gl),y
        sta (bp),y
        dey
        bpl @g
        lda bp
        clc
        adc #8
        sta bp
        bcc :+
        inc bp+1
:       inc cnt
        bne @ch
@r:     rts

; Bitmap and colour cells cleared
bm_clear:
        lda #<BITMAP
        sta bp
        lda #>BITMAP
        sta bp+1
        ldx #31                 ; $E000-$FEFF, then up to $FF3F: not the vectors
        ldy #0
        tya
@b:     sta (bp),y
        iny
        bne @b
        inc bp+1
        dex
        bne @b
@b2:    sta BITMAP+$1f00,y
        iny
        cpy #$40
        bne @b2
        ldx #0
@c:     sta SCRBM,x
        sta SCRBM+$100,x
        sta SCRBM+$200,x
        sta SCRBM+$2e8,x        ; up to $C3E7
        inx
        bne @c
        rts

.pushseg
.segment "RODATA"
row_lo: .repeat 25, r
        .byte <(BITMAP + r*320)
        .endrepeat
row_hi: .repeat 25, r
        .byte >(BITMAP + r*320)
        .endrepeat
scr_lo: .repeat 25, r
        .byte <(SCRBM + r*40)
        .endrepeat
scr_hi: .repeat 25, r
        .byte >(SCRBM + r*40)
        .endrepeat
.popseg
