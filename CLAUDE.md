# Cosmo Blue 64: notes for Claude

A port of René's Godot game *Cosmo Blue* (isometric point-and-click adventure) to a **stock Commodore 64**. The whole port is done by Claude; René wrote, designed and drew the original game himself. Keep the README's "AI port, not AI slop" message honest: never present AI work as René's, never invent content he did not make.

René writes in German, addressed with "du". Code, comments, commits and README are in English.

## Target and accepted constraints

- Real C64 Ultimate in original C64 mode (PAL). VICE is only for testing. Nothing may depend on Ultimate-only features.
- Multicolor bitmap 160×200, standard C64 font, English only, no audio for now.
- Joystick cursor (port 1 or 2) like Maniac Mansion. No verbs: click an object, or click an inventory item, then the object you walked to.
- Not a 1:1 port. Simplify when needed. **Walking behind objects (occlusion) matters a lot.**

## Repos

- This repo: `/Users/rene/Develop/CosmoBlue-C64`, public, github.com/Krumelur/CosmoBlue-C64.
- `godot/` is a one-time copy of the original Godot project (CosmoBlue-Godot-OSS at `efd00b9`, see `godot/SOURCE.md`). It is the source of the C64 version from now on: the build renders the rooms from it, and C64 simplifications (walls, object positions, walk area) are made directly in its scenes. The original repo `../CosmoBlue-Godot-OSS` is never changed and not needed by the build; it is only a reference.

## Commands

| | |
|---|---|
| `make setup` | Python venv with Pillow |
| `make` | Build the EasyFlash cartridge `build/cosmoblue.crt` |
| `make game` | Start the cartridge in VICE (joystick: host pad on port 1, cursor keys + space on port 2) |
| `make gametest` | Automated story playthrough in VICE (`tools/story_test.py`), screenshots in `build/st_NN_tag.png`. Run after every change and look at the screenshots. |
| `make deploy` | Send the cartridge to René's C64 Ultimate over the network (`tools/c64u.sh crt`, REST `runners:run_crt`, IP in `.c64u`). No password needed. |

Tools: cc65 (ca65/ld65), VICE 3.9 at `/Applications/vice-arm64-gtk3-3.9`, Godot at `/Applications/Godot.app`.

**VICE: always pass `-config vicerc` (the repo's file). Never touch `~/.config/vice/vicerc`.**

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
- `scripts/home.py`: game logic of the living room and kitchen, written in the Python DSL from `tools/cbscript.py`.
- `tools/build_game.py`: renders the rooms with Godot (`tools/capture_room.gd`), converts them to multicolor (`tools/mcstyle.py`), and writes `build/gen/game_data.s` (rooms, objects, masks, walk grids, patches, scripts, texts, icons). Renders are cached in `build/gen/<Room>/s<shift>/`; delete that folder to re-render.
- `tools/playerspr.py`: player sprites from the original sprite sheet.
- `tools/vicetest.py`: drives VICE over its remote monitor (cursor, fire, click, peek, screenshot). Used by `story_test.py`.
- `docs/ENGINE.md`: how the engine works, for readers (diagram, DSL example, own rooms, path finding); update it when the engine changes. `docs/SCUMM_NOTES.md`: what we learned from SCUMM. The README only links to them.
- `art/objects/{auto,fixed}`, `art/icons/{auto,fixed,src}`: C64 versions of the graphics. `fixed/` (hand-made) wins over `auto/`. Hand-drawn icons live as ASCII in `art/icons/src/*.txt` and are built with `tools/asciiart.py build <txt> <png>`.

## How the engine works (short)

- **Cartridge:** the game is a 1 MB EasyFlash `.crt` (no PRG/D64 any more; a disk version is milestone 8). Bank 0 ROMH holds the boot code (`src/engine/boot.s`, at $E000 in Ultimax mode after reset). From bank 1 on: the engine image (copied to $0800 at boot), then one block per room, each starting on a page and allowed to run into the next bank. `tools/make_crt.py` packs it and patches the engine's `room_dir` (bank, page, pages per room). The cartridge is off while the game runs; `copy_room` switches it on (16K mode, $01=$37, interrupts off, screen already blanked) only to copy a room block to `ROOMBUF`.
- **Room blocks:** `build_game.py` puts each room into its own ld65 segment (`ROOM_<name>`), all linked to run at `ROOMBUF` ($4000, max. up to $8EFF; constants at the top of `build_game.py`, linker template `src/engine/game.cfg` → `build/gen/game.cfg`). The descriptor comes first in the block. Texts the engine itself uses (messages, default phrases, item names) are global; all other texts are copied into every room block that uses them.
- **Memory:** VIC bank 3. Bitmap colour screen at $C000, text screen $C400, charset copy $C800, sprites $CC00, bitmap $E000. ROMs off ($01=$35). Engine code + global data from $0800, then the global game state (segment `BSS`: flags, object states; not in the image, cleared at start), all below $4000; current room block $4000–$8EFF. Buffers from $8F00 up to $BFFF: mask rows $8F00, walk map $9000 (2 KB), BFS queue $9800 (512 bytes), **free $9A00–$B5FF (7 KB)**, colour buffer $B600, text buffer $BA00, object table of the current room $BC00, icon colours $BF00, inventory $BF80. See the constants at the top of `main.s`.
- **Screen:** the room and the inventory bar (rows 22–24) are a multicolor bitmap. A raster IRQ at line 251 sets the sprites and, when there is text, switches the top rows to text mode (`topwin` = 0, 2 or 4 rows). A second IRQ switches back to bitmap mode below the window.
- **Room position:** rooms are drawn 24 px lower than in Godot (`room(..., shift=24)`) so the text window covers less. `build_game.py` shifts all coordinates from Godot by the same amount.
- **Sprites:** 0/1 cursor and its black outline. 2–5 the player: two hires sprites for the outline, two multicolor sprites for the body, double-buffered.
- **Occlusion:** every object has a mask. Objects whose sort-y is below the player's feet cut their mask out of the player sprites.
- **Walking:** 40×44 grid of 4×4 cells from the Godot navigation polygon, BFS from the target. One map, one byte per cell ($ff blocked, 0 free, 1–8 next step, 9 target), rows of 41 bytes; the BFS queue is a ring of 256 cells, and the build checks that every room fits (`bfs_queue_max`).
- **Game state is global (like SCUMM):** flags plus one state byte per global object ID (`OSTATE`): owner (in its room / player / gone) and an "inspected" bit. The build assigns the IDs and keeps them in `scripts/object_ids.txt` (commit it; IDs never change). GIVE/TAKE change the owner; an object that left its room is hidden. Conditions (IF, visibility, patches) are a 16-bit word: a flag number, or `$8000 | ID` for `taken(item)`.
- **Scripts:** a small byte-code VM (SAY, SET/CLR flag, IF condition, GOROOM, GIVE/TAKE item, DEFAULT, ACTIVE). Events: ENTER, ARRIVE, INSPECT, INTERACT, USE. Without a handler, the default behaviour of the original game applies (inspect message, random phrases, doors change rooms).
- **Visibility conditions** change parts of the room through cell patches (base and variant render), e.g. the mug disappears from the table once `taken(MUG)`.

## Changing a room for the C64 (conversion workflow)

The pipeline: scene in `godot/` → Godot renders it (`tools/capture_room.gd`) → `tools/mcstyle.py` converts the render to multicolor → `tools/build_game.py` (game) or `tools/convert_all.py` (review sheets).

- **Content changes go into the scene in `godot/`**, never into the pipeline: tiles (walls, floor), object positions, the walk area. The scene stays a normal Godot scene, so René can open `godot/` in the Godot editor and see or change the same thing.
- `tools/tscn.py` edits scenes from Python and only touches the changed lines: `tscn.py show <scene> [Layer]` prints a tile layer as a grid; in Python `Scene(path)` has `tiles/set_tiles`, `position/set_position/move` (in floor tiles), `cell_point` (map point to pixel) and `bake_nav(outline)`.
- **The walk area must fit the picture.** After moving objects or changing the floor, rebake it: `scene.bake_nav(outline)` (or `tscn.py bake <scene>` with the scene's own outline). It runs `tools/bake_nav.gd`, which does what the editor's "Bake NavigationPolygon" does: the outline minus the room objects' colliders. Check it with an overlay of the polygons on the C64 render (see `build/review/control_room_nav.png`).
- Markers (walk targets, `Marker…`) must stay inside the walk area.
- Colour-only options per room (flat or two-tone walls, no shading) are in `tools/room_style.py`.
- After a change: `tools/convert_all.py <room>` re-renders one room (`--force` ignores the render cache), look at `build/review/rooms/<room>/c64.png`; for rooms in the game also `make` and `make gametest`. Delete `build/gen/<Room>` to force a re-render in the game build.
- Record every change of a scene or asset in `godot/C64_CHANGES.md` (room, what, why), so it stays clear what differs from the original.

## Adding a room

1. Read the room's `.tscn` and `.gd` in `godot/`.
2. Add `room("Name", "res://...tscn")` and translate its logic into the DSL, as in `scripts/home.py`. Doors are objects named `DoorTo<Room>`, the target marker `MarkerDoorTo<Room>`.
3. Objects without a C64 graphic print "no C64 version for …" during the build. Convert them (`tools/objconv.py`) or draw them into `art/objects/fixed/`.
4. Build, play it in VICE, extend `story_test.py`, check the screenshots (occlusion, click areas, text).

**Limits:** the engine, its global data and the global state must stay below `ROOMBUF` ($4000), the biggest room block must fit into $4000–$8EFF (ld65 reports an overflow). At most 32 objects per room.

## Rules

- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (or the model you are). Commit and push only when René asks.
- Never use, repeat or store passwords René posts in chat.
- `.c64u`, `build/` and `.venv/` are git-ignored.
