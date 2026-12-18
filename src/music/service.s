; =====================================================================================
; Music service (#72): the one copy of the SID player (player.s) that every program
; uses: the engine, the intro, the main menu, later the moon DJ room and the credits.
;
; It lives in RAM at MUS_BASE ($7200-$79FF), which no room and no mini-game overwrites,
; and below $8000, so it also works while flash_read has the cartridge at $8000-$BFFF.
; The boot code copies it there from the cartridge (src/engine/boot.s, tools/make_crt.py).
; Fixed entry points (src/minigames/mgapi.inc):
;
;   MUS_TICK    call once per frame from whatever raster IRQ is active. Plays a frame
;               if the music is on; keeps A, X, Y and the player's zero page
;   MUS_IRQ_ON  the music's own raster IRQ (line 251, through $FFFE and ($0314)), for
;               the time a program has no IRQ of its own: while it switches screens or
;               copies from the cartridge. Interrupts on at return. Keep $01 = $35 or
;               $37 (I/O on) while it runs; SEI before anything that maps the I/O out
;   MUS_START   start the tune from the beginning (interrupts kept as they were)
;   MUS_STOP    stop: the voices fade with their release, MUS_TICK plays nothing
;
; The player's two zero page bytes (MUS_ZP) are saved around every call, so a program
; may use them for itself.
; =====================================================================================
.include "mgapi.inc"
        .import mus_init, mus_play, mus_stop
        .importzp MUS_ZP

        .segment "MUSJMP"
        .assert * = MUS_TICK, lderror, "music jump table moved"
        jmp tick
        jmp irq_on
        jmp start
        jmp stop

tick:   php
        cld
        pha
        txa
        pha
        tya
        pha
        lda #<mus_play
        ldx #>mus_play
        jsr zpcall
        pla
        tay
        pla
        tax
        pla
        plp
        rts

start:  php
        sei
        cld
        lda #<mus_init
        ldx #>mus_init
        jsr zpcall
        plp
        rts

stop:   php
        sei
        cld
        lda #<mus_stop
        ldx #>mus_stop
        jsr zpcall
        plp
        rts

; A/X = routine; called with the player's zero page saved (only with interrupts off or
; from the IRQ, so nobody else runs it at the same time)
zpcall: sta @j+1
        stx @j+2
        lda MUS_ZP
        pha
        lda MUS_ZP+1
        pha
@j:     jsr $ffff
        pla
        sta MUS_ZP+1
        pla
        sta MUS_ZP
        rts

irq_on: sei
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<irq_k             ; while flash_read has the KERNAL in: its IRQ entry
        sta $0314               ; saves A/X/Y like irq, then jmp ($0314)
        lda #>irq_k
        sta $0315
        lda #251
        sta $d012
        lda $d011
        and #$7f
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        cli
        rts

irq:    pha
        txa
        pha
        tya
        pha
irq_k:  lda #$ff
        sta $d019
        jsr tick
        pla
        tay
        pla
        tax
        pla
        rti
