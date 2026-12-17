# Changes to the Godot scenes for the C64

Every change to a scene in this copy, compared with the original (`efd00b9`). See CLAUDE.md, "Changing a room for the C64".

| Scene | Change | Why |
|---|---|---|
| `scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn` | Floor filled to a rectangle (x -8..0, y 6..13), walls replaced by two straight walls behind it, NavigationMainframe moved one tile back (map y -1) and WasteProcessingMainframe one tile right (map x +1) so both stand at the wall again, walk area rebaked from the rectangle. | The jagged walls around the mainframe niches read badly in C64 colours (René's review). |
| `scenes/rooms/SpaceStationFloor3/ChompChampVR/ChompChampVR.tscn` | 1 floor cell: atlas tile (2,0) → (0,4). | A wrong tile in the scene data drew a dark "crack" through the figure. |
| `scenes/rooms/SpaceStationFloor3/OrbitalInvadersVR/OribtalInvadersVR.tscn` | 4 floor cells: atlas tile (4,0) → (3,4). | Same kind of wrong tile. |
