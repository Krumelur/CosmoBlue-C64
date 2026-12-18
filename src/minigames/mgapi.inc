; =====================================================================================
; Mini-game API (#28): what the engine offers a mini-game. See docs/ENGINE.md,
; "Mini-games". Included by the engine (src/engine/main.s) and by every mini-game.
;
; A mini-game is its own program in a block on the cartridge, linked to run at MG_BASE
; (src/minigames/minigame.cfg). A room script starts it with minigame(...); the engine
; turns off its raster IRQ and the sprites, saves the zero page, copies the block's
; resident part to MG_BASE and calls MG_ENTRY with JSR, interrupts off. The mini-game
; owns the screen and the machine. It writes its result into the game state (a flag or
; a variable, MG_SETFLAG / MG_SETVAR) and returns with RTS. The engine then restores the
; zero page, the VIC, its IRQ, the charset and the cursor sprites, reloads the room and
; puts the player at the marker the script named; the room's ENTER event runs, and
; the room script reacts to the result whenever it tests the flag.
;
; The mini-game may use:
;   - RAM $4000-$6CFF (MG_BASE-MG_END) and $7200-$BFFF; zero page $02-$FF (restored
;     after the return, but the helpers below use their own addresses, see MG_ZP_*)
;   - VIC bank 3 ($C000-$FFF9) as it likes; the engine's helpers expect the
;     charset at $C800 and the cursor sprites in slots 48 and 57 ($CC00, $CE40), so
;     keep those if you use MG_CURSOR_ON or text. Screens: $C000 (bitmap colours),
;     $C400 (text). Sprite slots 60-63 ($CF00-$CFFF) are free.
;   - its own IRQ through $FFFE/$FFFF ($01 = $35: KERNAL off). Only if it calls
;     MG_FLASH_READ with interrupts on: that maps the KERNAL in, so the IRQ goes
;     through the KERNAL entry and ($0314); point $0314 at a handler that ends with
;     PLA/TAY/PLA/TAX/PLA/RTI (the engine restores $0314 afterwards).
; Not: $6D00-$71FF (saved zero page, game state), $0200-$03FF, the stack below its own.
;
; Block layout: MG_BASE: .word length of the resident part (from MG_BASE, this word
; included); MG_ENTRY: the code. Anything after the resident part stays on the
; cartridge and can be fetched with MG_FLASH_READ (addresses as linked).
; =====================================================================================

MG_BASE     = $4000
MG_ENTRY    = $4002
MG_END      = $6D00         ; resident part and its RAM end below this
MG_ZPSAVE   = $6D00         ; the engine's zero page while a mini-game runs

; ---- jump table (fixed addresses; JSR to them) ---------------------------------------
MG_READJOY   = $0803        ; -> A = joystick bits of both ports (1 up, 2 down, 4 left,
                            ;    8 right, $10 fire), C = 1 if fire was pressed since the
                            ;    last call. Uses MG_ZP_JOY. X, Y kept.
MG_CURSOR_ON = $0806        ; show the engine's arrow cursor (sprites 0 and 1, pointers
                            ;    in both screens $C3F8 and $C7F8), other sprites off.
MG_CURSOR    = $0809        ; move the cursor one frame's worth by the joystick bits of
                            ;    the last MG_READJOY (with acceleration) and set the
                            ;    sprite registers. Position: MG_ZP_CX (word, 0-319),
                            ;    MG_ZP_CY (0-199), screen pixels of the arrow's tip.
MG_WAITFRAME = $080C        ; wait for the lower border (once per frame, IRQ or not)
MG_PRINT     = $080F        ; A/X = text (screen codes, 0 at the end, at most 255) -> to the
                            ;    address in MG_ZP_DST. Uses $0c/$0d. Y = 0 on return.
MG_GETFLAG   = $0812        ; X = flag number -> A = 0 or 1
MG_SETFLAG   = $0815        ; X = flag number, A = 0 or 1
MG_GETVAR    = $0818        ; X = variable number -> A
MG_SETVAR    = $081B        ; X = variable number, A = value
MG_FLASH_READ = $081E       ; copy from the mini-game's own block: MG_ZP_FLSRC (address
                            ;    as linked), MG_ZP_FLDST, MG_ZP_FLLEN (word, 1-$7FFF)

; Flag and variable numbers: build/gen/state.inc (FLAG_<NAME>, VAR_<NAME>).

; ---- zero page of the helpers -------------------------------------------------------
MG_ZP_DST   = $0a           ; MG_PRINT destination (word)
MG_ZP_CX    = $34           ; cursor x (word)
MG_ZP_CY    = $36           ; cursor y
MG_ZP_JOY   = $2f           ; joystick bits, and $30, $31, $32, $33 (cursor speed)
MG_ZP_FLSRC = $b9           ; MG_FLASH_READ: source, destination, length, and $bf, $c0,
MG_ZP_FLDST = $bb           ;    $c1 (the block's place on the cartridge: keep them)
MG_ZP_FLLEN = $bd
MG_ZP_FREE  = $e0           ; $e0-$ff: used by no helper
