; CosmoBlue C64 - toolchain smoke test.
; Shows a message and moves a cursor sprite with joystick port 2.

        .setcpu "6502"

        .segment "LOADADDR"
        .word   $0801

        .segment "EXEHDR"
        ; BASIC stub: 10 SYS 2061
        .word   basend, 10
        .byte   $9e, "2061", 0
basend: .word   0

        .segment "CODE"
start:
        sei
        lda     #$06            ; blue border / background
        sta     $d020
        sta     $d021
        ldx     #0
@clr:   lda     #$20
        sta     $0400,x
        sta     $0500,x
        sta     $0600,x
        sta     $06e8,x
        lda     #$01
        sta     $d800,x
        sta     $d900,x
        sta     $da00,x
        sta     $dae8,x
        inx
        bne     @clr

        ldx     #0
@msg:   lda     message,x
        beq     @msgdone
        sta     $0400+40*12+7,x
        inx
        bne     @msg
@msgdone:

        ; copy cursor sprite to $0340 (block 13)
        ldx     #62
@spr:   lda     cursor,x
        sta     $0340,x
        dex
        bpl     @spr
        lda     #13
        sta     $07f8
        lda     #$01
        sta     $d015           ; enable sprite 0
        lda     #$07
        sta     $d027           ; yellow
        lda     #160
        sta     $d000
        lda     #140
        sta     $d001

loop:
        lda     $d012           ; wait for raster line 250 (once per frame)
        cmp     #250
        bne     loop
        lda     $dc00           ; joystick port 2
        lsr
        bcs     @nu
        dec     $d001
@nu:    lsr
        bcs     @nd
        inc     $d001
@nd:    lsr
        bcs     @nl
        dec     $d000
@nl:    lsr
        bcs     @nr
        inc     $d000
@nr:
@wait:  lda     $d012
        cmp     #250
        beq     @wait
        jmp     loop

message:
        .byte   3,15,19,13,15,2,12,21,5,32,3,54,52,32,15,11,33,0  ; "COSMOBLUE C64 OK!" screen codes

cursor:
        .byte   %11111000,0,0
        .byte   %11110000,0,0
        .byte   %11100000,0,0
        .byte   %11110000,0,0
        .byte   %10111000,0,0
        .byte   %00011100,0,0
        .byte   %00001000,0,0
        .res    63-21, 0
