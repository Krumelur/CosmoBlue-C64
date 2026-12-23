; =====================================================================================
; Asteroid flight (#30): chapter 2, a program in the mini-game frame (#28).
; Port of godot/scenes/rooms/SpaceFlight/ (spaceflight.gd, asteroid.gd, playershuttle.gd).
;
; The shuttle follows the space highway and is steered directly with the joystick. The
; first asteroids keep to the shoulder (nothing can hit), then they come onto the road.
; Every hit costs 25 % damage, the fifth one is the end. Speeds, hits, safe time and the
; table of all asteroids: src/minigames/spaceflight.tune, converted together with the
; graphics by tools/spaceflight_gfx.py (build/gen/SpaceFlight.inc).
;
; Result: VAR_FLIGHT_STATUS = 2 (DEAD) or 3 (ARRIVED), see scripts/garage.py. After a death
; FLAG_SEEN_SpaceFlight is set: the next flight starts right before the first asteroid on
; the road, without the introduction (the original's SKIP_INTRO).
;
; Screen: text mode, one charset at $C800. Nothing scrolls by $D011: the road is four
; columns of characters whose pictures are rewritten, the stars are one character each.
; Rows 0-21 are multicolor (the road's edges; stars and lines are hires cells), row 23 is
; the display (distance, damage).
; Texts are in a window over rows 0-1, as in the rooms: a second screen (TXT) that has only
; these two lines and blank sprite pointers, so the asteroids are hidden behind it. $D018
; changes to the road's screen at the end of row 1 (EV_WIN).
; Sprites: 0 and 1 the shuttle (1 changes its colour in the middle and is the exhaust
; below it), 2-7 the asteroids, reused down the screen (big ones take 2 x 2).
;
; A frame: the IRQ at line 251 takes over the sprite list the main loop has finished,
; sets the first sprites and counts `tick`; more IRQs down the screen work through the
; list (events); at SF_CLIP all sprites are cut off above the display. The main loop first
; changes the characters (before the beam reaches them), then moves everything and builds
; the next list in the other buffer.
; With -D FLIGHT_DEBUG (make flighttest) it measures itself (dbg_max, dbg_late, dbg_slip) and
; can fly by itself (dbg_auto) along a way the build has found.
; =====================================================================================
.include "mgapi.inc"
.include "state.inc"
.include "sfx_ids.inc"
.include "SpaceFlightDefs.inc"

SCR     = $C400
TXT     = $C000               ; the text window's screen: rows 0-1 and the sprite pointers
WINLINE = 66                ; last raster line of the window
D018ROAD = $12              ; screen SCR, characters CHARS
D018TXT  = $02              ; screen TXT
CHARS   = $C800
COLRAM  = $D800
SPRITES = $E000
PTRS    = SCR+$3f8
RC      = 128               ; road characters: 4 columns of 11
SC      = 176               ; star characters: all in one page (STARPG)
STARPG  = CHARS + SC*8 & $FF00
STAROFS = <(CHARS + SC*8)
HUDROW  = SF_ROWS+1
EXH_DY  = 24                ; the exhaust's sprite below the shuttle's (at least 21)
SETUP   = 251               ; raster line of the frame IRQ

COL_RED = 2
COL_CYAN = 3
COL_PINK = 10
COL_GREY = 15
COL_HUD = 15                ; like the original's labels

NAST    = 10                ; asteroids at once
NV      = 18                ; sprites for them at once
NEV     = 25                ; events of a frame (sprites, 2 for the shuttle, window, end)
EV_COLOUR = $80             ; e_hw: a sprite number or one of these
EV_CLIP   = $81
EV_SETUP  = $82
EV_WIN    = $83

FL_DEAD    = 2              ; values of FLIGHT_STATUS (scripts/state.py)
FL_ARRIVED = 3

ST_FLIGHT  = 0              ; flight_state of the original: IN_FLIGHT
ST_PAST    = 1              ;   PAST_FIRST_ASTEROID
ST_EVADING = 2
ST_ARRIVED = 3
ST_DEAD    = 4

; ---- zero page ($2f-$33: MG_READJOY) ----
p0      = $40
p1      = $42
time    = $44               ; frames since the start (word)
nspawn  = $46               ; next asteroid of the table
passed  = $47               ; asteroids behind the shuttle
hits    = $48
state   = $49
safe    = $4a               ; frames without another hit
sxf     = $4b               ; shuttle: centre, 8.8; y with SF_BIAS
sx      = $4c
syf     = $4d
sy      = $4e
roadf   = $4f               ; road: position in the repeat, 8.8
roadp   = $50
exht    = $51               ; exhaust: frames left, picture
exhn    = $52
tpage   = $53               ; text page shown, $ff none
tlast   = $54               ; last page of this text
ttimer  = $55
tnew    = $56               ; 1: the page has to be drawn
hudnew  = $57
seen    = $58               ; the last tick
quit    = $59
nofire  = $5a               ; frames in which fire does nothing yet
tm0     = $5b
tm1     = $5c
tm2     = $5d
tm3     = $5e
tm4     = $5f
vn      = $60               ; sprites of the list
bo      = $61               ; buffer being built: 0 or NEV
cur     = $62               ; next hardware sprite
last    = $63               ; raster line of the last event
shp     = $64               ; events of the shuttle done
shl     = $65               ; 2: their raster lines
hidden  = $67               ; shuttle not shown
rndn    = $68
deadt   = $69
; IRQ
tick    = $70
ready   = $71               ; the other buffer holds a new list
fb      = $72               ; buffer shown
evp     = $73               ; next event
sfxreq  = $74               ; sound effect to start
hum     = $75               ; the engine runs
nfirst  = $7a
winev   = $7b               ; build: 1: the end of the text window is still to come

.segment "HEADER"
        .word mg_end - MG_BASE

.segment "CODE"
        .assert * = MG_ENTRY, lderror, "entry"
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d010
        sta $d017
        sta $d01b
        sta $d01d
        sta $d020
        sta $d021
        lda #$0b                ; screen off while it is drawn
        sta $d011
        jsr init_screen
        jsr init_vars
        jsr road_draw
        jsr hud
        jsr build               ; the first list
        lda #1
        sta ready
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #EV_SETUP
        sta e_hw+2*NEV
        lda #SETUP
        sta $d012
        lda #2*NEV
        sta evp
        lda #$ff
        sta $d019
        lda #1
        sta $d01a
        lda tick
        sta seen
        cli
        jsr frame               ; the first sprites are set: screen on
        lda #$1b
        sta $d011

loop:   jsr frame
        jsr road
        jsr stars
        jsr MG_READJOY
        lda #0
        rol
        sta tm4                 ; 1: fire was pressed
        lda nofire
        beq :+
        dec nofire
        lda #0
        sta tm4
:       lda state
        cmp #ST_DEAD
        bne @alive
        dec deadt               ; the explosion, then back to the script
        bne :+
        inc quit
:       jsr explode
        jmp @list
@alive: jsr steer
        jsr spawn
        jsr asteroids
        jsr progress
@list:  jsr text
        lda hudnew
        beq :+
        jsr hud
:       jsr build
.ifdef FLIGHT_DEBUG
        jsr measure
.endif
        lda #1
        sta ready
        lda quit
        beq loop

        sei
        lda #0
        sta $d01a
        sta $d015
        lda #$0b
        sta $d011
        lda #$ff
        sta $d019
        jsr SFX_STOP
        lda #0
        sta $d010
        lda state
        cmp #ST_DEAD
        beq @dead
        lda #FL_ARRIVED
        bne @res
@dead:  lda #1
        ldx #FLAG_SEEN_SpaceFlight
        jsr MG_SETFLAG
        lda #FL_DEAD
@res:   ldx #VAR_FLIGHT_STATUS
        jmp MG_SETVAR

; Wait for the next frame
frame:  lda tick
        cmp seen
        beq frame
.ifdef FLIGHT_DEBUG
        sec
        sbc seen
        cmp #2
        bcc :+
        inc dbg_slip
:       lda tick
.endif
        sta seen
        rts

; ------------------------------------------------------------------ set-up --------------
init_screen:
        ldx #0
@sp:
.repeat (SF_NSPR*64+255)/256, i
        lda sf_sprites+i*256,x
        sta SPRITES+i*256,x
.endrepeat
        lda #32
        sta SCR,x
        sta SCR+$100,x
        sta SCR+$200,x
        sta SCR+$2e8,x
        sta TXT,x
        sta TXT+$100,x
        sta TXT+$200,x
        sta TXT+$2e8,x
        lda #1                  ; stars and lines: white hires cells
        sta COLRAM,x
        sta COLRAM+$100,x
        sta COLRAM+$200,x
        sta COLRAM+$2e8,x
        lda #0
        sta STARPG,x            ; star characters (and four unused ones around them)
        inx
        bne @sp
        ldx #39
@pc:    lda #COL_HUD
        sta COLRAM+HUDROW*40,x
        dex
        bpl @pc
        lda #SPR_BLANK          ; no sprites in the text window
        ldx #7
@bl:    sta TXT+$3f8,x
        dex
        bpl @bl
        ; the road's columns
        ldx #0                  ; row
        lda #0
        sta tm0                 ; row mod 11
@row:   lda scr_lo,x
        sta p0
        sta p1
        lda scr_hi,x
        sta p0+1
        clc
        adc #>(COLRAM-SCR)
        sta p1+1
        lda tm0
        clc
        adc #RC
        ldy #9
        sta (p0),y
        ldy #30
        sta (p0),y
        adc #11
        ldy #116/8
        sta (p0),y
        adc #11
        ldy #158/8
        sta (p0),y
        adc #11
        ldy #200/8
        sta (p0),y
        lda #8                  ; multicolor cells: the edges
        ldy #9
        sta (p1),y
        ldy #30
        sta (p1),y
        inc tm0
        lda tm0
        cmp #11
        bne :+
        lda #0
        sta tm0
:       inx
        cpx #SF_ROWS
        bne @row
        ; labels
        ldx #txt_dist_n-1
@l1:    lda txt_dist,x
        sta SCR+HUDROW*40+1,x
        dex
        bpl @l1
        ldx #txt_dmg_n-1
@l2:    lda txt_dmg,x
        sta SCR+HUDROW*40+27,x
        dex
        bpl @l2
        ; stars
        lda #0
        sta rndn
        ldx #SF_NSTARS-1
@st:    lda sf_starrow,x
        sta st_row,x
        lda #0
        sta st_f,x
        jsr star_new
        dex
        bpl @st
        ; VIC
        lda #D018ROAD
        sta $d018
        lda #$18
        sta $d016
        lda #COL_RED
        sta $d022
        lda #1
        sta $d023
        lda #%11111100          ; asteroids multicolor, the shuttle hires
        sta $d01c
        lda #0
        sta $d025
        lda #1
        sta $d026
        lda #COL_GREY
        ldx #5
@gc:    sta $d029,x
        dex
        bpl @gc
        lda #0
        ldx #15
@px:    sta $d000,x
        dex
        bpl @px
        lda #$ff
        sta $d015
        rts

init_vars:
        ldx #$40
        lda #0
@z:     sta $00,x
        inx
        cpx #$80
        bne @z
        lda #$ff
        ldx #NAST-1
@a:     sta a_kind,x
        dex
        bpl @a
        sta tpage
        lda #SF_START_X
        sta sx
        lda #SF_START_Y
        sta sy
        lda #SF_EXH_FR
        sta exht
        lda #50                 ; fire does nothing in the first second (spaceflight.gd:35)
        sta nofire
        lda #1
        sta hum
.ifdef FLIGHT_DEBUG
        ldx #dbg_end-dbg_max-1
        lda #0
@d:     sta dbg_max,x
        dex
        bpl @d
.endif
        ldx #FLAG_SEEN_SpaceFlight
        jsr MG_GETFLAG
        beq @intro
        lda #ST_EVADING         ; after a death: right to the asteroids on the road
        sta state
        lda #<SF_RETRY_T
        sta time
        lda #>SF_RETRY_T
        sta time+1
        lda #SF_EVADING
        sta nspawn
        sta passed
        rts
@intro: lda #PG_START
        ldx #PG_START_END
        jmp say

; ------------------------------------------------------------------ road and stars ------
; The road moves down: its characters show the repeat from (SF_PERIOD - roadp) on. 88 lines
; are two repeats, so every byte goes to two places.
road:   lda roadf
        clc
        adc #<SF_ROAD
        sta roadf
        lda roadp
        tax
        adc #>SF_ROAD
        cmp #SF_PERIOD
        bcc :+
        sbc #SF_PERIOD
:       sta roadp
        cpx roadp
        bne road_draw           ; (else no whole pixel yet)
        rts
road_draw:
        lda #SF_PERIOD
        sec
        sbc roadp
        tax
        ldy #0
@l:
.repeat 4, i
        lda .ident(.sprintf("sf_road%d", i)),x
        sta CHARS+(RC+i*11)*8,y
        sta CHARS+(RC+i*11)*8+SF_PERIOD,y
.endrepeat
        inx
        iny
        cpy #SF_PERIOD
        bne @l
        rts

stars:  ldx #SF_NSTARS-1
@s:     lda st_f,x
        clc
        adc st_spd,x
        sta st_f,x
        bcc @n                  ; slower than a pixel per frame
        ldy st_pos,x
        lda #0
        sta STARPG,y
        tya
        and #7
        cmp #7
        beq @cell
        iny
        tya
        sta st_pos,x
        lda st_bit,x
        sta STARPG,y
@n:     dex
        bpl @s
        rts
@cell:  jsr star_cell           ; out of this cell
        cmp (p0),y
        bne :+                  ; (another star is in it)
        lda #32
        sta (p0),y
:       inc st_row,x
        lda st_row,x
        cmp #SF_ROWS
        bcc :+
        lda #0
        sta st_row,x
        jsr star_new
        jmp @n
:       jsr star_put
        jmp @n

; X = star -> p0, Y = its cell, A = its character
star_cell:
        ldy st_row,x
        lda scr_lo,y
        sta p0
        lda scr_hi,y
        sta p0+1
        ldy st_col,x
        txa
        clc
        adc #SC
        rts

; X = star: new column, place in the cell and speed, at the top of row st_row
star_new:
        lda rndn
        inc rndn
        and #63
        tay
        lda sf_starcol,y
        sta st_col,x
        lda sf_starbit,y
        sta st_bit,x
        lda sf_starspd,y
        sta st_spd,x
star_put:
        txa
        asl
        asl
        asl
        adc #STAROFS
        sta st_pos,x
        tay
        lda st_bit,x
        sta STARPG,y
        jsr star_cell
        sta (p0),y
        rts

; ------------------------------------------------------------------ shuttle -------------
steer:
.ifdef FLIGHT_DEBUG
        jsr autopilot
.endif
        lda MG_ZP_JOY
        and #$0f
        tax
        lda dir_x,x
        beq @y
        ldy dir_y,x             ; diagonal: slower on both axes
        jsr speed               ; tm0/tm1 = way of this frame
        lda dir_x,x
        bmi @left
        lda sxf
        clc
        adc tm0
        sta sxf
        lda sx
        adc tm1
        cmp #SF_X1
        bcc @sx
        lda #SF_X1
        bne @sx
@left:  lda sxf
        sec
        sbc tm0
        sta sxf
        lda sx
        sbc tm1
        cmp #SF_X0
        bcs @sx
        lda #SF_X0
@sx:    sta sx
@y:     lda dir_y,x
        beq @r
        ldy dir_x,x
        jsr speed
        lda dir_y,x
        bmi @up
        lda syf
        clc
        adc tm0
        sta syf
        lda sy
        adc tm1
        cmp #SF_Y1
        bcc @sy
        lda #SF_Y1
        bne @sy
@up:    lda syf
        sec
        sbc tm0
        sta syf
        lda sy
        sbc tm1
        cmp #SF_Y0
        bcs @sy
        lda #SF_Y0
@sy:    sta sy
@r:     dec exht                ; the exhaust flickers on
        bne :+
        lda #SF_EXH_FR
        sta exht
        inc exhn
        lda exhn
        cmp #SF_NEXH
        bcc :+
        lda #0
        sta exhn
:       lda #0
        sta hidden
        lda safe                ; after a hit the shuttle blinks
        beq :+
        dec safe
        and #4
        sta hidden
:       rts

speed:  cpy #0
        bne :+
        lda #<SF_SPEED
        sta tm0
        lda #>SF_SPEED
        sta tm1
        rts
:       lda #<SF_DIAG
        sta tm0
        lda #>SF_DIAG
        sta tm1
        rts

; The end: the shuttle flashes, then it is gone
explode:
        lda deadt
        cmp #60
        lda #1
        bcc :+
        lda deadt
        and #2
:       sta hidden
        rts

; ------------------------------------------------------------------ asteroids -----------
; The next ones of the table
spawn:  lda tpage               ; nothing comes before the introduction is read
        cmp #PG_START_END+1
        bcs :+
        rts
:       inc time
        bne :+
        inc time+1
:
@n:     ldy nspawn
        lda time
        cmp sf_t_lo,y
        lda time+1
        sbc sf_t_hi,y
        bcc @r
        ldx #NAST-1             ; a free place
@f:     lda a_kind,x
        bmi @put
        dex
        bpl @f
        rts                     ; none: it comes a bit later
@put:   lda sf_x_lo,y
        sta a_xlo,x
        lda sf_x_hi,y
        sta a_xhi,x
        lda sf_kind,y
        sta a_kind,x
        tay
        lda sf_y_in,y
        sta a_y,x
        lda #0
        sta a_yf,x
        sta a_past,x
        sta a_hit,x
        lda nspawn
        inc nspawn
        cmp #SF_EVADING
        bne @q
        lda state               ; the first one on the road (spaceflight.gd:80)
        cmp #ST_EVADING
        beq @n                  ; (Retry: nothing to say)
        lda #ST_EVADING
        sta state
        lda #PG_BUCKLE
        ldx #PG_BUCKLE_END
        jsr say
        jmp @n
@q:     cmp #SF_QUIET
        bne @n
        jsr say_nothing
        jmp @n
@r:     rts

; Move all, count the ones behind the shuttle, find a hit
asteroids:
        ldx #NAST-1
@a:     ldy a_kind,x
        bmi @n
        lda a_yf,x
        clc
        adc sf_sp_lo,y
        sta a_yf,x
        lda a_y,x
        adc sf_sp_hi,y
        sta a_y,x
        cmp sf_y_out,y
        bcs @out
        cmp sy                  ; behind the shuttle now?
        bcc @hit
        lda a_past,x
        bne @hit
        jsr count
@hit:   lda state
        cmp #ST_EVADING
        bne @n
        lda safe
        ora a_hit,x             ; each asteroid hits once (area_entered in the original)
        bne @n
        jsr hit_test
        bcc @n
        jsr hit
@n:     dex
        bpl @a
        rts
@out:   lda a_past,x
        bne :+
        jsr count
:       lda #$ff
        sta a_kind,x
        bne @n

count:  inc a_past,x
        inc passed
        inc hudnew
        lda state               ; the first one (spaceflight.gd:76)
        bne :+
        lda #ST_PAST
        sta state
        stx tm3
        lda #PG_MEMO
        ldx #PG_MEMO_END
        jsr say
        ldx tm3
:       rts

; X = asteroid, Y = its kind -> C = 1: the shapes overlap (sf_reach: per line of distance)
hit_test:
        lda a_y,x
        sec
        sbc sy
        clc
        adc #48
        cmp #96
        bcs @no
        sty tm0
        tay
        lda a_xlo,x             ; tm1 = distance in x
        sec
        sbc sx
        sta tm1
        lda a_xhi,x
        sbc #0
        beq @pos
        cmp #$ff
        bne @no
        lda #0
        sec
        sbc tm1
        sta tm1
@pos:   lda tm0
        beq @k0
        cmp #1
        beq @k1
        lda sf_reach2,y
        bcs @t
@k0:    lda sf_reach0,y
        jmp @t
@k1:    lda sf_reach1,y
@t:     beq @no
        cmp tm1
        beq @no
        rts                     ; C = 1: distance < reach
@no:    clc
        rts

; spaceflight.gd:128
hit:    inc a_hit,x
        inc hits
        inc hudnew
        lda #SF_SAFE
        sta safe
        lda #SFX_HIT
        ldy hits
        cpy #SF_LIVES+1
        bcc @s
        lda #ST_DEAD
        sta state
        lda #90
        sta deadt
        lda #0
        sta hum
        stx tm3
        jsr say_nothing
        ldx tm3
        lda #SFX_EXPLODE
@s:     sta sfxreq
        rts

; All behind the shuttle: arrived (spaceflight.gd:87)
progress:
        lda state
        cmp #ST_EVADING
        bne @r
        lda passed
        cmp #SF_N
        bne @r
        lda #ST_ARRIVED
        sta state
        lda #25                 ; a fire press from the flight does not turn the page
        sta nofire
        lda #PG_MADE
        ldx #PG_MADE_END
        jmp say
@r:     rts

; ------------------------------------------------------------------ display and text ----
hud:    lda #0
        sta hudnew
        ldx passed
.repeat 4, i
        lda .ident(.sprintf("sf_dist%d", i)),x
        sta SCR+HUDROW*40+1+txt_dist_n+i
.endrepeat
        ldy sf_dlen,x           ; " miles" behind the number
        ldx #0
@m:     lda txt_miles,x
        sta SCR+HUDROW*40+1+txt_dist_n,y
        iny
        inx
        cpx #txt_miles_n
        bne @m
        lda hits
        asl
        asl
        tax
        ldy #0
@d:     lda sf_damage,x
        sta SCR+HUDROW*40+27+txt_dmg_n,y
        inx
        iny
        cpy #4
        bne @d
        rts

; A = first, X = last page of a text
say:    sta tpage
        stx tlast
say_page:
        lda #SF_PAGE
        sta ttimer
        lda #1
        sta tnew
        rts
say_nothing:
        lda #$ff                ; closes the window
        sta tpage
        rts

; Draw a new page. The introduction and the arrival wait for fire on every page and show the
; triangle; after the arrival the flight is over (spaceflight.gd:104). The texts on the way
; have no triangle and go on by themselves (fire turns them too).
text:   lda tnew
        beq @turn
        dec tnew
        ldy tpage
        bmi @r
        lda sf_page_lo,y
        sta p0
        lda sf_page_hi,y
        sta p0+1
        ldy #79
@l:     lda (p0),y
        sta TXT,y
        dey
        bpl @l
        rts
@turn:  lda tpage
        bmi @r
        lda tm4
        bne @next
        lda tpage               ; a text that waits?
        cmp #PG_START_END+1
        bcc @r
        cmp #PG_MADE
        bcs @r
        lda ttimer
        beq @next
        dec ttimer
        rts
@next:  lda tpage
        cmp tlast
        beq @last
        inc tpage
        jmp say_page
@last:  lda state
        cmp #ST_ARRIVED
        bne say_nothing
        inc quit
@r:     rts

; ------------------------------------------------------------------ sprite list ---------
; All sprites of the asteroids, sorted by height, then the events of the frame: the first
; six are set in the lower border, every further one takes the hardware sprite that is
; free first, as soon as all 21 lines of its old picture are done (even if the last ones are
; empty: until then the VIC would show the new picture's lines there).
build:  lda #0
        sta vn
        ldx #NAST-1
@a:     ldy a_kind,x
        bpl :+
@n:     dex
        bpl @a
        jmp events
:       stx tm3
        lda a_y,x
        cpy #1
        bcc @small
        beq @medium
        ; big: 48 x 42 around the centre
        sec
        sbc #SF_BIAS-30
        sta tm0
        lda a_xlo,x
        sta tm1
        lda a_xhi,x
        sta tm2
        lda #SPR_BIG
        jsr push
        ldx tm3
        lda tm0
        clc
        adc #21
        sta tm0
        lda #SPR_BIG_BL
        jsr push
        ldx tm3
        lda a_xlo,x
        clc
        adc #24
        sta tm1
        lda a_xhi,x
        adc #0
        sta tm2
        lda #SPR_BIG_BR
        jsr push
        ldx tm3
        lda tm0
        sec
        sbc #21
        sta tm0
        lda #SPR_BIG_TR
        jsr push
        ldx tm3
        jmp @n
@small: sbc #SF_BIAS-42-1       ; C = 0
        sta tm0
        jsr one
        lda #SPR_SMALL
        jsr push
        ldx tm3
        jmp @n
@medium:
        sbc #SF_BIAS-40         ; C = 1
        sta tm0
        jsr one
        lda #SPR_MEDIUM
        jsr push
        ldx tm3
        jmp @n
one:    lda a_xlo,x             ; a single sprite: x centre + 12
        clc
        adc #12
        sta tm1
        lda a_xhi,x
        adc #0
        sta tm2
        rts

; A = picture, tm0 = sprite y, tm1/tm2 = sprite x: into the sorted list
push:   ldx vn
        cpx #NV
        bcs @r
        sta v_ptr,x
        lda tm0
        cmp #SF_CLIP
        bcs @r
        sta v_y,x
        lda tm1
        sta v_x,x
        lda tm2
        sta v_xh,x
        ldy vn
@s:     cpy #0
        beq @put
        ldx ord-1,y
        lda v_y,x
        cmp tm0
        bcc @put
        beq @put
        txa
        sta ord,y
        dey
        bpl @s
@put:   lda vn
        sta ord,y
        inc vn
@r:     rts

events: lda #0
        ldx fb                  ; the buffer that is not shown
        bne :+
        lda #NEV
:       sta bo
        tay
        ldx #0
        lda sx
        clc
        adc #12
        sta f_shx,y
        lda sy
        sec
        sbc #SF_BIAS-41
        sta f_shy,y
        clc
        adc #11                 ; line 10 of the picture: the colour change
        sta shl
        adc #7                  ; the picture is done: the exhaust below it (the last lines
                                ; of its pictures are empty, so it may be set 3 lines early)
        sta shl+1
        lda #SPR_SHIP_R
        ldx hidden
        beq :+
        lda #SPR_BLANK
:       sta f_shr,y
        lda #SPR_SHIP_C
        ldx hidden
        beq :+
        lda #SPR_BLANK
:       sta f_shc,y
        lda #0
        sta shp
        sta last
        sta winev
        lda #1                  ; colour of the road's edges in rows 0-1: white hires text,
        ldx tpage
        bpl :+
        lda #8                  ; or multicolor
:       sta f_win,y
        cpx #$80
        bcs :+
        inc winev
:       lda state
        cmp #ST_DEAD
        bne :+
        lda hidden
        beq :+
        lda #2                  ; exploded: no exhaust either
        sta shp
:       lda #2
        sta cur
        lda #0
        sta tm3                 ; number in the list
@v:     ldx tm3
        cpx vn
        bcc :+
        jmp @rest
:       lda ord,x
        tax
        lda tm3
        cmp #6
        bcs @re
        lda #0                  ; the first six: line 0
        beq @line
@re:    stx tm2
        ldx cur
        lda free_l,x
        cmp last
        bcs :+
        lda last
:       sta tm1
        lda dma_y,x             ; the old picture must be over (else: leave it out)
        ldx tm2
        cmp v_y,x
        beq :+
        bcs @skip
:       lda tm1
        cmp #SF_CLIP-4
        bcs @rest
        jsr shuttle_ev          ; the shuttle's events before it
        lda tm1
        cmp last
        bcs @line
        lda last
@line:  sta e_line,y
        sta last
        lda v_y,x
        sta e_y,y
        clc
        adc #21
        sta tm0
        adc #1
        sta tm1
        lda v_x,x
        sta e_x,y
        lda v_ptr,x
        sta e_ptr,y
        lda #COL_GREY
        sta e_col,y
        lda v_xh,x
        ldx cur
        cmp #0
        beq :+
        lda bits,x
:       sta e_msb,y
        txa
        sta e_hw,y
        lda tm0
        sta dma_y,x
        lda tm1
        sta free_l,x
        iny
        inx
        cpx #8
        bcc :+
        ldx #2
:       stx cur
@skip:  inc tm3
        jmp @v
@rest:  lda #$ff                ; the shuttle's events behind the last asteroid
        sta tm1
        jsr shuttle_ev
        lda #EV_CLIP
        sta e_hw,y
        lda #SF_CLIP
        sta e_line,y
        lda vn                  ; how many are set in the border
        cmp #6
        bcc :+
        lda #6
:       ldy bo
        sta f_n,y
        rts

; Y = next event, tm1 = line of the next asteroid event: the events of the shuttle that
; come before it. They have to be on time (the asteroids have more), so nothing may start
; just before them.
; X kept.
shuttle_ev:
        lda winev               ; first the end of the text window, high above the shuttle
        beq @sh
        lda #WINLINE-5
        cmp tm1
        bcs @r0
        lda #WINLINE-1
        sta e_line,y
        sta last
        lda #EV_WIN
        sta e_hw,y
        iny
        dec winev
        beq @sh
@r0:    rts
@sh:    lda shp
        cmp #1
        beq @exh
        bcs @r
        lda shl
        sec
        sbc #4
        cmp tm1
        bcs @r
        lda shl
        sta e_line,y
        sta last
        lda #EV_COLOUR
        sta e_hw,y
        iny
        inc shp
@exh:   lda shl+1
        sec
        sbc #4
        cmp tm1
        bcs @r
        lda shl+1
        cmp last
        bcs :+
        lda last
:       sta e_line,y
        sta last
        lda #1
        sta e_hw,y
        lda sy
        sec
        sbc #<(SF_BIAS-41-EXH_DY)
        sta e_y,y
        lda sx
        clc
        adc #12
        sta e_x,y
        lda #0
        sta e_msb,y
        lda #1
        sta e_col,y
        lda exhn
        clc
        adc #SPR_EXHAUST
        sta e_ptr,y
        iny
        inc shp
@r:     rts

; ------------------------------------------------------------------ IRQ -----------------
irq:    pha
        txa
        pha
        tya
        pha
        lda #1
        sta $d019
        ldy evp
@ev:    ldx e_hw,y
        bmi @special
        jsr put
        iny
@next:  lda $d012               ; the next one is due as well?
        clc
        adc #2
        cmp e_line,y
        bcs @ev
        lda e_line,y
        sta $d012
@done:  sty evp
        pla
        tay
        pla
        tax
        pla
        rti
@special:
        cpx #EV_CLIP
        beq clip
        bcc @col
        cpx #EV_SETUP
        bne @win
        jmp setup
@win:   lda $d012               ; the end of the text window: in its last line, before the
        cmp #WINLINE            ; road's next row is read
        bcc @win
        lda #D018ROAD
        sta $d018
        iny
        bne @next
@col:
        lda e_line,y            ; the colour change: in the line without a pixel of sprite 1
:       cmp $d012
        beq :-
        lda #COL_PINK
        sta $d028
        iny
        bne @next

; X = hardware sprite, Y = event
put:    lda e_ptr,y
        sta PTRS,x
        lda e_col,y
        sta $d027,x
        lda $d010
        and nbits,x
        ora e_msb,y
        sta $d010
        txa
        asl
        tax
        lda e_x,y
        sta $d000,x
        lda e_y,y
        sta $d001,x
.ifdef FLIGHT_DEBUG
        lda e_line,y            ; set too late? (not in the border)
        beq :+
        lda $d012
        cmp e_y,y
        bcc :+
        inc dbg_late
        lda e_hw,y
        sta dbg_lhw
:
.endif
        rts

; Below the road: all sprites off the screen, then the display in hires
clip:   lda #0
        sta $d010
.repeat 8, i
        sta $d000+i*2
.endrepeat
        lda #50+8*SF_ROWS-1     ; the switch at the end of the road's last line, right of
:       cmp $d012               ; its edge (cycle 46-52): the next line is the display's
        bcs :-
        nop
        ldx #7
:       dex
        bne :-
        lda #$08
        sta $d016
        lda #SETUP
        sta $d012
        ldy #2*NEV              ; EV_SETUP
        jmp irqend

; Line 251: the next frame
setup:  lda #$18
        sta $d016
        lda ready
        beq @old                ; not finished: the old list again
        lda #0
        sta ready
        lda #NEV
        sec
        sbc fb
        sta fb
@old:   ldy fb
        lda f_win,y             ; text window or road in rows 0-1
        sta COLRAM+9
        sta COLRAM+30
        sta COLRAM+49
        sta COLRAM+70
        ldx #D018ROAD
        cmp #8
        beq :+
        ldx #D018TXT
:       stx $d018
        lda f_shx,y
        sta $d000
        sta $d002
        lda f_shy,y
        sta $d001
        sta $d003
        lda f_shr,y
        sta PTRS
        lda f_shc,y
        sta PTRS+1
        lda #COL_RED
        sta $d027
        lda #COL_CYAN
        sta $d028
        lda f_n,y
        sta nfirst
        beq @nf
@f:     ldx e_hw,y
        jsr put
        iny
        dec nfirst
        bne @f
@nf:    lda e_line,y
        sta $d012
        sty evp
        inc tick
        lda sfxreq
        beq @hum
        jsr SFX_PLAY
        lda #0
        sta sfxreq
        beq @tk
@hum:   lda hum                 ; the engine, whenever nothing else plays
        beq @tk
        lda #SFX_ENGINE
        jsr SFX_SOFT
@tk:    jsr SFX_TICK
        jmp irqret
irqend: sty evp
irqret: pla
        tay
        pla
        tax
        pla
        rti

.ifdef FLIGHT_DEBUG
; dbg_auto: joystick bits towards the next place of sf_way (one every 4 frames)
autopilot:
        lda dbg_auto
        beq @r
        lda time                ; p0 = sf_way + (time - first frame) / 4 * 2
        sec
        sbc sf_t_lo+SF_EVADING
        sta p0
        lda time+1
        sbc sf_t_hi+SF_EVADING
        bcc @r
        lsr
        ror p0
        sta p0+1
        lda p0
        and #$fe
        clc
        adc #<(sf_way+2)        ; where to be 4 frames from now
        sta p0
        lda p0+1
        adc #>(sf_way+2)
        sta p0+1
        lda p0
        cmp #<sf_way_end
        lda p0+1
        sbc #>sf_way_end
        bcs @r
        ldx #0
        ldy #0
        lda (p0),y
        jsr @cmpx
        iny
        lda (p0),y
        cmp sy
        beq @set
        bcs @dn
        inx
        bne @set
@dn:    inx
        inx
@set:   stx MG_ZP_JOY
@r:     rts
@cmpx:  cmp sx
        beq @e
        ldx #8
        bcs @e
        ldx #4
@e:     rts

; The longest frame so far: raster lines from the frame IRQ (251) to the end of the work
measure:
        lda $d011
        and #$80
        asl
        lda $d012
        bcs @hi
        cmp #251
        bcs @lo                 ; 251-255
        adc #61                 ; 0-250 -> 61-311 lines after line 251 (312 lines)
        sta tm0
        lda #0
        adc #0
        sta tm1
        jmp @cmp
@hi:    sec                     ; 256-311 -> 5-60
        adc #4
        sta tm0
        lda #0
        sta tm1
        beq @cmp
@lo:    sbc #251
        sta tm0
        lda #0
        sta tm1
@cmp:   lda tm0
        cmp dbg_max
        lda tm1
        sbc dbg_max+1
        bcc @r
        lda tm0
        sta dbg_max
        lda tm1
        sta dbg_max+1
        lda vn
        sta dbg_vn
@r:     lda vn
        cmp dbg_maxvn
        bcc :+
        sta dbg_maxvn
:       rts
.endif

.segment "RODATA"
; joystick bits (1 up, 2 down, 4 left, 8 right) -> direction
dir_x:  .byte 0, 0, 0, 0, $ff, $ff, $ff, $ff, 1, 1, 1, 1, 0, 0, 0, 0
dir_y:  .byte 0, $ff, 1, 0, 0, $ff, 1, 0, 0, $ff, 1, 0, 0, $ff, 1, 0
bits:   .byte 1, 2, 4, 8, 16, 32, 64, 128
nbits:  .byte $fe, $fd, $fb, $f7, $ef, $df, $bf, $7f
scr_lo: .repeat 25, r
        .byte <(SCR + r*40)
        .endrepeat
scr_hi: .repeat 25, r
        .byte >(SCR + r*40)
        .endrepeat
; hud.gd:49-50, screen codes
txt_dist: .byte $44, $09, $13, $14, $01, $0e, $03, $05, ": "
txt_dist_n = * - txt_dist
txt_miles: .byte " ", $0d, $09, $0c, $05, $13, "  "
txt_miles_n = * - txt_miles
txt_dmg: .byte $44, $01, $0d, $01, $07, $05, ": "
txt_dmg_n = * - txt_dmg

.include "SpaceFlight.inc"
.ifdef FLIGHT_DEBUG
.include "SpaceFlightWay.inc"
.endif
mg_end:

.segment "BSS"
a_kind: .res NAST               ; $ff: free
a_xlo:  .res NAST
a_xhi:  .res NAST
a_yf:   .res NAST               ; centre, 8.8, with SF_BIAS
a_y:    .res NAST
a_past: .res NAST               ; behind the shuttle
a_hit:  .res NAST               ; has hit the shuttle
st_f:   .res SF_NSTARS
st_spd: .res SF_NSTARS
st_row: .res SF_NSTARS
st_col: .res SF_NSTARS
st_bit: .res SF_NSTARS
st_pos: .res SF_NSTARS          ; its byte in the page STARPG
v_y:    .res NV                 ; the sprites of the asteroids
v_x:    .res NV
v_xh:   .res NV
v_ptr:  .res NV
ord:    .res NV+1               ; their numbers, sorted by y
free_l: .res 8                  ; per hardware sprite: line where its picture is over,
dma_y:  .res 8                  ;   first y it can start again
; events of the two buffers (offset 0 and NEV), then EV_SETUP
e_line: .res 2*NEV+1
e_hw:   .res 2*NEV+1
e_x:    .res 2*NEV
e_y:    .res 2*NEV
e_msb:  .res 2*NEV
e_ptr:  .res 2*NEV
e_col:  .res 2*NEV
f_shx:  .res NEV+1              ; shuttle and number of first sprites (offset 0 and NEV)
f_shy:  .res NEV+1
f_shr:  .res NEV+1
f_shc:  .res NEV+1
f_n:    .res NEV+1
f_win:  .res NEV+1              ; 1: the text window is open, 8: not
.ifdef FLIGHT_DEBUG
dbg_max: .res 2                 ; most raster lines a frame's work took (312 = a frame)
dbg_vn: .res 1                  ; ... and the sprites in that frame
dbg_maxvn: .res 1               ; most sprites
dbg_late: .res 1                ; sprites set too late
dbg_auto: .res 1                ; fly by itself
dbg_lhw: .res 1                 ; ... the last one: hardware sprite
dbg_slip: .res 1                ; frames missed
dbg_end:
.endif
bss_end:
        .assert bss_end <= MG_END, lderror, "program and data too big"
        .assert SC*8 .mod 256 + SF_NSTARS*8 <= 256, error, "the stars must fit into one page"
        .assert RC + 44 <= SC, error, "road and star characters overlap"
        .assert SF_NSPR*64 <= $1f00, error, "too many sprite pictures"
