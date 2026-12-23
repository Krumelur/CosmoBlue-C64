# Changes to the Godot project for the C64

Every change to a scene or asset in this copy, compared with the original (`efd00b9`). See CLAUDE.md, "Changing a room for the C64".

| Scene | Change | Why |
|---|---|---|
| `scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | Floor filled to a rectangle (x -8..0, y 6..13), walls replaced by two straight walls behind it, NavigationMainframe moved one tile back (map y -1) and WasteProcessingMainframe one tile right (map x +1) so both stand at the wall again, walk area rebaked from the rectangle. | The jagged walls around the mainframe niches read badly in C64 colours (René's review). |
| `assets/objects/object_mainframe_{1,2,3,rotated_1,rotated_2,rotated_3}.png` | The two vertical black lines on the narrow side face are painted over with the face colour. | They turned into noise in the multicolor conversion (René's review). |
| `scenes/rooms/HomeOnPlanetEarth/garage/garage.tscn` | Navigation polygon baked from its own outline (`tscn.py bake`); the scene had only the outline. | Without the baked polygons the build finds no walk area. The original game bakes at run time; the walk area is the same. |
| `scenes/rooms/HomeOnPlanetEarth/{bedroom/bedroom,living_room/living_room}.tscn` | `inspect_message` of Chuck and of the phone replaced by the English text of 1.2.0. | The C64 build takes its texts from the scenes and does not read `translations.csv`, so typos and older wording showed up (#92). |
| `scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.tscn` | The "Please be patient" box moved by 6 and 4 pixels onto the 8x8 grid, its side borders 2 pixels wide, its label hidden. | The box is drawn as cells of the multicolor picture; the label is shown as sprites (`art/text/please_be_patient.txt`, redrawn in capitals as two centred lines). |
| `scenes/rooms/SpaceStationFloor1/hangar/hangar.tscn` | `inspect_message` of the three cabinets: "cupboards" instead of "cuboards", as in the English text of 1.2.0. Navigation polygon rebaked from its own outline (`tscn.py bake`). | Texts: see bedroom and living room. The stored polygon was old: the player could stand in the left cabinet. The original game bakes at run time; the walk area is the same as there. |

The asteroid flight (`scenes/rooms/SpaceFlight/`, #30) changes nothing in the scene: `tools/spaceflight_gfx.py` converts `assets/asteroids/*.png` and `object_shuttle_top_view.png` for the C64 (asteroids with double-wide pixels; the road's edges on the character grid, 5 pixels further left and 2 further right; the black lines inside the shuttle red). The positions of the asteroids were converted once into `src/minigames/spaceflight.tune`; the last nine come earlier there, because the original's end is mostly empty road.

Object graphics that differ on purpose are in `art/objects/fixed/`: `object_small_round_table.png` has a white top instead of the blue one, because in the bathroom it looked like the blue towel was still there.
