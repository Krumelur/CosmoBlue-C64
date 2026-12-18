; Listening preview (#71): a PSID that plays every effect once, in the order of
; effects.sfx, with a gap of 1.2 s after each one. make sfx-preview (see the Makefile).
.import sfx_state, __SFX_RUN__
SFX_PLAY = __SFX_RUN__
SFX_TICK = __SFX_RUN__ + 6

.segment "LOADADDR"
        .word $1000

.segment "CODE"
        jmp init                ; $1000
        jmp play                ; $1003
init:   lda #0
        sta cur
        lda #50
        sta gap
        rts
play:   jsr SFX_TICK
        lda sfx_state
        bne @r
        lda cur
        cmp #SFX_COUNT
        bcs @r
        dec gap
        bne @r
        lda #60
        sta gap
        inc cur
        lda cur
        jsr SFX_PLAY
@r:     rts
cur:    .byte 0
gap:    .byte 0
.include "sfx_ids.inc"
