# Changes to the Godot project for the C64

Every change to a scene or asset in this copy, compared with the original (`efd00b9`). See CLAUDE.md, "Changing a room for the C64".

| Scene | Change | Why |
|---|---|---|
| `scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | Floor filled to a rectangle (x -8..0, y 6..13), walls replaced by two straight walls behind it, NavigationMainframe moved one tile back (map y -1) and WasteProcessingMainframe one tile right (map x +1) so both stand at the wall again, walk area rebaked from the rectangle. | The jagged walls around the mainframe niches read badly in C64 colours (René's review). |
| `scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | `WasteProcessingMainframe` no longer plays its animation but stands still on a frame with a lamp lit; new object `WasteProcessingMainframeOff` in the same place, without the lamp and with the original's text for the disabled cleaning bot. | The C64 shows a still picture: the lamp is on while the cleaning bot works and off afterwards (#38). |
| `assets/objects/object_mainframe_{1,2,3,rotated_1,rotated_2,rotated_3}.png` | The two vertical black lines on the narrow side face are painted over with the face colour. | They turned into noise in the multicolor conversion (René's review). |
| `scenes/rooms/HomeOnPlanetEarth/garage/garage.tscn` | Navigation polygon baked from its own outline (`tscn.py bake`); the scene had only the outline. | Without the baked polygons the build finds no walk area. The original game bakes at run time; the walk area is the same. |
| `scenes/rooms/HomeOnPlanetEarth/{bedroom/bedroom,living_room/living_room}.tscn` | `inspect_message` of Chuck and of the phone replaced by the English text of 1.2.0. | The C64 build takes its texts from the scenes and does not read `translations.csv`, so typos and older wording showed up (#92). |
| `scenes/rooms/HomeOnPlanetEarth/bedroom/bedroom.tscn` | Chuck's `inspect_message` says "some mansion owned by a maniac" again, not the text of 1.2.0. | René wants his Maniac Mansion joke back; he had not removed it himself. |
| `scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.tscn` | The "Please be patient" box moved by 6 and 4 pixels onto the 8x8 grid, its side borders 2 pixels wide, its label hidden. | The box is drawn as cells of the multicolor picture; the label is shown as sprites (`art/text/please_be_patient.txt`, redrawn in capitals as two centred lines). |
| `scenes/rooms/SpaceStationFloor1/hangar/hangar.tscn` | `inspect_message` of the three cabinets: "cupboards" instead of "cuboards", as in the English text of 1.2.0. Navigation polygon rebaked from its own outline (`tscn.py bake`). | Texts: see bedroom and living room. The stored polygon was old: the player could stand in the left cabinet. The original game bakes at run time; the walk area is the same as there. |
| `scenes/rooms/SpaceStationFloor1/hangar/hangar.tscn` | Door to the aisle moved 3 pixels down; its marker and collider stay where they were. | A strip of floor showed under the door (seen by René). |
| Station rooms (#106): the scenes under `scenes/rooms/SpaceStationFloor{1,2,3}/` except hangar, closet, lunar lander, VR games, code terminal and dark power core | Navigation polygons rebaked from their own outlines (`tscn.py bake`); objects that are not in the scene have no collider, and the bake follows the script's `shown` / `hidden` objects. | The stored polygons were old; the original bakes at run time. |
| The same scenes | `inspect_message` and `display_name` replaced by the English text of 1.2.0 where they differed (typos, "Jerrick, the cat", "arcade cabinet", "punch card form template", "habitat maintenance mainframe"). | The C64 build takes its texts from the scenes. |
| `scenes/rooms/SpaceStationFloor2/MessHall/mess_hall.tscn` | Fridge moved by (-2, 9) pixels: out of the wall, flush beside the vending machine; its collider mirrored to where the fridge is drawn. | It stood inside the wall, half behind the vending machine (seen by René). |
| `main_aisle_floor1.tscn`, `main_aisle_floor2.tscn`, `reception.tscn` | The elevator buttons without a `display_name` are named "'UP' button" / "'DOWN' button", after the original's line "I should use the 'UP' and 'DOWN' buttons to move to a different floor." | The original shows "[NO DISPLAY NAME]" for them; the C64 would show the node name. |

The puzzle of the power core (`scenes/rooms/SpaceStationFloor1/power_core/`, #35) is changed by René's decision; the scene is not, the C64 logic is in `scripts/station1.py`. It keeps the inventory at 12 items at most (#77) and removes a pointless death:

- Original: any plant goes into any empty reactor, and every plant can be taken out again. Taking the last one leads to the dark power core and to death.
- C64: Chuck only goes into reactor 1, his clone only into reactor 3. The plant in reactor 2 cannot be taken ("Better leave it there. I don't want to shut down the station's last running reactor."; once another reactor runs too, only the first sentence).
- Chuck comes out of reactor 1 again only while there is no clone, so that he can still be cloned. A click on reactor 2 does the same then ("I'll just take Chuck again, he's practically his twin."). Once the clone exists, the plants stay ("Better leave it there.").
- New line for a plant on the wrong empty reactor: "This plant belongs in the other empty reactor."
- The dark power core (`power_core_dark`, #36) is dropped: it can no longer be reached.

The asteroid flight (`scenes/rooms/SpaceFlight/`, #30) changes nothing in the scene: `tools/spaceflight_gfx.py` converts `assets/asteroids/*.png` and `object_shuttle_top_view.png` for the C64 (asteroids with double-wide pixels; the road's edges on the character grid, 5 pixels further left and 2 further right; the black lines inside the shuttle red). The positions of the asteroids were converted once into `src/minigames/spaceflight.tune`; the last nine come earlier there, because the original's end is mostly empty road.

The cleaning bot (`scenes/rooms/SpaceStationFloor1/waste_processing/`, #34) changes nothing in the scene; `tools/npcspr.py` converts `assets/vacuumbot/vacuumbot.png`. What differs from the original:

- The hunt begins when the player moves, not with any click in the room. So the line "Maybe I'll leave it alone. That robot's giving off some serious 'stay back' vibes." can really be read; in the original the click for it already starts the hunt.
- The white light of its eye is light red, the grey specks of dust are left out, and the player's hands are light red in this room (sprite colours).
- The running vacuum cleaner makes no sound.
- Four piles that nobody can see separately are only part of the picture (`decoration`), and a space before the name "miscellaneous trash" is dropped.

The third puzzle chain of the station (medical bay, mess hall, dormitory and crew bathroom, #45 to #49, #96) changes one thing in the scenes: the dormitory has a second object `JerrickCabinetSleeping`, a copy of `JerrickCabinet` with the animation `sleeping`, which replaces it once Jerrick is asleep. What differs from the original:

- The water jets are cyan sprites without black outline and three pixels shorter. They are always in front of the picture; where they start, the part behind the sink is left out.
- The jets are more forgiving: a hit needs the middle of the jet and the middle of the player (`tools/waterjets.py`). With the original's collision shapes René found the way too hard; the speeds are the original's.
- The drip of a jet that starts again only plays when no other sound does (one voice for all effects).
- Jerrick does not move. The open source version already draws him with one single pose for all four animations (`THIRD_PARTY_NOTICES.md`); his hissing and playing are the sounds and texts. Asleep he has a picture of his own, drawn by Claude for the C64 (`art/objects/src/cat_sleeping.txt`). His other picture is drawn again with a black outline for the wide C64 pixels (`art/objects/src/cat.txt`, after `assets/cat.png`; credits in `THIRD_PARTY_NOTICES.md`).
- The "Pümpel 3000" can be built as soon as the player has the lever arm and the ball halves. In the original the crew bathroom has to be seen first ("Why would I want to do this?"); René dropped that.
- "Here Jerrick, a toy for you!" has to be clicked away before he sleeps, as every text here.
- The glass in the bar is drawn after `assets/objects/object_glass.png` and `object_glass_full.png` (`art/icons/src/icon_glass*.txt`).

The commander's cabin and Space-Wrex (#42, #44, #50, #97):

- `scenes/rooms/SpaceStationFloor2/RecreationRoom/recreation_room.tscn` has a new object `NasaMedal` outside the picture (`is_in_scene` off). In the original the medal belongs to the scene of the mini-game, which is no room on the C64; the recreation room hands it out on the return from the game.
- The uniform in the bar is drawn for the C64 (`art/icons/src/icon_uniform.txt`).
- Space-Wrex (`LunarLander/`) changes nothing in the scene. `tools/spacewrex_gfx.py` converts `assets/lunarlander/*.png`: the picture is 160 instead of 164 pixels wide, the lattice of the tower is black on the colour of the ground without its light grey, the platform is not light red, and the buttons have no black edge. The rocket's flame is white all over.
- It is played with the joystick instead of three buttons, so the main engine and the steering can run together; each uses fuel. RUN/STOP stops the game for Retry and Quit. The physics runs 50 instead of 60 times a second with the same speeds. The engine burns 56 instead of 60 percent of the fuel per second (René found the medal a little too hard to win).
- Own wording there: "Use joystick to steer rocket." and the two lines about the controls below it, "Press fire to start!" for "Tap to start!", "Paused. Up: back to the flight.", the words "Retry" and "Quit" beside the buttons, and "RUN/STOP" below Quit.
- A landing makes a sound of its own; the original is silent there.

The reception and the security lock (`scenes/rooms/SpaceStationFloor3/`, #53, #54, #98, #100):

- `reception.tscn`: the walk area is baked with the laser barrier in the way (the build bakes it a second time without it). The collider of the punch card machine is smaller (radius 9 instead of 12.5): the gap between it and the desk was only 5 pixels high, too narrow for the 4 x 4 cells of the C64, and nobody would have got behind the desk to the shelf.
- The shelf and the punch card machine cannot be clicked from the other side of the barrier; a click there does nothing.
- Distracting the robot does not melt the icicle. The original runs its ENTER code again at that moment (`reception.gd:148`), which counts the icicle down although nobody entered the room.
- The secretary robot and the laser beams keep their two frames each. The distracted robot sits still.
- The scene has no 'UP' button; the original's code for one is not ported.
- The four consoles of the lock are one object on the C64, with the pictures of the others on top.
- Drawn again for the wide pixels after the originals (`art/objects/src/`): the console in its four states (numbers in the boxes, a red or green key), the punch card machine, the storage furniture (also in the commander's cabin and the galley), the robot (a face with eyes); and the key card in the bar (`art/icons/src/icon_keycard.txt`).
- The punch card machine makes one short sound for the whole card (`PUNCH` in `src/sfx/effects.sfx`).
- Backticks in the texts (`A38`) are shown as apostrophes, the C64 font has none.

The main aisle and the teleporter (`scenes/rooms/SpaceStationFloor3/`, #52, #55, #56, #101, #103):

- Nothing is changed in the scenes. The biometric scanner is drawn again for the wide pixels (`art/objects/fixed/object_biometric_scanner*.png`): a sad face while it is locked, a smile when it is unlocked, as in the original, without the side of the box.
- The running teleporter shows two pictures in turns. Its hum fades after three seconds (`POWERON` in `src/sfx/effects.sfx`) instead of going on for ever, because a footstep or any other effect would cut it off. Switching it off is silent.
- The aisle's doors to galley and VR deck are answered when the player has walked there, as every click in the C64 version.
- After "Moon, here I come!" the page with the code of the Moon is shown before the arrival.
- The calibration (`Moon/TeleporterMiniGame/`) is played with the joystick instead of dragging the knob with the mouse, so there are eight directions, always with full force. The physics runs 50 times a second with the original's numbers. The Moon has two colours, the lines are white and light blue, green on the Moon.
- The original's Quit button is there; RUN/STOP presses it, so the key stands below it.
- Own wording there: "The joystick allows me to move the crosshair.", "Press fire to start." for "Tap to start.", "RUN/STOP" below "Quit".

The VR deck, its two VR rooms and the crew galley (`scenes/rooms/SpaceStationFloor3/`, #64 to #67, #101):

- Nothing is changed in the scenes, and there is no wording of our own.
- The tin foil hat is drawn into the player's sprites, in light blue. It covers all his hair, because an upper body has only three colours here, and his hands are light red as long as he wears it.
- The exit buttons of the VR rooms are clicked where they are seen; the click area of the original lies a little below the picture.
- The five coffee machines of the original are one object on the C64, with the pictures of the later states on top. So are the texts and what each item does.
- The sandwich lies on the floor at once instead of falling out of the machine.
- The fan of the power supply and the smell of the barrel show two pictures in turns, the fan slower than in the original.
- Sounds that the original plays at the same time are one effect (`CANOPEN`, `EJECT` in `src/sfx/effects.sfx`); the breaking metal is the sound `SNAP`.
- The crank in the bar is drawn for the C64 (`art/icons/src/icon_crank.txt`).

The kitchen of the ending (`scenes/rooms/TheEnd/kitchen/`, #68):

- The sandwich on the table is a texture of its own, `assets/objects/object_sandwich_table.png` (the same picture as `icon_sandwich.png`, which the scene used), drawn for the C64 with a black outline (`art/objects/fixed/`, source `art/icons/src/object_sandwich_table.txt`): the converted icon was not recognisable on the table. Other rooms keep the icon.
- `DjBeats` (the original's `intro_timing.ogg`, autoplay) is the C64 title theme, as in the intro and the menu.
- The exit to the main menu has no transition effect.

The Moon (`scenes/rooms/Moon/`, #58 to #62, #102):

- `moon_secret_cave2.tscn`: the walk area is baked with the Lunolotl in the way. The original bakes it on entering the cave; the one saved in the scene led past the Lunolotl to the slush.
- `moon_secret_cave.tscn`: the two nodes "Steam" are named `SteamActive` and `SteamFilled`, so the build can tell them apart.
- `moon_party_area.tscn`, `moon_storage_tunnel.tscn`: two inspect texts are those of the English column of `translations.csv` ("making the Moon shake!", "secret entrance").
- The D.J.'s music is not ported. When he is fixed and when the player comes into his cave afterwards, two bars of a drum and a hi-hat play (`BEATS` in `src/sfx/effects.sfx`), a sound effect, not a tune. The hums of teleporter and speakers are left out, a footstep would cut them off.
- The steam that fills the caves is a dark grey background and a grid of dots over the picture, the player and the Lunolotl instead of a moving blur. The steam over the crater and the floating Lunolotl are sprites, the Lunolotl in one colour, moving up and down.
- When the volume goes to 11, the picture moves four pixels to and fro instead of the camera's random shaking.
- The doors of the caves make no sound, as in the original.
- Toolbox crank, empty glass, frozen towel: the scenes keep them parked outside the room. Here they are items only.
- Rock and fungus in the bar are drawn for the C64 (`art/icons/src/`).
- Own wording: only the titles of the two code pages, "On the Moon" and "Back on the station".

Object graphics that differ on purpose are in `art/objects/fixed/`: `object_small_round_table.png` has a white top instead of the blue one, because in the bathroom it looked like the blue towel was still there.
