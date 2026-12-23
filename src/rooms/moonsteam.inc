; =====================================================================================
; The steam in the two secret caves of the Moon (#61, #62): room code (Room.code, docs/ENGINE.md),
; assembled into both blocks (mooncave1.inc, mooncave2.inc) in a scope of its own. MS_CAVE = 1 or 2.
;
; Fog: once the sauna works, the background colour of the room is grey (bgcol, npc.inc) and a grid of
; dots goes over the picture and the player (occlude_at in main.s), one character row per frame from the top. That stays in the bitmap; the
; rows are done again and again, slowly, because a patch (a rock that is taken) brings clean cells.
; Cave 1: the steam over the hot crater, sprite 6 (white) and 7 (black) on the same place.
; Cave 2: the Lunolotl floats once it is high, sprites 6 and 7 side by side; and the animated cells.
; Pictures and places: tools/mooncave.py.
; =====================================================================================
MSSLOT = 18                     ; sprite slots 18-21 ($C480), as the moving characters
MS_FOG = 11                     ; dark grey

ms_frame:                       ; main loop, once per screen frame, also while a text shows
        lda ms_on
        bne @run
        ldx #0
@s:     lda ms_pic,x            ; first frame since the room was loaded
        sta $C000+MSSLOT*64,x
        inx
        bne @s
        inc ms_on
@run:
.if MS_CAVE = 2
        jsr ca_MoonSecretCave2::ca_frame
.endif
        inc ms_t
        lda ms_t
        cmp #100                ; both movements fit into 2 seconds
        bcc :+
        lda #0
        sta ms_t
:       lda FLAGS+FLAG_MOON_SAUNA_BLUR_ENABLED
        beq @r
        lda bgcol
        bne :+
        sta mkey_ok             ; the player gets the dots too (occlude_at): a new mask
        lda #MS_FOG
        sta bgcol
        sta spr_dirty
:
        lda ms_swept            ; one row per frame, later every fourth frame, not while the player walks
        beq @go
        lda walking
        bne @r
        lda ms_t
        and #3
        bne @r
@go:    ldx ms_row
        lda ms_lo,x
        sta fp0
        lda ms_hi,x
        sta fp0+1
        ldx #40                 ; cells
        ldy #1
@c:     lda (fp0),y             ; lines 1, 3, 5 and 7 of the cell: every second dot goes
        and #%11001100
        sta (fp0),y
        iny
        iny
        lda (fp0),y
        and #%00110011
        sta (fp0),y
        iny
        iny
        lda (fp0),y
        and #%11001100
        sta (fp0),y
        iny
        iny
        lda (fp0),y
        and #%00110011
        sta (fp0),y
        iny
        iny
        cpy #1                  ; Y went over 255: the next page
        bne :+
        inc fp0+1
:       dex
        bne @c
        inc ms_row
        lda ms_row
        cmp #MS_ROWS
        bcc @r
        stx ms_row              ; (0)
        inc ms_swept
        bne @r
        inc ms_swept            ; never 0 again
@r:     rts

ms_irq:                         ; line 251, after the engine has set sprites 0-5
        lda ms_on
        beq @r
        lda spr_en
        beq @r
.if MS_CAVE = 1
        lda FLAGS+FLAG_MOON_CRATER_ACTIVE
.else
        lda FLAGS+FLAG_MOON_SAUNA_BLUR_ENABLED
.endif
        beq @r
        lda $d01c
        and #%00111111          ; hires
        sta $d01c
        lda sx_msb              ; never beyond x = 255 (mooncave.py)
        sta $d010
        lda spr_en
        ora #%11000000
        sta $d015
.if MS_CAVE = 1
        lda #1
        sta $d02d
        lda #0
        sta $d02e
        lda #MS_STEAMX
        sta $d00c
        sta $d00e
        lda #MS_STEAMY
        sta $d00d
        sta $d00f
        lda ms_t                ; 5 pictures per second
        ldx #MSSLOT
@f:     sec
        sbc #20
        bcs @f
        adc #10                 ; C = 1: the second half of the 20 frames
        bcc :+
        inx
        inx
:
.else
        lda #10
        sta $d02d
        sta $d02e
        lda #MS_LUNOX
        sta $d00c
        lda #MS_LUNOX+24
        sta $d00e
        ldx #MSSLOT             ; one picture per second
        ldy ms_t                ; up and down again, 10 pixels in 2 seconds
        cpy #50
        bcc :+
        ldx #MSSLOT+2
        tya
        eor #$ff
        adc #100                ; (C = 1) 100 - Y
        tay
:       lda #MS_LUNOY
        sec
        sbc ms_bob,y
        sta $d00d
        sta $d00f
.endif
        stx SCRBM+$3fe
        stx SCRTX+$3fe
        inx
        stx SCRBM+$3ff
        stx SCRTX+$3ff
@r:     rts

ms_on:    .byte 0               ; 1: the pictures are there (the block is fresh after every load)
ms_t:     .byte 0               ; frames, 0-99
ms_row:   .byte 0
ms_swept: .byte 0
ms_lo:
.repeat MS_ROWS, i
        .byte <(BITMAP + (i+2)*320)
.endrepeat
ms_hi:
.repeat MS_ROWS, i
        .byte >(BITMAP + (i+2)*320)
.endrepeat
