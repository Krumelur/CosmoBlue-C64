; =====================================================================================
; Main menu (#17): the title screen the cartridge boots into.
; Port of godot/scenes/main_menu/main_menu.tscn and main_menu.gd, static (the raster
; bars belong to the intro, #20). A program in the mini-game frame (#28): the engine
; starts it at boot (src/engine/main.s, start) and loads the first room when it returns.
;
; Buttons as in the original, "Enter Code" in the place of "Continue Game", no
; "Language" (English only):
;   Enter Code      no codes yet (#10): shows a hint below the buttons
;   Start New Game  returns to the engine, which starts the game
;   About           the original's About text, page by page in text mode
;
; Screen: hires bitmap (buttons, stars, the shuttle's exhaust; the texts are drawn into
; it with the C64 font at start), the moon as 12 multicolor sprites (3 wide, 4 bands of
; 21 lines, sprites 2-4 and 5-7 take turns), the shuttle as 3 hires sprites (one per
; colour) that bob like in the original. A raster IRQ moves the sprites from band to
; band. Data: build/gen/Menu.inc (tools/menu_gfx.py, from a Godot render of the menu);
; the bitmap, its colours and the About pages stay on the cartridge (segment CART).
; =====================================================================================
.include "mgapi.inc"

SCRBM   = $C000             ; colours of the bitmap; sprite pointers at $C3F8
SCRTX   = $C400             ; text screen (About)
CHARS   = $C800             ; the engine's copy of the C64 font
BITMAP  = $E000
COLRAM  = $D800
SPRRAM  = $D000             ; moon and shuttle sprites: RAM under the I/O, slots 64-78
SPRSLOT = (SPRRAM - $C000) / 64
START_CX = 204              ; the cursor starts on "Start New Game"
START_CY = 62
BTN_START = 1               ; button numbers
BTN_ABOUT = 2

tp      = MG_ZP_FREE        ; text pointer
tx      = MG_ZP_FREE+2      ; text position: x (word), y
ty      = MG_ZP_FREE+4
gl      = MG_ZP_FREE+5      ; glyph pointer
bp      = MG_ZP_FREE+7      ; bitmap pointer
sh      = MG_ZP_FREE+9      ; x & 7
ln      = MG_ZP_FREE+10     ; glyph line
gb      = MG_ZP_FREE+11     ; glyph byte, shifted, and what spills into the next cell
gs      = MG_ZP_FREE+12
yy      = MG_ZP_FREE+13
hov     = MG_ZP_FREE+14     ; button under the cursor, $ff none
istate  = MG_ZP_FREE+15
bob     = MG_ZP_FREE+16
tmp     = MG_ZP_FREE+17
page    = MG_ZP_FREE+18
hp      = MG_ZP_FREE+19     ; word
cnt     = MG_ZP_FREE+21
ntext   = MG_ZP_FREE+22     ; texts drawn: MN_NTEXT, or MN_ALLTEXT with the hint
bt      = MG_ZP_FREE+23     ; boot screen: record pointer (word)
cur     = MG_ZP_FREE+25     ; cursor address (word)
curon   = MG_ZP_FREE+27     ; cursor shown at all
blink   = MG_ZP_FREE+28     ; frames to the next blink, phase (bit 0: block shown)
phase   = MG_ZP_FREE+29
bflags  = MG_ZP_FREE+30
CURCHR  = $1e               ; screen code that becomes the cursor block (no reverse font)
BLINK   = 20                ; frames per blink phase, like the KERNAL

.segment "HEADER"
        .word mg_end - MG_BASE  ; resident part: code and RODATA (not CART)

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        jsr boot_screen
        sei
        lda #0
        sta $d020
        sta $d021
        sta $d015
        sta $d010
        sta bob
        lda #$0b
        sta $d011
        ldx #7                  ; e acute (René) into the font
@ac:    lda mn_acute,x
        sta a:CHARS+MN_ACUTE_E*8,x
        dex
        bpl @ac
        lda #$34                ; sprites to the RAM under the I/O
        sta $01
        ldx #0
@sp:
.repeat 4, i                     ; 1 KB: up to 16 sprites
        lda mn_sprites+i*256,x
        sta SPRRAM+i*256,x
.endrepeat
        inx
        bne @sp
        lda #$35
        sta $01
        lda #MN_NTEXT
        sta ntext
        lda #<START_CX
        sta MG_ZP_CX
        lda #>START_CX
        sta MG_ZP_CX+1
        lda #START_CY
        sta MG_ZP_CY
        jsr menu_screen

loop:   jsr MG_WAITFRAME
        jsr MG_READJOY
        php
        jsr MG_CURSOR
        jsr hover
        plp
        bcc loop
        lda hov
        bmi loop
        cmp #BTN_START
        beq @start
        cmp #BTN_ABOUT
        beq @about
        lda ntext               ; Enter Code: the hint
        cmp #MN_NTEXT
        bne loop
@h:     ldx ntext
        jsr draw_text
        inc ntext
        lda ntext
        cmp #MN_ALLTEXT
        bne @h
        beq loop
@about: jsr about
        jsr menu_screen
        jmp loop
@start: sei                     ; back to the engine: it starts the game
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        rts

; The fake C64 boot screen of the original (load_screen.gd): header, READY., the LOAD
; command typed, searching, loading, RUN; text mode in the real colours. Fire skips it.
boot_screen:
        lda #0
        sta $d01a
        sta $d015
        lda #$0b
        sta $d011
        lda #14                 ; light blue on blue, light blue border
        sta $d020
        lda #6
        sta $d021
        ldx #0
@cl:    lda #32
        sta SCRTX,x
        sta SCRTX+$100,x
        sta SCRTX+$200,x
        sta SCRTX+$2e8,x
        lda #14
        sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$2e8,x
        inx
        bne @cl
        lda #$ff                ; the cursor block
        ldx #7
:       sta CHARS+CURCHR*8,x
        dex
        bpl :-
        lda #0
        sta curon
        lda #<SCRTX
        sta cur
        lda #>SCRTX
        sta cur+1
        lda #<mn_boot
        sta bt
        lda #>mn_boot
        sta bt+1
        lda #$12                ; text screen $C400, font $C800
        sta $d018
        lda #$08
        sta $d016
        lda #$1b
        sta $d011
@rec:   ldy #1
        lda (bt),y
        cmp #$ff
        bne :+
        rts
:       jsr cur_off
        ldy #0                  ; tp: where the line goes
        lda (bt),y
        sta tp
        iny
        lda (bt),y
        sta tp+1
        ldy #4
        lda (bt),y
        sta bflags
        ldy #6
@ch:    lda (bt),y
        beq @eol
        sty tmp
        ldy #0
        sta (tp),y
        inc tp
        bne :+
        inc tp+1
:       lda bflags
        lsr
        bcc @nx                 ; not typed: the whole line at once
        lda tp
        sta cur
        lda tp+1
        sta cur+1
        lda #1
        sta curon
        jsr cur_reset
        lda #MN_BOOT_CHAR
        jsr bwait
        bcs @end
@nx:    ldy tmp
        iny
        bne @ch
@eol:   iny                     ; length of the record
        sty tmp
        lda tp                  ; the cursor was at the end of the line (if at all)
        sta cur
        lda tp+1
        sta cur+1
        jsr cur_off
        ldy #2                  ; the cursor goes to the next line
        lda (bt),y
        sta cur
        iny
        lda (bt),y
        sta cur+1
        lda bflags
        lsr
        lsr
        and #1
        sta curon
        jsr cur_reset
        ldy #5                  ; the pause after the line
        lda (bt),y
        pha
        lda bt                  ; next record
        clc
        adc tmp
        sta bt
        bcc :+
        inc bt+1
:       pla
        jsr bwait
        bcs @end
        jmp @rec
@end:   rts

; A = frames to wait (0: none) with the cursor blinking. C = 1: fire pressed.
bwait:  tax
        beq @r
@f:     txa
        pha
        jsr MG_WAITFRAME
        dec blink
        bne :+
        lda #BLINK
        sta blink
        lda phase
        eor #1
        sta phase
:       jsr cur_draw
        jsr MG_READJOY
        pla
        tax
        bcs @x
        dex
        bne @f
@r:     clc
@x:     rts

cur_reset:
        lda #BLINK
        sta blink
        lda #1
        sta phase
cur_draw:
        lda curon
        and phase
        beq cur_off
        lda #CURCHR
        .byte $2c               ; skip the next instruction
cur_off:
        lda #32
        ldy #0
        sta (cur),y
        rts

; The menu: bitmap and colours from the cartridge, the texts, VIC and IRQ.
menu_screen:
        sei
        lda #0
        sta $d01a
        sta $d015
        lda #$0b
        sta $d011
        lda #<mn_bitmap
        ldx #>mn_bitmap
        jsr fl_src
        lda #<BITMAP
        ldx #>BITMAP
        jsr fl_go8000
        lda #<mn_colours
        ldx #>mn_colours
        jsr fl_src
        lda #<SCRBM
        ldx #>SCRBM
        jsr fl_go1000
        ldx #0
@t:     stx cnt
        jsr draw_text
        ldx cnt
        inx
        cpx ntext
        bne @t
        lda #$ff
        sta hov
        lda #$08                ; hires bitmap at $E000, colours at $C000
        sta $d018
        sta $d016
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #0
        sta istate
        lda #251
        sta $d012
        lda #$3b
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        jsr MG_CURSOR_ON
        lda #$ff
        sta $d015
        cli
        rts

; A/X = source on the cartridge (as linked)
fl_src: sta MG_ZP_FLSRC
        stx MG_ZP_FLSRC+1
        rts
; A/X = destination; 1000 or 8000 bytes
fl_go1000:
        ldy #<1000
        sty MG_ZP_FLLEN
        ldy #>1000
        bne fl_go
fl_go8000:
        ldy #<8000
        sty MG_ZP_FLLEN
        ldy #>8000
fl_go:  sty MG_ZP_FLLEN+1
        sta MG_ZP_FLDST
        stx MG_ZP_FLDST+1
        jmp MG_FLASH_READ       ; with interrupts off: it maps the KERNAL in

; About: the pages in text mode, fire turns the page; after the last one back.
about:  lda #0
        sta page
@pg:    sei
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        lda #$0b
        sta $d011
        ldy page
        lda mn_page_lo,y
        ldx mn_page_hi,y
        jsr fl_src
        lda #<SCRTX
        ldx #>SCRTX
        jsr fl_go1000
        ldx page                ; the colours follow the screen codes
        lda mn_page_lo,x
        clc
        adc #<1000
        sta MG_ZP_FLSRC
        lda mn_page_hi,x
        adc #>1000
        sta MG_ZP_FLSRC+1
        lda #<COLRAM
        ldx #>COLRAM
        jsr fl_go1000
        lda #$12                ; text screen $C400, font $C800
        sta $d018
        lda #$08
        sta $d016
        lda #$1b
        sta $d011
@w:     jsr MG_WAITFRAME
        jsr MG_READJOY
        bcc @w
        inc page
        lda page
        cmp #MN_NPAGES
        bne @pg
        rts

; The button under the cursor gets the hover colour, the one before the normal one.
hover:  ldx #$ff
        lda MG_ZP_CX
        sec
        sbc #<MN_BTN_X
        tay
        lda MG_ZP_CX+1
        sbc #>MN_BTN_X
        bne @set                ; left of the buttons, or far right
        cpy #MN_BTN_W
        bcs @set
        ldx #MN_NBTN-1
@b:     lda MG_ZP_CY
        cmp mn_btn_y0,x
        bcc @nx
        cmp mn_btn_y1,x
        bcc @set
        beq @set
@nx:    dex
        bpl @b
@set:   cpx hov
        beq @r
        txa
        pha
        ldx hov
        bmi @no
        lda #MN_COL_NORMAL
        jsr btn_col
@no:    pla
        sta hov
        tax
        bmi @r
        lda #MN_COL_HOVER
        jmp btn_col
@r:     rts

; X = button, A = colour byte -> the colour cells of its label
btn_col:
        sta tmp
        lda mn_hl_lo,x
        sta hp
        lda mn_hl_hi,x
        sta hp+1
        ldy #0
        lda (hp),y
        sta cnt
@run:   ldy #1
        lda (hp),y
        sta bp
        iny
        lda (hp),y
        sta bp+1
        iny
        lda (hp),y
        tay
        dey
        lda tmp
@c:     sta (bp),y
        dey
        bpl @c
        lda hp
        clc
        adc #3
        sta hp
        bcc :+
        inc hp+1
:       dec cnt
        bne @run
        rts

; X = text number -> drawn into the bitmap with the C64 font (ORed, at any x)
draw_text:
        lda mn_txt_lo,x
        sta tp
        lda mn_txt_hi,x
        sta tp+1
        ldy #0
        lda (tp),y
        sta tx
        iny
        lda (tp),y
        sta tx+1
        iny
        lda (tp),y
        sta ty
        lda tp
        clc
        adc #3
        sta tp
        bcc @ch
        inc tp+1
@ch:    ldy #0
        lda (tp),y
        beq @done
        sta gl                  ; glyph = CHARS + code * 8
        tya
        asl gl
        rol
        asl gl
        rol
        asl gl
        rol
        adc #>CHARS
        sta gl+1
        lda tx
        and #7
        sta sh
        lda ty
        sta yy
        lda #0
        sta ln
@line:  lda yy
        lsr
        lsr
        lsr
        tax
        lda tx
        and #$f8
        clc
        adc row_lo,x
        sta bp
        lda tx+1
        adc row_hi,x
        sta bp+1
        ldy ln
        lda (gl),y
        sta gb
        lda #0
        sta gs
        ldx sh
        beq @ns
@sh:    lsr gb
        ror gs
        dex
        bne @sh
@ns:    lda yy
        and #7
        tay
        lda (bp),y
        ora gb
        sta (bp),y
        tya
        ora #8                  ; the same line of the next cell
        tay
        lda (bp),y
        ora gs
        sta (bp),y
        inc yy
        inc ln
        lda ln
        cmp #8
        bne @line
        lda tx
        clc
        adc #8
        sta tx
        bcc :+
        inc tx+1
:       inc tp
        bne :+
        inc tp+1
:       jmp @ch
@done:  rts

; Raster IRQ: the sprites from band to band.
;   line 251       sprites 2-4: moon band 0, 5-7: band 1
;   I_BAND2        (band 0 over) sprites 2-4: band 2
;   I_BAND3        (band 1 over) sprites 5-7: band 3
;   I_SHUTTLE      (band 2 over) sprites 2-4: the shuttle, hires, bobbing
MOON_Y   = MN_MOON_Y
I_BAND2  = MOON_Y + 21 + 2
I_BAND3  = MOON_Y + 42 + 2
I_SHUTTLE = MOON_Y + 63 + 2
        .assert I_SHUTTLE + 2 < MN_SHUTTLE_Y - 2, error, "shuttle too close to the moon"
irq:    pha
        txa
        pha
        lda $d019
        sta $d019
        ldx istate
        bne :+
        jmp @top
:       dex
        bne :+
        jmp @band2
:       dex
        bne :+
        jmp @band3
:
        lda #%11100000          ; the shuttle
        sta $d01c
        lda #MN_SHUTTLE_COL1
        sta $d029
        lda #MN_SHUTTLE_COL2
        sta $d02a
        lda #MN_SHUTTLE_COL3
        sta $d02b
        lda #MN_SHUTTLE_X
        sta $d004
        sta $d006
        sta $d008
        ldx bob
        lda mn_bob,x
        clc
        adc #MN_SHUTTLE_Y
        sta $d005
        sta $d007
        sta $d009
        lda #SPRSLOT+12
        sta SCRBM+$3fa
        lda #SPRSLOT+13
        sta SCRBM+$3fb
        lda #SPRSLOT+14
        sta SCRBM+$3fc
        lda #251
        ldx #0
        jmp @next
@band2: lda #MOON_Y+42
        sta $d005
        sta $d007
        sta $d009
        lda #SPRSLOT+6
        sta SCRBM+$3fa
        lda #SPRSLOT+7
        sta SCRBM+$3fb
        lda #SPRSLOT+8
        sta SCRBM+$3fc
        lda #I_BAND3
        ldx #2
        jmp @next
@band3: lda #MOON_Y+63
        sta $d00b
        sta $d00d
        sta $d00f
        lda #SPRSLOT+9
        sta SCRBM+$3fd
        lda #SPRSLOT+10
        sta SCRBM+$3fe
        lda #SPRSLOT+11
        sta SCRBM+$3ff
        lda #I_SHUTTLE
        ldx #3
        jmp @next
@top:   lda #%11111100          ; the moon: multicolor
        sta $d01c
        lda #MN_MC1
        sta $d025
        lda #MN_MC2
        sta $d026
        lda #MN_MOONCOL
        ldx #5
:       sta $d029,x
        dex
        bpl :-
        lda #MN_MOON_X
        sta $d004
        sta $d00a
        lda #MN_MOON_X+24
        sta $d006
        sta $d00c
        lda #MN_MOON_X+48
        sta $d008
        sta $d00e
        lda #MOON_Y
        sta $d005
        sta $d007
        sta $d009
        lda #MOON_Y+21
        sta $d00b
        sta $d00d
        sta $d00f
        ldx #5
:       txa
        clc
        adc #SPRSLOT
        sta SCRBM+$3fa,x
        dex
        bpl :-
        ldx bob
        inx
        cpx #MN_BOBLEN
        bcc :+
        ldx #0
:       stx bob
        lda #I_BAND2
        ldx #1
@next:  sta $d012
        stx istate
        pla
        tax
        pla
        rti

.segment "RODATA"
row_lo: .repeat 25, i
        .byte <(BITMAP + i*320)
        .endrepeat
row_hi: .repeat 25, i
        .byte >(BITMAP + i*320)
        .endrepeat

.include "Menu.inc"
mg_end:
        .assert mg_end <= MG_END, lderror, "resident part too big"
        .assert MN_MOON_X + 48 < 256 && MN_SHUTTLE_X < 256, error, "sprite x above 255"
        .assert MN_NSPR <= 16, error, "more sprites than the copy loop moves"
