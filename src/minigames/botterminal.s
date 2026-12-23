; =====================================================================================
; Terminal of the cleaning bot (#39): the control terminal of the control room.
; Port of godot/scenes/rooms/SpaceStationFloor1/disablevacuumbot/disablevacuumbot.gd.
;
; A keyboard on the screen, used with the cursor; the C64's own keyboard works too (RETURN =
; ENTER, RUN/STOP or the left arrow key = ESC). As in the original there is no way to delete
; a letter, and a ninth one only gets the hint to press ENTER.
;   ENTER  the right code sets VACUUMBOT_CODE_STATUS to CODE_CORRECT, anything else to
;          CODE_INCORRECT; back to the room, whose ENTER event reacts to it
;          (scripts/station1.py)
;   ESC    back to the room, nothing changed
;
; The original's screen is in the colours of the C64's start screen; so is this one. A hires
; bitmap with the C64 font (bmtext.inc). No IRQ of its own.
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.include "sfx_ids.inc"      ; sound effects (#71, MG_SFX)

COL_TEXT  = $e6             ; light blue on blue
COL_HOVER = $16             ; white on blue
COL_PRESS = $6e             ; blue on light blue
COL_SAY   = $10             ; white on black: the player speaks, in the top two rows
CODE_CORRECT   = 1          ; VACUUMBOT_CODE_STATUS (scripts/state.py)
CODE_INCORRECT = 2
CODELEN   = 8
EV_ESC    = 26              ; events and buttons: 0-25 = A-Z
EV_ENTER  = 27
NBTN      = 28
NONE      = $ff
PRESS_FR  = 5               ; frames a pressed key is shown
TITLE_ROW = 3
CMD_ROW   = 19
CMD_COL   = 4
CODE_COL  = CMD_COL + 23
; own characters, in the engine's copy of the font (it is copied anew after a mini-game)
CH_TM     = 119
CH_TL     = 120             ; the frame of a key
CH_T      = 121
CH_TR     = 122
CH_L      = 123
CH_R      = 124
CH_BL     = 125
CH_B      = 126
CH_BR     = 127
UNDERSCORE = 100

tp      = MG_ZP_FREE        ; bmtext.inc
gl      = MG_ZP_FREE+2
bp      = MG_ZP_FREE+4
sp_     = MG_ZP_FREE+6
col     = MG_ZP_FREE+8
row     = MG_ZP_FREE+9
colour  = MG_ZP_FREE+10
len     = MG_ZP_FREE+11
cnt     = MG_ZP_FREE+12
hov     = MG_ZP_FREE+13     ; button under the cursor, NONE
n       = MG_ZP_FREE+14     ; letters entered
i       = MG_ZP_FREE+15
kev     = MG_ZP_FREE+16     ; keyboard event
ev      = MG_ZP_FREE+17
t0      = MG_ZP_FREE+18
t1      = MG_ZP_FREE+19
said    = MG_ZP_FREE+20     ; 1: the hint is shown

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d010
        sta n
        sta said
        lda #6
        sta $d020
        sta $d021
        lda #$0b                ; screen off while it is drawn
        sta $d011
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        ldx #own_end-own_chars-1
@own:   lda own_chars,x
        sta CHARS + CH_TM*8,x
        dex
        bpl @own
        jsr bm_clear
        ldx #0
        lda #COL_TEXT
@col:   sta SCRBM,x
        sta SCRBM+$100,x
        sta SCRBM+$200,x
        sta SCRBM+$2e8,x
        inx
        bne @col
        sta colour
        lda #TITLE_ROW
        ldx #<t_title
        ldy #>t_title
        jsr centre_line
        lda #TITLE_ROW+1
        ldx #<t_copy
        ldy #>t_copy
        jsr centre_line
        lda #CMD_ROW
        sta row
        lda #CMD_COL
        sta col
        ldx #<t_cmd
        ldy #>t_cmd
        lda #23
        jsr print
        jsr code
        ldx #NBTN-1
@b:     stx i
        jsr draw_key
        ldx i
        dex
        bpl @b
        lda #NONE
        sta hov
        jsr keys                ; keys already held down do not count
        lda #160
        sta MG_ZP_CX
        lda #0
        sta MG_ZP_CX+1
        lda #17*8+6             ; below the keys: on no button
        sta MG_ZP_CY
        jsr MG_WAITFRAME
        jsr MG_CURSOR_ON
        lda #$3b
        sta $d011

loop:   jsr MG_WAITFRAME
        jsr MG_READJOY
        php
        jsr MG_CURSOR
        jsr hover
        plp
        bcc @key
        jsr unsay
        lda hov                 ; fire: the button under the cursor (NONE: nothing)
        jmp @ev
@key:   jsr keys
        lda kev
@ev:    cmp #NONE
        beq loop
        sta ev
        jsr unsay
        jsr press
        lda ev
        cmp #EV_ESC
        beq out
        cmp #EV_ENTER
        beq enter
        ldx n
        cpx #CODELEN
        bcs @full
        adc #'A'                ; C = 0
        sta entered,x
        inc n
        jsr code
        jmp loop
@full:  jsr say
        jmp loop

enter:  ldy #CODE_CORRECT
        ldx #CODELEN-1          ; fewer letters: there is a "_" at the end
@c:     lda entered,x
        cmp secret,x
        beq :+
        ldy #CODE_INCORRECT
:       dex
        bpl @c
        sty ev
        tya
        ldx #VAR_VACUUMBOT_CODE_STATUS
        jsr MG_SETVAR
        lda ev
        cmp #CODE_CORRECT
        bne @no
        lda #SFX_CORRECT        ; "CodeCorrect" (disablevacuumbot.gd:31)
        bne @snd
@no:    lda #SFX_WRONG          ; :34
@snd:   jsr MG_SFX
@w:     jsr MG_WAITFRAME        ; the engine stops the effect after the program
        lda SFX_STATE
        bne @w
out:    lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        rts

; Button ev is pressed: click, the key lights up for a moment
press:  lda #SFX_CLICK          ; disablevacuumbot.gd:27
        jsr MG_SFX
        ldx ev
        lda #COL_PRESS
        jsr btn_colour
        lda #PRESS_FR
        sta i
@w:     jsr MG_WAITFRAME
        dec i
        bne @w
        ldx ev
        lda #COL_TEXT
        cpx hov
        bne btn_colour
        lda #COL_HOVER
        ; fall through
; X = button, A = colour: its three rows of colour cells
btn_colour:
        sta colour
        lda btn_w,x
        sta t0
        lda btn_col,x
        sta col
        lda #3
        sta t1
        lda btn_row,x
        tax
@r:     lda scr_lo,x
        clc
        adc col
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        ldy t0
        lda colour
@c:     dey
        sta (sp_),y
        bne @c
        inx
        dec t1
        bne @r
        rts

; The button under the cursor -> hov, in the hover colour
hover:  lda MG_ZP_CX+1          ; column of the cursor
        lsr
        lda MG_ZP_CX
        ror
        lsr
        lsr
        sta t0
        lda MG_ZP_CY
        lsr
        lsr
        lsr
        sta t1
        ldx #NBTN-1
@b:     lda t1
        sec
        sbc btn_row,x
        cmp #3                  ; (above the button: a big number)
        bcs @no
        lda t0
        sec
        sbc btn_col,x
        cmp btn_w,x
        bcc @set
@no:    dex
        bpl @b                  ; none: X = $ff
@set:   cpx hov
        beq @r
        txa
        pha
        ldx hov
        bmi :+
        lda #COL_TEXT
        jsr btn_colour
:       pla
        sta hov
        tax
        bmi @r
        lda #COL_HOVER
        jmp btn_colour
@r:     rts

; Key i: frame and label
draw_key:
        lda #COL_TEXT
        sta colour
        lda btn_row,x
        sta row
        ldy #0                  ; the parts of `parts`: upper row
        jsr @line
        ldy #3
        jsr @line
        ldy #6
@line:  ldx i                   ; Y = left, middle and right character
        lda btn_w,x
        sta len
        lda parts,y
        sta buf
        lda parts+1,y
        ldx #1
@m:     sta buf,x
        inx
        cpx len
        bcc @m
        lda parts+2,y
        sta buf-1,x
        cpy #3
        bne @pr
        ldx i                   ; the middle row has the label
        cpx #EV_ESC
        bcs @wide
        txa
        adc #'A'                ; C = 0
        sta buf+1
        bne @pr
@wide:  bne @ent
        ldx #2
:       lda t_esc,x
        sta buf+1,x
        dex
        bpl :-
        bmi @pr
@ent:   ldx #4
:       lda t_ent,x
        sta buf+1,x
        dex
        bpl :-
@pr:    ldx i
        lda btn_col,x
        sta col
        ldx #<buf
        ldy #>buf
        lda len
        jsr print
        inc row
        rts

; The letters entered, "_" for the others
code:   ldx #CODELEN-1
        lda #UNDERSCORE
@l:     cpx n
        bcc @p
        sta entered,x
        dex
        bpl @l
@p:     lda #COL_TEXT
        sta colour
        lda #CMD_ROW
        sta row
        lda #CODE_COL
        sta col
        ldx #<entered
        ldy #>entered
        lda #CODELEN
        ; fall through
; X/Y = text, A = its length, at col, row
print:  stx tp
        sty tp+1
        sta len
        jmp bm_print

; The player speaks, in the two rows a text has in the rooms
say:    lda #1
        sta said
        lda #COL_SAY
        ldx #<t_long
        ldy #>t_long
        bne top                 ; (always)
unsay:  lda said
        beq topr
        lda #0
        sta said
        lda #COL_TEXT
        ldx #<t_blank
        ldy #>t_blank
top:    sta colour
        lda #0
        sta col
        sta row
        lda #40
        jsr print
        lda tp
        clc
        adc #40
        sta tp
        bcc :+
        inc tp+1
:       inc row
        jmp bm_print            ; len is still 40
topr:   rts

; A = row, X/Y = text (0 at the end): centred on the screen, in `colour`
centre_line:
        sta row
        stx tp
        sty tp+1
        lda #0
        sta col
        lda #40
        sta cnt
        jmp bm_centre

.include "kbd.inc"
.include "bmtext.inc"

.segment "RODATA"
; buttons A-Z, ESC, ENTER in the original's places: three rows of a keyboard, ESC to the left
; of Q, ENTER to the right of M. Column, row, width with the frame (each three rows high)
btn_col:
        ;     A   B   C   D   E   F   G   H   I   J   K   L   M
        .byte 8,  22, 16, 14, 13, 17, 20, 23, 28, 26, 29, 32, 28
        ;     N   O   P   Q   R   S   T   U   V   W   X   Y   Z
        .byte 25, 31, 34, 7,  16, 11, 19, 25, 19, 10, 13, 22, 10
        .byte 1, 32
btn_row:
        .byte 11, 14, 14, 11, 8,  11, 11, 11, 8,  11, 11, 11, 14
        .byte 14, 8,  8,  8,  8,  11, 8,  8,  14, 8,  14, 8,  14
        .byte 8, 14
btn_w:  .repeat 26
        .byte 3
        .endrepeat
        .byte 5, 7

parts:  .byte CH_TL, CH_T, CH_TR, CH_L, ' ', CH_R, CH_BL, CH_B, CH_BR

own_chars:
        .byte $e9, $4f, $49, $49, $00, $00, $00, $00    ; TM
        .byte $00, $3f, $40, $40, $40, $40, $40, $40
        .byte $00, $ff, $00, $00, $00, $00, $00, $00
        .byte $00, $fc, $02, $02, $02, $02, $02, $02
        .byte $40, $40, $40, $40, $40, $40, $40, $40
        .byte $02, $02, $02, $02, $02, $02, $02, $02
        .byte $40, $40, $40, $40, $40, $40, $3f, $00
        .byte $00, $00, $00, $00, $00, $00, $ff, $00
        .byte $02, $02, $02, $02, $02, $02, $fc, $00
own_end:
        .assert own_end - own_chars <= 128, error, "own_chars: copied with X counting down"

; keyboard matrix, column by column ($DC00), rows 0-7 ($DC01): event (kbd.inc)
keytab:
        .byte NONE, EV_ENTER, NONE, NONE, NONE, NONE, NONE, NONE ; DEL RET - - - - - -
        .byte NONE, 22, 0, NONE, 25, 18, 4, NONE        ; 3 W A 4 Z S E -
        .byte NONE, 17, 3, NONE, 2, 5, 19, 23           ; 5 R D 6 C F T X
        .byte NONE, 24, 6, NONE, 1, 7, 20, 21           ; 7 Y G 8 B H U V
        .byte NONE, 8, 9, NONE, 12, 10, 14, 13          ; 9 I J 0 M K O N
        .byte NONE, 15, 11, NONE, NONE, NONE, NONE, NONE ; + P L - . : @ ,
        .byte NONE, NONE, NONE, NONE, NONE, NONE, NONE, NONE
        .byte NONE, EV_ESC, NONE, NONE, NONE, NONE, 16, EV_ESC  ; 1 left-arrow - 2 - - Q STOP

secret: .byte "UPUPDOWN"        ; (capitals: screen codes = ASCII)

; Texts in screen codes: capitals and signs as ASCII, small letters minus 96
.macro  text s
        .repeat .strlen(s), k
        .if .strat(s, k) >= 97
        .byte .strat(s, k) - 96
        .else
        .byte .strat(s, k)
        .endif
        .endrepeat
.endmacro
t_title: text "Zero-Trace Disposal"
        .byte CH_TM
        text " Control Console"
        .byte 0
t_copy: text "(c) 1982 Kinamo"
        .byte 0
t_cmd:  text "Enter control command: "
t_esc:  text "ESC"
t_ent:  text "ENTER"
t_long: text "The input cannot be longer. I should try"  ; two rows of 40
        text "and hit ENTER.                          "
t_blank: .res 80, ' '
        .assert t_blank - t_long = 80, error, "t_long: two rows of 40 characters"

mg_end:

.segment "BSS"
entered: .res CODELEN
kbd_prev: .res 8
buf:    .res 8
bss_end:
        .assert bss_end <= MG_END, lderror, "too long"
