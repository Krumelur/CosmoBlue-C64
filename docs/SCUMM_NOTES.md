# What SCUMM on the C64 teaches us about memory

Ron Gilbert's SCUMM ran Maniac Mansion (1987, SCUMM version 0) and Zak McKracken on a stock C64, with 52 rooms from two floppy disk sides. This note collects how it saved memory and compares it with the Cosmo Blue 64 engine (issue #79). The facts come from the sources at the end, mostly from the commented disassembly *mm-explained*; numbers there are from the C64 Maniac Mansion.

## How SCUMM v0 stores things

**Rooms are character graphics, not bitmaps.** A room is a multicolor charset (up to 256 tiles of 8×8 pixels, decoded to $D800–$DFFF), a tile map, a colour map (one colour per cell, 0–7) and three shared background colours. Rooms are 17 rows high and 40 to 160 columns wide (they scroll). Each layer is compressed with a simple RLE whose stream starts with the four most common bytes, so runs of those cost one byte.

**Occlusion is a second charset.** A mask charset plus a mask map with one byte per cell give the foreground. The mask is per cell and static: whatever is foreground always covers the actors. Each sprite byte is ANDed with the mask byte of its row, expanded to multicolor pixel pairs.

**Walk areas are boxes.** A box is 5 bytes: left, right, top, bottom and an attribute with a slope code, so a box can be a trapezoid. Each box has a list of adjacent boxes (ended by $FF). The path search is a depth-first search over at most 16 boxes; actors then walk straight lines inside the boxes.

**Objects have global IDs.** An object has a 16-bit ID. A global table `object_attributes` is indexed by that ID and holds the state bits and the owner in 4 bits: $0F in a room, $0D limbo, 1–7 a kid. "Picked up" just means the owner changed; "removed from the room" is one bit. The per-room tables (position, size, walk-to point, graphics pointer, about 28 slots) only map the room's object index to the global ID. Game logic uses 256 global one-byte variables. There is no per-room memory.

**Text is inline.** Messages are inside the scripts (or at an offset from the script), plain bytes, no compression and no word dictionary. Object names are per object. Only verb and character names are global tables.

**Actors are sprites, with savings at draw time.** Only front, back and right views are stored. Facing left mirrors the data through a lookup table while plotting. One pixel of the face is added at plot time instead of being stored. Costumes are built from limbs and cels, so frames share parts.

**Resources are cached in a heap.** Rooms, costumes, scripts and sounds are loaded from disk into a heap with 4-byte block headers, best-fit allocation and compaction. Every resource has a lock bit and an age; when memory runs out, the oldest unlocked room, then unused costumes, sounds and scripts are evicted. Scripts are global or room-scoped. The rest of RAM is used to the last byte: even the stack page holds the decompressor.

## Our engine today

Measured on the prototype (two rooms, build of issue #6):

| Part of a room block | Living room | Kitchen |
|---|---|---|
| Texts | 3140 | 1616 |
| Bitmap, screen and colour RAM (LZ packed) | 2550 | 2101 |
| Object masks + hit masks | 1291 | 1086 |
| Objects, scripts, events, patches, walk grid, markers | 1050 | 794 |
| **Block in RAM** | **8031** | **5597** |

RAM is used like this: engine code and global data $0800–$35FF (11.5 KB, of which 5 KB player sprites), room block $4000–$8EFF (20 KB reserved), walk buffers $8F00–$B5FF (about 10 KB: walk map 3 KB, path map 3 KB, BFS queue 3.5 KB), then colour buffer, text buffer, tables, and the VIC area from $C000.

The cartridge changes the picture compared to SCUMM: flash is 1 MB and reading it is as fast as RAM. Saving flash space hardly matters. What matters is RAM, because the room in RAM, the engine, the mini-games and later the sound player have to share it.

## Ideas, compared

| # | Idea from SCUMM | Use for us | RAM saved | Cost |
|---|---|---|---|---|
| 1 | Global object IDs, all state in global tables (owner, state bits) | Yes, already decided: #78. Take over the owner field too: "in room / inventory / gone" per object instead of separate TAKEN_ flags | per-room state not needed; ~1 byte per object | small |
| 2 (#80) | Load only what the room needs (SCUMM reads a room's header first, then only the tables it needs) | Yes, and the cartridge makes it better: **texts stay in flash** and are copied to the text buffer only when they are shown. **Packed pictures** are copied to a scratch buffer only during the room change | texts (40–55 % of a block) and pictures (25–30 %): a block in RAM shrinks from 8 KB to about 2.5 KB | small–medium |
| 3 (#81) | Small walk data (boxes, DFS over ≤ 16 boxes) | Not the boxes: our isometric floors and the grid work well. But shrink the grid buffers: walk map and path map can share one byte per cell, and the BFS queue can be a small ring buffer | about 6 KB | small |
| 4 (#82) | Mirror the left view at draw time | Check whether the west frames of the original sprite sheet are the mirrored east frames. If yes, store only one of them. Checked: they are exact mirrors, but moving all frames to $8000 (#7) freed more with less code, so the mirroring is not needed for now | about 1.25 KB | small |
| 5 | Global vs. room scripts | Later: scripts used in several rooms (e.g. "check the phone first") once in a global script bank in flash | small | small |
| 6 | Per-cell, static foreground mask | Not as a replacement: our occlusion depends on the player's y (in front of or behind a chair), which SCUMM v0 cannot do. Possibly useful for #75: walls and other objects that are always in front could be merged into one mask | — | — |
| 7 | Charset rooms instead of bitmaps | No. It would save about 6 KB of RAM, but 256 tiles are not enough for the detailed isometric rooms René approved | (6 KB) | very high, worse pictures |
| 8 | Heap with LRU cache and eviction | Not for the cartridge: a room comes from flash in a tenth of a second, so caching gains nothing. Interesting again for the disk version (#73) | — | high |
| 9 | Plain inline text, no compression | Matches us. With idea 2, text compression (#8) no longer saves RAM; it only matters for the disk version | — | — |

**Recommended order:** 1 (#78), 2 and 3 together with the memory map (#7), then 4. Together they free about 20 KB of RAM (room area 20 KB → about 4–6 KB, walk buffers 10 KB → 4 KB) for the full game's engine, mini-games and sound.

## Sources

- enthusi: [The Mansion – Technical Aspects](https://www.pagetable.com/?p=603) (pagetable.com, 2011)
- pditincho: [mm-explained](https://github.com/pditincho/mm-explained), commented disassembly of the C64 Maniac Mansion: `data_structures.txt`, `memory_mgmt.asm`, `rsrc_mgmt.asm`, `room_loader.asm`, `decompressor.asm`, `masking.asm`, `globals.inc`, `text_data.inc`, `ops_messages.asm`, `walkbox_dfs.asm`, `render_room.asm`
- segrax: [Maniac.Mansion.Disassembly](https://github.com/segrax/Maniac.Mansion.Disassembly) (game scripts)
- ScummVM wiki: [SCUMM](https://wiki.scummvm.org/index.php/SCUMM), [SCUMM V0](https://wiki.scummvm.org/index.php/SCUMM/V0), [Costume resources](https://wiki.scummvm.org/index.php/SCUMM/Technical_Reference/Costume_resources)
