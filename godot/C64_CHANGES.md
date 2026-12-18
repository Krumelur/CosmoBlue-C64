# Changes to the Godot project for the C64

Every change to a scene or asset in this copy, compared with the original (`efd00b9`). See CLAUDE.md, "Changing a room for the C64".

| Scene | Change | Why |
|---|---|---|
| `scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | Floor filled to a rectangle (x -8..0, y 6..13), walls replaced by two straight walls behind it, NavigationMainframe moved one tile back (map y -1) and WasteProcessingMainframe one tile right (map x +1) so both stand at the wall again, walk area rebaked from the rectangle. | The jagged walls around the mainframe niches read badly in C64 colours (René's review). |
| `assets/objects/object_mainframe_{1,2,3,rotated_1,rotated_2,rotated_3}.png` | The two vertical black lines on the narrow side face are painted over with the face colour. | They turned into noise in the multicolor conversion (René's review). |
| `scenes/rooms/HomeOnPlanetEarth/garage/garage.tscn` | Navigation polygon baked from its own outline (`tscn.py bake`); the scene had only the outline. | Without the baked polygons the build finds no walk area. The original game bakes at run time; the walk area is the same. |
