; =====================================================================================
; The two water jets of the crew bathroom (#47): room code (Room.code, docs/ENGINE.md),
; assembled into the room's block. crew_bathroom.gd:21-37, 143-154.
;
; Each jet is one hires sprite (6 and 7), which flies from its sink along a fixed diagonal, two
; pixels right and one down, and starts again after 130 pixels. The whole state of a jet is
; the distance wj_p (pixels to the right): one byte, so the IRQ never sees half of a change.
; Pictures, positions, speeds and the table for touching the player: tools/waterjets.py.
; =====================================================================================
WJSLOT  = 18                    ; sprite slots 18-22 ($C480), as the moving characters
WJCOLOR = 3

room_code_CrewBathroom_frame:   ; main loop, once per screen frame, also while a text shows
        lda wj_on
        bne @run
        jsr wj_shapes           ; first frame since the room was loaded
        inc wj_on
@run:   lda FLAGS+FLAG_TOILET1_FIXED
        bne @r                  ; both stop: the original looks at the sinks, which toilet 1 fixes
        lda npc_hit
        bne @r                  ; he is dead: they stand still
        ldx #1
@jet:   lda wj_f,x
        clc
        adc wj_speed,x
        sta wj_f,x
        lda wj_p,x
        adc #1                  ; 1.2 and 1.6 pixels per frame
        cmp #WJ_END
        bcc :+
        lda #0
        sta wj_f,x
:       sta wj_p,x
        lsr
        sta u0
        lda py                  ; jet and player move in the same units: which line of the
        sec                     ; path he is on says how far away the jet has to be
        sbc px
        sec
        sbc wj_line,x
        cmp #WJ_LINES
        bcs @no
        tay
        txa
        beq :+
        tya
        adc #WJ_LINES           ; (C = 0)
        tay
:       lda py
        sec
        sbc u0
        sec
        sbc wj_lo,y
        cmp wj_len,y
        bcs @no
        lda #1
        sta npc_hit             ; the main loop runs on_touch
@no:    lda wj_p,x              ; it starts again: a drop, if nothing else plays
        ora SFX_STATE
        bne @n
        txa
        pha
        lda #SFX_DRIP
        jsr sfx_start
        pla
        tax
@n:     dex
        bpl @jet
@r:     rts

room_code_CrewBathroom_irq:     ; line 251, after the engine has set sprites 0-5
        lda wj_on
        beq @r
        lda FLAGS+FLAG_TOILET1_FIXED
        bne @r
        lda spr_en
        beq @r
        ora #%11000000
        sta $d015
        lda sx_msb              ; never beyond x = 255
        sta $d010
        lda #WJCOLOR
        sta $d02d
        sta $d02e
        ldx #1
@jet:   txa
        asl
        tay
        lda wj_p,x
        clc
        adc wj_x,x
        sta $d00c,y
        lda wj_p,x
        lsr
        clc
        adc wj_y,x
        sta $d00d,y
        lda wj_p,x              ; the first pixels are still behind the sink
        lsr
        lsr
        cmp #4
        bcc :+
        lda #4
:       clc
        adc #WJSLOT
        sta SCRBM+$3fe,x
        sta SCRTX+$3fe,x
        dex
        bpl @jet
@r:     rts

; Five shapes: 16, 12, 8, 4 and 0 columns on the left missing
wj_shapes:
        ldy #0
@s:     ldx #0
@b:     lda wj_pic,x
        and wj_mask,y
        sta u0
@at:    lda u0
        sta $C000+WJSLOT*64,x
        inx
        iny                     ; next column's mask
        tya
        sec
        sbc wj_first
        cmp #3
        bne :+
        ldy wj_first
:       cpx #63
        bne @b
        lda @at+3               ; next slot
        clc
        adc #64
        sta @at+3
        bcc :+
        inc @at+4
:       lda wj_first
        clc
        adc #3
        sta wj_first
        tay
        cpy #15
        bne @s
        rts
wj_first: .byte 0
wj_mask:  .byte $00,$00,$ff, $00,$0f,$ff, $00,$ff,$ff, $0f,$ff,$ff, $ff,$ff,$ff

wj_on:    .byte 0               ; 1: the shapes are there (the block is fresh after every load)
wj_p:     .byte 0, 0            ; distance, 1/256 of it
wj_f:     .byte 0, 0
.include "waterjets_data.inc"
