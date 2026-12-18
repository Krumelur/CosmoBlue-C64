; Cosmo Blue 64: small SID music player (#72)
;
; Written for this port by Claude. It plays one tune written in the text format of
; src/music/*.tune (see src/music/README.md); tools/sidtune.py compiles the tune to
; music_data.s, which this file includes.
;
;   mus_init   start the tune from the beginning (A, X, Y are free)
;   mus_play   call once per frame (50 Hz PAL), e.g. from the raster IRQ
;   mus_stop   stop: all voices are released, mus_play does nothing until mus_init
;
; Uses two zero page bytes (MUS_ZP, MUS_ZP+1) only while mus_play/mus_init run, so an
; IRQ caller must not share them with the code it interrupts. Everything else is
; in RAM after the code (segment MUSIC). Each voice per frame: the pattern events on a
; new row, then the wave table (waveform and arpeggio/drum notes), vibrato, pulse
; width sweep and filter cutoff sweep. Every note gets a hard restart: two frames
; before it the gate goes off and ADSR is set to 0, so every attack sounds the same.

        .export mus_init, mus_play, mus_stop

.ifndef MUS_ZP
MUS_ZP = $fb
.endif
        .exportzp MUS_ZP

SID     = $d400

.ifdef WITH_SFX                 ; the game build (build.sh): SFX_STATE (#71). While a
.include "mgapi.inc"            ; sound effect plays, voice 3 is its: this player goes
.endif                          ; on counting but writes nothing to it

        .segment "MUSIC"

; ---------------------------------------------------------------- start / stop

mus_init:
        lda #0
        ldx #vars_end - vars - 1
:       sta vars,x
        dex
        bpl :-
        ldx #$18                ; SID off
:       sta SID,x
        dex
        bpl :-
        ldx #2
@voice: lda #1
        sta durleft,x           ; the first frame starts row 0 and fetches
        jsr next_pattern
        dex
        bpl @voice
        lda mus_filtmode
        sta SID+$18
        lda #1
        sta playing
        rts

mus_stop:
        lda #0
        sta playing
        ldx #2
:       lda ctrl,x              ; gate off: the voices fade with their release
        and #$fe
        sta ctrl,x
        ldy sidoff,x
        sta SID+4,y
        dex
        bpl :-
        rts

; ---------------------------------------------------------------- one frame

mus_play:
        lda playing
        bne :+
        rts
:       lda #0
        sta rowstart
        sta filtbits
        dec tick
        bpl :+
        lda mus_speed           ; a new row
        sec
        sbc #1
        sta tick
        inc rowstart
:       ldx #2
:       jsr voice
        dex
        bpl :-
        lda mus_filtres
        ora filtbits
.ifdef WITH_SFX
        ldy SFX_STATE
        beq :+
        and #$fb                ; the effect's voice 3 not through the filter
:
.endif
        sta SID+$17
        lda filtcut
        sta SID+$16
        lda mus_filtmode
        sta SID+$18
        rts

; one voice, X = 0..2
voice:
        lda rowstart
        beq @hrchk
        dec durleft,x
        bne @run
        jsr fetch               ; next note or rest
        jmp @run
@hrchk: lda tick                ; hard restart in the last 2 frames of a note
        cmp #1
        bne @run
        lda durleft,x
        cmp #1
        bne @run
        lda ctrl,x
        and #$fe
        sta ctrl,x
        lda #0
        sta ad,x
        sta sr,x
        sta active,x

@run:   ldy instr,x             ; filter routing follows the instrument
        lda ins_cut,y
        beq :+
        lda filtbits
        ora vbit,x
        sta filtbits
:       lda active,x
        bne :+
        jmp @write

        ; wave table step: waveform, note (relative or absolute)
:       ldy wpos,x
        lda wt_wave,y
        sta ctrl,x
        lda wt_note,y
        bmi @abs
        clc
        adc note,x
        jmp @setn
@abs:   and #$7f
@setn:  sta curnote,x
        iny
        lda wt_wave,y
        cmp #$ff                ; jump (loop, or hold the last step)
        bne :+
        lda wt_note,y
        tay
:       tya
        sta wpos,x

        ; frequency
        ldy curnote,x
        lda freq_lo,y
        sta flo,x
        lda freq_hi,y
        sta fhi,x

        ; vibrato after a delay: a triangle of +-1/4 semitone, 8 frames
        ldy instr,x
        lda ins_vib,y
        beq @novib
        lda vibcnt,x
        cmp ins_vib,y
        bcs @dovib
        inc vibcnt,x
        jmp @novib
@dovib: ldy curnote,x
        lda freq_lo+1,y         ; step = (f(n+1) - f(n)) / 8
        sec
        sbc freq_lo,y
        sta tmp
        lda freq_hi+1,y
        sbc freq_hi,y
        lsr
        ror tmp
        lsr
        ror tmp
        lsr
        ror tmp
        sta tmp+1
        lda vphase,x
        tay
        clc
        adc #1
        and #7
        sta vphase,x
        lda vibdir,y
        bmi @vsub
        lda voffl,x
        clc
        adc tmp
        sta voffl,x
        lda voffh,x
        adc tmp+1
        sta voffh,x
        jmp @vapp
@vsub:  lda voffl,x
        sec
        sbc tmp
        sta voffl,x
        lda voffh,x
        sbc tmp+1
        sta voffh,x
@vapp:  lda flo,x
        clc
        adc voffl,x
        sta flo,x
        lda fhi,x
        adc voffh,x
        sta fhi,x
@novib:
        ; pulse width sweep, bouncing between $200 and $e00
        lda pwspd,x
        beq @pwok
        clc
        adc pwlo,x
        sta pwlo,x
        lda pwspd,x
        bmi :+
        lda pwhi,x
        adc #0
        jmp @pwst
:       lda pwhi,x
        adc #$ff
@pwst:  and #$0f
        sta pwhi,x
        cmp #$0e
        bcc :+
        lda pwspd,x
        bpl @pwneg
        bmi @pwok
:       cmp #$02
        bcs @pwok
        lda pwspd,x
        bpl @pwok
@pwneg: eor #$ff
        clc
        adc #1
        sta pwspd,x
@pwok:
        ; filter cutoff sweep (instruments with a cutoff)
        ldy instr,x
        lda ins_cut,y
        beq @write
        lda ins_cuts,y
        bmi @cdown
        clc
        adc cut,x
        bcc @cset
        lda #$ff
        bne @cset
@cdown: clc
        adc cut,x
        bcs :+
        lda #0
:       cmp #CUT_MIN
        bcs @cset
        lda #CUT_MIN
@cset:  sta cut,x
        sta filtcut

@write:
.ifdef WITH_SFX
        cpx #2
        bne :+
        lda SFX_STATE
        beq :+
        rts                     ; voice 3 plays a sound effect
:
.endif
        ldy sidoff,x
        lda flo,x
        sta SID+0,y
        lda fhi,x
        sta SID+1,y
        lda pwlo,x
        sta SID+2,y
        lda pwhi,x
        sta SID+3,y
        lda ad,x
        sta SID+5,y
        lda sr,x
        sta SID+6,y
        lda ctrl,x
        sta SID+4,y
        rts

CUT_MIN = $10

; ---------------------------------------------------------------- patterns

; Read pattern events up to the next note or rest. X = voice.
;   $00-$5f note (C-0..B-7, plus the voice's transpose)
;   $60     rest (gate off)
;   $80-$bf duration of the following notes: 1..64 rows
;   $c0-$fe instrument
;   $ff     end of pattern
fetch:  lda ptrlo,x
        sta MUS_ZP
        lda ptrhi,x
        sta MUS_ZP+1
        ldy #0
@rd:    lda (MUS_ZP),y
        iny
        cmp #$ff
        bne :+
        jsr next_pattern
        jmp fetch
:       cmp #$60
        bcc @note
        beq @rest
        cmp #$c0
        bcs @ins
        and #$3f                ; carry is clear
        adc #1
        sta dur,x
        jmp @rd
@ins:   and #$3f
        sta instr,x
        jmp @rd

@rest:  jsr @adv
        lda ctrl,x
        and #$fe
        sta ctrl,x
        lda #0
        sta active,x
        rts

@note:  clc
        adc transp,x
        sta note,x
        jsr @adv
        ldy instr,x
        lda ins_ad,y
        sta ad,x
        lda ins_sr,y
        sta sr,x
        lda ins_wave,y
        sta wpos,x
        lda ins_pw,y
        sta pwhi,x
        lda ins_pws,y
        sta pwspd,x
        lda ins_cut,y
        sta cut,x
        lda #0
        sta pwlo,x
        sta vibcnt,x
        sta vphase,x
        sta voffl,x
        sta voffh,x
        lda #1
        sta active,x
        rts

@adv:   tya                     ; pattern pointer += Y, the row counter restarts
        clc
        adc MUS_ZP
        sta ptrlo,x
        lda MUS_ZP+1
        adc #0
        sta ptrhi,x
        lda dur,x
        sta durleft,x
        rts

; Next entry of the voice's order list. X = voice.
;   $00-$7f pattern number
;   $80-$bf transpose for the following patterns: value - $a0 (-32..+31)
;   $ff, n  jump to position n (the loop)
next_pattern:
        lda mus_ord_lo,x
        sta MUS_ZP
        lda mus_ord_hi,x
        sta MUS_ZP+1
@rd:    ldy ordpos,x
        lda (MUS_ZP),y
        cmp #$ff
        bne :+
        iny
        lda (MUS_ZP),y
        sta ordpos,x
        jmp @rd
:       inc ordpos,x
        cmp #$80
        bcc :+
        sec
        sbc #$a0
        sta transp,x
        jmp @rd
:       tay
        lda mus_pat_lo,y
        sta ptrlo,x
        lda mus_pat_hi,y
        sta ptrhi,x
        rts

; ---------------------------------------------------------------- tables

sidoff: .byte 0, 7, 14
vbit:   .byte 1, 2, 4
vibdir: .byte 1, 1, $ff, $ff, $ff, $ff, 1, 1

        .include "music_data.s"

; ---------------------------------------------------------------- state

vars:
playing:  .res 1
tick:     .res 1
rowstart: .res 1
filtbits: .res 1
filtcut:  .res 1
tmp:      .res 2
ordpos:   .res 3
ptrlo:    .res 3
ptrhi:    .res 3
transp:   .res 3
dur:      .res 3
durleft:  .res 3
instr:    .res 3
note:     .res 3
curnote:  .res 3
active:   .res 3
wpos:     .res 3
ctrl:     .res 3
ad:       .res 3
sr:       .res 3
flo:      .res 3
fhi:      .res 3
pwlo:     .res 3
pwhi:     .res 3
pwspd:    .res 3
cut:      .res 3
vibcnt:   .res 3
vphase:   .res 3
voffl:    .res 3
voffh:    .res 3
vars_end:
