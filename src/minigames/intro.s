; =====================================================================================
; Intro (#20): a homage to the cracktros, port of godot/scenes/Intro/intro.gd.
;
; The title picture over a moving star field, the shuttle that flies up from the horizon,
; hovers and leaves again, a scroll text over the dithered floor and a raster bar that
; swings over the scroll text: on its way down in front of the text, on its way up
; behind it. Simplified with René: the bar runs from the start, and the background
; flashes every 15 seconds. The intro ends after 118 s (the length of the original's
; music, intro_timing.ogg) or with a click.
;
; Start flow (docs/ENGINE.md): the engine starts this program once at boot. It first
; shows the original's fake C64 load screen (godot/scenes/LoadScreen/: its header,
; LOAD "COSMO BLUE",8,1 typed, searching, loading, RUN; fire skips it), then the intro.
; The music (#72, src/music/) starts with the intro and plays on in the main menu: this
; program calls MUS_TICK from its own IRQ, the engine keeps it going in between.
;
; Screen (VIC bank 3):
;   rows 0-16   multicolor bitmap $E000, colours $C000/$D800: the title picture
;   row 17      hires text: the subtitle in the C64 font (purple)
;   rows 18-24  multicolor text: floor (dither = %01 = $d022), scroller
;               in rows 21-22 (2x2 characters per letter, art/font/intro_font.txt)
; The screen matrix is $C000 for all rows. Charsets: $C800 and $F800 (the same
; characters with the floor's dither shifted by one pixel: switched every frame, the
; dither stands still while the zone scrolls by one multicolor pixel), $D000 empty.
;
; Raster: irq1 (line IN_SYNC_RASTER-1) starts irq2 one line later with one cycle of
; jitter; irq2 runs the generated, cycle-exact zone_body (tools/intro_gfx.py), which
; writes $d021, $d022 and $d018 for every line from IN_ZONE_Y to 199 in the border
; before it, from the tables z21, z22, z18 that the main loop builds every frame:
;   no bar:            $d021 background, $d022 dither colour, $d018 charset of the phase
;   bar, behind text:  $d021 = $d022 = bar colour (hides the dither), charset as above
;   bar, in front:     $d021 = bar colour, $d018 = the empty charset
; No sprite may be on these lines (their DMA would break the timing): the shuttle and
; its exhaust are cut at IN_CLIP_Y and rise from behind the subtitle.
; Sprites: 0 shuttle outline (hires), 1 shuttle body (multicolor), 2 exhaust (hires);
; all behind the picture's %10/%11 pixels. Data from build/gen/Intro.inc.
; =====================================================================================
.include "mgapi.inc"
.include "IntroDefs.inc"

SCR     = $C000
COLRAM  = $D800
BITMAP  = $E000
CHARS0  = $C800
CHARS1  = $F800
BLANK   = $D000
SPRBUF  = $C400             ; slots 16-18: the sprites as shown (cut at IN_CLIP_Y)
D018_BM = $08               ; bitmap $E000, screen $C000
D018_C0 = $02               ; charset $C800
D018_C1 = $0E               ; charset $F800
D018_NO = $04               ; charset $D000 (empty)

FPS        = 50
END_FRAMES = 118 * FPS      ; intro_timing.ogg is 118 s long
FLASH_EVERY = 15 * FPS
LEAVE_FRAME = 106 * FPS     ; intro.gd:82, the shuttle leaves
SPEED      = 77             ; shuttle_speed 15 px/s = 0.3 px per frame (x 256)
TARGET_TOP = 73             ; ShuttleTarget y 82.98 - 9.5 (half the sprite)
START_HI   = 239            ; start y 249.35 - 9.5 = 239.85
START_LO   = 218
NSTARS     = 25             ; intro.tscn StarField amount

; zero page ($E0-$FF: used by no helper)
fflag   = $e0               ; set by irq2 once per frame
frame   = $e1               ; 2
xs      = $e3               ; x scroll 6, 4, 2, 0
half    = $e4               ; scroller: left or right half of the current glyph
tptr    = $e5               ; 2: position in in_text
barph   = $e7               ; frame of the bar's swing (0..IN_BAR_PERIOD-1)
bgcol   = $e8
flash_i = $e9               ; position in flash_seq, $ff = no flash
flash_t = $ea               ; 2: frames until the next flash
d018tx  = $ec               ; $d018 for the text lines in this frame
zone_d016 = $ed             ; $d016 for the scrolling lines (read by zone_body)
sy_lo   = $ee               ; shuttle top (8.8)
sy_hi   = $ef
sstate  = $f0               ; 0 rising, 1 hovering, 2 leaving, 3 gone
bobi    = $f1
ex_c    = $f2               ; exhaust: frames left of this picture, picture 0-11
ex_f    = $f3
ptr     = $f4               ; 2
ptr2    = $f6               ; 2
tmp     = $f8
tmp2    = $f9
rnd     = $fa
stopp   = $fb               ; shuttle top this frame
cnt     = $fc
sidx    = $fd
; the load screen's, before the intro's
b_tp    = $e0               ; where the line goes (word)
b_bt    = $e2               ; record pointer (word)
b_cur   = $e4               ; cursor address (word)
b_curon = $e6               ; cursor shown at all
b_blink = $e7               ; frames to the next blink
b_phase = $e8               ; bit 0: block shown
b_flags = $e9
b_tmp   = $ea
BT_SCR    = $C400           ; the load screen's text screen
BT_CURCHR = $1e             ; screen code that becomes the cursor block (no reverse font)
BT_BLINK  = 20              ; frames per blink phase, like the KERNAL

.segment "HEADER"
        .word mg_end - MG_BASE  ; resident part

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        jsr boot_screen         ; the load screen first (#17); fire skips it
        sei
        lda #$0b
        sta $d011
        lda #0
        sta $d015
        sta $d020
        sta $d021
        ; the subtitle's characters from the engine's charset (C64 font) before the
        ; scroller's charset replaces it
        ldx #0
        stx tmp2
@sv:    ldx tmp2
        lda in_sub_rom,x
        sta ptr
        lda #0
        asl ptr
        rol
        asl ptr
        rol
        asl ptr
        rol
        adc #>CHARS0
        sta ptr+1
        txa
        asl
        asl
        asl
        tax
        ldy #0
@sv2:   lda (ptr),y
        sta subbuf,x
        inx
        iny
        cpy #8
        bne @sv2
        inc tmp2
        lda tmp2
        cmp #IN_SUB_N
        bne @sv

        .macro FL src, dst, len
        lda #<src
        sta MG_ZP_FLSRC
        lda #>src
        sta MG_ZP_FLSRC+1
        lda #<dst
        sta MG_ZP_FLDST
        lda #>dst
        sta MG_ZP_FLDST+1
        lda #<(len)
        sta MG_ZP_FLLEN
        lda #>(len)
        sta MG_ZP_FLLEN+1
        jsr MG_FLASH_READ
        .endmacro
        FL in_bitmap, BITMAP, IN_BM_ROWS*320
        FL in_screen, SCR, IN_BM_ROWS*40
        FL in_colram, COLRAM, IN_BM_ROWS*40
        FL in_star, star_tab, IN_BM_ROWS*40
        FL in_chars0, CHARS0, IN_NCHARS*8
        FL in_chars1, CHARS1, IN_NCHARS*8
        FL in_sprites, spr_src, 14*64

        ldx #IN_SUB_N*8-1       ; the subtitle's characters after the scroller's
@sc:    lda subbuf,x
        sta CHARS0+IN_SUB_FIRST*8,x
        sta CHARS1+IN_SUB_FIRST*8,x
        dex
        bpl @sc
        lda #$34                ; the empty charset under the I/O area
        sta $01
        lda #>BLANK
        sta ptr+1
        ldy #0
        sty ptr
        tya
@bl:    sta (ptr),y
        iny
        bne @bl
        inc ptr+1
        ldx ptr+1
        cpx #>(BLANK+$800)
        bne @bl
        lda #$35
        sta $01

        ; rows 17-24 of the screen and their colours
        ldx #39
@r17:   lda in_sub_row,x
        sta SCR+IN_SUB_ROW*40,x
        lda #IN_SUB_COLOUR
        sta COLRAM+IN_SUB_ROW*40,x
        lda #IN_FLOOR+0
        sta SCR+18*40,x
        lda #IN_FLOOR+1
        sta SCR+19*40,x
        lda #IN_FLOOR+2
        sta SCR+20*40,x
        lda #IN_FLOOR+3
        sta SCR+23*40,x
        lda #IN_FLOOR+4
        sta SCR+24*40,x
        txa
        and #1                  ; the space glyph (glyph 0)
        sta SCR+IN_SCROLL_ROW*40,x
        ora #2
        sta SCR+(IN_SCROLL_ROW+1)*40,x
        lda #8|IN_LETTER
        sta COLRAM+18*40,x
        sta COLRAM+19*40,x
        sta COLRAM+20*40,x
        sta COLRAM+21*40,x
        sta COLRAM+22*40,x
        sta COLRAM+23*40,x
        sta COLRAM+24*40,x
        dex
        bpl @r17

        ; sprites
        lda #16
        sta SCR+$3f8
        lda #17
        sta SCR+$3f9
        lda #18
        sta SCR+$3fa
        lda #0                  ; outline black, body light red / red / cyan
        sta $d027
        lda #10
        sta $d028
        lda #1                  ; exhaust white
        sta $d029
        lda #2
        sta $d025
        lda #3
        sta $d026
        lda #%010
        sta $d01c
        lda #%111
        sta $d01b
        lda #0
        sta $d017
        sta $d01d
        sta $d010
        lda #IN_SPR_X
        sta $d000
        sta $d002
        lda #IN_SPR_X+IN_EXH_DX
        sta $d004

        ; VIC
        lda $dd00
        and #$fc                ; bank 3
        sta $dd00
        lda #$18
        sta $d016
        lda #D018_BM
        sta $d018
        lda #IN_DITHER
        sta $d022
        lda #IN_OUTLINE
        sta $d023

        ; state
        ldx #$1f
        lda #0
@z:     sta $e0,x
        dex
        bpl @z
        lda #6
        sta xs
        lda #<in_text
        sta tptr
        lda #>in_text
        sta tptr+1
        lda #$ff
        sta flash_i
        lda #<FLASH_EVERY
        sta flash_t
        lda #>FLASH_EVERY
        sta flash_t+1
        lda #START_HI
        sta sy_hi
        lda #START_LO
        sta sy_lo
        lda #$5a
        sta rnd
        jsr stars_init
        jsr scroll_regs
        jsr tables

        lda #<irq1
        sta $fffe
        lda #>irq1
        sta $ffff
        lda #IN_SYNC_RASTER-1
        sta $d012
        lda #$3b
        sta $d011
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        jsr MUS_START           ; the music (#72) starts with the intro, as intro_timing.ogg
        cli                     ; does in the original; it plays on in the main menu
        jsr MG_READJOY          ; a fire button pressed before is no click here

; ---- main loop: once per frame, from the lower border on ------------------------------
@loop:  lda fflag
        beq @loop
        lda #0
        sta fflag
        jsr sprites
        jsr scroll
        jsr timing
        jsr tables
        jsr stars
        jsr MG_READJOY
        bcs @exit
        lda frame+1
        cmp #>END_FRAMES
        bcc @loop
        lda frame
        cmp #<END_FRAMES
        bcc @loop
@exit:  sei
        lda #0
        sta $d01a
        sta $d015
        lda #$ff
        sta $d019
        lda #$0b
        sta $d011
        rts

; ---- raster IRQs --------------------------------------------------------------------
irq1:   pha
        txa
        pha
        tya
        pha
        lda #<zone_body         ; irq2: zone_body, which begins with txs (the stack as
        sta $fffe               ; here)
        lda #>zone_body
        sta $ffff
        inc $d012
        asl $d019
        tsx
        cli
        .repeat 32
        nop
        .endrepeat
zone_end:
        lda #251                ; below the screen: back to the picture's mode
@w:     cmp $d012
        bne @w
        lda #$3b
        sta $d011
        lda #D018_BM
        sta $d018
        lda #$18
        sta $d016
        lda bgcol
        sta $d021
        lda #<irq1
        sta $fffe
        lda #>irq1
        sta $ffff
        lda #IN_SYNC_RASTER-1
        sta $d012
        asl $d019
        inc fflag
        jsr MUS_TICK            ; the music (#72), once per frame
        pla
        tay
        pla
        tax
        pla
        rti

; ---- load screen ------------------------------------------------------------------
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
        sta BT_SCR,x
        sta BT_SCR+$100,x
        sta BT_SCR+$200,x
        sta BT_SCR+$2e8,x
        lda #14
        sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$2e8,x
        inx
        bne @cl
        lda #$ff                ; the cursor block
        ldx #7
:       sta CHARS0+BT_CURCHR*8,x
        dex
        bpl :-
        lda #0
        sta b_curon
        lda #<BT_SCR
        sta b_cur
        lda #>BT_SCR
        sta b_cur+1
        lda #<in_boot
        sta b_bt
        lda #>in_boot
        sta b_bt+1
        lda #$12                ; text screen $C400, font $C800
        sta $d018
        lda #$08
        sta $d016
        lda #$1b
        sta $d011
@rec:   ldy #1
        lda (b_bt),y
        cmp #$ff
        bne :+
        rts
:       jsr cur_off
        ldy #0                  ; b_tp: where the line goes
        lda (b_bt),y
        sta b_tp
        iny
        lda (b_bt),y
        sta b_tp+1
        ldy #4
        lda (b_bt),y
        sta b_flags
        ldy #6
@ch:    lda (b_bt),y
        beq @eol
        sty b_tmp
        ldy #0
        sta (b_tp),y
        inc b_tp
        bne :+
        inc b_tp+1
:       lda b_flags
        lsr
        bcc @nx                 ; not typed: the whole line at once
        lda b_tp
        sta b_cur
        lda b_tp+1
        sta b_cur+1
        lda #1
        sta b_curon
        jsr cur_reset
        lda #IN_BOOT_CHAR
        jsr bwait
        bcs @end
@nx:    ldy b_tmp
        iny
        bne @ch
@eol:   iny                     ; length of the record
        sty b_tmp
        lda b_tp                ; the cursor was at the end of the line (if at all)
        sta b_cur
        lda b_tp+1
        sta b_cur+1
        jsr cur_off
        ldy #2                  ; the cursor goes to the next line
        lda (b_bt),y
        sta b_cur
        iny
        lda (b_bt),y
        sta b_cur+1
        lda b_flags
        lsr
        lsr
        and #1
        sta b_curon
        jsr cur_reset
        ldy #5                  ; the pause after the line
        lda (b_bt),y
        pha
        lda b_bt                ; next record
        clc
        adc b_tmp
        sta b_bt
        bcc :+
        inc b_bt+1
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
        dec b_blink
        bne :+
        lda #BT_BLINK
        sta b_blink
        lda b_phase
        eor #1
        sta b_phase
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
        lda #BT_BLINK
        sta b_blink
        lda #1
        sta b_phase
cur_draw:
        lda b_curon
        and b_phase
        beq cur_off
        lda #BT_CURCHR
        .byte $2c               ; skip the next instruction
cur_off:
        lda #32
        ldy #0
        sta (b_cur),y
        rts

; ---- the frame's work ---------------------------------------------------------------
; Timers, flash, the bar's swing and the shuttle's path.
timing:
        inc frame
        bne :+
        inc frame+1
:       ; flash every 15 s (simplified; intro.gd:84): white, then fading to black
        lda flash_t
        bne :+
        dec flash_t+1
:       dec flash_t
        lda flash_t
        ora flash_t+1
        bne @nf
        lda #<FLASH_EVERY
        sta flash_t
        lda #>FLASH_EVERY
        sta flash_t+1
        lda #0
        sta flash_i
@nf:    ldx flash_i
        bmi @bar
        lda flash_seq,x
        bpl :+
        lda #$ff
        sta flash_i
        lda #0
        beq :++
:       inc flash_i
:       sta bgcol
@bar:   ldx barph
        inx
        cpx #IN_BAR_PERIOD
        bne :+
        ldx #0
:       stx barph
        ldx bobi
        inx
        cpx #IN_BOB_PERIOD
        bne :+
        ldx #0
:       stx bobi
        ldx ex_c                ; exhaust: a new picture every 3 frames
        inx
        cpx #3
        bne @exs
        ldx ex_f
        inx
        cpx #12
        bne :+
        ldx #0
:       stx ex_f
        ldx #0
@exs:   stx ex_c
        ; shuttle (intro.gd:69-88)
        lda sstate
        beq @rise
        cmp #2
        beq @leave
        bcs @done
        ldx bobi                ; hovering: the base plus the bob
        lda #TARGET_TOP
        clc
        adc in_bob,x
        sta sy_hi
        lda frame+1
        cmp #>LEAVE_FRAME
        bcc @done
        lda frame
        cmp #<LEAVE_FRAME
        bcc @done
        lda #2
        sta sstate
        bne @done
@rise:  jsr up
        lda sy_hi
        cmp #TARGET_TOP+1
        bcs @done
        lda #1
        sta sstate
        bne @done
@leave: jsr up
        lda sy_hi               ; above the screen (top < -21): gone
        cmp #IN_CLIP_Y
        bcc @done
        cmp #256-21
        bcs @done
        lda #3
        sta sstate
@done:  rts

up:     lda sy_lo
        sec
        sbc #SPEED
        sta sy_lo
        bcs :+
        dec sy_hi
:       rts

; The sprites: shuttle outline, body, exhaust, each copied to its buffer and cut at
; IN_CLIP_Y.
sprites:
        lda #0
        sta tmp2                ; $d015
        lda sstate
        cmp #3
        bcs @off
        lda sy_hi
        sta stopp
        lda #<spr_src
        ldx #>spr_src
        ldy #0
        jsr show
        lda #<(spr_src+64)
        ldx #>(spr_src+64)
        ldy #1
        jsr show
        lda tmp2                ; no exhaust without the shuttle
        beq @off
        lda stopp
        clc
        adc #IN_EXH_DY
        sta stopp
        lda ex_f                ; ex_f * 64
        lsr
        lsr
        sta tmp
        lda ex_f
        and #3
        asl
        asl
        asl
        asl
        asl
        asl
        clc
        adc #<(spr_src+128)
        pha
        lda tmp
        adc #>(spr_src+128)
        tax
        pla
        ldy #2
        jsr show
@off:   lda tmp2
        sta $d015
        rts

; A/X = sprite data, Y = sprite (0-2), stopp = its top line. Visible: top below
; IN_CLIP_Y, or (leaving) above the screen's top edge.
show:
        sta ptr
        stx ptr+1
        sty sidx
        lda #21                 ; rows to show
        sta cnt
        lda stopp
        cmp #IN_CLIP_Y
        bcc @in
        ldx sstate              ; top >= IN_CLIP_Y: hidden, unless it means above the
        cpx #2                  ; screen while leaving
        bne @r
        cmp #256-21
        bcc @r
        bcs @full
@in:    cmp #IN_CLIP_Y-21+1
        bcc @full
        lda #IN_CLIP_Y          ; cut: rows above the line, at the bottom of the sprite
        sec
        sbc stopp
        sta cnt
        lda #IN_CLIP_Y-21
        bne @pos
@full:  lda stopp
@pos:   clc
        adc #50
        pha
        lda sidx
        asl
        tax
        pla
        sta $d001,x
        ldx sidx                ; buffer: rows 0..20-cnt empty, then cnt rows
        lda bufaddr,x
        sta ptr2
        lda #>SPRBUF
        sta ptr2+1
        lda #21
        sec
        sbc cnt
        sta tmp
        asl
        adc tmp                 ; * 3
        tay
        beq @cp
        lda #0
@zr:    dey
        sta (ptr2),y
        bne @zr
@cp:    lda tmp                 ; ptr2 += (21-cnt)*3
        asl
        adc tmp
        adc ptr2
        sta ptr2
        lda cnt
        asl
        adc cnt
        tax                     ; bytes to copy
        ldy #0
@c:     lda (ptr),y
        sta (ptr2),y
        iny
        dex
        bne @c
        ldx sidx
        lda tmp2
        ora bits,x
        sta tmp2
@r:     rts

; The scroller: one multicolor pixel per frame; every 4 frames rows 21-22 move one
; character to the left and the next half glyph comes in at the right.
scroll:
        lda xs
        sec
        sbc #2
        bpl @s
        ldx #0
@mv:    lda SCR+IN_SCROLL_ROW*40+1,x
        sta SCR+IN_SCROLL_ROW*40,x
        lda SCR+(IN_SCROLL_ROW+1)*40+1,x
        sta SCR+(IN_SCROLL_ROW+1)*40,x
        inx
        cpx #39
        bne @mv
        ldy #0
        lda (tptr),y
        cmp #$ff
        bne :+
        lda #<in_text
        sta tptr
        lda #>in_text
        sta tptr+1
        lda (tptr),y
:       asl
        asl
        ora half
        sta SCR+IN_SCROLL_ROW*40+39
        ora #2
        sta SCR+(IN_SCROLL_ROW+1)*40+39
        lda half
        eor #1
        sta half
        bne :+
        inc tptr
        bne :+
        inc tptr+1
:       lda #6
@s:     sta xs
scroll_regs:
        lda xs
        ora #$10                ; multicolor, 38 columns
        sta zone_d016
        lda xs
        and #2
        beq :+
        lda #D018_C1-D018_C0
:       clc
        adc #D018_C0
        sta d018tx
        rts

; The tables for zone_body: lines IN_ZONE_Y..199 (index line - IN_ZONE_Y).
tables:
        ldx #IN_ZONE_N-1
@d:     lda bgcol
        sta z21,x
        lda #IN_DITHER
        sta z22,x
        lda d018tx
        sta z18,x
        dex
        bpl @d
        ldy barph
        lda in_bar_y,y
        sec
        sbc #IN_ZONE_Y
        tax
        ldy #0
@b:     lda in_bar_col,y
        sta z21,x
        sta z22,x
        lda barph
        cmp #IN_BAR_PERIOD/2    ; on its way down: in front of the text
        bcs :+
        lda #D018_NO
        sta z18,x
:       inx
        iny
        cpy #IN_BAR_LINES
        bne @b
        rts

; ---- the star field (intro.tscn StarField: 25 stars falling at 13-18 px/s) ---------
; A star is a multicolor pixel in the bitmap, drawn only where the picture is empty
; and in a cell that has white among its colours (in_star: its bit pair).
stars_init:
        ldx #NSTARS-1
@i:     jsr newstar
        jsr random
        and #127
        sta st_y,x
        lda #0
        sta st_on,x
        dex
        bpl @i
        rts

newstar:                        ; X = star: new column and speed, at the top
        jsr random
        and #127
        sta tmp
        jsr random
        and #31
        adc tmp
        sta st_x,x
        jsr random
        and #31
        adc #65
        sta st_v,x
        lda #0
        sta st_y,x
        sta st_f,x
        rts

random: lda rnd
        asl
        bcc :+
        eor #$1d
:       sta rnd
        rts

stars:
        ldx #NSTARS-1
@s:     lda st_on,x             ; erase
        beq @mv
        lda st_lo,x
        sta ptr
        lda st_hi,x
        sta ptr+1
        lda st_m,x
        eor #$ff
        ldy #0
        and (ptr),y
        sta (ptr),y
        lda #0
        sta st_on,x
@mv:    lda st_f,x              ; move
        clc
        adc st_v,x
        sta st_f,x
        bcc :+
        inc st_y,x
:       lda st_y,x
        cmp #IN_BM_ROWS*8
        bcc :+
        jsr newstar
:       lda st_y,x              ; draw
        lsr
        lsr
        lsr
        tay                     ; character row
        lda st_x,x
        lsr
        lsr
        sta tmp                 ; column
        clc
        adc strow_lo,y
        sta ptr2
        lda strow_hi,y
        adc #0
        sta ptr2+1
        tya
        pha
        ldy #0
        lda (ptr2),y            ; the cell's bit pair for white, or none
        sta tmp2
        pla
        tay
        lda tmp2
        beq @nx
        lda tmp                 ; bitmap: row base + column * 8 + line
        asl
        asl
        asl
        php
        clc
        adc bmrow_lo,y
        sta ptr
        lda bmrow_hi,y
        adc #0
        plp
        adc #0
        sta ptr+1
        lda st_y,x
        and #7
        clc
        adc ptr
        sta ptr
        bcc :+
        inc ptr+1
:       lda st_x,x
        and #3
        tay
        lda pixmask,y
        sta st_m,x
        ldy #0
        and (ptr),y
        bne @nx                 ; the picture is there
        ldy tmp2
        lda pairs,y
        and st_m,x
        ldy #0
        ora (ptr),y
        sta (ptr),y
        lda ptr
        sta st_lo,x
        lda ptr+1
        sta st_hi,x
        lda #1
        sta st_on,x
@nx:    dex
        bmi :+
        jmp @s
:       rts

.segment "RODATA"
flash_seq: .byte 1, 1, 1, 1, 1, 1, 15, 15, 12, 12, 11, 11, $ff
bits:    .byte 1, 2, 4
bufaddr: .byte <SPRBUF, <(SPRBUF+64), <(SPRBUF+128)
pixmask: .byte $c0, $30, $0c, $03
pairs:   .byte $00, $55, $aa, $ff
bmrow_lo: .repeat IN_BM_ROWS, i
        .byte <(BITMAP + i*320)
        .endrepeat
bmrow_hi: .repeat IN_BM_ROWS, i
        .byte >(BITMAP + i*320)
        .endrepeat
strow_lo: .repeat IN_BM_ROWS, i
        .byte <(star_tab + i*40)
        .endrepeat
strow_hi: .repeat IN_BM_ROWS, i
        .byte >(star_tab + i*40)
        .endrepeat

.include "Intro.inc"

.segment "CODE"
        jmp zone_end            ; after zone_body (generated in Intro.inc)

.segment "RESEND"
mg_end:
        .assert mg_end <= MG_END, lderror, "intro: resident part too big"

.segment "HIBSS"
star_tab: .res IN_BM_ROWS*40
spr_src:  .res 14*64
subbuf:   .res IN_SUB_N*8
z21:    .res IN_ZONE_N
z22:    .res IN_ZONE_N
z18:    .res IN_ZONE_N
st_x:   .res NSTARS
st_y:   .res NSTARS
st_f:   .res NSTARS
st_v:   .res NSTARS
st_on:  .res NSTARS
st_lo:  .res NSTARS
st_hi:  .res NSTARS
st_m:   .res NSTARS
