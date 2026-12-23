; =====================================================================================
; Objects with two pictures that swap (#53, Room.animate, docs/ENGINE.md "Animated objects"): room
; code, assembled into the block of every room that has one, inside a scope of its own (ca_<room>).
; tools/build_game.py writes the tables around it: CA_N and, per animation,
;   ca_ticks  frames between two changes      ca_cond   flag it depends on, $ff: none
;   ca_want   it runs while the flag is this  ca_rest   1: goes back to the first picture when it stops
;   ca_full   1: whole cells, 0: colours only ca_cnt    cells
;   ca_lo/hi  the cells
; A cell holds the difference (EOR) of the two pictures, so the same step leads there and back and
; the tables never change: an object can go away in the middle of a change and come back later.
;   whole cell    .word bitmap address - 4, screen address - 12, 8 bitmap bytes, screen, colour
;   colours only  .word screen address - 2, screen, colour
; =====================================================================================
CA_STEP = 3                     ; whole cells per frame, so no pass of the main loop gets long

ca_frame:                       ; main loop, once per screen frame, also while a text shows
        ldx #CA_N-1
@a:     ldy ca_cond,x
        cpy #$ff
        beq @run
        lda FLAGS,y
        cmp ca_want,x
        beq @run
        lda ca_rest,x           ; stopped. 0: a patch has repainted its cells, so write nothing
        beq @reset              ; more, also not the rest of a change
        lda ca_left,x
        bne @work
        lda ca_st,x
        bne @start
@skip:  jmp @next
@reset: sta ca_left,x           ; (0) it starts again from the first picture, with full time
        sta ca_st,x
        lda ca_ticks,x
        sta ca_t,x
        bne @skip
@run:   lda ca_left,x
        bne @work               ; in the middle of a change
        dec ca_t,x
        bne @skip
@start: lda ca_ticks,x
        sta ca_t,x
        lda ca_st,x
        eor #1
        sta ca_st,x
        lda ca_lo,x
        sta ca_pl,x
        lda ca_hi,x
        sta ca_ph,x
        lda ca_cnt,x
        sta ca_left,x
@work:  stx ca_x
        lda ca_pl,x
        sta fp0
        lda ca_ph,x
        sta fp0+1
        lda #CA_STEP
        sta ca_n
@cell:  ldx ca_x
        lda ca_full,x
        beq @col
        ldy #0                  ; fp1 + 4..11 = the bitmap cell
        lda (fp0),y
        sta fp1
        iny
        lda (fp0),y
        sta fp1+1
        ldy #11
@b:     jsr ca_swap
        dey
        cpy #3
        bne @b
        dey                     ; (2)
        lda #12
        jsr ca_colors
        dec ca_n
        lda #14
        bne @adv
@col:   tay
        lda #2
        jsr ca_colors
        lda #4
@adv:   clc
        adc fp0
        sta fp0
        bcc :+
        inc fp0+1
:       ldx ca_x
        dec ca_left,x
        beq @next
        lda ca_n
        bne @cell
        lda fp0                 ; the rest in the next frame
        sta ca_pl,x
        lda fp0+1
        sta ca_ph,x
@next:  dex
        bmi ca_irq
        jmp @a
ca_irq: rts

; Y = place of the screen address in the cell, A = place of the two colour bytes
ca_colors:
        pha
        lda (fp0),y
        sta fp1
        iny
        lda (fp0),y
        sta fp1+1
        pla
        tay
        jsr ca_swap
        iny
        lda fp1                 ; colour RAM: the same place, but the byte is one further on
        bne :+
        dec fp1+1
:       dec fp1
        lda fp1+1
        clc
        adc #>(COLRAM-SCRBM)
        sta fp1+1
ca_swap:                        ; the difference (fp0),y into (fp1),y
        lda (fp1),y
        eor (fp0),y
        sta (fp1),y
        rts

ca_x:    .byte 0
ca_n:    .byte 0
ca_t:    .res CA_N, 1           ; frames until the next change
ca_st:   .res CA_N, 0           ; 1: the second picture is on the screen
ca_left: .res CA_N, 0           ; cells the change still has to do, and where they are
ca_pl:   .res CA_N, 0
ca_ph:   .res CA_N, 0
