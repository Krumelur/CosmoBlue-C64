; =====================================================================================
; Chapter codes (#10). A program in the mini-game frame (#28) with two screens in the look
; of the dialog (src/minigames/dialog.s):
;
;   the page     (variable SAVE_POINT = a save point; script command chapter_code) shows
;                the save point's title and its code until fire is pressed. Fire counts
;                only after PAGE_WAIT frames, so a quick click on the last text before it
;                does not skip the page.
;   "Enter Code" (SAVE_POINT = 0: only in the main menu, started by the engine after it).
;                All digits and letters are there, in the usual order, although codes
;                use only 23 of them (cc_alphabet): with another one a code is not valid.
;                Characters are chosen with the cursor or typed on the keyboard: DEL
;                deletes, RUN/STOP or the left arrow key goes back. The eighth character
;                checks the code.
;                Result: A = 0 back to the menu; 1 the code is right, and SNAP holds the
;                state to start with. The engine then does what it does for Retry (#11,
;                state_restore). The game state itself is not touched here, so "Start New
;                Game" is as clean after a wrong code as without one.
;
; The format of the codes is defined in tools/chaptercode.py; the save points are declared
; in the scripts (save_point() in tools/cbscript.py) and come as tables in
; build/gen/ChapterCodes.inc (tools/build_game.py, write_save_points).
; The program stays below the inventory (MG_INV) and uses no MG_HI except SNAP.
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.segment "RODATA"
.include "ChapterCodes.inc"

COL_TITLE = $10             ; as in dialog.s: white on black
COL_TEXT  = $f0             ; light grey on black
COL_BTN   = $fb             ; light grey on grey
COL_HOVER = $1b             ; white on grey
NSYM      = 36              ; character buttons (key_chr); their numbers are also the events
EV_DEL    = NSYM            ; further buttons / events
EV_BACK   = NSYM + 1
NBTN      = NSYM + 2
NONE      = $ff
PAGE_WAIT = 75              ; frames
FIELD_ROW = 3               ; the eight boxes of the code on the input screen
MSG_ROW   = 7
GRID_ROW  = 9
GRID_COL  = 1               ; ten buttons in a row
WIDE_COL  = GRID_COL + 24   ; Delete and Back, behind the Z
PAGE_FIELD = 8              ; ... and on the page
CURSORCHR = 100             ; "_" where the next character goes

SNAP_INV  = MG_SNAP + $3E0  ; as in main.s: 16 items, count, room, marker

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
n       = MG_ZP_FREE+14     ; characters entered
i       = MG_ZP_FREE+15
frow    = MG_ZP_FREE+16     ; row of the code's boxes
kev     = MG_ZP_FREE+17     ; keyboard event
chr     = MG_ZP_FREE+18
t0      = MG_ZP_FREE+19
t1      = MG_ZP_FREE+20
; $40-$5f are free too (the engine's zero page is saved)
p       = $40               ; -> save point data
q       = $42               ; -> a byte of the state
v       = $44               ; 3 bytes: payload
w       = $47               ; 3 bytes
opt     = $4a               ; 2 bytes: options
bits    = $4c               ; 2 bytes: bit of the current option
doit    = $4e               ; change: 1 apply, 0 skip
nopt    = $4f
cmp_    = $50
bad     = $51

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d010
        sta $d020
        sta $d021
        lda #$0b                ; screen off while it is drawn
        sta $d011
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        ldx #VAR_SAVE_POINT
        jsr MG_GETVAR
        tax
        beq enter
        jmp page

; ------------------------------------------------------------------ "Enter Code" -------
enter:  jsr MUS_IRQ_ON          ; the menu's music plays on; no other IRQ
        jsr bm_clear
        lda #COL_TITLE
        sta colour
        lda #1
        ldx #<t_enter
        ldy #>t_enter
        jsr centre_line
        ldx #NBTN-1             ; the buttons and their labels
@b:     stx i
        lda #COL_BTN
        jsr btn_colour
        ldx i
        cpx #NSYM
        bcs @nb
        lda key_chr,x
        sta chr
        lda btn_col,x
        clc
        adc #1
        sta col
        ldy btn_row,x
        iny
        sty row
        jsr print_chr
@nb:    ldx i
        dex
        bpl @b
        ldy #GRID_ROW+13        ; labels of the two wide buttons
        sty row
        lda #<t_del
        ldx #>t_del
        ldy #WIDE_COL
        jsr wide_label
        lda #<t_back
        ldx #>t_back
        ldy #WIDE_COL+8
        jsr wide_label
        lda #NONE
        sta hov
        lda #0
        sta n
        lda #FIELD_ROW
        sta frow
        jsr field
        ldx #<t_help
        ldy #>t_help
        jsr message
        jsr keys                ; keys already held down do not count
        lda #160
        sta MG_ZP_CX
        lda #0
        sta MG_ZP_CX+1
        lda #FIELD_ROW*8+12     ; between the two groups of boxes: on no button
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
        lda hov
        plp
        bcs @ev                 ; fire: the button under the cursor (NONE: nothing)
        jsr keys
        lda kev
@ev:    cmp #NONE
        beq loop
        cmp #EV_BACK
        beq @back
        cmp #EV_DEL
        beq @del
        ldx n
        cpx #8                  ; full (a wrong code): delete first
        beq loop
        tay
        lda key_chr,y
        sta syms,x
        inc n
        jsr field
        lda n
        cmp #8
        bne loop
        jsr decode
        bcs @ok
        ldx #<t_wrong
        ldy #>t_wrong
        jsr message
        jmp loop
@del:   lda n
        beq loop
        dec n
        jsr field
        ldx #<t_help
        ldy #>t_help
        jsr message
        jmp loop
@back:  lda #0
        beq @out
@ok:    lda #1
@out:   sei
        ldx #0
        stx $d01a
        stx $d015
        dex
        stx $d019
        rts

; X/Y = text -> the line below the code
message:
        lda #COL_TEXT
        sta colour
        lda #MSG_ROW
        ; fall through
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

; A/X = text, Y = column of a wide button, row: its label
wide_label:
        sta tp
        stx tp+1
        sty col
        lda #7
        sta cnt
        lda #COL_BTN
        sta colour
        jmp bm_centre

; chr at col, row, on a grey box
print_chr:
        lda #COL_BTN
        sta colour
        lda #<chr
        sta tp
        lda #>chr
        sta tp+1
        lda #1
        sta len
        jmp bm_print

; The eight boxes of the code: syms 0..n-1, then the cursor, then empty
field:  ldx #7
@l:     stx i
        lda #COL_BTN
        sta colour
        lda field_col,x
        sta col
        lda frow
        sta row
        ldy #2
        jsr box
        ldx i
        inc col
        ldy frow
        iny
        sty row
        lda #' '
        cpx n
        beq @cur
        bcs @put
        lda syms,x
        bne @put
@cur:   lda #CURSORCHR
@put:   sta chr
        jsr print_chr
        ldx i                   ; (white: print_chr made it the colour of a button)
        ldy frow
        iny
        lda scr_lo,y
        sta sp_
        lda scr_hi,y
        sta sp_+1
        ldy field_col,x
        iny
        lda #COL_HOVER
        sta (sp_),y
        dex
        bpl @l
        rts

; Three rows from `row`, Y+1 cells from `col`: colour cells
box:    sty t0
        lda #3
        sta t1
        ldx row
@r:     lda scr_lo,x
        clc
        adc col
        sta sp_
        lda scr_hi,x
        adc #0
        sta sp_+1
        ldy t0
        lda colour
@c:     sta (sp_),y
        dey
        bpl @c
        inx
        dec t1
        bne @r
        rts

; X = button, A = colour
btn_colour:
        sta colour
        lda btn_col,x
        sta col
        lda btn_row,x
        sta row
        ldy btn_w,x
        jmp box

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
        cmp btn_w,x             ; btn_w = width - 1
        beq @set
        bcc @set
@no:    dex
        bpl @b                  ; none: X = $ff
@set:   cpx hov
        beq @r
        txa
        pha
        ldx hov
        bmi :+
        lda #COL_BTN
        jsr btn_colour
:       pla
        sta hov
        tax
        bmi @r
        lda #COL_HOVER
        jmp btn_colour
@r:     rts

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

; ------------------------------------------------------------------ the page -----------
page:   stx v
        jsr point_ptr
        bcc @end                ; no such save point: cannot happen
        jsr bm_clear
        jsr encode
        lda #COL_TITLE
        sta colour
        lda #4
        ldx title
        ldy title+1
        jsr centre_line
        lda #8
        sta n
        lda #PAGE_FIELD
        sta frow
        jsr field
        lda #COL_TEXT
        sta colour
        lda #13
        ldx #<t_page1
        ldy #>t_page1
        jsr centre_line
        lda #15
        ldx #<t_page2
        ldy #>t_page2
        jsr centre_line
        lda #16
        ldx #<t_page3
        ldy #>t_page3
        jsr centre_line
        jsr MG_WAITFRAME
        lda #$3b
        sta $d011
        lda #PAGE_WAIT
        sta i
@w:     jsr MG_WAITFRAME
        jsr MG_READJOY          ; fire pressed meanwhile is used up
        dec i
        bne @w
        lda #COL_TITLE
        sta colour
        lda #20
        ldx #<t_fire
        ldy #>t_fire
        jsr centre_line
@f:     jsr MG_WAITFRAME
        jsr MG_READJOY
        bcc @f
@end:   lda #0
        rts

; ------------------------------------------------------------------ the code -----------
; X = save point -> C = 1, p behind its title; or C = 0: there is none. Copies room and
; marker to SNAP_INV+17/18 and the title's address to `title`.
point_ptr:
        cpx #CC_NPOINTS
        bcs @no
        lda cc_point_lo,x
        sta p
        lda cc_point_hi,x
        beq @no
        sta p+1
        stx t0
        jsr fetch
        sta room
        jsr fetch
        sta marker
        jsr fetch
        sta title
        jsr fetch
        sta title+1
        ldx t0
        sec
        rts
@no:    clc
        rts

; The next byte of the save point data (X kept)
fetch:  ldy #0
        lda (p),y
        inc p
        bne :+
        inc p+1
:       tay                     ; flags of A
        rts

; A change (items, bytes to set): applied to SNAP if doit = 1, else skipped
change: jsr fetch
        sta cnt
        beq @pk
@it:    jsr fetch
        ldx doit
        beq @i2
        ldx SNAP_INV+16
        sta SNAP_INV,x
        inc SNAP_INV+16
@i2:    dec cnt
        bne @it
@pk:    jsr fetch
        sta cnt
        beq @r
@pl:    jsr fetch
        clc
        adc #<MG_SNAP
        sta q
        jsr fetch
        adc #>MG_SNAP           ; (fetch keeps C)
        sta q+1
        jsr fetch
        ldx doit
        beq @p2
        ldy #0
        sta (q),y
@p2:    dec cnt
        bne @pl
@r:     rts

; v = save point, p from point_ptr -> syms: the code for the current game state
encode: lda #0
        sta opt
        sta opt+1
        sta doit
        sta bits+1
        lda #1
        sta bits
        jsr change
        jsr fetch
        sta nopt
        beq @pay
@o:     jsr test
        bcc @no
        lda opt
        ora bits
        sta opt
        lda opt+1
        ora bits+1
        sta opt+1
@no:    asl bits
        rol bits+1
        jsr change
        jsr change
        dec nopt
        bne @o
@pay:   ; entry for tools/code_test.py: v = save point, opt = options
enc_payload:
        ldx #0
        stx v+2
        lda opt                 ; payload = options * 32 + save point
        ldx #5
@sh:    asl
        rol opt+1
        rol v+2
        dex
        bne @sh
        ora v
        sta v
        lda opt+1
        sta v+1
        ldx #3                  ; four digits in base 23, the lowest first
@dig:   lda #0
        ldy #24
@div:   asl v
        rol v+1
        rol v+2
        rol
        cmp #CC_P
        bcc :+
        sbc #CC_P
        inc v
:       dey
        bne @div
        sta digs,x
        dex
        bpl @dig
        ldx #0                  ; check digits: rows of cc_check times the data digits
        stx i                   ; i: place in cc_check
@chk:   lda #0
        sta t0                  ; t0: data digit
@sum:   ldy i
        pha
        lda cc_check,y
        sta t1
        pla
        ldy t0
        jsr muladd
        inc i
        inc t0
        ldy t0
        cpy #4
        bne @sum
        sta digs+4,x
        inx
        cpx #4
        bne @chk
        ldx #7                  ; mask
@m:     lda digs,x
        clc
        adc cc_mask,x
        jsr mod
        tay
        lda cc_alphabet,y
        sta syms,x
        dex
        bpl @m
        rts

; A = A + t1 * digs[Y] mod 23 (A below 23)
muladd: dec t1
        bmi @r
        clc
        adc digs,y
        jsr mod
        jmp muladd
@r:     rts
mod:    cmp #CC_P
        bcc :+
        sbc #CC_P
:       rts

; p at an option -> C = 1: its condition holds in the game state. p behind the test
test:   jsr fetch
        clc
        adc #<MG_STATE
        sta q
        jsr fetch
        adc #>MG_STATE
        sta q+1
        jsr fetch
        sta t0
        jsr fetch
        sta cmp_
        jsr fetch
        sta t1
        ldy #0
        lda (q),y
        and t0
        ldx cmp_                ; CMP_EQ, NE, LT, GE (cbscript.py)
        cmp t1
        beq @eq
        bcs @gt
        cpx #1                  ; below: NE, LT
        beq @yes
        cpx #2
        beq @yes
        bne @no
@eq:    cpx #0                  ; equal: EQ, GE
        beq @yes
        cpx #3
        beq @yes
        bne @no
@gt:    cpx #1                  ; above: NE, GE
        beq @yes
        cpx #3
        bne @no
@yes:   sec
        rts
@no:    clc
        rts

; syms -> C = 1: a valid code, SNAP = the state to start with; C = 0: not valid
decode: ldx #7
@m:     lda syms,x              ; character -> its place in the alphabet
        ldy #CC_P-1
@find:  cmp cc_alphabet,y
        beq @found
        dey
        bpl @find
        jmp no                  ; one that no code has
@found: tya                     ; mask off
        sec
        sbc cc_mask,x
        bcs :+
        adc #CC_P
:       sta digs,x
        dex
        bpl @m
        lda #1                  ; the polynomial must be 0 for x = 1, 2, 4, 8
        sta t0
@x:     ldy #0
        tya
@horn:  sta t1                  ; s = s * x + digit
        lda digs,y
        ldx t0
@mul:   clc
        adc t1
        jsr mod
        dex
        bne @mul
        iny
        cpy #8
        bne @horn
        cmp #0
        beq :+
        jmp no
:       asl t0
        lda t0
        cmp #16
        bne @x
        lda #0                  ; the payload
        sta v
        sta v+1
        sta v+2
        tax
@d:     ldy #2
:       lda v,y
        sta w,y
        dey
        bpl :-
        lda digs,x
        sta v
        lda #0
        sta v+1
        sta v+2
        ldy #CC_P
@a:     clc
        lda v
        adc w
        sta v
        lda v+1
        adc w+1
        sta v+1
        lda v+2
        adc w+2
        sta v+2
        dey
        bne @a
        inx
        cpx #4
        bne @d
        lda v+2
        cmp #4                  ; more than 18 bits
        bcc :+
        jmp no
:
        lda v
        and #31
        pha
        ldx #5
@s:     lsr v+2
        ror v+1
        ror v
        dex
        bne @s
        lda v
        sta opt
        lda v+1
        sta opt+1
        pla
        tax
dec_payload:                    ; X = save point, opt = options
        jsr point_ptr
        bcs :+
        jmp no
:
        ldx #0                  ; SNAP = the clean state of a new game ...
@c:
.repeat 4, k
        lda MG_STATE + k*256,x
        sta MG_SNAP + k*256,x
.endrepeat
        inx
        bne @c
        stx SNAP_INV+16         ; no items
        lda room
        sta SNAP_INV+17
        lda marker
        sta SNAP_INV+18
        lda #1                  ; ... with the changes of the save point ...
        sta doit
        jsr change
        jsr fetch
        sta nopt
        beq @end
@o:     ldx #5                  ; ... and of its options (their tests are skipped)
:       jsr fetch
        dex
        bne :-
        lsr opt+1
        ror opt
        lda #0
        rol
        sta doit
        jsr change
        lda doit
        eor #1
        sta doit
        jsr change
        dec nopt
        bne @o
@end:   lda opt                 ; option bits this save point does not have
        ora opt+1
        bne no
        sec
        rts
no:     clc
        rts

.include "bmtext.inc"

.segment "RODATA"
; the buttons: 1-9, 0, A-Z in rows of 10, 3 x 3 cells; the last row ends with two wide ones
key_chr: .byte 49, 50, 51, 52, 53, 54, 55, 56, 57, 48   ; 1-9, 0
        .repeat 26, k
        .byte 65 + k            ; A-Z
        .endrepeat
btn_col: .repeat NSYM, k
        .byte GRID_COL + (k .mod 10) * 4
        .endrepeat
        .byte WIDE_COL, WIDE_COL+8
btn_row: .repeat NSYM, k
        .byte GRID_ROW + (k / 10) * 4
        .endrepeat
        .byte GRID_ROW+12, GRID_ROW+12
btn_w:  .repeat NSYM            ; width - 1
        .byte 2
        .endrepeat
        .byte 6, 6
field_col: .byte 3, 7, 11, 15, 22, 26, 30, 34

colsel: .byte $fe, $fd, $fb, $f7, $ef, $df, $bf, $7f

; keyboard matrix, column by column ($DC00), rows 0-7 ($DC01): event
keytab:
        .byte EV_DEL, NONE, NONE, NONE, NONE, NONE, NONE, NONE   ; DEL RET - - - - - -
        .byte 2, 32, 10, 3, 35, 28, 14, NONE   ; 3 W A 4 Z S E -
        .byte 4, 27, 13, 5, 12, 15, 29, 33   ; 5 R D 6 C F T X
        .byte 6, 34, 16, 7, 11, 17, 30, 31   ; 7 Y G 8 B H U V
        .byte 8, 18, 19, 9, 22, 20, 24, 23   ; 9 I J 0 M K O N
        .byte NONE, 25, 21, NONE, NONE, NONE, NONE, NONE   ; + P L - . : @ ,
        .byte NONE, NONE, NONE, NONE, NONE, NONE, NONE, NONE   ; pound * ; - - = up /
        .byte 0, EV_BACK, NONE, 1, NONE, NONE, 26, EV_BACK   ; 1 left-arrow - 2 - - Q STOP

; texts (screen codes)
t_enter: .byte 69, 14, 20, 5, 18, 32, 67, 15, 4, 5, 0   ; Enter Code
t_help: .byte 84, 25, 16, 5, 32, 20, 8, 5, 32, 3, 15, 4, 5, 32, 15, 18, 32, 16, 9, 3, 11, 32, 9, 20, 19, 32, 3, 8, 1, 18, 1, 3, 20, 5, 18, 19, 0   ; Type the code or pick its characters
t_wrong: .byte 32, 32, 32, 32, 32, 32, 32, 84, 8, 9, 19, 32, 3, 15, 4, 5, 32, 9, 19, 32, 14, 15, 20, 32, 22, 1, 12, 9, 4, 32, 32, 32, 32, 32, 32, 32, 0   ; This code is not valid (as wide as t_help, which it replaces)
t_del: .byte 68, 5, 12, 5, 20, 5, 0   ; Delete
t_back: .byte 66, 1, 3, 11, 0   ; Back
t_page1: .byte 87, 18, 9, 20, 5, 32, 4, 15, 23, 14, 32, 20, 8, 9, 19, 32, 3, 15, 4, 5, 46, 0   ; Write down this code.
t_page2: .byte 34, 69, 14, 20, 5, 18, 32, 67, 15, 4, 5, 34, 32, 9, 14, 32, 20, 8, 5, 32, 13, 1, 9, 14, 32, 13, 5, 14, 21, 0   ; "Enter Code" in the main menu
t_page3: .byte 2, 18, 9, 14, 7, 19, 32, 25, 15, 21, 32, 2, 1, 3, 11, 32, 20, 15, 32, 20, 8, 9, 19, 32, 16, 15, 9, 14, 20, 46, 0   ; brings you back to this point.
t_fire: .byte 80, 18, 5, 19, 19, 32, 6, 9, 18, 5, 32, 20, 15, 32, 3, 15, 14, 20, 9, 14, 21, 5, 0   ; Press fire to continue

mg_end:

.segment "BSS"
syms:   .res 8                  ; the characters of the code (screen codes; digits and letters: as ASCII)
digs:   .res 8                  ; its digits
kbd_prev: .res 8                ; keys held down at the last scan, per column
title:  .res 2
room:   .res 1
marker: .res 1
bss_end:
        .assert bss_end <= MG_INV, lderror, "the program overwrites the inventory"
