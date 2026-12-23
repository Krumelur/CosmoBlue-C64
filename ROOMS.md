# Cosmo Blue 64: room analysis

This file lists every room and mini-game of the original Godot game (`Godot/scenes/rooms/**`) and says how hard each one is to port. It is the result of issue #1 and it decides the order of the engine work in milestone 1. The decisions behind the port are in [PLAN.md](PLAN.md).

How the numbers were made: rooms, objects, animations and deaths were read from the `.tscn` and `.gd` files. Flags were read from the `get_/set_global_memory` and `get_/set_room_memory` calls. Text sizes are the English bytes in `translations.csv` of every string that the room scene or script mentions (inspect texts, display names, `say` lines, death messages). A string used in two rooms counts in both. Sizes and the bit estimates are estimates, not exact values. Counts of rooms, objects, flags and deaths were counted.

**Columns.** Objects = children of `RoomElements` that the player can click (doors, items lying around, scenery). `G:` = global flag, `R:` = room flag, `(r)` read, `(w)` written. `SKIP_INTRO` is the "first visit" text. Deaths = number of different death messages in the room.

**Categories.**

- **simple**: the current engine plus a script is enough (SAY, SET/CLR, IF flag, GOROOM, GIVE/TAKE, ACTIVE, DEFAULT, visibility flags). Counters and item tests can be replaced by flags where the cell says so. Cosmetic animation is listed as optional and does not change the category.
- **engine**: needs a new engine feature that has no good workaround. The cell names it.
- **special**: mini-game or own screen.

## Summary

- 43 room scenes plus the hot water part of the crew bathroom = 44 rows: **21 simple, 17 engine, 6 special** (5 scenes + 1 embedded mini-game).
- 13 death messages in 10 rooms. 1 moving NPC (the vacuum bot). 24 rooms with a first-visit text. 35 kinds of inventory items.
- The original has about 70,000 bytes of English room text (1,067 strings). The whole `translations.csv` is 71,994 bytes in 1,147 strings.
- No scripted walking and no real elevator UI exist in the original. The elevator is two room objects and a level number plate.

## Chapter 1: Home on Planet Earth

8 rows, about 12,425 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| Bedroom<br>`scenes/rooms/HomeOnPlanetEarth/bedroom/bedroom.tscn` | **simple** | 8 | Badge (bed, only after the nightstand was inspected), Chuck | G: HAS_COMPLETED_TUTORIAL (r)<br>R: BADGE_STATUS (rw) | 1,944 | - | 0 | None needed. BADGE_STATUS (3 values) becomes two flags. The tutorial lock (every action answered with a "coffee first" line) is the same pattern as in the living room and kitchen. |
| Living room<br>`scenes/rooms/HomeOnPlanetEarth/living_room/living_room.tscn` | **engine**: death screen<br>optional: animation | 16 | Electric wire (cardboard box) | G: GARAGE_ELECTRICITY_BACK (r), HAS_COMPLETED_TUTORIAL (r), HAS_USED_TOILET (r), HAS_WASHED_HANDS_AFTER_TOILET (r)<br>R: HAS_CHECKED_PHONE (rw) | 3,511 | Phone blinks (AnimatedSprite2D) | 1 | Already prototyped (without death). Death = washing hands rule on the way to the garage. The phone blink can be two static variants or dropped. Five doors. |
| Kitchen<br>`scenes/rooms/HomeOnPlanetEarth/kitchen/kitchen.tscn` | **simple**<br>optional: animation | 10 | Coffee mug | G: HAS_COMPLETED_TUTORIAL (rw) | 1,814 | Fridge flashes as a hint during the tutorial (colour tween, cosmetic) | 0 | Already prototyped. Add the missing object texts. The fridge flash can be a colour cycle on the fridge cells or dropped. |
| Bathroom<br>`scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.tscn` | **simple**<br>optional: wait or shake | 8 | Towel (the small table appears after taking it) | G: HAS_USED_TOILET (rw), HAS_WASHED_HANDS_AFTER_TOILET (w) | 840 | - | 0 | The toilet blocks input for 5 s with a "Please be patient" box. Replace it with two SAY lines and no wait. |
| Garage, dark<br>`scenes/rooms/HomeOnPlanetEarth/garage_dark/garage_dark.tscn` | **engine**: death screen, picture-less room | 7 | - | G: GARAGE_ELECTRICITY_BACK (w)<br>R: FUSEBOX_FIXED (rw) | 1,366 | - | 1 | No picture: black screen with 7 clickable named objects (fuse box, light switch, pin pad, workbench, cabinet, car, door). Death: bare hands in the fuse box. Fixing it sets FUSEBOX_FIXED; the light switch then enters the lit garage. |
| Garage<br>`scenes/rooms/HomeOnPlanetEarth/garage/garage.tscn` | **engine**: item test | 8 | Navigation disk (from the car) | G: CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD (w), HAS_OPENED_GARAGE_DOOR (rw), HAS_USED_TOILET (r), MEMORY_CARD_IS_UPDATED (r), NAVIGATION_MEMORY_CARD_STATUS (rw)<br>R: HAS_ANNOUNCED_ELECTRICITY_BACK (rw) | 1,674 | - | 0 | The departure check tests 4 inventory items (Chuck, badge, mug, towel) plus 4 flags and gives a different line for each missing thing. Needs an "IF has item" op, or 4 extra flags set at pick-up. |
| Office<br>`scenes/rooms/HomeOnPlanetEarth/office/office.tscn` | **simple** | 5 | Garage door PIN (whiteboard) | G: CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD (r), CRAPTCHA_SOLVED (r), MEMORY_CARD_IS_UPDATED (w)<br>R: SKIP_INTRO (rw) | 985 | - | 0 | The single item test (PIN already taken) becomes a flag. Computer starts the CRAPTCHA, the disk is written here. |
| CRAPTCHA (mini-game)<br>`scenes/rooms/HomeOnPlanetEarth/craptcha/craptcha.tscn` | **special** | 3 digits x 7 segments | - | G: CRAPTCHA_SOLVED (w) | 291 | Intro: three seven-segment digits count down 888 to 149 in 8 steps (0.3 s each) | 0 | Own screen. 3 digits x 7 segments, exactly 2 clicks. The only solution is 7 - 4 = 3 (add the top segment of the 1, remove the top-left segment of the 9). Ported (#28) as a mini-game program: multicolor bitmap from the original segment images, the full 8-step intro (2.4 s). |

## Chapter 2: Space flight

1 row, about 578 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| Asteroid flight (mini-game)<br>`scenes/rooms/SpaceFlight/spaceflight.tscn` | **special** | 61 asteroids + shuttle | - | R: SKIP_INTRO (rw) | 578 | Scrolling road, 61 asteroids (16 big, 20 medium, 25 small), starfield particles | 1 | Own screen. The last asteroid passes after about 98 s (the 1008 miles are only a display). The shuttle flies to the clicked point at 90 px/s. Hits cost 25 % (4 hits survive, the 5th kills). On arrival the inventory is cleared and the Hangar gives the 4 items back. Show at most 6 to 8 asteroids at once, scroll the road with the character set. |

## Chapter 3: Orbital Station E-17 (levels 1 to 3, science section)

25 rows, about 34,569 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| Hangar<br>`scenes/rooms/SpaceStationFloor1/hangar/hangar.tscn` | **engine**: death screen, clear inventory | 10 | Gets back mug, Chuck, badge, towel (shuttle) | R: HAS_BELONGINGS (rw), SKIP_INTRO (rw) | 1,927 | - | 1 | Death: the hangar doors switch (vacuum). Inventory is cleared on arrival (done in the flight script) and refilled by one script. Three cabinets with texts only. |
| Aisle, level 1 ("Aisle1")<br>`scenes/rooms/SpaceStationFloor1/aisle_l2_1/aisle_l2_1.tscn` | **simple** | 5 | - | - | 104 | Starfield behind the window (particles) | 0 | No script. 5 doors (hangar, personal pod, unfinished room, waste processing, main aisle). Static stars. |
| Waste processing<br>`scenes/rooms/SpaceStationFloor1/waste_processing/wasteprocessing.tscn` | **engine**: moving NPC, death screen, more than 32 objects<br>optional: animation | 33 | Rubber ball (only when the bot is disabled) | G: VACCUMBOT_STATE (r)<br>R: FOUND_RUBBER_BALL (rw), SKIP_INTRO (rw) | 1,347 | Vacuum bot: walks randomly, chases the player when the trash is touched, kills on contact (3 speeds); disabled-bot animation | 1 | 33 objects (more than the 32 object slots): 29 are trash piles with only a name, 1 has the ball. Merge them into 4 to 5 clickable zones. Replace the physics bot by a sprite on fixed waypoints; when the trash is touched it follows the walk grid to the player (BFS is already in the engine) and kills after N steps unless the player leaves. |
| Main aisle, level 1 (elevator)<br>`scenes/rooms/SpaceStationFloor1/MainAisle/main_aisle_floor1.tscn` | **simple** | 7 | - | G: POWER_CORE_FIXED (r) | 405 | - | 0 | Elevator is two room objects (stuck/fixed variant, up button, level number plate). Flag POWER_CORE_FIXED swaps the variant. No elevator UI exists in the original. |
| Power core<br>`scenes/rooms/SpaceStationFloor1/power_core/power_core.tscn` | **engine**: identical items<br>optional: animation | 14 | Takes the plant out of reactor 2 (Chuck, second) | G: POWER_CORE_FIXED (w)<br>R: PLANT_OBJECTS (rw), SKIP_INTRO (rw) | 1,917 | 3 reactor animations; control panel swaps warning/ok | 0 | Reactor 2 starts active, 1 and 3 empty. Plants are interchangeable, so keep 3 "reactor active" flags and let all three Chuck items be one item type (count 0 to 3). Taking the last plant out sends the player to the dark core (death there). Intro text on first visit. |
| Power core, dark<br>`scenes/rooms/SpaceStationFloor1/power_core_dark/power_core_dark.tscn` | **engine**: death screen, picture-less room, counter | 4 | - | R: SKIP_INTRO (rw) | 910 | - | 1 | No picture: black screen, 4 clickable objects (3 reactors, panel). Every click or item use counts; the 3rd kills. A 2-flag counter is enough. |
| Personal pod<br>`scenes/rooms/SpaceStationFloor1/personal_pod/personal_pod.tscn` | **simple** | 5 | Clone of Chuck (Xorox) | G: READ_ABOUT_KINAMO_CHEAT_CODE (w)<br>R: HAS_CLONED_CHUCK (rw), SKIP_INTRO (rw) | 1,448 | - | 0 | USE events with items (Chuck, magazine) on Xorox and chair. Reading the magazine sets READ_ABOUT_KINAMO_CHEAT_CODE. |
| Main aisle, level 2 (elevator)<br>`scenes/rooms/SpaceStationFloor2/MainAisle/main_aisle_floor2.tscn` | **engine**: item test, counter | 9 | - | G: ICICLE_MELT_COUNT (rw) | 337 | - | 0 | Elevator buttons up (to reception) and down (to level 1). Each entry ticks ICICLE_MELT_COUNT down; at 0 the icicle disappears from the inventory (needs "IF has item" and a counter 3..0). |
| Recreation room<br>`scenes/rooms/SpaceStationFloor2/RecreationRoom/recreation_room.tscn` | **engine**: counter, item test | 9 | Retro Gamer magazine (5th click on the bookshelf); 4 uninteresting magazines are given and returned | R: BOOKS_CHECKED (rw), SKIP_INTRO (rw) | 2,161 | - | 0 | Bookshelf: 5 clicks, 5 texts. Drop the 4 temporary magazine items: just show the text, and give the real magazine on the 5th click. Then a counter 0..5 or 5 flags is enough. The arcade starts the Space-Wrex mini-game. |
| Space-Wrex lunar lander (mini-game)<br>`scenes/rooms/SpaceStationFloor2/LunarLander/lunarlander.tscn` | **special** | 3 thrust buttons, retry/quit, medal | N.A.S.A. medal (score of 8000 or more) | G: LUNARLANDER_HISCORE (rw)<br>R: IS_RETRYING (rw) | 757 | Rocket (thrust animation), tower, crash sprite | 0 | Own screen. 3 thrust buttons, gravity 0.25, wind, fuel 100 %, score = fuel x 137 + soft-landing bonus ((0.5 - touchdown speed) x 15430). Hiscore is stored globally (not needed). Medal after score of 8000. Joystick left/right/fire maps well to the buttons. |
| Control room<br>`scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | **simple**<br>optional: animation | 6 | - | G: READ_ABOUT_KINAMO_CHEAT_CODE (r), VACCUMBOT_STATE (rw), VACUUMBOT_CODE_STATUS (rw)<br>R: KINAMO_MAINFRAME_STATUS (rw), READ_ABOUT_KINAMO_CHEAT_CODE (r), SKIP_INTRO (rw) | 2,060 | 4 mainframes with blinking lights (the waste mainframe stops after the bot is disabled) | 0 | Terminal starts the vacuum-bot mini-game; its result comes back in a global state (CODE_CORRECT or CODE_INCORRECT) and is evaluated on entry. Blinking lights can be dropped. Note: the "I have a hint" branch reads room memory but the flag is set globally (see open questions). |
| Vacuum bot terminal (mini-game)<br>`scenes/rooms/SpaceStationFloor1/disablevacuumbot/disablevacuumbot.tscn` | **special** | 28 keys | - | G: VACUUMBOT_CODE_STATUS (w) | 108 | - | 0 | Own screen: text entry of up to 8 characters on a 26-key on-screen keyboard plus ESC and ENTER. Correct code: UPUPDOWN. On the C64 the real keyboard can be used, or a joystick letter picker. |
| Dormitory<br>`scenes/rooms/SpaceStationFloor2/Dormitory/dormitory.tscn` | **simple**<br>optional: animation | 14 | ASTRAL BODY note; Pümpel 3000 (crafted: lever arm + rubber ball half) | G: HAS_SEEN_CREW_BATHROOM_MESS (r)<br>R: JERRICK_STATUS (rw), SKIP_INTRO (rw) | 1,489 | Jerrick the cat: default, hissing, playing, sleeping | 0 | Show the cat as 4 static variants set by flags (hissing only during the text). JERRICK_STATUS needs 1 flag. 14 objects: 4 bunk beds with the same text. Cat sprites are CC BY 3.0 (see credits). |
| Medical bay<br>`scenes/rooms/SpaceStationFloor2/MedicalBay/medical_bay.tscn` | **simple** | 10 | Empty glass; lever arm (after coffee) | R: DRANK_COFFEE (rw) | 1,678 | - | 0 | Lever has 3 states (stuck, drank coffee, snapped). DRANK_COFFEE is one flag. |
| Crew bathroom (room logic)<br>`scenes/rooms/SpaceStationFloor2/CrewBathroom/crew_bathroom.tscn` | **simple**<br>optional: animation | 26 | Paper clip (drain grate) | G: HAS_SEEN_CREW_BATHROOM_MESS (w)<br>R: SKIP_INTRO (rw) | 1,562 | 3 steam clouds, 2 flooded-toilet animations, 2 hot water jets | 0 | 26 objects, 17 of them swap visibility (sinks, showers, toilets, 5 flooded floor tiles, drain grate). Check the number of cell patches. Two plunger uses; after the second the plunger breaks and the grate appears. The hot water hazard is the next row. |
| Hot water (inside crew bathroom)<br>`scenes/rooms/SpaceStationFloor2/CrewBathroom/crew_bathroom.tscn` (`crew_bathroom.gd`) | **special** | - | - | - | - | Two water jets cross the room diagonally (30 and 40 px/s, 130 px path, then restart); jets stop when the matching sink is fixed | 1 | Embedded mini-game: the player must walk to the toilets without touching a jet. Use two sprites that move along fixed lines and a collision test with the player position. Death message on contact. |
| Mess hall<br>`scenes/rooms/SpaceStationFloor2/MessHall/mess_hall.tscn` | **engine**: counter, item test | 14 | Zero-Gummies (7th click on the vending machine); icicle (fridge); glass of Space Cola (dispenser) | G: ICICLE_MELT_COUNT (w)<br>R: SNACK_INDEX (rw) | 1,758 | - | 0 | Vending machine cycles 7 snack texts; the 7th gives the gummies. Counter 0..6. Fridge sets ICICLE_MELT_COUNT to 3. Dispenser turns an empty glass into a full glass. |
| Commander's cabin<br>`scenes/rooms/SpaceStationFloor2/MasterCabin/master_cabin.tscn` | **simple** | 11 | Uniform; portrait (after the security console was seen); fingerprint mold + empty gummy bag (gummies on the computer) | G: KNOWS_ABOUT_TRIPLESEC (r)<br>R: SKIP_INTRO (rw) | 1,935 | - | 0 | Uses KNOWS_ABOUT_TRIPLESEC to allow the portrait and the mold. Item crafting by USE event. |
| Reception<br>`scenes/rooms/SpaceStationFloor3/Reception/reception.tscn` | **engine**: death screen, item test, counter<br>optional: animation | 14 | Punch card template; A38 form (crafted); commander key card (reward) | G: ICICLE_MELT_COUNT (rw), VACCUMBOT_STATE (r)<br>R: A38_STATUS (rw), FOUND_OUT_ABOUT_BADGE_NOT_WORKING (rw), HAS_PRESENTED_PORTRAIT (rw), PUNCHCARD_MACHINE_FIXED (rw), SECRETARY_DISTRACTED (rw), SKIP_INTRO (rw), TOOK_PUNCHCARD_TEMPLATE (rw) | 5,414 | Secretary robot (2 states), laser barrier (2 layers) | 2 | Largest dialogue room after the galley (5.4 KB). A38_STATUS has 5 steps (none, informed, created, handed over, door unlocked): use 3 to 4 flags. Also ticks the icicle melt count. Two deaths: touching the laser, and using any other item on it (only the magazine works). Elevator "up" leads to a floor that does not exist (see open questions). |
| Security lock<br>`scenes/rooms/SpaceStationFloor3/SecurityLock/security_lock.tscn` | **simple** | 7 | - | G: KNOWS_ABOUT_TRIPLESEC (rw) | 2,388 | - | 0 | Console has 4 visual states (locked, 1 of 3, 2 of 3, 3 of 3) and the door swaps from locked to open. Two flags plus KNOWS_ABOUT_TRIPLESEC are enough. Uses note, fingerprint, key card. |
| Main aisle, level 3<br>`scenes/rooms/SpaceStationFloor3/MainAisle/main_aisle_floor3.tscn` | **simple** | 6 | - | G: MOON_HAS_FOUND_NOTE (r)<br>R: SKIP_INTRO (rw) | 2,086 | - | 0 | Door gating by MOON_HAS_FOUND_NOTE (galley and VR deck are blocked before the Moon visit, the security lock after). The biometric scanner swaps to the unlocked variant with the pixel. Visited in chapters 3 and 5. |
| Station teleporter<br>`scenes/rooms/SpaceStationFloor3/SpaceStationTeleporter/space_station_teleporter.tscn` | **simple**<br>optional: animation | 7 | - | G: MOON_HAS_FOUND_NOTE (r), SPACE_STATION_TELEPORTER_STATUS (rw)<br>R: HAS_SAID_BACK_FROM_MOON_MESSAGE (rw), HAS_SAID_CALIBRATION_SUCCESS_MESSAGE (rw), SKIP_INTRO (rw) | 1,548 | Teleporter rings bob up and down (tween); hum sound while on | 0 | Console starts the calibration mini-game, the wall switch turns the teleporter on after SUCCESS. Rings: drop or two sprite frames. |
| Teleporter calibration (mini-game)<br>`scenes/rooms/Moon/TeleporterMiniGame/TeleporterMiniGame.tscn` | **special** | knob, retry/quit | - | G: SPACE_STATION_TELEPORTER_STATUS (w) | 405 | Moon with small idle orbit, crosshair with random drift, scan lines, knob | 0 | Own screen. 30 s. Crosshair gets random impulses (8 to 10 px/s every 0.5 to 1 s, max 25 px/s). Joystick pushes against the drift. Lock +20 %/s inside 13 px of the moon, -5 %/s outside; 100 % wins. Two sprites (crosshair, moon) plus a bar. |
| Unfinished room (red herring)<br>`scenes/rooms/SpaceStationFloor1/unfinished_room/unfinished_room.tscn` | **simple** | 9 | - | R: SKIP_INTRO (rw) | 484 | - | 0 | 9 objects, one intro text, no puzzle. A table, a toolbox, a broken screen, 4 barriers, a box. |
| Closet (red herring)<br>`scenes/rooms/SpaceStationFloor2/Closet/closet.tscn` | **simple** | 5 | - | R: SKIP_INTRO (rw) | 341 | - | 0 | No door in the original leads here (see open questions). 5 objects, the cabinet says "Nada.". |

## Chapter 4: Moon

5 rows, about 13,424 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| Moon teleporter<br>`scenes/rooms/Moon/MoonTeleporter/moon_teleporter.tscn` | **simple**<br>optional: animation | 8 | Crank (toolbox); 2 rocks | G: MOON_HAS_FOUND_NOTE (r)<br>R: MOON_HAS_FIXED_TELEPORTER (rw), SKIP_INTRO (rw) | 2,241 | Teleporter rings bob (tween); hum | 0 | Teleporter has 3 states (working, broken after the first use, repaired with the cool towel). Rocks: the player can carry only one at a time, so a single CARRY_ROCK flag works. |
| Moon party area<br>`scenes/rooms/Moon/MoonPartyArea/moon_party_area.tscn` | **simple**<br>optional: animation, wait or shake | 12 | Glass of Space Cola (dispenser); 2 small rocks | G: MOON_DJ_STATUS (rw), MOON_FOUND_CRATER_CRACK (r)<br>R: SKIP_INTRO (rw) | 3,397 | DJ bot (2 sprites, idle and working); screen shake when the volume goes to 11 | 0 | MOON_DJ_STATUS has 4 values (disabled, tried, low volume, max volume): 2 flags. The shake can be a short border colour flash. Music is a sound issue (milestone 7). |
| Moon storage tunnel<br>`scenes/rooms/Moon/MoonStorageTunnel/moon_storage_tunnel.tscn` | **simple** | 12 | 2 rocks | G: MOON_HAS_FOUND_NOTE (w)<br>R: SKIP_INTRO (rw) | 1,998 | - | 0 | Inspecting the table sets MOON_HAS_FOUND_NOTE and speaks 11 lines. The crank on the skeleton makes a door appear. 12 objects (barrels, fungus, trash only have texts). |
| Moon secret cave 1 (crater)<br>`scenes/rooms/Moon/MoonSecretCave/moon_secret_cave.tscn` | **engine**: counter, screen effect<br>optional: animation | 10 | Fungus; empty glass back; 2 rocks | G: MOON_DJ_STATUS (r), MOON_FOUND_CRATER_CRACK (w), MOON_SAUNA_BLUR_ENABLED (rw)<br>R: FUNGUS_IS_ON_CRATER (rw), SAUNA_ROCKS (rw), SKIP_INTRO (rw) | 3,692 | Steam over the active and filled crater | 0 | Crater has 4 visuals (inactive, active, filled, plus steam). SAUNA_ROCKS counts 0..4 (4 flags or a counter). The "high" blur overlay is a full-screen effect (here and in cave 2): try a colour or dither change. Most texts of the game per object (3.7 KB). |
| Moon secret cave 2 (Lunolotl)<br>`scenes/rooms/Moon/MoonSecretCave2/moon_secret_cave2.tscn` | **engine**: death screen, screen effect<br>optional: animation | 7 | Cool towel (crafted at the puddle); 1 rock | G: MOON_SAUNA_BLUR_ENABLED (r)<br>R: HAS_EXPLAINED_HIGH_LUNOLOTL (rw), SKIP_INTRO (rw) | 2,096 | Lunolotl (normal, and a high version bobbing), puddle | 3 | Three deaths: touch the puddle, use the crank on it, or leave after feeding the Lunolotl any item (the item is hidden until retry). The retry state must contain the hidden item. A static creature with two variants is enough. |

## Chapter 5: Back on Orbital Station E-17

4 rows, about 10,639 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| VR deck<br>`scenes/rooms/SpaceStationFloor3/VRDeck/vrdeck.tscn` | **engine**: player hat sprite, item test | 5 | Empty gummy bag comes back here | G: PLAYER_WEARS_TIN_FOIL_HAT (rw), VR_VISIT_COUNTER (w)<br>R: SKIP_INTRO (rw) | 1,181 | Player wears the bag on the head (icon sprite) | 0 | Using the bag on the VR device sets PLAYER_WEARS_TIN_FOIL_HAT. The player sprite then needs a hat variant (also in the two VR rooms). Coming back with the pixel and the hat removes the hat and fixes the terminal. |
| Chomp-Champ VR<br>`scenes/rooms/SpaceStationFloor3/ChompChampVR/ChompChampVR.tscn` | **engine**: death screen, player hat sprite, counter | 2 | Glitchy pixel | G: PLAYER_WEARS_TIN_FOIL_HAT (r), VR_VISIT_COUNTER (rw)<br>R: SKIP_INTRO (rw) | 861 | - | 1 | Second entry without the hat is a death, and its retry goes to the VR deck, not to the room entry (custom retry target). VR_VISIT_COUNTER is 0 or 1 here. |
| Orbital Invaders VR<br>`scenes/rooms/SpaceStationFloor3/OrbitalInvadersVR/OribtalInvadersVR.tscn` | **engine**: player hat sprite | 1 | - | G: PLAYER_WEARS_TIN_FOIL_HAT (r) | 268 | - | 0 | One exit button: with the hat it leaves to the VR deck, without it back to Chomp-Champ. |
| Crew galley<br>`scenes/rooms/SpaceStationFloor3/CrewGalley/crew_galley.tscn` | **engine**: item test, counter<br>optional: wait or shake, animation | 21 | Manual; flip phone; HazMat sandwich barrel; sandwich (after the third purge) | R: HAS_CHECKED_RADIOACTIVE_WASTE (rw), HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE (rw), INTAKE_EJECT_COUNTER (rw), KNOWS_DIP_SWITCH_COMBO (rw), SKIP_INTRO (rw) | 8,329 | Fan on the power supply, steam on the barrel, sandwich drops out of the machine (0.8 s tween) | 0 | Longest puzzle chain (8.3 KB of text, 101 strings). Coffee machine has 6 visual states, and 14 of 21 objects swap. 3 item tests (manual, sandwich) plus eject counter 0..3. The phone call ends the game (go to the end kitchen). |

## Chapter 6: Back home

1 row, about 1,066 bytes of text.

| Room (Godot path) | Category | Objects | Items found | Flags read/written | Text (bytes) | Animations/NPCs | Deaths | Simplification |
|---|---|---|---|---|---|---|---|---|
| The end: kitchen<br>`scenes/rooms/TheEnd/kitchen/theend_kitchen.tscn` | **simple**: clear inventory<br>optional: animation | 10 | - | - | 1,066 | Steam over the coffee | 0 | Inventory is cleared on entry. Three clicks swap the table picture (sandwich + coffee, coffee, empty) and then the game returns to the title. 10 objects. The scene to credits link is missing (see open questions). |
## Engine features needed

Order: by the number of rooms that need the feature. "Rooms" counts rooms where I judged the feature necessary, "optional" counts rooms where it is only cosmetic. The issue numbers are from milestone 1 ("1 Engine for the full game").

| # | Feature | Rooms | Required? | Issue |
|---|---|---|---|---|
| 1 | First-visit text per room (`SKIP_INTRO`) | 24 rooms (every room with `say_room_introduction`: Office, Hangar, Waste processing, Power core, Power core dark, Personal pod, Control room, Unfinished room, Closet, Crew bathroom, Dormitory, Recreation room, Master cabin, Main aisle 3, Station teleporter, VR deck, Chomp-Champ, Galley, Moon teleporter, party area, storage tunnel, caves 1 and 2, Reception) | Optional text, but it costs 24 flag bits. Can be dropped from chapter codes. | #9 |
| 2 | Animated room elements (blinking lights, steam, fans, bobbing rings) | 15 rooms (Living room, Kitchen, Waste processing, Power core, Control room, Dormitory, Crew bathroom, Reception, Station teleporter, Moon teleporter, party area, caves 1 and 2, Galley, End kitchen) | Optional. Nothing in the logic depends on it. | #14 |
| 3 | Item test in scripts ("IF has item") | 12 rooms call `has_inventory_item`: Garage (4 checks), Office, Recreation room, Mess hall, VR deck, Galley (3), Moon teleporter, party area, storage tunnel, cave 1 (rocks), plus the icicle check in Main aisle 2 and Reception. Needed in 7 (Garage, Main aisle 2, Recreation room, Mess hall, Reception, VR deck, Galley). The rest can use a flag. | Needed in 7 rooms. A flag set at pick-up works for the others. | #9 |
| 4 | Death screen and retry | 10 rooms, 13 messages: Living room 1, Dark garage 1, Hangar 1, Waste processing 1, Dark power core 1, Hot water 1, Reception 2, Cave 2 3, Chomp-Champ 1, Asteroid flight 1 | Required (the messages are part of the humour). Retry restores the state from room entry. Chomp-Champ retries into the VR deck, and the asteroid game restarts itself. | #11 |
| 5 | Counters and multi-step state | 8 rooms: Dark power core (3 tries), Main aisle 2 and Reception (icicle melts in 3 entries), Recreation room (5 books), Mess hall (7 snacks), Cave 1 (4 rocks), Chomp-Champ (visit count), Galley (3 purges). Also the 5-step form A38 in Reception and the 3-slot plant state in the Power core. | Required in practice. Unary flags work for counters of up to 4, but 7 snacks and 5 books would burn flags. | #9 |
| 6 | Persistent state for the whole game | All rooms. The engine has 64 flag bytes (`FLAGS` at $BE80). The game needs about 24 global + 31 room + 24 first-visit + up to 109 visibility flags (see "Global state"). Inventory needs 35 kinds (11 slots shown). | Required. | #9 |
| 7 | Moving or animated NPC | 1 moving NPC (vacuum bot in Waste processing). 4 more NPCs only change state: Jerrick (Dormitory), Lunolotl (cave 2), DJ bot (party area), secretary robot (Reception). | The bot is required for the puzzle. The others can be static variants. | #13 |
| 8 | Player hat sprite (gummy bag on the head) | 3 rooms: VR deck, Chomp-Champ, Orbital Invaders | Required for the VR puzzle to read well. Needs one extra sprite or a second player variant (art in #4). | #13 (sprite budget), #4 |
| 9 | Wait, shake, tween in scripts | 3 rooms: Bathroom (5 s wait), party area (screen shake), Galley (sandwich drops 40 px in 0.8 s). The Craptcha start also animates. | Optional. All three can be replaced by plain SAY lines. | #12 |
| 10 | Screen effect "high" (sauna blur) | 2 rooms: caves 1 and 2 (a full-screen blur sprite when MOON_SAUNA_BLUR_ENABLED is on) | Optional. A colour or dither change is enough. | #14 |
| 11 | Room without picture | 2 rooms: Dark garage, Dark power core (black screen, only clickable named objects) | Required to save banks. Needs a "no bitmap" room type in the memory map. | #7 |
| 12 | Clear inventory and refill | 3 places: arrival after the flight (clear), Hangar (give 4 items), End kitchen (clear) | Small VM ops. | #9, #12 |
| 13 | More than 32 objects in a room | 1 room: Waste processing has 33 (the object table has 32 slots). | Solved by merging trash piles. | #7 |
| 14 | Identical items | Power core: 3 plant objects with one icon. Moon: 9 rock objects with one icon, carried one at a time. | One item type with a count, or a single flag for the rocks. | #9 |
| 15 | Many cell patches in one room | Crew bathroom (17 swaps), Galley (14), Power core (8), Security lock (6), Cave 1 (5) | Check the patch buffer size. | #7, #14 |
| 16 | Elevator | 3 rooms: Main aisle 1, Main aisle 2, Reception. They are plain room objects (stuck or fixed variant, one or two buttons, a level number plate) and a GOROOM. There is no floor selection UI. The only rules are POWER_CORE_FIXED and the icicle tick. | No engine work. Issue #15 can become a script task for the three rooms. | #15 |
| 17 | Mini-games (own screens) | 6: CRAPTCHA, Asteroid flight, Vacuum bot terminal, Space-Wrex, Hot water, Teleporter calibration | Each is its own issue. | #28, #30, #39, #44, #47, #56 |

Notes on the order:

- Death screen and retry (#11) and persistent state (#9) block the most rooms in the first chapters: Living room and Dark garage in chapter 1, and 8 more rooms later.
- Animation (#14) touches many rooms but blocks none. It can come last in milestone 1.
- The original has no scripted walking, no dialog trees and no timed events except the bathroom wait. So #12 can stay small: "wait N frames" and "shake" at most.
- A moving NPC (#13) is needed once (vacuum bot). The player already uses 4 of 8 sprites, so the bot takes 2 more (hires outline + body); the hat sprite needs its own slot while the player is in the VR rooms (no bot there).

## Items

There are 35 kinds of inventory items (34 different icon files in `assets/icons` and `assets/objects`). In the original the inventory has no limit. Along the walkthrough the player carries at most 10 items at once (counted by hand, just before the icicle is used in Reception). A player who takes things in another order can carry more than the 11 visible slots.

| Item | Icon file | Found | Used |
|---|---|---|---|
| Badge | `icon_badge.png` | Bedroom bed (after the nightstand); returned in the Hangar | Reception: card reader and robot. Galley: coffee machine lid. Garage: needed to leave |
| Coffee mug | `icon_coffee_mug.png` | Kitchen table; returned in the Hangar | Medical bay lever (drunk). Garage: needed to leave |
| Chuck, the plant (3 objects: Chuck, Chuck the second, Chuck clone) | `icon_plant_in_pot.png` | Bedroom; power core reactor 2; clone at the Xorox in the personal pod | Xorox (clone); power core reactors. Garage: the original Chuck is needed to leave |
| Towel | `icon_towel.png` | Bathroom hook; returned in the Hangar | Moon cave 2 puddle (becomes the cool towel). Garage: needed to leave |
| Electric wire | `icon_wire.png` | Living room cardboard box | Dark garage fuse box |
| Navigation disk | `icon_floppy_old.png` | Garage car (Teslol) | Office computer (update), then back into the car |
| Garage door PIN | `icon_pin.png` | Office whiteboard (after the pin pad was used) | Garage pin pad |
| Old rubber ball | `icon_rubber_ball.png` | Waste processing trash (bot disabled) | Dormitory: Jerrick cuts it in halves |
| Lever arm | `icon_lever_arm.png` | Medical bay lever (after the coffee) | Dormitory: with the ball halves it becomes the plunger |
| Pümpel 3000 (plunger) | `icon_plunger.png` | Dormitory (crafted) | Crew bathroom, two toilets; breaks after the second |
| Paperclip (Clippy) | `icon_clip.png` | Crew bathroom drain grate | Galley coffee machine DIP switches |
| Empty glass | `object_glass.png` | Medical bay equipment | Mess hall or Moon party dispenser; Moon crater (no effect) |
| Glass of Space Cola | `object_glass_full.png` | Mess hall or Moon party dispenser | Moon cave 1 crater (twice: reveals the crack, then the sauna steam) |
| Retro Gamer magazine | `icon_magazine.png` | Recreation room bookshelf (5th click) | Personal pod chair (read it); reception laser barrier (consumed) |
| Some magazine (4 temporary copies) | `icon_book.png` | Recreation room bookshelf (clicks 1 to 4) | Returned automatically |
| N.A.S.A. medal | `icon_medal.png` | Won in the Space-Wrex game | Reception robot (second proof) |
| Note "ASTRAL BODY" | `icon_note_astral_body.png` | Dormitory cabinet | Security console, step 1 (something you know) |
| Zero-Gummies | `icon_gummibear.png` | Mess hall vending machine (7th click) | Commander cabin computer (mold of the fingerprint) |
| Empty Zero-Gummies bag | `icon_gummibear_torn_open.png` | Result of the mold in the Commander cabin | VR deck device (worn as hat) |
| Uniform | `object_uniform_pickup.png` | Commander cabin | Moon party DJ bot (coat hook as antenna) |
| Portrait of the Commander | `icon_portrait.png` | Commander cabin (after the security console was seen) | Reception robot |
| Fingerprint (mold) | `icon_finger.png` | Commander cabin computer + gummies | Security console, step 2 |
| Key card | `icon_keycard.png` | Reception robot (after portrait and medal) | Security console, step 3 |
| Icicle | `icon_icicle.png` | Mess hall fridge (melts after 3 entries of the level 2 aisle or reception) | Reception punch card machine |
| Punch card template | `icon_punchcard.png` | Reception shelf | Reception punch card machine |
| Punch card form A38 | `icon_punchcard_a38.png` | Reception punch card machine | Reception robot |
| Crank | `object_crank.png` | Moon teleporter toolbox (after the first teleport breaks it) | Moon skeleton; galley power supply (ends the game) |
| Rock (9 objects, 4 needed, one carried at a time) | `object_rock.png` | Moon: teleporter 2, storage tunnel 2, cave 1 2, cave 2 1, party area 2 | Moon cave 1 crater |
| Fungus | `object_fungus2.png` | Moon cave 1 | Moon cave 1 crater (once it is a sauna) |
| Cool towel | `icon_towel_frozen.png` | Moon cave 2 puddle (towel dipped) | Moon teleporter |
| Glitchy pixel | `icon_pixel.png` | Chomp-Champ VR | Main aisle level 3 biometric scanner |
| Olivitto manual | `icon_book.png` | Galley cabinet | Galley coffee machine (twice) |
| Flip phone | `icon_phone.png` | Galley storage shelf | Galley door (phone call to the robot) |
| Sandwich in HazMat container | `icon_radioactive_waste.png` | Galley barrel | Galley coffee machine |
| Cosmo-Blue sandwich | `icon_sandwich.png` | Galley (third purge of the machine) | Ends the game (the end kitchen table) |

Objects with item scenes that are never used: `key.tscn` and `wire.tscn` in `scenes/room_objects`.

## Global state

Counted from all `.gd` files.

| Kind | Count | Bits (estimate) |
|---|---|---|
| Global memory keys (without `GAME_LANGUAGE`) | 24 | About 29: 16 booleans, 5 enums, 2 counters; `LUNARLANDER_HISCORE` is a number (about 15 bits if kept) |
| Room memory keys | 31 plus `SKIP_INTRO` | About 41: 21 booleans, 8 counters or enums (badge 2, books 3, A38 3, purge 2, Jerrick 1, plants 3, rocks 3, snacks 3) |
| First-visit flag (`SKIP_INTRO`) | 24 rooms (25th use: asteroid game retry) | 24 |
| Objects that change visibility (`is_in_scene`) | 109 objects, many in pairs (stuck lever and snapped lever) | 65 to 109, say 90 |
| Inventory | 35 kinds | 35 as a set (order is not important), or 66 as 11 slots of 6 bits |
| Room | about 45 rooms | 6 |
| **Total for a full save** | | **about 225 bits, about 28 bytes** |

The original saves one JSON file per room and a global file on every room entry. The room object memory stores `is_in_scene` and `can_move` for every object of every visited room, which is much more than the game needs.

What this means for the chapter codes (#10):

- A code that holds the full state would need about 225 bits. In base 32 that is 45 characters. That is too long to type.
- Codes sit at fixed points, so most of the state is implied. For example, when the power is back (elevator works), these are always true: Chuck planted twice, the clone made, the bot not yet disabled, the magazine not yet found. At the "science section open" gate the inventory is nearly fixed too. The code mainly needs the checkpoint number plus a few bits for free choices (empty or full glass, rocks already carried, first-visit texts). I estimate 16 to 32 bits plus a checksum, so 6 to 10 characters.
- Candidate gates (suggestion, to be confirmed in #10): 1 after the departure from home (inventory is exactly badge, mug, Chuck, towel), 2 power restored and elevator working, 3 science section open (security lock passed), 4 arrival on the Moon, 5 back on the station with the sandwich note found. The Hangar already restores exactly the 4 items, so chapters 2 and 3 can share a code.
- The original autosaves on every room entry and "Retry" returns to it. On the C64 that becomes a RAM snapshot taken on room entry (flags, room state, inventory), not a code. Its size is the same estimate (about 28 bytes).

## Answers from René (2026-12-17)

**Rule for every puzzle:** puzzles must behave exactly like the original. René worked hard to avoid deadlocks. How it is implemented on the C64 does not matter.

1. **Closet:** leave it out. It is unreachable in the original.
2. **Elevator "up" in Reception:** a short text, "The elevator does not go higher." (Claude's decision.)
3. **Control room hint:** behave like the original. The room flag that is never set can go; the global flag checks stay.
4. **Credits:** like the original, no credits screen. The ending returns to the title. The OSS version already replaced all assets that need attribution, and the port does not use the Cozette font.
5. **Chuck items:** free to implement as long as the puzzle behaves the same.
6. **Inventory limit:** the bar scrolls; picking up is never blocked, because a block could create a deadlock. (Claude's decision.)
7. **Third hot water jet:** two jets, as in the scene. (Claude's decision.)
8. **Magazine in Reception:** keep the dependency on the vacuum bot, as in the original.
9. **Retry targets:** keep all three special cases, as in the original.
10. **First-visit texts:** not stored in chapter codes; they may show again after entering a code. (Claude's decision.)
11. **Space-Wrex hiscore:** RAM only, not in codes. (Claude's decision.)
12. **Station layout:** PLAN.md now counts 43 scenes from this file.

### Original questions



1. **Closet.** No door in the original leads to the closet (nothing links to `Closet`; its only door goes back to the recreation room). Is it unreachable on purpose? I plan to port it as a room that cannot be reached. If you want it reachable, I need a door in the recreation room or the aisle.
2. **Elevator button "up" in Reception.** It calls `go_to_room_in_other_level("SpaceStationFloor4", "MainAisleFloor5")`, and no such level exists. What should happen on the C64? I suggest the text "The elevator does not go higher."
3. **Control room hint.** `control_room.gd` reads `READ_ABOUT_KINAMO_CHEAT_CODE` from room memory, but the Personal pod sets it in global memory. So the line "I have a hint for a KINAMO cheat code" can never appear when using the terminal directly. Using the magazine on the terminal (global check) works. Do you want the global flag used in both places?
4. **Credits.** `scenes/credits/credits.tscn` (a scrolling line with Jerrick sprites by bluecarrot16 and AntumDeluge CC BY 3.0, Cozette font, "Cyber Time" by VEXED CC BY 4.0, a 1541 recording by Oliver Dorn CC BY 4.0) is not instanced anywhere in the code. The ending goes straight back to the main menu. What should the C64 credits show, and may I reuse the cat sprite look? The attribution would have to be kept.
5. **Chuck items.** The game has three plant objects with the same icon. The garage only checks the original (`ChuckThePlant1`). May I merge them into one item with a count (0 to 3)? It makes the reactor puzzle much simpler.
6. **Inventory limit.** The original has no limit and can hold more than 11 items if you collect early (the intended path peaks at 10). Should the C64 scroll the bar, or should the port check the limit and, if needed, block extra pick-ups?
7. **Third hot water jet.** The script handles `WaterJet3` and `ShowerFixed1`, and the scene has a start marker for a 3rd jet, but only two jets exist. I plan two jets. Is that right?
8. **Hidden dependency in Reception.** The magazine only distracts the secretary when the vacuum bot has been disabled (`VACCUMBOT_STATE` = IDLING). Otherwise the player gets a text and keeps it. I will keep that. Is it intended as a guard against wrong order?
9. **Retry targets.** Retry normally restores the room entry. In Chomp-Champ it goes to the VR deck, and in the asteroid game it restarts the flight. In cave 2, after feeding the Lunolotl, the player loses an item and dies on leaving; retry gives it back. I plan to keep all three. OK?
10. **First-visit texts.** There are 24. Should they show again after entering a chapter code? That saves 24 bits in the code but shows some texts twice.
11. **Hiscore of Space-Wrex.** `LUNARLANDER_HISCORE` is stored globally. I suggest keeping it in RAM only and not in the codes.
12. **Station layout.** The PLAN.md count says floor 1 has 9 rooms and floor 3 has 8. In the project I count 10 on floor 1 (including the aisle "Aisle1" and the bot terminal) and 9 on floor 3 (including the calibration mini-game). The total of 43 scenes does not change. Nothing to decide, just so the issues match.

Puzzle logic I could not follow: none. The DIP switch text mentions "switches 1, 4, and 256", but the game does not show switches, so the number is only flavour text. The hidden state rules (order of notes, portrait and medal; magazine and bot) are listed above or in the room tables.