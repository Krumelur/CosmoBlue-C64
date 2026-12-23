; =====================================================================================
; Sound effect player (#71). One SID voice (voice 3), one effect at a time.
; Effects: src/sfx/effects.sfx, compiled by tools/sfxc.py to build/gen/sfx_data.s;
; the format and the byte code are in src/sfx/README.md.
;
; In the game this is its own block on the cartridge, linked to run at SFX_BASE ($7A00,
; right after the music service, below $8000: the IRQ that calls SFX_TICK also runs
; while flash_read has the cartridge at $8000-$BFFF). The engine copies it there at
; boot and after every mini-game. No zero page: the read pointer is in the code.
;
;   SFX_PLAY  A = effect number (SFX_<NAME>, build/gen/sfx_ids.inc): start it, cut off
;             the effect that is playing. Interrupts may be on or off. X, Y changed.
;   SFX_SOFT  the same, but only if no effect is playing (footsteps)
;   SFX_TICK  once per frame (the engine's raster IRQ; mini-games: MG_WAITFRAME)
;   SFX_STOP  gate off at once
;   SFX_STATE (+12) 0 while no effect plays. The music player (src/music/player.s)
;             leaves voice 3 alone while it is not 0.
;
; Voice 3 only, and $D417 (nothing filtered) and $D418 (volume 15, no filter) at the start
; of each effect; the music player writes both again in its next frame.
; =====================================================================================

V3_FREQ = $d40e
V3_PW   = $d410
V3_CTL  = $d412
V3_AD   = $d413
V3_SR   = $d414
SID_FILT = $d417
SID_VOL = $d418

.export sfx_state

.segment "SFX"
entry:  jmp sfx_play            ; +0  SFX_PLAY
        jmp sfx_soft            ; +3  SFX_SOFT
        jmp sfx_tick            ; +6  SFX_TICK
        jmp sfx_stop            ; +9  SFX_STOP

sfx_state: .byte 0              ; +12: 0 idle, 1 hard restart next frame, 2 playing
        .assert sfx_state - entry = 12, error, "SFX_STATE moved (mgapi.inc)"
wait:   .byte 0                 ; frames to hold before the next byte code
ctl:    .byte 0
freq:   .word 0
pw:     .word 0
dfreq:  .word 0
dpw:    .word 0
jit:    .word 0                 ; modulators: random XOR mask on the frequency,
crk:    .byte 0                 ;   gate off at random (chance of 256),
arpctl: .byte 0                 ;   every second frame this waveform (0: none)
arpf:   .word 0                 ;   and frequency
vars_end:
phase:  .byte 0
seed:   .byte 1
oc:     .byte 0                 ; the values written this frame
of:     .word 0

sfx_soft:
        ldx sfx_state
        beq sfx_play
        rts

sfx_play:
        tax
        php
        sei
        lda sfx_lo-1,x
        sta rd+1
        lda sfx_hi-1,x
        sta rd+2
        lda #1
        sta sfx_state
        plp
        rts

sfx_stop:
        lda sfx_state           ; voice 3 is the music's while no effect plays
        beq :+
        lda #0
        sta sfx_state
        sta V3_CTL
:       rts

sfx_tick:
        lda sfx_state
        bne :+
        rts
:       cmp #1
        bne @run
        ; hard restart: gate off and test bit (resets the oscillator and the noise
        ; register), envelope 0, so the attack sounds the same every time
        lda #$08
        sta V3_CTL
        ldx #vars_end - wait - 1
        lda #0
        sta V3_AD
        sta V3_SR
:       sta wait,x
        dex
        bpl :-
        lda #0                  ; the music may have stopped with voice 3 routed to the
        sta SID_FILT            ; filter: silent, as $D418 has no filter mode here
        lda #$0f
        sta SID_VOL
        inc sfx_state
        rts

@run:   lda wait
        bne :+
        jmp @read
:       dec wait
        clc                     ; slides
        lda freq
        adc dfreq
        sta freq
        lda freq+1
        adc dfreq+1
        sta freq+1
        clc
        lda pw
        adc dpw
        sta pw
        lda pw+1
        adc dpw+1
        sta pw+1
@out:   inc phase
        lda arpctl              ; every second frame the other sound
        beq @na
        lda phase
        lsr
        bcc @na
        lda arpctl
        ldx arpf
        ldy arpf+1
        jmp @st
@na:    lda ctl
        ldx freq
        ldy freq+1
@st:    sta oc
        stx of
        sty of+1
        lda jit
        ora jit+1
        beq @nojit
        jsr rnd
        and jit
        eor of
        sta of
        jsr rnd
        and jit+1
        eor of+1
        sta of+1
@nojit: lda crk
        beq @nocrk
        jsr rnd
        cmp crk
        bcs @nocrk
        lda oc
        and #$fe
        sta oc
@nocrk: lda of
        sta V3_FREQ
        lda of+1
        sta V3_FREQ+1
        lda pw
        sta V3_PW
        lda pw+1
        sta V3_PW+1
        lda oc
        sta V3_CTL
        rts

@read:  jsr get
        bmi @hold
        beq @end
        cmp #1
        bne @n1
        jsr get                 ; $01 ad sr
        sta V3_AD
        jsr get
        sta V3_SR
        jmp @read
@n1:    cmp #2
        bne @n2
        jsr get                 ; $02 ctl
        sta ctl
        jmp @read
@n2:    cmp #8
        bne @n8
        jsr get                 ; $08 p: crackle
        sta crk
        jmp @read
@n8:    cmp #9
        bne @n9
        jsr get                 ; $09 ctl lo hi: arpeggio
        sta arpctl
        lda #9
@n9:    asl                     ; $03-$07, $09: a word into freq, pw, dfreq, dpw, jit
        tay                     ; or arpf. Y = 6, 8, 10, 12, 14, 18
        jsr get
        sta freq-6,y
        jsr get
        sta freq-5,y
        cpy #10
        bcs @read
        lda #0                  ; a new frequency stops its slide, a new pulse width
        sta freq-2,y            ; its sweep (dfreq = freq+4, dpw = pw+4)
        sta freq-1,y
        jmp @read

@hold:  and #$7f                ; $80+n: hold n frames
        sec
        sbc #1
        sta wait
        jmp @out

@end:   lda ctl                 ; $00: release
        and #$fe
        sta V3_CTL
        lda #0
        sta sfx_state
        rts

get:
rd:     lda $ffff               ; operand: read pointer (set by sfx_play)
        inc rd+1
        bne :+
        inc rd+2
:       cmp #0
        rts

rnd:    lda seed                ; 8-bit LFSR
        asl
        bcc :+
        eor #$1d
:       sta seed
        rts

        .assert freq + 2 = pw && pw + 2 = dfreq && dfreq + 2 = dpw && dpw + 2 = jit, error, "word order"
        .assert freq - 6 + 18 = arpf, error, "arpf: op 9"

.include "sfx_data.s"
