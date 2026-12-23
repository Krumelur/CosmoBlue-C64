# How the Cosmo Blue 64 engine works

The engine knows nothing about Cosmo Blue. Everything that makes up the game is data: the rooms come from the Godot scenes, the logic from the scripts. The build turns both into one block per room on the cartridge.

```mermaid
flowchart LR
    subgraph build["Build (on the Mac or PC)"]
        scene["Godot scene<br/>godot/…/kitchen.tscn"] --> render["Godot renders the room<br/>capture_room.gd"]
        render --> mc["Multicolor picture<br/>mcstyle.py"]
        render --> data["Objects, masks, markers,<br/>walk grid<br/>build_game.py"]
        script["Room script<br/>scripts/home.py"] --> vm["Bytecode + texts<br/>cbscript.py"]
        mc --> block["Room block"]
        data --> block
        vm --> block
        block --> crt["cosmoblue.crt<br/>make_crt.py"]
    end
    subgraph c64["C64"]
        boot["Boot: engine and<br/>music to RAM; load screen,<br/>intro, main menu"] --> door["Door clicked:<br/>unpack the pictures,<br/>copy the resident part<br/>to RAM"]
        door --> unpack["Set up objects<br/>and walk grid"]
        unpack --> loop["Main loop:<br/>cursor, click, walk,<br/>scripts, text"]
        loop --> door
    end
    crt --> boot
```

Every frame, the main loop reads the joystick, moves the cursor and the player, and redraws the player sprites with the parts hidden by furniture cut out. A click on the floor starts a walk. As in Maniac Mansion, you first choose what to do in the bar at the bottom (nothing, the hand or an item), then click the object. The player walks there, and on arrival the engine runs the object's event: **inspect** with nothing chosen, **interact** with the hand (or after a double click), and the item is **used** with the object. The room's script decides what happens. Without a script the engine does what the original game does by default: it shows the object's inspect message from the Godot scene, says one of the standard phrases, or, for a door, changes the room.

### What comes from Godot, and what does not

Godot is only a tool of the build; the C64 never sees anything of it. From a scene, `capture_room.gd` takes:

| From the scene | Used for |
|---|---|
| Rendered room, without and with each object | Background bitmap, patches for objects that appear and disappear |
| Objects: position, sort-y, own image | Occlusion masks, click areas |
| Navigation polygon | Walk grid (40×44 cells) |
| Markers | Walk targets, where the player appears after a door |
| `display_name`, `inspect_message` | Object names and inspect texts |

The room's GDScript (`.gd`) is **not** converted automatically: GDScript can do anything, our script language only a few things. Its logic is translated by hand into the Python DSL (see the next section). What the DSL cannot express, such as animations, timers, dialog trees or mini-games, needs a new script command or engine feature, or is simplified.

So the engine does not need Godot, only the build does. A room drawn by hand would work the same way if the build had a second input that delivers the same data from plain files: a 160×176 multicolor picture, one image per object with position and sort-y, a black-and-white walk mask instead of the polygon, and markers and texts in the DSL. That input does not exist yet; today every room needs a scene.

## A room in a few lines

A room is a Godot scene plus a few lines of Python. This is a shortened version of the kitchen from [scripts/home.py](../scripts/home.py):

```python
from state import HAS_COMPLETED_TUTORIAL     # global flags and variables: scripts/state.py

KITCHEN = room("Kitchen", "res://scenes/rooms/HomeOnPlanetEarth/kitchen/kitchen.tscn")
MUG = item("CoffeeMug", "icon_coffee_mug", KITCHEN)

# Two versions of the table: the build renders both and stores the difference.
KITCHEN.visible("KitchenTableWithCoffeeMug", unless=taken(MUG))
KITCHEN.visible("KitchenTable", when=taken(MUG))

@KITCHEN.on_interact("Fridge")
def _(s):
    with s.if_not(HAS_COMPLETED_TUTORIAL):
        s.say("The door opens...", "And the sandwich...", "...IS MISSING!")
        s.set(HAS_COMPLETED_TUTORIAL)
        s.end()
    s.say("The sandwich is not there - I have to get my stuff and be on my way to the station ASAP.")

@KITCHEN.on_interact("KitchenTableWithCoffeeMug")
def _(s):
    s.say("Yes, that coffee is still important.")
    s.pickup("CoffeeMug")          # into the inventory, the mug disappears from the table

@KITCHEN.on_use("CoffeeMug", "KitchenTable")
def _(s):
    s.say("That was the plan. Sit here, have a coffee and a Cosmo-Blue sandwich.")
```

Object names, positions, inspect messages and walk targets are not in the script: they come from the scene. A door is an object named `DoorTo<Room>`, and the player appears at the marker `MarkerDoorTo<Room>` in the next room. The script language has `say`, `set`/`clr` for flags, `let`/`inc`/`dec` for variables, `if_`/`if_not` for a condition (a flag, `taken(item)`, `has(item)`, a comparison like `A38_STATUS == "CREATED"`, combined with `~`, `all_`, `any_`), `give`/`take`/`pickup` for items (`put_back` lets one lie in its room again), `intro` for a text on the first visit, `goroom`, `minigame` and `die` (see below), `active` and `default` (do what the engine would do without a script). [tools/cbscript.py](../tools/cbscript.py) compiles it to bytecode for a small interpreter in the engine.

### Game state

All game state is global, as in SCUMM; nothing is stored per room. It is one block of 1 KB at $6E00: the **flags** (one byte each, 0 or 1), the **variables** (one byte each, for states with several values and for counters) and one **state byte per object**. Flags and variables of the whole game are declared once, with names, in [scripts/state.py](../scripts/state.py); every room script imports them from there, so the logic of one room can test what another room did. What the original game remembers (its global memory, its per-room memory, the objects it shows or hides) and how each part maps to these three is in [GAME_STATE.md](GAME_STATE.md), together with what a chapter code has to carry.

Every object of the game has a global ID, which the build assigns once and keeps in [scripts/object_ids.txt](../scripts/object_ids.txt) (new objects are appended, IDs never change). The state byte holds the object's **owner**: in its room, the player, or gone. Picking something up only changes the owner: the object disappears from its room, `taken(item)` becomes true, and `has(item)` while the player holds it. A second bit (`ST_INSPECTED`) is reserved for "inspected once"; the engine does not use it any more, because a single click inspects every time (see below). With about 480 objects in the whole game this is 480 bytes, and the whole state about 600 of the 1024 bytes.

## A new room, or a different game

So yes: with your own Godot scenes and scripts you can build a new room, or a different game, without touching the engine:

1. Make the room as a Godot scene: tile maps for floor and walls, one node per object, a navigation polygon for the walk area, markers for the doors.
2. Add `room("Name", "res://…tscn")` to a script and write its events, as above.
3. Objects need a C64 version of their graphics in [art/objects](../art/objects). The build reports the missing ones.
4. `make game` builds the cartridge and starts it in VICE.

The engine has limits, though. A room has at most 32 objects; the part of its block that stays in RAM (objects, masks, walk grid, scripts) must fit into 6 KB, its packed pictures into 8.5 KB. The room picture is 160×176 multicolor pixels. The script language only has the commands above. Mini-games are separate programs (see below).

Two things help while a room is not finished, or has more in its scene than fits: `ROOM.shown("X")` and `ROOM.hidden("X")` override the scene's `is_in_scene` without a condition, and `ROOM.decoration("X", ...)` keeps an object in the picture only (it cannot be clicked, hides nothing and does not count among the 32 objects). Identical masks in a room are stored once. The floors of the station are [scripts/station1.py](../scripts/station1.py), [station2.py](../scripts/station2.py) and [station3.py](../scripts/station3.py); places where logic is still missing are marked `# LOGIC:` there.

## What stays on the cartridge

RAM is scarce, flash is not: the cartridge has 1 MB and reads as fast as RAM. So a room block is in three parts. The **resident part** (objects, masks, walk grid, markers, patches, events, scripts) is copied to RAM when you enter the room; in the prototype that is 2.4 KB for the living room. The **packed pictures** are copied to a scratch buffer only while the room is being set up and unpacked from there. The **texts** stay on the cartridge: when the player says something or you point at an object, the engine copies just that text to a small buffer. A room in RAM shrank from 8 KB to 2.4 KB this way, and together with the smaller walk buffers 20 KB of RAM are free for the rest of the game.

The engine and its global data have to end below `$4000`; the build prints how many bytes are left there. To keep that space for code, the player's sprite frames (5 KB, 20 frames of 256 bytes) are their own block on the cartridge and live at `$8000`–`$93FF` ([#7](https://github.com/Krumelur/CosmoBlue-C64/issues/7)). A mini-game may use that RAM, so the engine marks the frames as gone when it starts one, and the next room change copies them again (about 0.3 s).

There is a second set of the same 20 frames on the cartridge, the player with the tin foil hat of the VR deck (`hat()` in [tools/playerspr.py](../tools/playerspr.py)). A script only sets or clears the flag `PLAYER_WEARS_TIN_FOIL_HAT` (`PLAYER2_FLAG` in the build); `player_look` in `main.s` then copies the other set to `$8000` and changes the two sprite colours that differ. This takes a moment, about as long as for a room change, so it is for a change of clothes, not for an animation.

| Address | What |
|---|---|
| `$0800`–`$3FFF` | engine code and global data (tables); about 6 KB free |
| `$4000`–`$57FF` | resident part of the current room |
| `$5800`–`$61FF` | walk map and search queue (`$4000`–`$61FF`: packed pictures during a room change) |
| `$6200`–`$6DFF` | record of the room's character, object table, inventory, text and colour buffers |
| `$6E00`–`$71FF` | game state |
| `$7200`–`$79FF` | music service |
| `$7A00`–`$7FFF` | sound effects: player, and from `$7C80` the buffer for the effects in use |
| `$8000`–`$93FF` | player sprite frames |
| `$9400`–`$96FF` | mask rows of player and character, tables for the occlusion |
| `$9700`–`$9FFF` | engine code that only the main loop calls (`HICODE`), about 440 bytes free |
| `$A000`–`$BBFF` | sprite frames of the room's character: 28 frames of 256 bytes |
| `$BC00`–`$BFFF` | the game state on entering the room, for "Retry" after a death |
| `$C000`–`$FFFF` | screens, charset, sprites, bitmap |

RAM from `$8000` to `$BFFF` is hidden while the cartridge is on. Only the main loop may use it: the main loop also calls `flash_read`, so the two never overlap, but an interrupt can come at any time.

A room with a moving character fills the area at `$9400` with that character's data, see [Moving characters](#moving-characters). The part of the engine that only the main loop needs for drawing (occlusion, movement of the character) lives there too, as its own block on the cartridge (`$9700`, segment `HICODE`); it is copied together with the player's sprite frames and lost with them when a mini-game starts.

The left-facing frames are exact mirror images of the right-facing ones, shifted by 4 pixels. Mirroring them while drawing ([#82](https://github.com/Krumelur/CosmoBlue-C64/issues/82)) would save another 1.25 KB, but at `$8000`, at the price of tables and time per drawn frame. It is not done as long as there is room.

**The global store** is one more block, for data that belongs to no room and is needed only now and then: the tiles of the bar, the names and descriptions of the items, the standard phrases, the engine's messages, and the pictures of the cursor, the bar's frame and the "please be patient" label (segment `GLOBAL`, about 5 KB). It is linked at `$C000`, where no room block can be. That is how `flash_read` tells the two apart: an address below is in the current room's block, one from `$C000` up in the global store. A text or tile is copied to a small buffer when it is shown, exactly like a room text. This freed 4 KB below `$4000`.

One routine, `flash_read`, switches the cartridge on and off. While it is on, the KERNAL ROM is visible, so the raster interrupt goes through the KERNAL's IRQ entry to the engine's handler; interrupts stay on and the text window does not flicker.

## The text window

The room is a multicolor bitmap, but text is drawn in the C64's text mode with the standard font, so it reads well and costs almost nothing. When there is text, the top rows of the screen are in text mode and the rest is the bitmap.

The window has at most two rows of 40 characters, like the one-line window of Maniac Mansion (#76). The line that says what a click would do ("Look at fridge", "Use badge with card reader") takes one row, or two when it has more than 40 characters (see below); a message takes two. A longer message is broken at word boundaries into pages of two lines, and the next page comes when you click. A script waits until the last page is gone, so a sequence of messages in a script shows them one after the other. In the original game, 793 of the 1146 English texts fit on one page, 277 need two, 54 three and 20 four; only the death text of the VR deck (5 pages) and the scrolling credits text (7 pages) are longer.

**Long action lines** ([#95](https://github.com/Krumelur/CosmoBlue-C64/issues/95)): an item and an object with long names do not fit into one row, for example "Use empty Zero-Gummies bag with absolutely fatal laser barrier" (62 characters). `stat_show` breaks such a line at the last space that fits and centres both rows. The room moves out of the way of the second row only while it is needed. For that `set_topwin` waits for the interrupt at line 251, which has just read the old height of the window, and changes colours and text below the picture; the new height and the new text then come with the same frame. Checked frame by frame in VICE: a change shows the old line, then the new one, and nothing in between. The build tests every line that can occur (each object with each item) against the two rows and writes those over 40 characters to `build/gen/action_lines.txt`, the longest first.

Every room is centred vertically between the two text rows and the bar. The build does that on its own: it renders the room once, measures its height and computes the shift (`room(..., shift="auto")` in the script, the default). The living room moves down 16 pixels, the kitchen 7. The space between window and bar is 160 lines (lines 16 to 175), so a taller room loses the same number of lines at the top and at the bottom: the top lines are hidden only while a text is shown, the bottom lines lie behind the bar. The build prints both numbers for each room. For a single room the position can be set by hand with `shift=N` (in pixels).

A text has at most 383 characters, or 255 when a name is put into it (`{item}`, `{obj}`), because the name needs a part of the buffer; the build checks it.

Two raster interrupts do the split (a room with a moving character has two more, see [Moving characters](#moving-characters)). The first one, at line 251 below the picture, positions the sprites and, if a window is open, switches to text mode for the next frame. The second one switches back to the bitmap at the end of the window.

That second switch has to be exact. The first line below the window is a *badline*: the VIC chip reads the colours of the next character row and stops the processor from cycle 12 of that line on. Three registers have to change (`$D011` bitmap mode, `$D018` memory, `$D016` multicolor), and all three writes have to land in the short invisible stretch between the right edge of the last window line and cycle 12 of the badline. Too early, and the end of the last text line shows the bitmap; too late, and the processor is stopped until the right edge, so part of the first room line is drawn in the wrong mode. Before #83 the switch landed at a different place in every frame, and one line flickered.

Now the interrupt comes two lines early, waits for the last line of the window in a short polling loop (which sees the new line 0 to 6 cycles late), then waits a fixed 44 cycles and writes the three registers with values loaded beforehand. The first write lands at cycle 57 to 63 of the last window line, the last at cycle 2 to 8 of the badline. Measured in VICE, the switch stays clean from a first write at cycle 54 to a last write at cycle 11, so there are about three cycles to spare on either side. Sprite fetches at the end of a line only halt the processor in between: for the cursor sprites the writes still land in time. Only if the player's sprites reached up to the window edge could the last write come too late, and then only for that one line. The loop must not cross a memory page (a branch across a page takes one cycle more); the linker checks that.

## Clicks and the inventory bar

The controls follow Maniac Mansion ([#86](https://github.com/Krumelur/CosmoBlue-C64/issues/86)): first choose the hand or an item in the bar, then click the object. The original game did it the other way round (stand at an object, then pick an item), because it was made for touch screens; with a joystick cursor the Maniac Mansion order is clearer. There is one mode (`mode` in `main.s`: 0 look, 1 hand, 2 item), and the status line at the top shows it while you point at an object:

| Mode | Status line | Click on the object |
|---|---|---|
| Nothing chosen | "Look at fridge" | Walk there and **inspect** it, every time |
| Hand chosen | "Use fridge" | Walk there and **interact** with it |
| Item chosen | "Use towel with sink" | Walk there and **use** the item with it |

A double click on an object, with nothing chosen, is the shortcut for interact: the second click chooses the hand. The mode stays chosen while the player walks, and the status line shows the pending action ("Use phone") instead of the object under the cursor, so you can see what will happen; the mode decides the action on arrival. Then the mode is back to "nothing chosen". A click on a tile while walking changes the pending action; a click on another object makes it the target. The chosen tile has a light red frame (sprites 6 and 7) and the cursor is light red. To cancel:

| Click | Result |
|---|---|
| The chosen item again | Look at the item (its inspect message, as the original does for an item without an object, `room.gd:373`), nothing chosen |
| The hand again | Nothing chosen |
| Another tile | That tile is chosen. An item on another item never combines them: the original has no item combinations |
| The floor | Walk there, nothing chosen |
| Something else while walking | The new target replaces the old one, the old action is dropped |

While more pages follow, every click only turns the page, wherever it lands, so a long text (the answering machine) cannot be skipped by accident; a small triangle in the last column says that more follows. That includes the next message of the same script (`op_say` looks whether another SAY comes next). On the last page a click in the room only closes the text, so the player never walks off by it (into a water jet, for example); a click on a tile of the bar closes it and is carried out at once (`lastpg`, `click_pend` in `wait_fire`). A second click on the same object within the double-click window is always the double click, even while its look text is already shown: the text is dropped and the object is interacted with.

Room scripts did not change for this: the engine raises the same events as before (INSPECT, INTERACT, USE with item and object). The script command `active` still sets the object the player stands at, but clicks no longer use it.

The double click costs no waiting: the player starts walking on the first click. The click remembers the object and starts a window of 25 frames (half a second, `DBLCLICK` in `main.s`). A second click on the same object inside that window turns the pending inspect into interact. Only the arrival waits for the window: if the player already stands at the object, its inspect text comes after half a second. The same logic works for a joystick fire button now and for a mouse button later.

On arrival the engine runs the object's ARRIVE event. A room script can catch it (for example to stop the player during the tutorial); without one, or when the script calls `default`, a door changes the room and for everything else the engine runs the event the click asked for (`walk_ev`): inspect, interact or use (`walk_item` with the object). `act` runs that event for a door too: the commander's cabin is an object to look at and to use things on until its lock is open ([scripts/station2.py](../scripts/station2.py)).

The bar fills the bottom three character rows (rows 22–24) of the bitmap: **13 tiles of 3×3 characters** (24×24 pixels), the hand and 12 item slots, 39 of the 40 columns. Twelve is the most items a player can hold at once ([#9](https://github.com/Krumelur/CosmoBlue-C64/issues/9), [#35](https://github.com/Krumelur/CosmoBlue-C64/issues/35)), so everything fits on one screen without scrolling. If a script still gives a 13th item, the player says "My pockets are full." and the script ends, so the object stays where it was. `make fullinv` builds a test cartridge that starts with all 12 slots filled.

Icons are at most 10×20 multicolor pixels in a grey slot of 11×22. The build (`icon_tile()` in [tools/build_game.py](../tools/build_game.py)) stores each tile as 72 bitmap bytes, 9 screen bytes and 9 colour bytes in the global store. The engine fetches them one by one; all 13 take about 5 frames, so when an item comes or goes only the tiles that change are drawn.

## Mini-games

Five of the original's mini-games (the CRAPTCHA, the asteroid flight, the vacuum bot terminal, Space-Wrex and the teleporter calibration) need a screen and logic of their own, so they are not rooms: each is **its own program in its own block on the cartridge** ([#28](https://github.com/Krumelur/CosmoBlue-C64/issues/28)). The CRAPTCHA was the first, the asteroid flight the second, the vacuum bot terminal the third, Space-Wrex the fourth, the calibration the fifth; [src/minigames/craptcha.s](../src/minigames/craptcha.s) is the example to copy.

A room script starts one and names the marker where the player stands afterwards:

```python
CRAPTCHA = minigame("Craptcha", "craptcha.s", data="tools/craptcha_gfx.py")

@OFFICE.on_interact("Computer")
def _(s):
    with s.if_(CRAPTCHA_SOLVED):
        s.say("I have already signed in successfully but right now I don't know what to do.")
        s.end()
    s.say("Access to the computer is protected by a highly sophisticated algorithm...")
    s.minigame(CRAPTCHA, "MarkerComputer")
```

When the script has ended, the engine turns off its raster IRQ and the sprites, saves the zero page, copies the block's resident part from the cartridge to `$4000` (with only the music's IRQ on, see below) and calls it with `JSR $4002`, interrupts off. From then on the mini-game owns the machine: its own graphics mode, its own IRQ, its own loop. It writes its result into the global game state (the CRAPTCHA sets or clears `CRAPTCHA_SOLVED`) and returns with `RTS`. The engine puts the zero page, the VIC registers, the charset, the cursor sprites and its IRQ back, loads the room again with the player at the marker, and runs the room's ENTER event; the room script reads the result whenever it tests the flag.

| | |
|---|---|
| Source | `src/minigames/<name>.s`, one ca65 file, linked with [src/minigames/minigame.cfg](../src/minigames/minigame.cfg) |
| Block | first word: length of the resident part; code from `$4002`. The rest of the block (segment `CART`) stays on the cartridge and can be fetched with `MG_FLASH_READ` |
| RAM | `$4000`–`$6CFF` (resident part and its data) and `$7A00`–`$BFFF` (`$7200`–`$79FF` is the music service; `$7A00`–`$7FFF` holds the sound effects, so only a mini-game without `MG_SFX` may use it; the player's frames at `$8000` are loaded again afterwards); zero page `$E0`–`$FF` is used by no helper, the rest is restored afterwards |
| Screen | VIC bank 3 as it likes; screens `$C000`/`$C400`, charset `$C800`, cursor sprites in slots 48 and 57 |
| Game state | `build/gen/state.inc`: `FLAG_<NAME>` and `VAR_<NAME>` from [scripts/state.py](../scripts/state.py) |
| Build | `build.sh` assembles every mini-game the scripts declare; an optional Python script (`data=`) writes `build/gen/<name>.inc` first, e.g. graphics from the original's images. `make_crt.py` puts the blocks after the rooms |
| Linker | `src/minigames/minigame.cfg` (segment `CART`: data that stays on the cartridge, after the resident part), or `src/minigames/<name>.cfg` if there is one, like the intro's ([#20](https://github.com/Krumelur/CosmoBlue-C64/issues/20)) |

The engine offers a small **jump table** at a fixed address, so a mini-game needs nothing else from the engine ([src/minigames/mgapi.inc](../src/minigames/mgapi.inc) has the details). Using it is optional.

| Address | Routine | |
|---|---|---|
| `$0803` | `MG_READJOY` | joystick bits of both ports; C = 1 if fire was just pressed |
| `$0806` | `MG_CURSOR_ON` | show the engine's arrow cursor (sprites 0 and 1) |
| `$0809` | `MG_CURSOR` | move it by the joystick, with the engine's acceleration; position in screen pixels |
| `$080C` | `MG_WAITFRAME` | wait for the lower border, with or without an IRQ |
| `$080F` | `MG_PRINT` | copy a text (screen codes) to the screen |
| `$0812`–`$081B` | `MG_GETFLAG`, `MG_SETFLAG`, `MG_GETVAR`, `MG_SETVAR` | game state |
| `$081E` | `MG_FLASH_READ` | more data from the mini-game's own block |
| `$0821` | `MG_SFX` | start a sound effect; `MG_WAITFRAME` then plays it ([#71](https://github.com/Krumelur/CosmoBlue-C64/issues/71)). The build looks for `SFX_<NAME>` in the program's main source, and the engine loads exactly these effects before it starts the program, so name them there |

The CRAPTCHA draws the original's segment images, converted at build time by [tools/craptcha_gfx.py](../tools/craptcha_gfx.py), into a multicolor bitmap; every segment is a list of 8×8 cells with a mask, so toggling a segment redraws only its digit, and the same masks tell which segment the cursor is on. The title and the messages are text rows above and below the digits; the mini-game's own raster IRQ switches between text and bitmap in empty rows, where a switch is invisible. The hot water in the crew bathroom (#47) is not a mini-game of this kind; it stays part of its room.

A mini-game always belongs to a room, whose ENTER event runs afterwards. If that event goes straight on to something else (a death dialog, another mini-game, another room), the room is never shown: `load_room` runs ENTER while the screen is still dark (`room_dark`), and the first text, or the end of the event, switches the picture on (`show_room`). `s.halt(...)` in ENTER before any text shows its line and the bar on black.

### The asteroid flight

[src/minigames/spaceflight.s](../src/minigames/spaceflight.s) ([#30](https://github.com/Krumelur/CosmoBlue-C64/issues/30)) is chapter 2: the shuttle on the space highway, steered directly with the joystick, between 61 asteroids. The garage starts it; it sets `FLIGHT_STATUS` to `DEAD` or `ARRIVED`, and the garage's ENTER event shows the death dialog or, after the page with the code of chapter 3, goes on to the hangar ([scripts/station1.py](../scripts/station1.py)). Retry sets `FLIGHT_STATUS` to `START`, which starts the flight again; `SEEN_SpaceFlight` makes it begin right before the first asteroid on the road.

**Tuning:** `pace` makes the whole flight faster (1.25 now; not the shuttle). Speeds, limits, hits, safe time and the table of all asteroids are in [src/minigames/spaceflight.tune](../src/minigames/spaceflight.tune), with a comment on every line. [tools/spaceflight_gfx.py](../tools/spaceflight_gfx.py) reads it, converts the original's pictures, and plays the flight on paper: the build prints whether there is a way through without a hit, and warns when asteroids would flicker because too many are at the same height.

- **Road and stars** are characters on a text screen that never scrolls. The road repeats every 44 lines, so its edge and its three dashed lines are 4 × 11 characters whose pictures are rewritten when the road has moved a pixel. Each of the 12 stars is one character that moves from cell to cell.
- **Texts** are in a window over the top two rows, as in the rooms: a second screen at `$C000` with blank sprite pointers, so asteroids pass behind it. A page with the triangle waits for fire: the introduction (the asteroids start after its last page, unlike in the original) and the arrival. The texts on the way have no triangle and go on after 4 seconds. The IRQ switches `$D018` to the road's screen at the end of row 1.
- **Sprites:** the shuttle takes two hires sprites on top of each other (red; cyan that turns light red in the middle), and the second one is used again below it for the exhaust. The other six show the asteroids: one multicolor sprite for a small or medium one, 2 × 2 for a big one, at most 14 in the table as it is. The main loop sorts them by height and writes a list of events (raster line, sprite, position, picture); the raster IRQ works through it. A hardware sprite gets its next asteroid only when all 21 lines of the old picture are over. There are two lists, so the IRQ never reads a half-written one.
- **Hits** use the original's shapes (circles, and a capsule for the shuttle) minus 2 pixels: for every kind and every line of distance a table says how near is a hit. Each asteroid hits only once, as in the original, and nothing can hit for a second after a hit, while the shuttle blinks (the original has no such pause).
- **Time:** the longest frame of a whole flight takes 234 of 312 raster lines, IRQs included, measured in VICE by the program itself (`-D FLIGHT_DEBUG`). `make flighttest` repeats that: it flies the whole route by itself along the way the build has found.

### Space-Wrex

[src/minigames/spacewrex.s](../src/minigames/spacewrex.s) ([#44](https://github.com/Krumelur/CosmoBlue-C64/issues/44)) is the lunar lander on the arcade machine of the recreation room. Up or fire is the main engine, left and right steer; down or RUN/STOP stops the game and offers Retry and Quit, and up goes back to the flight. 8,000 points win the medal: the program sets `WON_NASA_MEDAL`, and the room's ENTER event hands it out. With a full bar it comes on a later visit. The hiscore is kept in two variables until the game is switched off.

**Tuning:** forces, fuel and points are in [src/minigames/spacewrex.tune](../src/minigames/spacewrex.tune), in pixels per second. The values are the original's. [tools/spacewrex_gfx.py](../tools/spacewrex_gfx.py) flies the landing on paper, in the same whole-number arithmetic as the program, for each of the 64 possible start pushes; the build stops if the medal cannot be won from one of them, and prints the points of a perfect and of an easy-going landing. Built with `-D WREX_DEBUG`, the program flies the way the build has found for the strongest push; it landed with exactly the computed points.

- **Picture:** a hires bitmap from the original's images, the values left and right of it, the message in the bottom three rows. In a cell of the tower only black and the colour of the ground are used, because a cell has two colours.
- **Sprites** are hires, one per colour, on top of each other: three for the catch-arm with its blinking lights, three for the rocket, one for the flame. The arm is in front of the rocket.
- **No interrupt:** the loop waits for the lower border, writes the sprites and the values that changed, then reads the joystick and moves the rocket, 50 times a second. The work of the longest frame seen in VICE was over after about 72 of 312 raster lines.

### The teleporter calibration

[src/minigames/calibration.s](../src/minigames/calibration.s) ([#56](https://github.com/Krumelur/CosmoBlue-C64/issues/56), [#103](https://github.com/Krumelur/CosmoBlue-C64/issues/103)) is started at the console of the teleporter room. The joystick pushes a sluggish crosshair that also gets a random push now and then; while its centre is on the Moon, the target lock rises, otherwise it falls. 100 % within 30 seconds sets `SPACE_STATION_TELEPORTER_STATUS` to `SUCCESS`, running out of time to `FAILED`. As in the original there is no "Retry": fire leads back to the room, and the console starts the next attempt. RUN/STOP leaves early and changes nothing (its name stands below the Quit button); fire does nothing meanwhile.

**Tuning:** [src/minigames/calibration.tune](../src/minigames/calibration.tune), with the original's values. [tools/calibration_gfx.py](../tools/calibration_gfx.py) plays each of the 64 possible starts on paper in the program's own whole-number arithmetic; the build stops if a good pilot loses one, and prints how an easy-going pilot and one who does not touch the stick do. Built with `-D CALIB_DEBUG`, the program plays start 0 with the joystick moves the build has found; it won after exactly the computed 251 frames.

- **Picture:** a hires bitmap: star field, values, control knob, Quit button. The Moon wobbles in the bitmap, in whole pixels: there are 36 pictures of 6 x 6 cells. They and the nine pictures of the knob (13 KB) are copied to `$8000` at the start.
- **Sprites:** the crosshair is all eight, four in a row, stretched, for each line.
- **No interrupt:** as in Space-Wrex. The Moon and the knob are never drawn in the same frame, so everything is ready before the beam gets there. The work of the longest of 120 frames seen in VICE was over about 141 of 312 raster lines after line 250.

## The terminal of the cleaning bot

[src/minigames/botterminal.s](../src/minigames/botterminal.s) ([#39](https://github.com/Krumelur/CosmoBlue-C64/issues/39)) is the terminal in the control room, in the colours of the C64's own start screen. The letters stand as on the original's screen, in three rows of a keyboard with ESC and ENTER; the cursor picks them, and the C64's keyboard works too (RETURN = ENTER, RUN/STOP or the left arrow = ESC). As in the original a letter cannot be deleted, and a ninth one only gets a hint. ENTER sets `VACUUMBOT_CODE_STATUS` to `CODE_CORRECT` or `CODE_INCORRECT`, ESC leaves it alone; the ENTER event of the control room does the rest ([scripts/station1.py](../scripts/station1.py)). The keyboard scan, [src/minigames/kbd.inc](../src/minigames/kbd.inc), is shared with the input screen of the chapter codes.

## Dialogs: death and quit

One program in the mini-game frame, [src/minigames/dialog.s](../src/minigames/dialog.s), asks every full-screen question: a title, a message and two answers, which the player chooses with the cursor. It is used for a death ([#11](https://github.com/Krumelur/CosmoBlue-C64/issues/11)) and for RUN/STOP ([#87](https://github.com/Krumelur/CosmoBlue-C64/issues/87)), but knows nothing about either. The engine (`dialog` in `main.s`) copies the text to `DLG_TEXT` (`$6680`), runs the program and gets the number of the answer back in A. The text is one string with four fields; `dialog_text()` in [tools/cbscript.py](../tools/cbscript.py) builds it and stops the build if it does not fit (message: 14 lines of 36 characters, all together 512 bytes). The longest death text of the original, the one of the VR deck, takes 11 lines.

**Death.** A script calls `die` with the original's title and message; what the original says before that is a normal `say`:

```python
s.say("Why are my hands itching and what are these red dots?")
s.die("Oh, oh...you are dead.", "Your last thought as a nasty rash ... Retry or give up?")
```

`die` ends the script. The engine lets a sound effect finish, then shows the dialog with "Retry" and "Give up".

- **Retry** does what the original does. `go_to_room()` there saves the game whenever the player enters a room, and Retry loads that save (`ingame_main.gd`, `load_savegame()`). Here `load_room` copies the game state, the inventory, the room and the marker to `$BC00` (`state_save`) before the ENTER event, and Retry copies them back and enters the room again. So everything done since entering the room is undone (an item taken there lies in its place again), everything done before is kept, the player stands at the marker he came in at, and ENTER runs again.
- The VR deck is an exception in the original: Retry goes to another room and keeps the state (`ChompChampVR.gd`). That is `s.die(title, message, retry=("Room", "Marker"))`.
- **Give up** goes to the main menu.

A mini-game cannot call `die` itself: it returns with a flag or variable, and the room script (e.g. its ENTER event) calls `die`. Entering the room after a mini-game saves the state again.

**RUN/STOP** asks "Quit to main menu?". The key only counts in the main loop, when nothing else is going on: it is ignored while a script runs or a text is shown, during a room change, in a mini-game, the menu and the dialog itself. At "End of this version" (`s.halt`) it works too; No leads back into the room. A key pressed at such a moment is used up; it does not open the question later. While the player walks it works; the walk and its action are dropped.

- **No** loads the room again from the current state with the marker number `KEEP_POS`: the player keeps his position and direction, ENTER does not run, the state saved for Retry stays as it was. The hand or item chosen in the bar is no longer chosen.
- **Yes** (and Give up) goes to `to_menu`, which runs the engine's start code again, only without load screen and intro and with the music started. So a new game always begins with a cleared state, in the dev build with the tutorial passed.

## Chapter codes

[src/minigames/chaptercode.s](../src/minigames/chaptercode.s) ([#10](https://github.com/Krumelur/CosmoBlue-C64/issues/10)) is one more program in the mini-game frame, in the look of the dialog (both draw with [src/minigames/bmtext.inc](../src/minigames/bmtext.inc)). It has two screens; the variable `SAVE_POINT` decides which. Format, save points and the script commands: [GAME_STATE.md](GAME_STATE.md#chapter-codes-10).

- **The page** with the code, started by `s.chapter_code(...)` between two chapters. It stays until fire is pressed; fire counts only after 1.5 seconds, so a quick click on the last text does not skip it. Between the garage and the flight, the garage sets `FLIGHT_STATUS` to `START`, the page follows, the garage is entered again without being shown, and its ENTER event starts the flight. After the flight the garage shows the page of chapter 3 in the same way and then goes to the hangar.
- **The input screen** behind "Enter Code". All digits and letters are buttons for the cursor, 1–9, 0 and A–Z in the usual order, although codes use only 23 of them (none that look alike); a code with another character is simply not valid. The keyboard works as well (the program scans it itself; DEL deletes, RUN/STOP or the left arrow key goes back). The eighth character checks the code. Joystick and keyboard share their lines, so no key is read while a joystick is moved. The menu's music plays on through `MUS_IRQ_ON`.

For a right code the program copies the clean state to `SNAP` (`$BC00`), applies the save point there and returns 1. The engine loads that state with `load_snap`, the routine behind "Retry". The real state is not touched before, so "Start New Game" stays clean after a wrong code, and after "Give up" `start` clears everything as always.

## Start flow and music

The frame of the game is made of programs of the same kind, declared in [scripts/intro.py](../scripts/intro.py) and [scripts/frame.py](../scripts/frame.py). At boot the engine runs them in the order of the original, then loads the first room:

```mermaid
flowchart LR
    load["Load screen<br/>(cold start)"] --> intro["Intro<br/>music starts"]
    intro --> menu["Main menu<br/>music plays on"]
    menu -- "About" --> menu
    menu -- "Enter Code" --> code["Input screen"]
    code -- "Back" --> menu
    code -- "right code" --> point["Game: save point"]
    menu -- "Start New Game" --> game["Game: bedroom<br/>music stops"]
    game -- "RUN/STOP: Yes,<br/>death: Give up" --> menu
```

- **Load screen and intro** ([#20](https://github.com/Krumelur/CosmoBlue-C64/issues/20), [src/minigames/intro.s](../src/minigames/intro.s), `MG_INTRO`): one program. It first shows the original's fake C64 load screen (`godot/scenes/LoadScreen/`: its header, `LOAD "COSMO BLUE",8,1` typed, searching, loading, `RUN`), then the intro: the title picture over a star field, the shuttle, the scroll text in its own font and the raster bar ([tools/intro_gfx.py](../tools/intro_gfx.py)). Fire skips each of them, as in the original; the intro ends by itself after 118 s.
- **Back to the menu from a script:** `s.main_menu()` hides the player, lets the running sound effect end and goes to the main menu. The ending uses it after the coffee.
- **Main menu** ([#17](https://github.com/Krumelur/CosmoBlue-C64/issues/17), [src/minigames/menu.s](../src/minigames/menu.s), `MG_MENU`): the original menu, rendered by Godot without buttons and texts ([tools/capture_menu.gd](../tools/capture_menu.gd), converted by [tools/menu_gfx.py](../tools/menu_gfx.py)): a hires bitmap with the buttons and the stars, the C64 font drawn into it at any x position, the moon as 12 multicolor sprites that a raster IRQ moves from band to band (sprites 2-4 and 5-7 take turns), the shuttle as 3 hires sprites and below it the intro's animated exhaust (sprite 5, once the moon is drawn). The bitmap, its colours and the About pages stay on the cartridge until they are shown. "About" pages through the original's text. "Enter Code" and "Start New Game" return to the engine with different results: it starts the [input screen](#chapter-codes), or stops the music and starts the game in the bedroom.

**Music** ([#72](https://github.com/Krumelur/CosmoBlue-C64/issues/72), [src/music/](../src/music/)) is one shared service, not part of any program: the player, the tune and four entry points, linked to run at `$7200` ([src/music/service.s](../src/music/service.s), [src/music/music.cfg](../src/music/music.cfg)). The boot code copies it there from the cartridge together with the engine. `$7200`–`$79FF` is overwritten by no room and no mini-game, and it lies below `$8000`, so the player also runs while `flash_read` has the cartridge in.

| Address | Routine | |
|---|---|---|
| `$7200` | `MUS_TICK` | once per frame from whatever raster IRQ is active: plays a frame if the music is on. Keeps all registers and the player's zero page (`$FB`/`$FC`) |
| `$7203` | `MUS_IRQ_ON` | the music's own raster IRQ (line 251, through `$FFFE` and `($0314)`), for the time a program has no IRQ of its own |
| `$7206` | `MUS_START` | start the tune from the beginning |
| `$7209` | `MUS_STOP` | stop; the voices fade with their release |

So the music never depends on who owns the machine: the engine's IRQ calls `MUS_TICK` at line 251 (later for the moon DJ room), the intro and the menu call it from their own IRQs, and whenever a program switches screens or copies from the cartridge without its own IRQ (the engine while it copies the next program, the menu while it fetches its bitmap or an About page), `MUS_IRQ_ON` keeps it playing. The intro calls `MUS_START` when its picture appears, where the original starts `intro_timing.ogg`; the engine calls `MUS_STOP` when the menu returns. A script starts it again with `s.music()` (`OP_MUSIC`): the kitchen of the ending, where the original autoplays `intro_timing.ogg` once more. It goes on under footsteps and effects, and the main menu starts it from the beginning. The only gap is the moment the engine puts its own hardware set-up back after a program (charset copy with interrupts off, about one frame): one tick may come late there.

## Sound effects

[#71](https://github.com/Krumelur/CosmoBlue-C64/issues/71). The effects are written in a small text format ([src/sfx/effects.sfx](../src/sfx/effects.sfx), described in [src/sfx/README.md](../src/sfx/README.md)) and compiled by [tools/sfxc.py](../tools/sfxc.py) into byte code for a small player ([src/sfx/player.s](../src/sfx/player.s)). The player is its own block on the cartridge; the engine copies it to `$7A00` (right after the music service) at boot and after every mini-game, and its raster IRQ calls the player once per frame, next to `MUS_TICK`. It uses SID voice 3; while an effect plays, the music player leaves voice 3 alone (it goes on counting, so the voice comes back in time) and plays one effect at a time; a new effect cuts off the old one, except the footsteps, which only start when nothing else plays.

```python
@KITCHEN.on_interact("Fridge")
def _(s):
    s.sfx("OPEN")               # kitchen.gd:44 play_fx("Open")
    s.say("The door opens...")
```

The engine itself plays the door sound when a door changes the room by default, and a footstep once per walk cycle; `s.pickup(item)` plays the "take" sound. All other sounds are `s.sfx(...)` calls in the room scripts, where the original calls `play_fx()`.

**The effects themselves stay on the cartridge**, in a block of their own, so their number is not limited by RAM (the build allows 127). RAM holds a buffer of 896 bytes at `$7C80` for up to 8 effects. When one is started that is not in the buffer (`sfx_start` in `main.s`), the engine copies it from the cartridge first, which takes well under a frame for a normal effect, and it stays there for the next time. When the buffer or its 8 slots are full, it is emptied and starts again. The raster IRQ only reads the buffer, never the cartridge: `$8000`–`$BFFF` changes under it while `flash_read` runs. A mini-game cannot copy effects itself (the flight starts them from its IRQ), so the engine loads all effects of a mini-game before it starts; the build checks that they fit together.

## Walking behind furniture

Every frame the engine copies the player's four sprites (256 bytes) and cuts out what furniture in front of him hides. Building that mask from the object masks is the expensive part: up to about 15,000 cycles when a chair or table covers him, of the roughly 17,000 a frame leaves for the main loop. Before #75 the player moved one step per pass of the main loop, so when a pass took two frames he walked at half speed behind furniture.

Now walking, the cursor and the double-click timer advance once for every frame that has passed (`fctr`), up to four at a time; only the sprites are then redrawn less often, which is hard to see. The mask is kept until the player's pixel position or the visible objects change (it does not depend on the walking animation or on fractions of a pixel), and the copy and the mask are done in one pass with an inverted mask. Measured in VICE behind the living-room chairs: about 5,700 cycles for a frame that reuses the mask and 15,000 to 17,700 for one that rebuilds it, instead of 19,000 to 20,000 before; behind the couch 4,300 and 8,400 instead of 20,000 to 21,700.

The mask routine (`occlude_at`) has been rewritten for the moving characters since then: it masks the player or a character, works byte by byte with two tables for the double-wide pixels, and first throws out objects that are too far away. A whole pass of the main loop in the living room now ends after at most 279 of 312 raster lines.

## Moving characters

A room can have one character that moves on its own ([#13](https://github.com/Krumelur/CosmoBlue-C64/issues/13)). The first one is the cleaning bot of the waste processing. The script declares it:

```python
WASTE.character("Vacuumbot", "res://assets/vacuumbot/vacuumbot.png", (18, 27), [(1 + 19 * i, 1) for i in range(8)],
                ticks=6, own=2, shared=10, blink=10, unless=VACUUMBOT_DISABLED,
                mode=VACUUMBOT_MODE, goto="BotClosingInOnPlayerMarker")

@WASTE.on_touch
def _(s):
    s.die("Game Over: Dust to Dust.", "...")
```

The name is the node in the scene; it gives the start position. [tools/npcspr.py](../tools/npcspr.py) cuts the frames out of the original's sprite sheet and turns each into 256 bytes: a black outline and a multicolor body, at most 24 pixels wide and 22 to 41 high. They are part of the room block and go to `$A000`. Look at `build/gen/npc_<name>.png` for the result.

**Movement.** The variable given as `mode` says what the character does, and a script changes it like any other variable: 0 wander about, 1 go to the marker `goto` and wait there, 2 hunt the player. As soon as the player moves, 1 becomes 2. The engine sets it back to 0 when the player enters the room. Without `mode` the character stands still and only plays its animation. It walks from cell to cell on the player's grid. There is only one map of arrows, and it belongs to the player while he walks. So only the way to the marker uses a search of its own, while the player stands; a hunting character runs straight at him, slides along walls, and when it is stuck it follows the player's own arrows for some cells. When character and player touch, both stop, an open text is closed and `on_touch` runs.

**Sprites.** All eight hardware sprites are taken: two for the cursor, four for the player, two for the frame around the chosen bar tile. The character uses the last two a second and a third time: they show its upper half, on the line below it (`npc_seam`, an extra raster interrupt) its lower half, and at line 222, below everything that walks (`npc_bar`), they become the frame of the bar tile again. The interrupt at the seam changes the two sprite pointers on exactly that line; when the line would be a badline, the picture is stored one line higher in the sprites. Whoever stands further down is in front: the sprite numbers of player and character are exchanged (`npc_ord`).

The two shared sprite colours are the same for all multicolor sprites. With `shared=10` the second one is light red instead of orange in that room. The engine swaps the two bit pairs in the player's upper half, so that his hair stays orange; only his hands turn light red.

**Things in the way.** `ROOM.visible(obj, when=..., barrier=True)` says that an object also changes the walk area: the build bakes it for both cases, and the cells that differ are part of the patch. The disabled bot stands in the way like this. It works while the player is in the room, too. What lies behind such a barrier is named with `ROOM.behind(obj, ...)`, like the punch card shelf behind the laser beams: a click there does nothing until the barrier has gone. `SHOW_WALK=<Room> make` prints the walk grid of a room, with the cells a barrier opens.

**Time.** The main loop draws the player and the character in turns, one per pass, and the new sprite positions are never stored right before the interrupt at line 251, which must find all of them or none. Measured in VICE with `CA65FLAGS="-D FRAMETIME" ./build.sh` (the counters are at `$9F00`, see `frametime` in `main.s`), in raster lines of 312 per frame, music off: bot alone at most 199; bot and player walking 160 to 190, at most 271 in 1,278 passes. The only passes that miss a frame are the path searches after a click, as in every other room.

**Limits:** one character per room, 28 frames, feet not below cell row 42 (it has to end above line 222), no mirrored frames yet.

## Room code

A room can bring assembler code of its own, for something that only happens there. The two water jets of the crew bathroom ([#47](https://github.com/Krumelur/CosmoBlue-C64/issues/47)) work like this:

```python
BATHROOM_E17.code("waterjets.inc", data="tools/waterjets.py", hide=("WaterJet1", "WaterJet2"))
```

The source in [src/rooms/](../src/rooms/) is assembled into the resident part of the room's block, so it costs nothing below `$4000` and can use every engine label and the numbers of flags and variables (`FLAG_...`, `VAR_...`). It defines two routines, whose addresses stand behind the room's descriptor: `room_code_<room>_frame`, which the main loop calls once per screen frame, also while a text is shown, and `room_code_<room>_irq`, which the raster interrupt calls at line 251 after it has set the engine's sprites. `npc_on` is then `$80` instead of 1. The code owns sprites 6 and 7 above line 222; below it `npc_bar` makes them the frame of the bar tile, as with a character. It sets `npc_hit` to 1 to run `on_touch`. `hide` leaves nodes of the scene out of the picture. The block is loaded fresh on every room change, so its variables start with the values in the source. A room has either code or a character; it can have animated objects as well (below), the code then calls `ca_<room>::ca_frame` itself. The interrupt part must not use the zero page variables of the main loop and must read only one byte per moving thing (or values that belong together only as a whole).

**The water jets.** Each jet is one hires sprite on the original's path: two pixels right, one down, with the speeds 30 and 40, starting again after 130 pixels (every 97 and 73 frames). In the units of the engine both the jet and the player move on a grid where the path has slope 1, so `py - px` says which line of the path the player is on, and a small table has the range of distances that touch him. `tools/waterjets.py` computes it from the original's two collision capsules. `tools/waterjets.py --check` walks all ways in the room on the walk grid for every moment to start. From the door to a toilet, without stopping, about a third of all moments work, up to 0.8 s in a row; for one jet at a time it is more than half on the way in and at least a quarter on the way out, and there is a safe place to wait between the two.

**The steam of the Moon caves.** [moonsteam.inc](../src/rooms/moonsteam.inc) ([#61](https://github.com/Krumelur/CosmoBlue-C64/issues/61), [#62](https://github.com/Krumelur/CosmoBlue-C64/issues/62)) is the code of both secret caves. The steam over the crater is sprites 6 and 7 in white and black on the same place; the Lunolotl that floats is the same two sprites side by side. The fog that fills the caves after the infusion is the background colour and a grid of dots: every second line of the bitmap gets every second pixel cleared to the background, one character row per frame from the top. The dots stay in the bitmap, so later only one row every fourth frame is done again, for cells that a patch has painted clean, and none while the player walks. The player gets the same grid: `occlude_at` starts his mask with it instead of a full one while `bgcol` is not 0, so the holes belong to the figure and move with it. The floating Lunolotl has it in its pictures ([tools/mooncave.py](../tools/mooncave.py)). Cursor, bar, text and the steam over the crater stay clear.

**Background colour of a room.** Room code may set `bgcol` (`npc.inc`). The room's part of the screen then has this colour as `$d021`; the text window and the bar stay black, because `npc_bar`, after it has set the frame of the bar tile at line 222, waits for the end of line 225 and puts black back. Line 226 stays black: the next line is a badline, and with the frame's sprites on it a write in its border could come too late. Every room change and every mini-game sets it to 0. Room pictures use black as background, so the whole space around the room changes too.

Measured with `FRAMETIME` in VICE: party cave standing 0 of 304 passes late, walking 32 of 1,712; first secret cave with fog and steam 0 of 253 standing; second one with fog and the floating Lunolotl 0 of 253. Walking, without the path search after the click: 8 of 663 in the first cave with fog and also without it, 8 of 906 in the second.

## Shaking

`s.shake(frames)` in a script moves the picture of the room four pixels to and fro with the scroll register `$d016`, for the volume knob of the D.J. (`op_shake` in `main.s`). Sprites and the bar's colours stay where they are.

## Animated objects

`ROOM.animate(obj, ticks, when=... / unless=...)` shows the first two frames of an object's `AnimatedSprite2D` in turns, each for `ticks` screen frames, for example the secretary robot and the laser beams of the reception. With `when=` the object may also be one that is only there with that flag (`ROOM.visible`), as the running teleporter; the first picture is then the room with the flag set. The build renders the room once more with the second frame and keeps, for the 8 x 8 cells that differ, the difference of the two pictures (exclusive or). [src/rooms/cellanim.inc](../src/rooms/cellanim.inc) is room code (see above): it applies the difference to the screen, three cells per frame, which turns either picture into the other, so no pass of the main loop gets long. If only colours differ, it swaps just these. When the condition ends, either the first picture comes back, or, if the object goes away with the same condition, the object's patch repaints the cells and the animation writes nothing more. It costs no sprites. Measured in the reception (`FRAMETIME`): standing 0 of 261 passes late, walking 16 of 780 with the animation and 13 of 673 without; in the galley with its two animations standing 0 of 268, walking 10 of 756. A room has either animated objects or a moving character; animated objects and room code of its own go together (second secret cave).

In a room whose ENTER empties the bar for good, `ROOM.no_items()` tells the build not to check the action lines "Use <item> with <object>" (the kitchen of the ending has an object with a long name).

## Overlapping versions

`ROOM.visible` stores one patch per condition, rendered alone. When the patches of two conditions share cells, both together would show the wrong picture there. `ROOM.implies(cond, a, b)` names a condition that is always set together with the others: its patch is rendered with all of them, covers the shared cells and is applied last. In the crew bathroom the drain grate appears when both toilets work, and its patch cleans up the floor where the puddles met. A room can have several such lines; for a chain name all below it, as for the console of the security lock: `implies(B, A)` and `implies(C, A, B)`.

If the later object only lies on top of an earlier one that stays (the filled crater on the glowing one), `ROOM.covers(obj, below)` gives it the clicks of the lower one's outline too.

## Path finding

The walk area of a room is a grid of 40×44 cells. A cell is 4 multicolor pixels wide and 4 lines high, so the grid covers the whole room picture. The build marks every cell whose center lies inside Godot's navigation polygon as walkable.

When you click, the engine runs a **breadth-first search starting at the target**, not at the player. It visits the cells in rings of growing distance from the target, over all 8 neighbours, and writes into every cell it reaches the direction back to the cell it came from. After that, every walkable cell knows its next step towards the target. The player only has to follow the arrows from wherever he stands:

```
↘ → → → → ↘ ↘ ↘ ↓ ↙        #  blocked (a sofa)
↘ ↗ # # # # ↘ ↓ ↙ ↙        T  target
↘ ↘ # # # # → T ← ↙        P  the player starts in the bottom left corner
↘ ↘ ↘ ↘ ↘ → ↗ ↑ ↖ ←
P → → → → ↗ ↗ ↗ ↑ ↖        path: right along the bottom row, then up past the sofa
```

Grid and arrows share one byte per cell: $ff for a blocked cell, 0 for a free one, 1–8 for the arrow and 9 for the target; a new search first sets every arrow back to 0. The search needs a queue of cells still to visit. It never holds more than two rings around the target, so it is a ring buffer of 256 cells (512 bytes); the build checks for every room and every possible target that this is enough. Grid and queue take 2.5 KB of RAM.

The player walks from the center of one cell to the center of the next and picks the walking animation from the direction. If the player stands on a blocked cell (at the edge of the walk area), the engine starts from a walkable neighbour. If the target itself is blocked, he does not walk. For a click on an object the target is the walkable cell nearest to the object's center, which the build computes in advance.

What SCUMM, the engine of Maniac Mansion, taught us about saving memory: [SCUMM_NOTES.md](SCUMM_NOTES.md).
