# Cosmo Blue 64: notes for Claude

A port of René's Godot game *Cosmo Blue* (isometric point-and-click adventure) to a **stock Commodore 64**. The whole port is done by Claude; René wrote, designed and drew the original game himself. Keep the README's "AI port, not AI slop" message honest: never present AI work as René's, never invent content he did not make.

René writes in German, addressed with "du". Code, comments, commits and README are in English.

## Target and accepted constraints

- Real C64 Ultimate in original C64 mode (PAL). VICE is only for testing. Nothing may depend on Ultimate-only features.
- Multicolor bitmap 160×200, standard C64 font, English only. Sound effects on SID voice 3 (#71, `src/sfx/`); music only in the frame (intro) and later on the moon.
- Joystick cursor (port 1 or 2) like Maniac Mansion. No verbs: click an object to look at it, or first the hand or an item in the bar, then the object (#86; double click = interact).
- Not a 1:1 port. Simplify when needed. **Walking behind objects (occlusion) matters a lot.**

## Repos

- This repo: `/Users/rene/Develop/CosmoBlue-C64`, public, github.com/Krumelur/CosmoBlue-C64.
- `godot/` is a one-time copy of the original Godot project (CosmoBlue-Godot-OSS at `efd00b9`, updated to 1.2.0 at `3162692`, see `godot/SOURCE.md`). It is the source of the C64 version from now on: the build renders the rooms from it, and C64 simplifications (walls, object positions, walk area) are made directly in its scenes. The original repo `../CosmoBlue-Godot-OSS` is never changed and not needed by the build; it is only a reference.

## Commands

| | |
|---|---|
| `make setup` | Python venv with Pillow |
| `make` | Build the EasyFlash cartridge `build/cosmoblue.crt` |
| `make game` | Start the cartridge in VICE (joystick: host pad on port 1, cursor keys + space on port 2). For now the dev build (see below) |
| `make dev` | Dev build `build/cosmoblue_dev.crt`: starts with the tutorial passed (`SKIP_TUTORIAL=1`, sets the flags of `TUTORIAL_DONE` in `scripts/state.py` at boot) |
| `make gametest` | Automated story playthrough in VICE (`tools/story_test.py`), screenshots in `build/st_NN_tag.png`. Uses the release build (with the tutorial). Only when René asks for it: normally short spot checks of the changed part are enough, and René tests the result himself. |
| `make fullinv` | Test cartridge `build/cosmoblue_fullinv.crt` that starts with 12 items in the bar (the maximum) (`fullinv-game`, `fullinv-deploy`) |
| `make flight` | Test cartridge `build/cosmoblue_flight.crt` that starts right in the asteroid flight, without intro and menu, with the four items of the garage in the bar (`flight-game`, `flight-deploy`; #30). Tuning: `src/minigames/spaceflight.tune` |
| `make flighttest` | Automated test of the flight in two VICEs at once (`tools/flight_test.py`, about 1 minute; ports `VICE_PORT` and the next one): hits, death, Retry, Give up, a whole flight without a hit, frame time. Screenshots `build/fl_*.png` |
| `make vmtest` | Script VM test of the game state commands in VICE (`tools/vm_test.py`): flags, variables, `has`/`taken`, `all_`/`any_` |
| `make codetest` | Checks the chapter code format on the Mac (`tools/code_test.py`, a few seconds). `make codevicetest`: the C64 side in VICE (a few minutes): input screen, page, start from a code, options (test save point 31). Screenshots `build/cc_*.png` |
| `make deadends` | Every order of actions in the station up to the teleport (`tools/deadend_check.py`) and from the arrival on the Moon to the ending (`tools/deadend_moon.py`), a few seconds: is there a dead end, and what can be in the bar? |
| `make moon` | Test cartridge `build/cosmoblue_moon.crt` that starts on the Moon (`moon-game`, `moon-deploy`; #58 to #62) |
| `make moontest` | Automated test of the Moon in parts at the same time, about 80 seconds (`tools/moon_test.py`). Screenshots `build/mo_*.png` |
| `make aftermoon` | Test cartridge `build/cosmoblue_aftermoon.crt` that starts back from the Moon in the teleporter room, with everything a player has then (`aftermoon-game`, `aftermoon-deploy`; #64 to #67) |
| `make aftermoontest` | Automated test from there to the ending, four VICEs at once, less than two minutes (`tools/aftermoon_test.py`, ports from `AM_PORT`, 6580). Screenshots `build/am_*.png` |
| `make theend` | Test cartridge `build/cosmoblue_theend.crt` that starts in the kitchen of the ending (`theend-game`, `theend-deploy`; #68) |
| `make theendtest` | From there to the main menu in VICE (`tools/theend_test.py`, about a minute), screenshots `build/te_*.png` |
| `make deploy` | Send the cartridge to René's C64 Ultimate over the network (`tools/c64u.sh crt`, REST `runners:run_crt`, IP in `.c64u`). No password needed. For now the dev build. |

Tools: cc65 (ca65/ld65), VICE 3.9 at `/Applications/vice-arm64-gtk3-3.9`, Godot at `/Applications/Godot.app`.

**Test save point 30:** only in the dev build, `play_test_point()` in `tools/build_game.py`: a place in the game René wants to test from; its code is printed by `make dev`. Change it for the next test.

**Tutorial:** `make game` and `make deploy` run the dev build, which skips the tutorial (phone message and fridge), so René can test without it. `make game TUTORIAL=1` / `make deploy TUTORIAL=1` run the release build `build/cosmoblue.crt` with the tutorial; to switch back for good, set `TUTORIAL ?= 1` in the Makefile. `make` alone always builds the release build.

VICE does not write to the cartridge file (`EasyFlashWriteCRT=0` in `vicerc`), so a test never changes a build.

**VICE: always pass `-config vicerc` (the repo's file). Never touch `~/.config/vice/vicerc`.** When another session runs a VICE test at the same time, use another monitor port: `VICE_PORT=6520 make gametest`.

## Plan and issues

The decisions for the full port are in `PLAN.md` (EasyFlash first, chapter codes, all mini-games, all rooms, one graphics pass, 1351 mouse, sound later). The work is split into GitHub milestones and issues (`gh issue list`). Pick an issue, work on it, and mention it in the commit (`Fixes #N` only when it is really done and tested on the C64 Ultimate).

Every issue has a model label:
- `model:opus`: engine, graphics quality, review, puzzle logic with deadlock risk, architecture.
- `model:sonnet`: mechanical work, such as room logic translated from a template, conversion scripts, batch work and docs.

New issues get a model label when they are created.

When René says "work on issue X" (or "Arbeite an Issue X"), read the issue's model label and start a separate session with that model and a self-contained brief. If the issue has no label, ask René which model to use.

A session can only start sessions with the same or a cheaper model, so the coordinating session should run on Opus.

## Layout

- `src/engine/main.s`: the whole engine in one ca65 file (IRQ, cursor, walking, occlusion, script VM, text, inventory bar). `src/engine/game.cfg`: memory map.
- `scripts/state.py`: every flag and variable of the whole game, declared once with the file:line of the original. Room scripts import the names from it.
- `scripts/home.py`: game logic of the living room and kitchen, written in the Python DSL from `tools/cbscript.py`.
- `tools/build_game.py`: renders the rooms with Godot (`tools/capture_room.gd`), converts them to multicolor (`tools/mcstyle.py`), and writes `build/gen/game_data.s` (rooms, objects, masks, walk grids, patches, scripts, texts, icons). Renders are cached in `build/gen/<Room>/s<shift>/`; delete that folder to re-render.
- `tools/playerspr.py`: player sprites from the original sprite sheet.
- `tools/vicetest.py`: drives VICE over its remote monitor (cursor, fire, click, peek, screenshot). Used by `story_test.py`.
- `src/rooms/`: assembler code of single rooms (`ROOM.code`).
- `docs/ENGINE.md`: how the engine works, for readers (diagram, DSL example, own rooms, path finding); update it when the engine changes. `docs/GAME_STATE.md`: what the original remembers, how it maps to the C64, what a chapter code carries. `docs/SCUMM_NOTES.md`: what we learned from SCUMM. The README only links to them.
- `art/objects/{auto,fixed}`, `art/icons/{auto,fixed,src}`: C64 versions of the graphics. `fixed/` (hand-made) wins over `auto/`. Hand-drawn icons live as ASCII in `art/icons/src/*.txt` and are built with `tools/asciiart.py build <txt> <png>`.

## How the engine works (short)

- **Cartridge:** the game is a 1 MB EasyFlash `.crt` (no PRG/D64 any more; a disk version is milestone 8). Bank 0 ROMH holds the boot code (`src/engine/boot.s`, at $E000 in Ultimax mode after reset). From bank 1 on: the engine image (copied to $0800 at boot), the music service (copied to $7200 at boot), then one block per room, each starting on a page and allowed to run into the next bank. `tools/make_crt.py` packs it and patches the engine's `room_dir` (bank and page per room). The cartridge is off while the game runs. **`flash_read` is the only routine that switches it on** (16K mode, $01=$37): it copies bytes from the current room's block (address as linked from `ROOMBUF`, across bank boundaries) to RAM. Interrupts stay on: with the KERNAL in, the IRQ goes through the KERNAL entry and `($0314)` to `irq_body`. While it runs, $8000–$BFFF is the cartridge, so nothing the IRQ uses (the music service included) may live there.
- **Room blocks:** `build_game.py` puts each room into its own ld65 segment (`ROOM_<name>`), all linked from `ROOMBUF` ($4000; constants at the top of `build_game.py`, linker template `src/engine/game.cfg` → `build/gen/game.cfg`). Order in the block: descriptor (with the sizes of the parts), resident part (objects, masks, walk grid, markers, patches, events, scripts), packed pictures, texts. Only the resident part is copied to `ROOMBUF` (it must end below `ROOMEND`, $5800). On a room change the packed pictures are copied to `SCRATCH` ($4000–$61FF, before the resident part and the walk map are loaded there) and unpacked from it. Texts stay on the cartridge: `say` and the status line copy a room text (any text address from `ROOMBUF` up) to `TXTSRC`/`NAMEBUF` when it is shown. Texts the engine itself uses (messages, default phrases, item names) are in the global store; all other texts are copied into every room block that uses them. The disk version (#73) needs its own way to get texts and pictures.
- **Memory:** VIC bank 3. Bitmap colour screen at $C000, text screen $C400, charset copy $C800, sprites $CC00, bitmap $E000. ROMs off ($01=$35). Engine code + global data from $0800, below $4000; then the buffers, the global game state (segment `STATE`, 1 KB at $6E00; not in the image, cleared at start), the music service at $7200 (2 KB), the sound effect player at $7A00 (#71), the player sprite frames at $8000 (5 KB, #7) then occlusion tables, more engine code and the frames of a room's moving character (#13, $9400–$BBFF; then `SNAP`, #11). The build prints the free bytes below $4000 (`engine RAM: …`). See the constants at the top of `main.s`:

  | Address | What |
  |---|---|
  | $0800–$3FFF | engine code, global data (texts, icons); about 5.9 KB free (#7) |
  | $4000–$57FF | resident part of the current room (`ROOMBUF`–`ROOMEND`) |
  | $5800–$5FFF | walk map (46 rows × 41 bytes) |
  | $6000–$61FF | BFS queue (ring of 256 cells) |
  | $4000–$61FF | also `SCRATCH`: packed pictures during a room change |
  | $6200 | record of the room's moving character (17 bytes, #13) |
  | $6280 | object table of the current room (23 × 32 bytes) |
  | $6560 / $6600 | icon bar colours / inventory |
  | $6680 / $6880 / $6980 | text buffer (512) / text from the cartridge (256, or 384 with the next one) / object name or item tile (128) |
  | $6A00–$6DE7 | colour buffer (the zero page is saved at $6D00 while a mini-game runs) |
  | $6E00–$71FF | global game state `STATE`: flags, variables, object states (`build/gen/state.txt`) |
  | $7200–$79FF | music service (#72): player, tune, `MUS_*` entry points; copied there at boot |
  | $7A00–$7FFF | sound effect player (#71, `src/sfx/`), copied by the engine at boot and after every mini-game, and from $7C80 its buffer for up to 8 effects (896 bytes; the effects stay on the cartridge); a mini-game that does not call `MG_SFX` may use this RAM (it starts `MG_HI`) |
  | $8000–$93FF | player sprite frames `PLRSPR` (#7), own cartridge block; `load_room` copies them when `player_ok` is 0 (first room, after a mini-game). Only the main loop reads them |
  | $9400–$96FF | mask rows and tables for occlusion |
  | $9700–$9FFF | engine code of the main loop (segment `HICODE`), loaded with the player frames; about 450 bytes free. Nothing the IRQ uses may be here |
  | $A000–$BBFF | frames of the room's moving character (28 × 256 bytes, #13) |
  | $BC00–$BFFF | `SNAP`: game state on entering the room, for Retry after a death (#11) |
  | $8000–$BFFF | also the rest of the mini-games' `HI`; hidden behind the cartridge while `flash_read` runs, so never used by the IRQ |
  | $C000–$FFFF | VIC bank 3: colour screen, text screen, charset, sprites, bitmap |
- **Screen:** the room and the inventory bar (rows 22–24) are a multicolor bitmap. A raster IRQ at line 251 sets the sprites and, when there is text, switches the top rows to text mode (`topwin` = 0, 1 or 2 rows: the status line has 1, or 2 when it is longer than 40 characters (#95), messages 2; longer messages are paged, the next page comes after a click, #76). A second IRQ switches back to bitmap mode below the window, timed to the cycle so the writes land in the border before the badline (#83, see `docs/ENGINE.md`).
- **Room position:** `room(..., shift="auto")`, the default, centres each room vertically between the 2 text rows (line 16) and the bar (line 176): the build renders the room at a probe shift and computes its shift (living room 16, kitchen 7). A room taller than 160 px loses the same number of lines at the top (under the text window, visible while no text is shown) and at the bottom (behind the bar). `build_game.py` shifts all coordinates from Godot by the same amount and prints both numbers per room. A fixed `shift=N` (pixels) overrides it per room, e.g. when René wants a room higher or lower.
- **Sprites:** 0/1 cursor and its black outline. 2–5 the player: two hires sprites for the outline, two multicolor sprites for the body, double-buffered. 6/7 the light red frame around the chosen hand or item tile (#86); in a room with a moving character they show it, and become the frame below the room (line 222).
- **Occlusion:** every object has a mask. Objects whose sort-y is below the player's feet cut their mask out of the player sprites.
- **Moving characters (#13):** one per room, `ROOM.character(...)` and `@ROOM.on_touch`; `src/engine/npc.inc`, `tools/npcspr.py`, see `docs/ENGINE.md`. `ROOM.visible(obj, when=..., barrier=True)`: the object also changes the walk area. Frame time: `CA65FLAGS="-D FRAMETIME" ./build.sh`, counters at $9F00.
- **Animated objects:** `ROOM.animate(obj, ticks, unless=FLAG)` (or `when=FLAG`, also for an object that is only there with the flag) swaps the cells of two frames (`src/rooms/cellanim.inc`, room code; not with a character; with `code()` see the Moon). `ROOM.behind(obj)`: only reachable once a barrier has gone. `SHOW_WALK=<Room> make` prints the walk grid.
- **Global store:** item tiles, item names and texts, standard phrases, engine messages and a few sprite pictures are one block on the cartridge (segment `GLOBAL`, linked at $C000); `flash_read` takes every address from $C000 up from there.
- **Space-Wrex (#44):** `src/minigames/spacewrex.s`, tuning in `spacewrex.tune`; the build checks for every start push that the medal can be won. `MGFLAGS="-D WREX_DEBUG"`: it flies the computed landing by itself.
- **Teleporter calibration (#56):** `src/minigames/calibration.s`, tuning in `calibration.tune`; the build checks for every start that it can be won. `MGFLAGS="-D CALIB_DEBUG"`: it plays the computed way by itself.
- **Action lines (#95):** `stat_show` breaks lines over 40 characters into two rows; the build checks every item with every object (`build/gen/action_lines.txt`).
- `item(..., texts=(name, text))`: an item whose room is not ported yet (the pixel). `s.main_menu()`: back to the menu from a script.
- **Second look of the player (#64):** the flag `PLAYER_WEARS_TIN_FOIL_HAT` loads a second set of player frames (`hat()` in `tools/playerspr.py`, `player_look` in `main.s`). `s.put_back(item)`: the item lies in its room again.
- **`s.act()`** in ARRIVE: the event the click asked for, also for a door that is still locked.
- **Room code (#47):** `ROOM.code(source, data, hide)`: assembler code from `src/rooms/` in the room's block, with a frame and an IRQ routine; `npc_on` = $80. It owns sprites 6/7 above line 222, not together with a character. First use: the water jets of the crew bathroom (`waterjets.inc`; `tools/waterjets.py --check`: is it fair?).
- **Overlapping patches:** `ROOM.implies(cond, a, b)` when the patches of a and b share cells; set cond at once when both are set.
- **Icicle:** `check_icicle(s)` from `scripts/station2.py`, first in ENTER of the rooms where the original calls `check_icicle_melting()`. ENTER runs again after a mini-game or a code page and must not count twice.
- **Walking:** 40×44 grid of 4×4 cells from the Godot navigation polygon, BFS from the target. One map, one byte per cell ($ff blocked, 0 free, 1–8 next step, 9 target), rows of 41 bytes; the BFS queue is a ring of 256 cells, and the build checks that every room fits (`bfs_queue_max`).
- **Game state is global (like SCUMM, #9):** one 1 KB block at $6E00 with flags (`FLAGS`, a byte each), variables (`VARS`, a byte each, named values or counters, start values from the build) and one state byte per global object ID (`OSTATE`): owner (in its room / player / gone) and an "inspected" bit (unused since #77). Flags and variables are declared only in `scripts/state.py` (a plain string is not a flag); the original's global *and* per-room memory both map there, see `docs/GAME_STATE.md`. The build assigns the object IDs and keeps them in `scripts/object_ids.txt` (commit it; IDs never change). GIVE/TAKE change the owner; an object that left its room is hidden. Condition words (IF, visibility, patches): a flag number, `$8000 | ID` for `taken(item)`, `$C000 | ID` for `has(item)`; variables are compared with `JMPV`; `~`, `all_`, `any_` are compiled to jumps. Visibility only takes a flag or `taken(item)`.
- **Scripts:** a small byte-code VM (SAY, SET/CLR flag, LET/ADD variable, IF condition, JMPV variable comparison, GOROOM, DIE, GIVE/TAKE item, CLRINV, DEFAULT, ACTIVE). Events: ENTER, ARRIVE, INSPECT, INTERACT, USE. Without a handler, the default behaviour of the original game applies (inspect message, random phrases, doors change rooms).
- **Start flow:** at boot the engine runs the intro program (load screen, then intro; #20, `src/minigames/intro.s`) and the main menu (#17, `src/minigames/menu.s`), both programs in the mini-game frame, then loads the first room (the bedroom). Fire skips the load screen and the intro.
- **Music (#72):** one shared service at $7200 (`src/music/service.s` + `player.s`, `MUS_TICK`/`MUS_IRQ_ON`/`MUS_START`/`MUS_STOP` in `src/minigames/mgapi.inc`). Whatever raster IRQ is active calls `MUS_TICK` once per frame (engine IRQ, the intro's and the menu's); `MUS_IRQ_ON` is the music-only IRQ while a program switches screens or copies from flash. The intro starts it, it plays on through the menu, the engine stops it when the game starts.
- **Sound effects (#71):** `src/sfx/effects.sfx` (text format, `src/sfx/README.md`) → `tools/sfxc.py` → byte code for `src/sfx/player.s` (voice 3, one effect at a time, ticked by the raster IRQ next to `MUS_TICK`; while an effect plays the music leaves voice 3 alone). Scripts: `s.sfx("NAME")`; the engine plays DOOR (default doors) and STEP (walking), `s.pickup()` plays TAKE. The effects are a cartridge block of their own, so their number is not limited by RAM: `sfx_start` in `main.s` copies one into the player's buffer when it is missing there. Mini-games cannot do that; the build finds every `SFX_<NAME>` in a program's main source and the engine loads these before it starts. Each effect clears the SID filter routing first (the music may stop with voice 3 on the filter, which would be silent). `make sfx-mp3` records all effects for listening.
- **Mini-games (#28)** are their own programs in cartridge blocks, not rooms: `minigame(name, source)` in a script, `s.minigame(GAME, marker)`; the engine copies the block to $4000, JSRs $4002, and reloads the room afterwards. Sources in `src/minigames/`, API (jump table at $0803) in `src/minigames/mgapi.inc`, see `docs/ENGINE.md`.
- **Asteroid flight (#30, chapter 2):** `src/minigames/spaceflight.s`, started by `scripts/garage.py`, whose ENTER event reacts to `FLIGHT_STATUS`. All tuning values and the asteroid table are in `src/minigames/spaceflight.tune`; the build checks them (winnable, no flicker). On arrival `scripts/garage.py` shows the code of chapter 3 (save point 2) and goes to the Hangar.
- **Station (chapter 3):** `scripts/station1.py`, `station2.py`, `station3.py` have floors 1 to 3 (21 rooms). Complete so far: the hangar (#32) and the first puzzle, from the clone in the personal pod (#37) over the power core (#35, changed for the C64, see `godot/C64_CHANGES.md`) to the elevator of floor 1 (#33) and save point 3; and the second puzzle, from the bookshelf of the recreation room (#43, not the arcade #44) over the pod (magazine) to the control room (#38) and its terminal (#39, `src/minigames/botterminal.s`), which sets `VACUUMBOT_DISABLED` (option 1 of save point 3). The waste processing with the cleaning bot and the rubber ball (#34) is complete too, and the third puzzle: medical bay, mess hall, dormitory, crew bathroom (#45 to #49, #96), and the commander's cabin with its lock and Space-Wrex (#42, #44, #50, #97): floor 2 is done. On floor 3 the reception and the security lock (#53, #54, #98, #100) with save point 4, the aisle (#52, #101) and the teleporter with its calibration (#55, #56, #103) are complete. VR deck, both VR rooms and the galley (#64 to #67) are complete; their doors open after the Moon (`MOON_HAS_FOUND_NOTE`). The ending is the room `TheEndKitchen` (`scripts/theend.py`, #68): `s.music()` starts the title theme there (it plays on through the RUN/STOP dialog; there is no command to stop it), `ROOM.no_items()` skips the action line check of a room whose bar is always empty. All rooms of the station are complete now; pieces of logic that are still missing somewhere are marked `# LOGIC: <file.gd:line>, <what>`.
- **Moon (chapter 4):** `scripts/moon.py`, five rooms, complete; the arrival, save points 5 and 6 and the state at the return (`AFTER_MOON`) are in `scripts/station3.py`. Fog, crater steam and floating Lunolotl: `src/rooms/moonsteam.inc`. Room code may set `bgcol`, the room's background colour; while it is set, the player gets the fog's dots too. `s.shake(frames)`. `ROOM.covers(obj, below)`: obj takes the clicks of the one below. `animate()` and `code()` go together (the code calls `ca_<room>::ca_frame`).
- **Dark ENTER:** `load_room` runs ENTER before the picture is switched on; the first text or the end of ENTER shows the room (`show_room`). If ENTER starts a dialog, mini-game or room change, the room is never shown.
- **Dialog (#11, #87):** `src/minigames/dialog.s`, a full-screen question with two answers in the mini-game frame; the engine passes the text and gets the answer (`run_dialog`, `dialog` in `main.s`). Death: `s.die(title, message)` with the original's full texts (`en` column, including "Retry or give up?"); it ends the script. Retry = the original's `load_savegame()`: state, inventory and marker as on entering the room (`state_save`/`state_restore`), ENTER runs again; `retry=(room, marker)` goes there and keeps the state instead. Give up = main menu. RUN/STOP asks "Quit to main menu?", only when no script, text, room change or mini-game is running; No reloads the room with `KEEP_POS` (same position and direction, no ENTER), Yes runs `start` again without load screen and intro (`to_menu`).
- **Chapter codes (#10):** `save_point(num, title, room, marker, flags=, vars=, items=, gone=, options=)` in the room script; `s.chapter_code(POINT, marker)` shows the page with the code once. Program: `src/minigames/chaptercode.s` (the page, and the input screen behind the menu's "Enter Code"). A right code builds the state in `SNAP`, the engine starts it with `load_snap` (as Retry; a later autosave can use it too). **Once released, the format in `tools/chaptercode.py` never changes, save point numbers are never reused, options are only appended.** Rules and planned save points with the conditions of #104: `docs/GAME_STATE.md`.
- **Waiting:** `s.busy(text, frames, x, y)` shows a one-page text for some frames without input; the player's sprites show the label from `art/text/please_be_patient.txt` meanwhile (toilet in the bathroom).
- **Fixed overrides:** `ROOM.shown(obj)` / `ROOM.hidden(obj)` put an object in or out of a room whatever the scene says (e.g. an open door until its puzzle exists); `ROOM.decoration(obj, ...)` leaves objects or markers out of the room data, they stay in the picture (no click, no occlusion). Pass the same hide/show to `Scene.bake_nav`. An `on_inspect` handler replaces the scene's inspect text, which is how texts over the limit are said in two parts.
- **Visibility conditions** change parts of the room through cell patches (base and variant render), e.g. the mug disappears from the table once `taken(MUG)`.

## Changing a room for the C64 (conversion workflow)

The pipeline: scene in `godot/` → Godot renders it (`tools/capture_room.gd`) → `tools/mcstyle.py` converts the render to multicolor → `tools/build_game.py` (game) or `tools/convert_all.py` (review sheets).

- **Content changes go into the scene in `godot/`**, never into the pipeline: tiles (walls, floor), object positions, the walk area. The scene stays a normal Godot scene, so René can open `godot/` in the Godot editor and see or change the same thing.
- `tools/tscn.py` edits scenes from Python and only touches the changed lines: `tscn.py show <scene> [Layer]` prints a tile layer as a grid; in Python `Scene(path)` has `tiles/set_tiles`, `position/set_position/move` (in floor tiles), `cell_point` (map point to pixel) and `bake_nav(outline)`.
- **The walk area must fit the picture.** After moving objects or changing the floor, rebake it: `scene.bake_nav(outline)` (or `tscn.py bake <scene>` with the scene's own outline). It runs `tools/bake_nav.gd`, which does what the editor's "Bake NavigationPolygon" does: the outline minus the room objects' colliders (objects with `is_in_scene` off have none, as at run time; `bake_nav(hide=..., show=...)` overrides that). The build drops parts of the walk area that no marker leads to. Check it with an overlay of the polygons on the C64 render (see `build/review/control_room_nav.png`).
- Markers (walk targets, `Marker…`) must stay inside the walk area.
- Colour-only options per room (flat or two-tone walls, no shading) are in `tools/room_style.py`.
- After a change: `tools/convert_all.py <room>` re-renders one room (`--force` ignores the render cache), look at `build/review/rooms/<room>/c64.png`; for rooms in the game also `make` and `make gametest`. Delete `build/gen/<Room>` to force a re-render in the game build, also after a change of the room's `visible` / `shown` / `hidden` lines: the cached base picture would keep the old objects.
- Renders must not depend on chance: `capture_room.gd` gives the star field (all station rooms) a fixed seed and hides the game's mouse pointer (autoload `ClassicCursor`); stars do not count for the room's position (`content_rows` in `build_game.py`).
- Record every change of a scene or asset in `godot/C64_CHANGES.md` (room, what, why), so it stays clear what differs from the original.

## Adding a room

1. Read the room's `.tscn` and `.gd` in `godot/`. The English text the player sees in the original is the `en` column of `translations.csv`, not the key in the `.gd` or `.tscn` file; use that one (#92).
2. Add `room("Name", "res://...tscn")` and translate its logic into the DSL, as in `scripts/home.py`. Doors are objects named `DoorTo<Room>`, the target marker `MarkerDoorTo<Room>`. Global and room memory of the original become the names in `scripts/state.py` (declare missing ones there, with file:line); `has_inventory_item` becomes `has(item)`, `say_room_introduction` becomes `s.intro(...)`, object pairs switched with `set_is_in_scene` become one flag and `ROOM.visible(...)`.
3. Objects without a C64 graphic print "no C64 version for …" during the build. Convert them (`tools/objconv.py`) or draw them into `art/objects/fixed/`.
4. Build, play it in VICE, extend `story_test.py`, check the screenshots (occlusion, click areas, text).

Texts may contain ü and ™ (own glyphs, `own_glyphs` in `main.s`); other special characters become a space.

**Limits:** the engine and its global data must stay below `ROOMBUF` ($4000). A room's resident part must end below `ROOMEND` ($5800, 6 KB), its packed pictures must fit into `SCRATCH` (8.5 KB), the whole block into 32 KB (ld65 reports each). At most 32 objects per room. A text is at most 383 characters (255 with `{item}` or `{obj}`). The game state (`STATE`, 1 KB, 992 bytes usable) holds at most 256 flags, 64 variables and one byte per object; the build prints its size.

## Rules

- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (or the model you are). Commit and push only when René asks.
- Never use, repeat or store passwords René posts in chat.
- `.c64u`, `build/` and `.venv/` are git-ignored.
