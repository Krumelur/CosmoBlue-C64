; =====================================================================================
; Sound effect player (#71). One SID voice (voice 3), one effect at a time.
; Effects: src/sfx/effects.sfx, compiled by tools/sfxc.py; the format and the byte code
; are in src/sfx/README.md.
;
; In the game this is its own block on the cartridge, linked to run at SFX_BASE ($7A00,
; right after the music service, below $8000: the IRQ that calls SFX_TICK also runs
; while flash_read has the cartridge at $8000-$BFFF). The engine copies it there at
; boot and after every mini-game. No zero page: the read pointer is in the code.
;
; The effects themselves stay on the cartridge, so their number is not limited by this
; RAM. The buffer behind the player (SFX_BUF-SFX_END) holds the ones played last, at most
; NSLOT; the engine fetches a missing one (sfx_start in main.s). Before a mini-game it
; fetches all effects the program uses, so SFX_PLAY always finds them there.
;
;   SFX_PLAY  A = effect number (SFX_<NAME>, build/gen/sfx_ids.inc): start it, cut off
;             the effect that is playing. Interrupts may be on or off. C = 1: it is not in
;             the buffer, nothing happened. X changed.
;   SFX_SOFT  the same, but only if no effect is playing
;   SFX_TICK  once per frame (the engine's raster IRQ; mini-games: MG_WAITFRAME)
;   SFX_STOP  gate off at once
;   SFX_STATE (+12) 0 while no effect plays. The music player (src/music/player.s)
;             leaves voice 3 alone while it is not 0.
;   SFX_CLEAR (+13) empty the buffer (stops the effect)
;   SFX_ADD   (+16) A = effect, X/Y = its length (lo/hi): make room for it, emptying the
;             buffer if it is full -> A/X = address (lo/hi) to copy the byte code to
;
; With PREVIEW defined (make sfx) all effects are linked behind the player instead.
;
; Voice 3 only, and $D417 (nothing filtered) and $D418 (volume 15, no filter) at the start
; of each effect; the music player writes both again in its next frame.
; =====================================================================================

.ifndef PREVIEW
.include "mgapi.inc"
.endif
.include "sfx_ids.inc"
NSLOT   = 8                     ; effects in the buffer at the same time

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
.ifndef PREVIEW
        jmp sfx_clear           ; +13 SFX_CLEAR
        jmp sfx_add             ; +16 SFX_ADD
        .assert entry = SFX_BASE && * = SFX_ADD + 3, lderror, "SFX jump table moved (mgapi.inc)"
.endif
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
        clc
        rts

.ifdef PREVIEW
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
.else
nslot:  .byte 0                 ; effects in the buffer: number and address
slot_id: .res NSLOT, 0
slot_lo: .res NSLOT, 0
slot_hi: .res NSLOT, 0
free:   .word SFX_BUF           ; the next one goes here
len:    .word 0

sfx_play:
        ldx #0
@f:     cpx nslot
        beq @no
        cmp slot_id,x
        beq @go
        inx
        bne @f
@no:    sec
        rts
@go:    php
        sei
        lda slot_lo,x
        sta rd+1
        lda slot_hi,x
        sta rd+2
        lda #1
        sta sfx_state
        plp
        clc
        rts

sfx_clear:
        jsr sfx_stop            ; the IRQ reads nothing from the buffer any more
        lda #0
        sta nslot
        lda #<SFX_BUF
        sta free
        lda #>SFX_BUF
        sta free+1
        rts

sfx_add:
        stx len
        sty len+1
        pha
        ldx nslot
        cpx #NSLOT
        bcs @clr
        lda free
        adc len                 ; C = 0
        lda free+1
        adc len+1
        cmp #>SFX_END
        bcc @fits
@clr:   jsr sfx_clear
@fits:  ldx nslot
        inc nslot
        pla
        sta slot_id,x
        lda free
        sta slot_lo,x
        clc
        adc len
        sta free
        lda free+1
        sta slot_hi,x
        adc len+1
        sta free+1
        lda slot_lo,x
        ldy slot_hi,x
        pha
        tya
        tax
        pla
        rts
.endif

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

.ifdef PREVIEW
.include "sfx_data.s"
.else
        .assert * <= SFX_BUF, lderror, "the sound effect player overlaps its buffer (SFX_BUF, mgapi.inc)"
        .assert SFX_MAXLEN < SFX_END - SFX_BUF, error, "an effect is longer than the buffer"
.endif
