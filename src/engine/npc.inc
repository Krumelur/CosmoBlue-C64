; =====================================================================================
; The moving character of a room (#13): sprites, walking, touching the player.
; Included by main.s. How it works: docs/ENGINE.md, "Moving characters".
;
; Two hardware sprites on top of each other (hires outline, multicolor body), each used
; twice, one above the other: the bitmap room has no other sprite left, because 6/7 are the
; frame around the chosen bar tile. Raster IRQs share them out (npc_irq, npc_seam, npc_bar).
; Nothing the IRQ reads is above $8000 (flash_read): it reads the variables here and
; the sprite buffers in the unused part of the text screen.
; =====================================================================================

; the character's record in the room block (tools/build_game.py), copied to NREC
N_VMODE  = 0                ; 0 always there, 1 when, 2 unless the condition holds
N_COND   = 1
N_X      = 3                ; start: feet, multicolor x and y
N_Y      = 4
N_H      = 5                ; lines of a frame (22-41)
N_FRAMES = 6
N_TICKS  = 7
N_MODE   = 8                ; variable: 0 wander, 1 go to N_GX/N_GY, 2 hunt; $ff stands still
N_GX     = 9
N_GY     = 10
N_OWN    = 11               ; colours of the body
N_SHARED = 12
N_DATA   = 13               ; frames in the room block, length
N_LEN    = 15
NRECLEN  = 17

NPC_WANDER = 0
NPC_GOTO   = 1
NPC_HUNT   = 2
NPC_SPEED  = 96             ; 1/256 MC pixels per step, as the player (vacuumbot.gd: 40);
NPC_HUNTSPEED = 120         ;    50 while hunting; GOTO makes two steps per frame (80)
NPC_BAR    = 222            ; raster line where sprites 6/7 become the bar frame
NPC_BGEND  = 225            ; last line with the background colour bgcol; the bar starts at 227
NPC_MAXGY  = 42             ; lowest cell it may enter: its feet stay above NPC_BAR
NPCSLOT    = 18             ; sprite slots 18-25 ($C480-$C67F): two sets of four
NPCBUF     = $C000 + NPCSLOT*64

.segment "CODE"
; ---- IRQ ----------------------------------------------------------------------------
; Line 251, instead of the plain copy: all eight sprites. npc_ord = 0: the character is behind
; the player (hardware sprites 6/7), 2: in front (2/3, the player in 4-7).
npc_irq:
        ldx #5
@p:     txa
        cpx #2
        bcc @hw
        clc
        adc npc_ord
@hw:    tay
        lda sptr,x
        sta SCRBM+$3f8,y
        sta SCRTX+$3f8,y
        tya
        asl
        tay
        lda sx_lo,x
        sta $d000,y
        lda sy,x
        sta $d001,y
        dex
        bpl @p
        ldx npc_ord             ; the character: upper sprites
        ldy npc_hw,x
        sty nq_hw
        lda npc_sp
        sta SCRBM+$3f8,y
        sta SCRTX+$3f8,y
        clc
        adc #1                  ; for npc_seam: pointer of the lower outline
        sta nq_ptr
        adc #1
        sta SCRBM+$3f9,y
        sta SCRTX+$3f9,y
        tya
        asl
        tay
        lda npc_sx
        sta $d000,y
        sta $d002,y
        lda npc_sy
        sta $d001,y
        sta $d003,y
        clc
        adc #21
        sta nq_y                ; line of the seam and y of the lower sprites
        lda sx_msb
        and #%00000011
        sta nq_t
        lda sx_msb
        and #%00000100
        beq :+
        lda npc_pmsb,x
        ora nq_t
        sta nq_t
:       lda npc_msb
        beq :+
        lda npc_nmsb,x
:       ora nq_t
        sta $d010
        lda npc_mc,x
        sta $d01c
        lda npc_colat,x         ; colours of sprites 2-7 in this order
        tax
        ldy #0
@c:     lda npc_cols,x
        sta $d029,y
        inx
        iny
        cpy #6
        bne @c
        lda spr_en
        beq :+
        lda #$ff
:       sta $d015
        rts

; The seam: the upper sprites end here and the same two start again right below. Their new y
; may be set any time before; the pointers only on this one line, after the VIC has read
; them for it (cycle 10) and before it reads them for the next (sprite 2: cycle 62). The line is
; never a badline (npc_compose), so the CPU runs from cycle 11 to 54.
npc_seam:
        lda nq_hw
        asl
        tax
        lda nq_y
        sta $d001,x
        sta $d003,x
        ldy nq_hw
@w:     cmp $d012
        bcc @now                ; too late (should not happen)
        bne @w
        nop
        nop
        nop
        nop
@now:   lda nq_ptr
        sta SCRBM+$3f8,y
        clc
        adc #2
        sta SCRBM+$3f9,y
npc_hl: lda bgcol               ; background of the picture (steam on the Moon, #61); 0: black
        sta $d021
        ora hl_en
        beq npc_last
        lda #3
        ldx #NPC_BAR
        bne npc_next
npc_last:
        lda #1
        ldx #251
npc_next:
        sta irqstate
        stx $d012
        rts

; Below the character and the player: sprites 6/7 become the frame around the chosen tile
npc_bar:
        lda hl_en
        beq @bg
        lda $d01c
        and #%00111111
        sta $d01c
        lda #10
        sta $d02d
        sta $d02e
        jsr hl_regs
        lda $d010
        and #%00111111
        ora hl_msb
        sta $d010
@bg:    lda bgcol
        beq npc_last
        lda #NPC_BGEND          ; the bar and the text window stay black
:       cmp $d012
        bcs :-
        lda #0                  ; at the start of the line after NPC_BGEND, which is not a badline
        sta $d021
        beq npc_last

; Code of the room's own (#47, Room.code in tools/cbscript.py): part of the room block, npc_on = $80
room_frame: jmp (ROOMBUF+RDLEN+2)
room_irq:   jmp (ROOMBUF+RDLEN+4)

; A/X = next line and state after the window or the bitmap switch: the seam or line 251
npc_after:
        lda npc_on
        beq npc_last
        bmi npc_hl
        lda nq_y
        sec
        sbc #3
        tax
        lda #2
        bne npc_next

; ---- tables and variables the IRQ reads: below $8000 ------------------------------------
bgcol:    .byte 0                           ; set by room code; load_room and run_minigame set it to 0
npc_hw:   .byte 6, 0, 2                     ; by npc_ord (0, 2): first sprite of the character
npc_mc:   .byte %10110000, 0, %11001000     ; multicolor sprites
npc_pmsb: .byte %00111100, 0, %11110000     ; the player's bits of $d010
npc_nmsb: .byte %11000000, 0, %00001100     ; the character's
npc_colat: .byte 0, 0, 6
npc_cols: .res 12, 0
npc_sx:   .byte 0               ; what the IRQ shows: x, x bit 8, y, pointer, order
npc_msb:  .byte 0
npc_sy:   .byte 100
npc_sp:   .byte NPCSLOT
npc_ord:  .byte 0
npc_set:  .byte 0               ; hidden sprite set
nq_hw:    .byte 6               ; for the seam of this frame
nq_ptr:   .byte 0
nq_y:     .byte 121
nq_t:     .byte 0
body_top: .byte 10              ; colour of sprite 4 (player's upper body), see player_swap

.segment "HICODE"
; ---- loading ------------------------------------------------------------------------
; load_room, sprites off, resident part in ROOMBUF: the character of this room, if any.
; t7 = KEEP_POS: it goes on where it was (zero page, saved over the dialog).
npc_load:
        lda #0
        sta npc_on
        lda ROOMBUF+RDLEN       ; word after the descriptor: record or 0
        sta ptr0
        lda ROOMBUF+RDLEN+1
        sta ptr0+1
        beq @none
        ldy #NRECLEN-1
@r:     lda (ptr0),y
        sta NREC,y
        dey
        bpl @r
        lda NREC+N_VMODE
        beq @here
        lda NREC+N_COND
        ldy NREC+N_COND+1
        jsr test_cond
        beq @f
        lda NREC+N_VMODE        ; holds: there for "when"
        cmp #1
        beq @here
        bne @none
@f:     lda NREC+N_VMODE        ; does not hold: there for "unless"
        cmp #2
        beq @here
@none:  ldx #8                  ; no character: colours as always
        jsr player_swap
        jsr player_colors
        lda #0
        sta $d029
        sta $d02a
        lda #10
        sta $d02d
        sta $d02e
        lda ROOMBUF+RDLEN+3     ; code of the room's own?
        beq @r1
        lda #0
        sta npc_hit
        lda #$80
        sta npc_on
@r1:    rts
@here:  lda NREC+N_DATA
        sta fl_src
        lda NREC+N_DATA+1
        sta fl_src+1
        lda #<NPCFR
        sta fl_dst
        lda #>NPCFR
        sta fl_dst+1
        lda NREC+N_LEN
        sta fl_len
        lda NREC+N_LEN+1
        sta fl_len+1
        jsr flash_read
        lda #0
        tax
@z:     sta NPCBUF,x
        sta NPCBUF+$100,x
        inx
        bne @z
        lda NREC+N_H
        asl
        adc NREC+N_H
        sta h3
        ldx NREC+N_SHARED
        jsr player_swap
        ; colours per order: behind the player 2,3 outline, 4,5 body, 6,7 character
        lda #0
        ldx #11
@k:     sta npc_cols,x
        dex
        bpl @k
        lda body_top
        sta npc_cols+2
        sta npc_cols+6+4
        lda #11
        sta npc_cols+3
        sta npc_cols+6+5
        lda NREC+N_OWN
        sta npc_cols+5
        sta npc_cols+6+1
        lda #0
        sta npc_hit
        sta npc_wait
        sta npc_det
        sta nkey_ok
        lda #1
        sta npc_ft
        sta npc_dirty
        sta npc_on
        lda #$ff
        sta npc_md
        lda t7
        cmp #KEEP_POS
        beq @r2
        lda #0
        sta npc_xf
        sta npc_yf
        sta npc_fr
        ldx NREC+N_MODE
        bmi :+
        sta VARS,x
:       lda NREC+N_X
        sta npc_x
        lsr
        lsr
        tax
        lda NREC+N_Y
        sta npc_y
        lsr
        lsr
        tay
        jmp npc_walk            ; first to the middle of its cell
@r2:    rts

; X = 8 or 10: colour that $d026 has for the player and the character. 8: hair and hands orange,
; as everywhere. 10 (light red): the hair keeps its colour, the two bit pairs of the
; player's upper body change places in all frames; only his hands turn light red.
player_swap:
        stx $d026
        lda #10
        cpx #8
        beq :+
        lda #8
:       cmp body_top
        beq @r
        sta body_top
        lda #0
        sta ptr0
        lda #>PLRSPR
        sta ptr0+1
        ldx #20                 ; frames
@f:     ldy #62
@b:     lda (ptr0),y            ; 10 <-> 11
        lsr
        and #%01010101
        eor (ptr0),y
        sta (ptr0),y
        dey
        bpl @b
        inc ptr0+1
        dex
        bne @f
@r:     rts

; ---- every frame -----------------------------------------------------------------------
; One frame's worth of animation and walking (from frame, also while a text is shown)
npc_update:
        lda npc_hit
        beq :+
        rts
:        dec npc_ft
        bne @an
        lda NREC+N_TICKS
        sta npc_ft
        ldx npc_fr
        inx
        cpx NREC+N_FRAMES
        bcc :+
        ldx #0
:       stx npc_fr
        lda #1
        sta npc_dirty
@an:    ldx NREC+N_MODE
        bmi @r
        lda VARS,x              ; a script changed the mode?
        cmp npc_md
        beq @same
        jsr npc_enter
@same:  lda npc_md
        cmp #NPC_GOTO
        bne @go
        lda px                  ; waiting at the marker: until the player moves
        cmp npc_px
        bne @hunt
        lda py
        cmp npc_py
        bne @hunt
        lda npc_det             ; a click on something right here: the way map is the
        beq @go2                ; player's now, so search the way again
        lda walking
        bne @near
        jsr npc_enter1
        jmp @go2
@hunt:  lda #NPC_HUNT
        ldx NREC+N_MODE
        sta VARS,x
        jsr npc_enter
        jmp @go
@go2:   jsr npc_step            ; twice as fast
@go:    jsr npc_step
        ; does it touch the player? Circles of 6.9 and 5.9 pixels in the original
@near:  lda npc_y
        sec
        sbc py
        bcs :+
        eor #$ff
        adc #1
:       cmp #13
        bcs @r
        tay
        lda npc_x
        sec
        sbc px
        bcs :+
        eor #$ff
        adc #1
:       cmp npc_near,y
        bcs @r
        lda #1
        sta npc_hit
@r:     rts

; A = new mode
npc_enter1:
        lda #NPC_GOTO
npc_enter:
        cmp #NPC_WANDER
        beq @set
        ldx walking             ; the way map is the player's while he walks
        bne @walks
        cmp #NPC_GOTO
        bne @me
        ldx px
        stx npc_px
        ldx py
        stx npc_py
        ldx NREC+N_GX
        ldy NREC+N_GY
        bpl @map                ; always
@me:    jsr npc_player
@map:   pha
        jsr cell_addr
        jsr bfs                 ; the way there from every cell
        pla
        jmp @set
@walks: cmp #NPC_GOTO           ; GOTO has to wait until the map is free
        beq @r
@set:   sta npc_md
        lda npc_gx              ; wandering: a new target at once
        sta npc_tx
        lda npc_gy
        sta npc_ty
        lda #0
        sta npc_det
        sta npc_wait
        lda #8
        sta npc_dl
@r:     rts

; -> X/Y = the player's cell. Keeps A.
npc_player:
        pha
        lda py
        lsr
        lsr
        tay
        lda px
        lsr
        lsr
        tax
        pla
        rts

; One step: at the middle of a cell choose the next one, then move towards it
npc_step:
        lda npc_mov
        bne npc_move
        lda npc_wait
        beq :+
        dec npc_wait
        rts
:       jsr npc_choose
        bcc npc_move
        rts

npc_move:
        lda npc_x
        cmp npc_wx
        beq @y
        ldx #1
        stx npc_dirty
        bcs @l
        lda npc_xf
        clc
        adc npc_sp1
        sta npc_xf
        bcc @y
        inc npc_x
        jmp @y
@l:     lda npc_xf
        sec
        sbc npc_sp1
        sta npc_xf
        bcs @y
        dec npc_x
@y:     lda npc_y
        cmp npc_wy
        beq @chk
        ldx #1
        stx npc_dirty
        bcs @u
        lda npc_yf
        clc
        adc npc_vy
        sta npc_yf
        bcc @chk
        inc npc_y
        jmp @chk
@u:     lda npc_yf
        sec
        sbc npc_vy
        sta npc_yf
        bcs @chk
        dec npc_y
@chk:   lda npc_x
        cmp npc_wx
        bne @r
        lda npc_y
        cmp npc_wy
        bne @r
        lda #0
        sta npc_mov
        sta npc_xf              ; both axes start the next cell together
        sta npc_yf
@r:     rts

; -> C = 0: a next cell is chosen, C = 1: stay for this frame
npc_choose:
        lda npc_md
        beq @wander
        cmp #NPC_GOTO
        beq @map
        cmp #NPC_HUNT
        beq @hunt
@stay:  sec
        rts
        ; the arrows of the last search lead to the marker, or to where the player goes
@map:   ldx npc_gx
        ldy npc_gy
        jsr cell_addr
        ldy #0
        lda (cp),y
        beq @stay
        cmp #9                  ; 9 there, $ff blocked
        bcs @stay
        tax
        lda step_dx,x
        sta u0
        lda step_dy,x
        sta u1
        jmp npc_try
        ; wander: straight towards a random cell up to 20 pixels away (vacuumbot.gd:43)
@wander:
        lda npc_tx
        sta u2
        lda npc_ty
        sta u3
        jsr npc_dir
        beq @new
        jsr npc_try
        bcc @ok
@new:   jsr npc_rand
        and #7
        tax
        lda npc_rx,x
        clc
        adc npc_gx
        sta npc_tx
        jsr npc_rand
        and #15
        tax
        lda npc_ry,x
        clc
        adc npc_gy
        sta npc_ty
        sec
@ok:    rts
        ; hunt: straight to the player, along a wall if there is one; when stuck, some
        ; cells along the arrows, each time more of them
@hunt:  lda npc_det
        beq @straight
        dec npc_det
        jsr @map
        bcc @ok
        lda #0
        sta npc_det
@straight:
        jsr npc_player
        stx u2
        sty u3
        jsr npc_dir
        beq @stay
        lda u0
        pha
        lda u1
        pha
        jsr npc_try
        pla
        sta u1
        pla
        sta u0
        bcc @ok
        lda u1
        beq @side
        pha
        lda #0
        sta u1
        ldx u0
        beq @nx
        jsr npc_try
@nx:    pla
        sta u1
        ldx u0                  ; (C is still that of npc_try, if u0 was not 0)
        beq @side
        bcc @ok
        lda #0
        sta u0
        jsr npc_try
        bcc @ok
@side:  lda npc_dl
        sta npc_det
        clc
        adc #8
        bcs :+
        sta npc_dl
:       lda #10                 ; a moment to think
        sta npc_wait
        lda walking             ; the player stands: the arrows shall lead to him
        bne @s2
        jsr npc_player
        jsr cell_addr
        jsr bfs
@s2:    sec
        rts

; u2/u3 = target cell -> u0/u1 = direction there (-1, 0, 1); Z = 1: there already
npc_dir:
        ldx #0
        lda u2
        cmp npc_gx
        beq :+
        inx                     ; 1
        bcs :+
        ldx #$ff
:       stx u0
        ldx #0
        lda u3
        cmp npc_gy
        beq :+
        inx
        bcs :+
        ldx #$ff
:       stx u1
        txa
        ora u0
        rts

; u0/u1 = direction -> C = 0: that cell is free, the character sets out for it
npc_try:
        lda npc_gy
        clc
        adc u1
        cmp #NPC_MAXGY+1
        bcs @no
        tay
        lda npc_gx
        clc
        adc u0
        tax
        jsr cell_addr
        sty u2
        ldy #0
        lda (cp),y
        ldy u2
        cmp #$ff
        bne npc_walk
@no:    sec
        rts
npc_walk:                       ; X/Y = cell to walk to
        stx npc_gx
        sty npc_gy
        lda #NPC_SPEED
        ldy npc_md
        cpy #NPC_HUNT
        bne :+
        lda #NPC_HUNTSPEED
:       sta npc_sp1
        sta npc_vy
        lda npc_gy
        asl
        asl
        ora #2
        sta npc_wy
        txa
        asl
        asl
        ora #2
        sta npc_wx
        cmp npc_x
        bne :+
        asl npc_vy              ; straight up or down: lines are half as wide as MC pixels
:       lda #1
        sta npc_mov
        clc
        rts

npc_rand:
        lda rnd
        asl
        asl
        clc
        adc rnd
        clc
        adc #17
        eor $d012
        sta rnd
        lsr
        rts

; It has touched the player: nothing else happens any more, and on_touch runs (mainloop)
npc_touch:
        inc npc_hit             ; 1 -> 2: only once
        lda #$ff
        sta pend_room
        sta pend_mg
        sta walk_obj
        lda #0
        sta pend_dlg
        sta walking
        sta arrived
        sta click_pend
        sta txt_skip
        jsr set_mode
        lda #EV_TOUCH
        ldx #$ff
        ldy #$ff
        jmp run_event

; ---- drawing ------------------------------------------------------------------------
; The frame, cut by the objects in front, into the hidden sprite set. The two sprites of a
; column are 42 lines, the character ends at the bottom of the lower one. If the seam would
; fall on a badline, everything sits one line higher in the sprites and these one lower.
npc_compose:
        lda #0
        sta npc_dirty
        ; mask
        lda nkey_ok
        beq @new
        lda npc_x
        cmp nkey_x
        bne @new
        lda npc_y
        cmp nkey_y
        beq @have
@new:   lda npc_x
        sta nkey_x
        sta oc_x
        lda npc_y
        sta nkey_y
        sta oc_y
        sec
        sbc NREC+N_H
        sta stop
        lda NREC+N_H
        sta oc_h
        lda #126
        sta oc_o
        lda #1
        sta nkey_ok
        jsr occlude_at
@have:  ; k3 = 3 * empty lines at the top: 42-h, or one less
        ldx #0
        lda npc_y
        and #7
        cmp #6                  ; seam at line npc_y + 29
        bne :+
        inx
:       stx u3                  ; 1: shifted
        lda #42
        sec
        sbc NREC+N_H
        sec
        sbc u3
        sta u0
        asl
        adc u0
        sta u0                  ; k3
        lda #63
        sec
        sbc u0
        sta u1                  ; bytes of the frame in the upper sprite
        ldx npc_set
        lda npc_setlo,x         ; outline and body, upper sprite
        clc
        adc u0
        sta fp1
        adc #$80
        sta fq1
        lda npc_sethi,x
        sta fp1+1
        adc #0                  ; ($C480 + $80 = $C500)
        sta fq1+1
        lda npc_fr
        clc
        adc #>NPCFR
        sta fp0+1
        sta fq0+1
        lda #0
        sta fp0
        lda #$80
        sta fq0
        ; the line next to the frame that the other position used
        lda u3
        bne @low
        ldy #2                  ; above it (fp1 - 3)
        lda fp1
        sec
        sbc #3
        sta fp1
        sec
        lda fq1
        sbc #3
        sta fq1
        lda #0
@c1:    sta (fp1),y
        sta (fq1),y
        dey
        bpl @c1
        lda fp1
        clc
        adc #4                  ; +3, and +1 for the unused byte 63 (lower sprite)
        sta fp1
        lda fq1
        clc
        adc #4
        sta fq1
        jmp @copy
@low:   inc fp1
        inc fq1
        ldy h3
        iny
        iny
        lda #0
@c2:    sta (fp1),y             ; below it
        sta (fq1),y
        dey
        cpy h3
        bcs @c2
@copy:  ldy h3
        dey
@l:     lda (fp0),y             ; lower sprites
        and NMASK,y
        sta (fp1),y
        lda (fq0),y
        and NMASK,y
        sta (fq1),y
        dey
        cpy u1
        bcs @l
        dec fp1
        dec fq1
@u:     lda (fp0),y             ; upper sprites
        and NMASK,y
        sta (fp1),y
        lda (fq0),y
        and NMASK,y
        sta (fq1),y
        dey
        bpl @u
        ; show it
        lda npc_x
        asl
        sta u0
        lda #0
        rol
        sta u1
        lda u0
        clc
        adc #12
        sta u0
        bcc :+
        inc u1
:       lda npc_y               ; y register: feet - 42 + 50, one more if shifted
        clc
        adc #8
        adc u3
        sta u2
        ldx npc_set
        lda npc_setsp,x
        tay
        txa
        eor #1
        sta npc_set
        jsr npc_order
        stx npc_ord
        sty npc_sp
        lda u0
        sta npc_sx
        lda u1
        sta npc_msb
        lda u2
        sta npc_sy
        rts

; Before new sprite values are stored: the IRQ at line 251 has to find all of them or none.
; Not with SEI, that would delay the IRQ at the end of the text window, which is timed to
; the cycle: just never store right before line 251 (the stores take two lines).
; -> X = 2 if the character stands in front of the player, else 0. Keeps Y.
npc_order:
@w:     lda $d012
        cmp #240
        bcc :+
        cmp #252
        bcc @w
:
        ldx #0
        lda py
        cmp npc_y
        bcs :+
        ldx #2
:       rts

; ---- tables, variables of the main loop ------------------------------------------------
npc_near: .byte 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 4, 3   ; by line distance: nearer than that (MC)
npc_rx:   .byte <-2, <-1, <-1, 0, 0, 1, 1, 2
npc_ry:   .byte <-5, <-4, <-3, <-3, <-2, <-2, <-1, 0, 0, 1, 2, 2, 3, 3, 4, 5
npc_setlo: .byte <NPCBUF, <(NPCBUF+$100)
npc_sethi: .byte >NPCBUF, >(NPCBUF+$100)
npc_setsp: .byte NPCSLOT, NPCSLOT+4
nkey_x:   .byte 0
nkey_y:   .byte 0
nkey_ok:  .byte 0
h3:       .byte 0               ; 3 * N_H
npc_sp1:  .byte 0
        .assert NPCBUF & $ff = $80, error, "npc_compose: sprite sets at $xx80"
