; =====================================================================================
; The C64 keyboard for a program with buttons (src/minigames/chaptercode.s, botterminal.s): it scans
; the matrix itself. Included in the CODE segment by a program that defines the zero page
; addresses kev and t0, NONE = $ff, kbd_prev (8 bytes in BSS: the keys held down at the
; last scan, per column) and keytab: the event of every key, NONE for none, column by column
; ($DC00), rows 0-7 ($DC01). Call `keys` once before the loop: keys already held down do not count.
; =====================================================================================
; Keyboard: one scan of the matrix -> kev = event of a key that went down since the last
; scan, or NONE. While a joystick is moved nothing is read: it uses the same lines.
keys:   lda #NONE
        sta kev
        jsr kbd_joy
        bne kbd_end
        ldx #7
kbd_col:
        lda colsel,x            ; (kbd_read: tools/code_test.py puts its own keys here)
        sta $dc00
kbd_read:
        lda $dc01
        eor #$ff
        tay
        eor kbd_prev,x
        sta t0
        tya
        sta kbd_prev,x
        and t0                  ; newly pressed
        beq @nx
        ldy #7
@bit:   asl
        bcs @key
        dey
        bpl @bit
@key:   sty t0                  ; row
        txa
        asl
        asl
        asl
        ora t0
        tay
        lda keytab,y
        cmp #NONE
        beq @nx
        sta kev
@nx:    dex
        bpl kbd_col
        jsr kbd_joy             ; a joystick moved meanwhile: not a key
        beq kbd_end
        lda #NONE
        sta kev
kbd_end:
        rts
kbd_joy:
        lda #$ff                ; Z = 0: a joystick line is low
        sta $dc00
        lda $dc00
        and $dc01
        eor #$ff
        rts

.pushseg
.segment "RODATA"
colsel: .byte $fe, $fd, $fb, $f7, $ef, $df, $bf, $7f
.popseg
