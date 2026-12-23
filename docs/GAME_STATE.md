# Game state

All state of Cosmo Blue 64 is global, as in SCUMM ([#9](https://github.com/Krumelur/CosmoBlue-C64/issues/9)). Nothing is stored per room, so a room script can test anything any other room has done. This page lists what the original game remembers, how each part maps to the C64, and which part a chapter code ([#10](https://github.com/Krumelur/CosmoBlue-C64/issues/10)) has to carry.

The asteroid flight adds `FLIGHT_STATUS` (`NONE`, `START`, `DEAD`, `ARRIVED`: what the garage does when the flight returns; not in chapter codes) and `SEEN_SpaceFlight` (the original's room memory `SKIP_INTRO`, set by a death). On arrival `s.clear_inventory()` empties the bar: the owner of each item becomes "gone".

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
| A list | 1 | `PLANT_OBJECTS` (`SpaceStationFloor1/power_core/power_core.gd:24`): which plant runs in each of the 3 reactors, becomes `REACTOR1`–`REACTOR3` |
| Room intros | 25 rooms | `say_room_introduction` (`room.gd:63`) and room memory `SKIP_INTRO`: said on the first visit only. The C64 flag `SEEN_<room>` is declared by `s.intro(...)` |
| Not game state | 3 | `GAME_LANGUAGE` (English only), `LUNARLANDER_HISCORE` and `IS_RETRYING` (belong to the mini-game) |

Two things in the original are worth knowing when porting:

- `control_room.gd:35` reads `READ_ABOUT_KINAMO_CHEAT_CODE` as room memory, but it is only ever set as global memory (`personal_pod.gd:51`). That branch never runs in the original; the C64 keeps it that way.
- `ICICLE_MELT_COUNT` starts at -1 ("no icicle"). On the C64 0 means "no icicle"; the count goes 3, 2, 1, melted.

### Objects shown or hidden

About 75 objects in 24 rooms are switched with `set_is_in_scene`, almost always in pairs: `Lever` / `LeverBroken`, `TeleporterOff` / `TeleporterOn`, `SecurityConsoleLocked` / `…OneOfThree` / `…TwoOfThree` / `…ThreeOfThree`. On the C64 each pair is one flag (or one variable value) and the room says `ROOM.visible("Lever", unless=LEVER_BROKEN)`. These flags are declared in `state.py` when the room is ported. Objects that are picked up need no flag: `taken(item)` is true once the object has left its room.

### Inventory checks across rooms

`has_inventory_item` is used in 15 places, for example the garage (`HomeOnPlanetEarth/garage/garage.gd:17-22`) checks the plant, the badge, the mug and the towel before the player may leave. On the C64 this is `has(item)`: the item's object belongs to the player now. `taken(item)` is wider: the object has left its room (the player has it, or it was used up).

Three cases need more than one object per item, which is for the room ports to solve:

- The hangar (`SpaceStationFloor1/hangar/hangar.gd:44-47`) gives back the mug, plant, badge and towel as new objects of its own after `clear_inventory()` at the end of the flight (`SpaceFlight/spaceflight.gd:107`).
- Rocks (4 of them, 1 at a time) and icicles (1 at a time) are tested with a fuzzy name (`has_inventory_item("rock", true)`): on the C64 `any_(has(ROCK1), has(ROCK2), ...)`.
- The power core puts plants into reactors and takes them out again; which plant is where is in `REACTOR1`–`REACTOR3`.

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
REACTOR2 = var("REACTOR2", "NONE", "CHUCK1", "CHUCK2", "CHUCK3", start="CHUCK2")
BOOKS_CHECKED = var("BOOKS_CHECKED")                  # a counter 0..255

# scripts/reception.py
from state import A38_STATUS, PUNCHCARD_MACHINE_FIXED

@RECEPTION.on_use("PunchCardTemplate", "PunchCardMachine")
def _(s):
    with s.if_(all_(A38_STATUS == "CREATED", PUNCHCARD_MACHINE_FIXED)):
        s.let(A38_STATUS, "HANDED_OVER")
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

A code of 6–8 characters holds about 30–40 bits, not the 600 bytes of the block. It does not need to: at the start of a chapter most of the state follows from the fact that the player got there. So a code carries:

1. **The save point** (5 bits): chapter or section, as listed in #10. The build knows the state of each save point (a declaration in the scripts: flags set, variables, owners), and the engine restores it: room, flags, variables, inventory.
2. **Optional state that matters later** (the remaining bits): things the player may or may not have done before the save point that a later room still tests. From the survey:
   - Items a player can carry over a boundary or not: in chapter 3 → 4, for example the glass of Space Cola (`EmptyGlass` or `GlassOfSpaceCola`), the uniform, the zero-gummies bag, the clip; in 4 → 5 the crank, the frozen towel. The inventory analysis in #9 gives the full list.
   - Flags of chapter 3 that chapter 5 reads in the same rooms (for example `PLAYER_WEARS_TIN_FOIL_HAT`, `VR_VISIT_COUNTER`, `KNOWS_DIP_SWITCH_COMBO`) and the `SEEN_` intro flags. Intro flags can be set to "seen" for every room the walkthrough has visited, and counters reset, without changing the puzzles.
3. **A checksum.**

Not in the code: anything only one chapter uses (all of chapter 1 is gone after the flight, `clear_inventory()` at `SpaceFlight/spaceflight.gd:107`), and the order of the items in the bar.

Codes must stay valid across releases (a code from the chapter 1 release should work in the full game), so a code never stores flag numbers or object IDs. It stores the save point number and its own list of optional bits, defined per save point. The numbers in the `STATE` block can therefore change between builds.
