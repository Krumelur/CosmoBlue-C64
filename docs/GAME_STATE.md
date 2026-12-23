# Game state

All state of Cosmo Blue 64 is global, as in SCUMM ([#9](https://github.com/Krumelur/CosmoBlue-C64/issues/9)). Nothing is stored per room, so a room script can test anything any other room has done. This page lists what the original game remembers, how each part maps to the C64, and which part a chapter code ([#10](https://github.com/Krumelur/CosmoBlue-C64/issues/10)) has to carry.

The asteroid flight adds `FLIGHT_STATUS` (`NONE`, `START`, `DEAD`, `ARRIVED`: what the garage does when it is entered; save point 1 sets `START`) and `SEEN_SpaceFlight` (the original's room memory `SKIP_INTRO`, set by a death). On arrival `s.clear_inventory()` empties the bar: the owner of each item becomes "gone".

## What the original remembers

The Godot game has four kinds of memory. Paths are relative to `godot/scenes/rooms/`.

| Original | What it is | C64 |
|---|---|---|
| Global memory, `set_global_memory` (`scripts/global.gd:155`) | A dictionary of strings, mostly `"YES"`/`"NO"` | Flags and variables in [scripts/state.py](../scripts/state.py) |
| Room memory, `set_room_memory` (`scenes/ingame_main/room.gd:123`) | One dictionary per room, saved with the room | The same flags and variables: global, nothing per room |
| Room object memory, `set_is_in_scene` (`room.gd:146`, `collect_room_objects_memory`) | Which objects of a room are shown, saved per room | Owner in the object's state byte (picked up or gone), or a flag that selects the version shown (`Room.visible`) |
| Inventory, `has_inventory_item` (`scenes/context_menu/context_menu.gd:58`) | The items the player holds | Owner "player" in the object's state byte; `has(item)` in a script |

### Global and room memory

Every key, with the file and line where it is set or read, is declared once in [scripts/state.py](../scripts/state.py). In short:

| Kind | Count | Examples |
|---|---|---|
| Yes/no keys | 37 | `HAS_COMPLETED_TUTORIAL` (global), `HAS_CHECKED_PHONE` (room), `HAS_CLONED_CHUCK` (room), `POWER_CORE_FIXED` (global) |
| Keys with several values | 9 (`JERRICK_STATUS` has only two and is a flag here) | `A38_STATUS` (5 values, `Reception/reception.gd:221`), `MOON_DJ_STATUS` (4), `VACUUMBOT_CODE_STATUS` (4), `BADGE_STATUS` (3) |
| Counters | 6 | `BOOKS_CHECKED`, `SNACK_INDEX`, `ICICLE_MELT_COUNT`, `VR_VISIT_COUNTER`, `SAUNA_ROCKS`, `INTAKE_EJECT_COUNTER` |
| A list | 1 | `PLANT_OBJECTS` (`SpaceStationFloor1/power_core/power_core.gd:24`): which plant runs in each of the 3 reactors, becomes the flags `REACTOR1_ACTIVE` and `REACTOR3_ACTIVE` (see below) |
| Room intros | 25 rooms | `say_room_introduction` (`room.gd:63`) and room memory `SKIP_INTRO`: said on the first visit only. The C64 flag `SEEN_<room>` is declared by `s.intro(...)` |
| Not game state | 3 | `GAME_LANGUAGE` (English only), `LUNARLANDER_HISCORE` (kept in two variables, in no code) and `IS_RETRYING` (inside the mini-game) |

Two things in the original are worth knowing when porting:

- `VACCUMBOT_STATE` (spelt that way) says whether the cleaning bot runs. Between rooms only `CLEANING` and `IDLING` matter, so on the C64 it is the flag `VACUUMBOT_DISABLED`. What the running bot does inside its room (`CLEANING`, `CLOSING_IN_ON_PLAYER`, `TRACKING_PLAYER`) is the variable `VACUUMBOT_MODE`, which the engine resets when the player enters. The flag alone decides what the control room says and shows, as in 1.2.0 ([#99](https://github.com/Krumelur/CosmoBlue-C64/issues/99)); `VACUUMBOT_CODE_STATUS` only carries the result of the terminal into the room.
- `ICICLE_MELT_COUNT` starts at -1 ("no icicle"). On the C64 0 means "no icicle"; the count goes 3, 2, 1, melted. It does not go down on every room change: `check_icicle_melting()` (`room.gd:105`) is only called on entering the main aisle of floor 2 and the reception, and at the DOWN button of that aisle. When the icicle melts there, the button has to be pressed again, and the reception says its introduction on the next visit. The C64 does the same (`check_icicle` in `scripts/station2.py`).

The commander's door is the flag `CABIN_UNLOCKED`, set by the paperclip (`main_aisle_floor2.gd:24`). `WON_NASA_MEDAL` is set by Space-Wrex; in the original the medal is an object of the mini-game's own scene, so there the check is whether it is still there. On the C64 it is an item of the recreation room outside the picture, which that room's ENTER event hands out. The original's `LUNARLANDER_HISCORE` is a number up to about 16,000: `WREX_HISCORE_LO` and `WREX_HISCORE_HI`.

### Objects shown or hidden

About 75 objects in 24 rooms are switched with `set_is_in_scene`, almost always in pairs: `Lever` / `LeverBroken`, `TeleporterOff` / `TeleporterOn`, `SecurityConsoleLocked` / `…OneOfThree` / `…TwoOfThree` / `…ThreeOfThree`. On the C64 each pair is one flag (or one variable value) and the room says `ROOM.visible("Lever", unless=LEVER_BROKEN)`. These flags are declared in `state.py` when the room is ported. Objects that are picked up need no flag: `taken(item)` is true once the object has left its room.

### Inventory checks across rooms

`has_inventory_item` is used in 15 places, for example the garage (`HomeOnPlanetEarth/garage/garage.gd:17-22`) checks the plant, the badge, the mug and the towel before the player may leave. On the C64 this is `has(item)`: the item's object belongs to the player now. `taken(item)` is wider: the object has left its room (the player has it, or it was used up).

Three cases need more than one object per item, which is for the room ports to solve:

- The hangar (`SpaceStationFloor1/hangar/hangar.gd:44-47`) gives back the mug, plant, badge and towel as new objects of its own after `clear_inventory()` at the end of the flight (`SpaceFlight/spaceflight.gd:107`). On the C64 the items of chapter 1 come back instead: `s.pickup` works on an item that is "gone", so later rooms test the same `has(MUG)`. Their names and descriptions stay those of chapter 1.
- Rocks (4 of them, 1 at a time) and icicles (1 at a time) are tested with a fuzzy name (`has_inventory_item("rock", true)`): on the C64 `any_(has(ROCK1), has(ROCK2), ...)`.
- The power core puts plants into reactors and takes them out again. On the C64 ([#35](https://github.com/Krumelur/CosmoBlue-C64/issues/35)) Chuck only fits into reactor 1 and the clone only into reactor 3, and the plant in reactor 2 stays, so two flags say which plant is where: `REACTOR1_ACTIVE` and `REACTOR3_ACTIVE`. `POWER_CORE_FIXED` is set with the third running reactor and never cleared. The dark power core ([#36](https://github.com/Krumelur/CosmoBlue-C64/issues/36)) is dropped: the last running reactor cannot be emptied.

## On the C64

### Storage

The whole state is one block of 1 KB at **$6E00–$71FF** (segment `STATE` in [src/engine/game.cfg](../src/engine/game.cfg)), cleared at start; the variables then get their start values. It is not part of the cartridge image and not below `ROOMBUF`, so it does not take space from the engine.

| Part | Size | Whole game (estimate) |
|---|---|---|
| `FLAGS`: one byte per flag, 0 or 1 | at most 256 | about 37 + 25 intros + 45 object versions = **110** |
| `VARS`: one byte per variable | at most 64 | 17 declared, about **25** |
| `OSTATE`: one byte per object of the game (owner bits 0–1, bit 7 reserved) | one per object | **about 480** (475 objects in all scenes, `scripts/object_ids.txt`) |
| **Sum** | **1024** | **about 615**, 400 bytes spare |

The build checks the sum and writes the addresses to `build/gen/state.txt`; the build refuses more than 992 bytes (the copy for Retry needs the rest, see [ENGINE.md](ENGINE.md#dialogs-death-and-quit)). A flag takes a byte rather than a bit, because it is simpler and faster, and the block has room for it.

The inventory bar (`INV`, the order of the items) is outside this block, but it follows from `OSTATE`: the items whose owner is the player.

### In the scripts

The names are declared once in [scripts/state.py](../scripts/state.py) and imported by every room script:

```python
# scripts/state.py
HAS_COMPLETED_TUTORIAL = flag("HAS_COMPLETED_TUTORIAL", "global HomeOnPlanetEarth/kitchen/kitchen.gd:61")
A38_STATUS = var("A38_STATUS", "NONE", "INFORMED", "CREATED", "HANDED_OVER", "DOOR_UNLOCKED")
BOOKS_CHECKED = var("BOOKS_CHECKED")                  # a counter 0..255

# scripts/station3.py
from state import A38_STATUS, PUNCHCARD_MACHINE_FIXED

@RECEPTION.on_use("PunchCardTemplate", "PunchCardMachine")
def _(s):
    with s.if_(all_(A38_STATUS == "INFORMED", PUNCHCARD_MACHINE_FIXED)):
        s.let(A38_STATUS, "CREATED")
```

A plain string is no longer a flag: `s.set("FOO")` is an error, so a typo cannot create a new flag. Commands: `set`/`clr` (flag), `let`/`inc`/`dec`/`add` (variable), `intro` (first visit), `give`/`take`/`pickup`/`clear_inventory` (owner). Conditions: a flag, `taken(item)`, `has(item)`, a comparison of a variable (`==`, `!=`, `<`, `>=`, `>`, `<=`, with a value name or a number), and `~c`, `all_(...)`, `any_(...)`. The compiler turns `all_`/`any_`/`~` into jumps; the engine only knows three tests:

| Engine | Bytes | Meaning |
|---|---|---|
| `JMPF` / `JMPNF cond.w label.w` | 5 | cond: flag number; `$8000 \| ID` taken; `$C000 \| ID` has |
| `JMPV var cmp value label.w` | 6 | jump unless `VARS[var] cmp value`; cmp is `=`, `<>`, `<` or `>=` |
| `LET var value`, `ADD var n` | 3 | set a variable; add (mod 256, so `dec` adds 255) |

`Room.visible` only takes a flag or `taken(item)`: those are the conditions the engine watches to redraw a room.

`make vmtest` runs every command and condition in VICE ([tools/vm_test.py](../tools/vm_test.py)).

## Chapter codes (#10)

There is no saving yet. At the start of a chapter or section the game shows a code of 8 characters, and "Enter Code" in the main menu goes back there. A code does not hold the whole state: at a save point most of it follows from the fact that the player got there. It holds only:

1. **The number of the save point** (5 bits, 1–31).
2. **Option bits** (up to 13): yes/no questions about what the player may or may not have done before, as far as a later room still asks. Each save point has its own list. Four questions give up to 16 different codes for the same place.
3. **Check characters.** Two codes always differ in at least 5 characters, so up to 4 wrong characters are always noticed. A random code is accepted with a chance of less than 1 in 279,841 even if every number and option were in use; with one save point without options it is about 1 in 78 billion.

### The format

The rules are in one place, [tools/chaptercode.py](../tools/chaptercode.py), and are **fixed for good** from the first release with codes: alphabet, field sizes, check characters and mask must not change, because a code from an old release has to work in every later one. The characters are `2345679CDFHJKLMPQRTVWXY`: the pairs that look most alike in the C64 font are avoided, and there are no vowels, so no code is a word. `make codetest` checks the rules on the computer (with two fixed codes that must stay valid), `make codevicetest` checks the C64 program against them.

What may grow:

- New save points. A number is never used for something else, not even when its save point is given up.
- New options, only at the end of a save point's list. Old codes have 0 there, so 0 must mean "as before".
- What a save point restores. The code holds no flag numbers, object IDs or rooms; the release that reads the code looks them up.

### Declaring a save point

In the script of the room where the game goes on:

```python
CHAPTER2 = save_point(1, "Chapter 2", GARAGE, "MarkerDoorToLivingRoom",
                      vars={FLIGHT_STATUS: "START"}, items=[MUG, CHUCK, BADGE, TOWEL])
```

`flags`, `vars`, `items` (in the bar, in this order) and `gone` (used up) describe the state, starting from the clean state of a new game. The room's ENTER event runs, so a chapter that is a mini-game starts from there. Options are questions, each with what to set for yes and, if needed, for no:

```python
options=[option(has(FULL_GLASS), items=[FULL_GLASS], otherwise=dict(items=[EMPTY_GLASS])),
         option(VR_VISIT_COUNTER >= 1, vars={VR_VISIT_COUNTER: 1})]
```

An option tests one flag, one variable, `has(item)` or `taken(item)`. A variable with several values takes several options in rising order (`>= 1`, `>= 2`, ...); later ones win.

`s.chapter_code(CHAPTER2, marker)` in a script shows the page with the code. It does so once: then it ends the script and enters the room again, and the next time it does nothing (the variable `SAVE_POINT` remembers the last code shown or entered). So it can stand at the start of an ENTER event, but only of one that does not run again later in the game: once a later code has been shown, `SAVE_POINT` is another number and the page would come back. The page of chapter 3 is therefore shown by the garage after the flight, not by the hangar; the pages of save points 3 and 4 have flags of their own (`POWER_CODE_SHOWN`, `SCIENCE_CODE_SHOWN`), which the save points also set. The state must be the save point's by then, because the options are read from it.

Not stored: first-visit texts (`SEEN_` flags; they may show again) and hiscores ([ROOMS.md](../ROOMS.md), answers 10 and 11), the order of the items in the bar, and anything only an earlier chapter uses.

### The save points

Numbers 1 to 6 exist. Any other is declared when its rooms are ported, and its number is fixed then. Before that, go through every flag, variable and item a later room reads (`scripts/state.py`, the item table in [ROOMS.md](../ROOMS.md)): what every player has at that point goes into the save point, what can differ becomes an option, and no combination may leave out something the player still needs.

| | Save point | State and conditions |
|---|---|---|
| 1 | Chapter 2: the asteroid flight | `FLIGHT_STATUS` = `START`; mug, Chuck, badge, towel. No options: the garage lets nobody leave without these four. |
| 2 | Chapter 3: arrival in the hangar | Mug, Chuck, badge and towel are "gone": they are in the shuttle (`HAS_BELONGINGS` is not set), and the bar is empty. No options: no later room reads any other flag or item of chapters 1 and 2. |
| 3 | Power restored: main aisle of floor 1, at the door to the power core | `POWER_CORE_FIXED`, `REACTOR1_ACTIVE`, `REACTOR3_ACTIVE`, `HAS_CLONED_CHUCK`, `HAS_BELONGINGS`, `POWER_CODE_SHOWN`; mug, badge and towel in the bar; Chuck and the clone are "gone" (in the reactors). Option 1: `VACUUMBOT_DISABLED`, option 2: `FOUND_RUBBER_BALL`, see below. |
| 4 | Science section open: main aisle of floor 3, at the door of the security lock | Everything of floors 1 and 2, the reception and the lock is done; the list is in `scripts/station3.py` (`SCIENCE_OPEN`). In the bar: badge, towel, paperclip, uniform, the empty Zero-Gummies bag and a glass. Option 1: the glass is full, see below. |
| 5 | On the Moon: arrival in the teleporter cave ([#104](https://github.com/Krumelur/CosmoBlue-C64/issues/104)) | Save point 4 with the calibrated teleporter (`ON_THE_MOON` in `scripts/station3.py`). In the bar: badge, towel, **paperclip**, **uniform**, the empty gummy bag and a **glass**. Option 1: the glass is full. Codes `CT5R PML5` and `CT65 3H5X`. |
| 6 | Back on the station: teleporter room, after the Moon ([#104](https://github.com/Krumelur/CosmoBlue-C64/issues/104)) | Everything of the Moon is done, `MOON_HAS_FOUND_NOTE` included (`AFTER_MOON`). In the bar: badge, **paperclip**, the empty gummy bag, crank, see [After the Moon](#after-the-moon). No options. Code `CT5T 2PDX`. |

What can differ between players at save point 3: whether the cleaning bot is disabled, and whether the rubber ball is taken. Everything else is the same. The power needs Chuck, Chuck comes only with the other three things from the shuttle, and no room of floor 1 uses up the mug, the badge or the towel. Two more things are possible before the power is back, because the elevator is not needed for them. Each is an option, with 0 = not done, so the code without options stays the same (`CT5P YK2L`):

- Option 1, done: the cleaning bot is disabled (`VACUUMBOT_DISABLED`), by a player who knows or guesses the code without the magazine of floor 2 (`control_room.gd:37-47`). Code `CT63 DDLD`. The laser barrier in the reception asks for it later.
- Option 2, done: the rubber ball is taken from the trash (`FOUND_RUBBER_BALL`, the ball in the bar; `wasteprocessing.gd:53-66`). That needs the disabled bot, so it only comes together with option 1. Code of both: `CTCV FH7P`.

Without these options nobody gets stuck: such a player finds the bot at work and the ball in the trash again. Not options, because only a text depends on them: `KINAMO_MAINFRAME_STATUS` and the first-visit flags.

What can differ between players at save point 4: only whether the **glass** is empty (code `CT5Q CLTD`) or full of Space-Cola (option 1, `CT64 QFD5`). The door asks for the note, the fingerprint, the key card and the uniform, and these lead through every puzzle of floors 1 and 2. This was checked with a search over the compiled room scripts: all orders of actions from the four states of save point 3, with 12 places in the bar. The search is [tools/deadend_check.py](../tools/deadend_check.py) (`make deadends`, a few seconds). It goes on to the teleport: 380,878 states, the trip to the Moon stays in reach from every one of them, and at most 11 items are in the bar at once. In all states with the open door:

- Set: `VACUUMBOT_DISABLED`, `FOUND_RUBBER_BALL`, `DRANK_COFFEE`, `JERRICK_SLEEPING`, `HAS_SEEN_CREW_BATHROOM_MESS`, `TOILET1_FIXED`, `TOILET2_FIXED`, `DRAIN_VISIBLE`, `DRAIN_CLEANED`, `CABIN_UNLOCKED`, `WON_NASA_MEDAL`, `KNOWS_ABOUT_TRIPLESEC` and all flags of the reception and the lock; `A38_STATUS` = `DOOR_UNLOCKED`, `BOOKS_CHECKED` = 5; `BALL_HALVES_ON_FLOOR` is not set.
- Used up: mug, rubber ball, lever arm, plunger, both magazines, gummies, note, fingerprint, portrait, medal, template, form A38 and key card. The gummy bag is empty for everybody, because the VR deck that fills it lies behind the lock.
- Not an option: the **icicle**. A player can fetch another one and carry it along, but nothing after the punch card machine needs it, so the code counts it as melted.
- Not options, because only a text depends on them: `READ_ABOUT_KINAMO_CHEAT_CODE`, `KINAMO_MAINFRAME_STATUS`, `VACUUMBOT_MODE`, `VACUUMBOT_CODE_STATUS`, the first-visit flags; and the hiscore of Space-Wrex.

The page is shown on the first visit of the aisle behind the lock (`SCIENCE_CODE_SHOWN`, which the save point also sets).

### On the way to the Moon

What a player has at the moment of "Moon, here I come!", from the same search. Save point 5 is shown on arrival (`MOON_CODE_SHOWN`).

- Always in the bar: badge, towel, **paperclip**, **uniform**, the empty gummy bag and a **glass**. Nobody can leave without what the Moon and the galley need.
- Can differ: the glass is empty or full, as at save point 4 (it cannot be filled or emptied any more without walking back to floor 2), and a player may carry an **icicle** that melts after one or two more rooms.
- Same for everybody: all flags of save point 4, `SPACE_STATION_TELEPORTER_STATUS` = `SUCCESS`, `TELEPORTER_ON`, `HAS_SAID_CALIBRATION_SUCCESS_MESSAGE`.
- Between save point 4 and the teleport lie only the aisle and the calibration. So save point 5 needs the same single option, the full glass. The icicle is not stored: nothing on the Moon needs it.

After the Moon (`MOON_HAS_FOUND_NOTE`) the aisle does not let the player back into the security lock, and its other doors open; the galley also needs `BIOMETRIC_SCANNER_UNLOCKED`, which the glitched pixel from the VR rooms sets.

### On the Moon

[tools/deadend_moon.py](../tools/deadend_moon.py) searches every order of actions from the arrival (four states: glass empty or full, with or without the icicle) through the five rooms of the Moon and the station to the ending: 22,648 states, the ending stays in reach from every one, at most 10 of 12 items are in the bar at once.

- `MOON_TELEPORTER_BROKEN`, `MOON_DJ_FIXED`, `MOON_PASSAGE_OPEN`, `MOON_CRATER_ACTIVE` and `MOON_CRATER_FILLED` replace pairs of objects that the original shows and hides.
- `LUNOLOTL_FED`: something was fed to the living Lunolotl. As in the original, leaving the cave is then the end ("You are stuck"), and Retry gives everything back: it restores the state on entering the cave. 21,236 of the states are such ones, with any set of items eaten.
- Eight rocks lie around, four are needed, one can be carried at a time.
- The teleporter back only works once the note is read and the frozen towel has cooled it, and the way to the slush leads through the passage, which only the crank opens. So everybody comes back with the crank.

### After the Moon

What a player has at the return, `AFTER_MOON` in `scripts/station3.py`. `make aftermoon` builds a cartridge that starts there, and [tools/deadend_moon.py](../tools/deadend_moon.py) (part of `make deadends`) searches every order of actions from there to the ending:

- In the bar: badge, **paperclip**, the empty **gummy bag** (the tin foil hat) and the **crank** from the toolbox in the Moon's teleporter room. All four are needed. The Moon uses up the towel, the uniform and the glass.
- A player may bring more that nothing needs any longer: a spare rock from the crater or an icicle.
- The search compares every state at the return with `AFTER_MOON`: they are the same but for these extras. The ending stays in reach from every one of them.
- The galley is a one-way street, as in the original: its door only opens for the phone call at the end. Everything else that is needed there lies in the galley.
- Lost in the VR rooms without the hat, Retry goes to the VR deck and the glitched pixel is back in its place (`put_back`).

The flags `GLITCH_FIXED`, `MACHINE_LID_OPEN`, `GRINDER_DISABLED`, `BARREL_INSTALLED`, `SANDWICH_EJECTED` and `POWER_SUPPLY_BROKEN` replace pairs of objects that the original shows and hides. The ending (`the_end` in `scripts/station3.py`) goes back to the main menu until the kitchen of chapter 6 is ported.

Save point 6 is exactly this state, without the extras, and is shown at the return (`RETURN_CODE_SHOWN`).

The conditions of #104 come from Godot 1.2.0 ([#90](https://github.com/Krumelur/CosmoBlue-C64/issues/90)), which closed these dead ends.

### How it runs

[src/minigames/chaptercode.s](../src/minigames/chaptercode.s) is one program for both screens. The build writes the tables of the format and the save points for it (`build/gen/ChapterCodes.inc`, `write_save_points` in `tools/build_game.py`). For a right code it builds a complete state in `SNAP` (state, inventory, room, marker), and the engine starts it with `load_snap`, the way "Retry" does. Anything else that has a complete state, such as an autosave later, can use the same way.
