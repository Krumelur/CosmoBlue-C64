# Cosmo Blue 64: plan

Work is tracked in [GitHub milestones and issues](https://github.com/Krumelur/CosmoBlue-C64/milestones). This file records the decisions behind them (December 2026).

**Status:** version 1.0 has the whole game, from the load screen to the ending (milestones 0 to 6, and the sound). Still open: the 1351 mouse, autosave and the disk version.

## Decisions

| Topic | Decision |
|---|---|
| Medium | **EasyFlash cartridge first** (1 MB, instant loading). A disk version is a bonus at the end. |
| Saving | **Chapter codes**: a short code at the start of each chapter or section, entered in the title menu. |
| Mini-games | **All six**, adapted freely for the C64 where it makes them more fun. |
| Puzzles | **Every puzzle behaves exactly like the original** (René designed them to avoid deadlocks). The implementation is free. |
| Rooms | **All rooms stay** (except the closet, which no door leads to), because even empty rooms and red herrings are part of the puzzles. Rooms where nothing happens may be simplified. Dark rooms (dark garage, dark power core) need no graphics: a black screen with clickable objects is enough. |
| Graphics | Converted **in one pass for the whole game** (rooms, objects, icons), with a contact sheet so René can review everything at once. |
| Frame | Title picture, intro, loading screen. Like the original, the ending returns to the title (no credits screen). The intro is a homage to C64 cracktros, so it keeps its **raster bars**. |
| Input | Joystick plus **1351 mouse** (the C64U can emulate one with a USB mouse). |
| Sound | **Sound effects and title music.** The music may be inspired by the original track but must not copy it, or we find a fitting SID tune whose author agrees. |
| Releases | **One release per chapter**, starting with chapter 1 (Earth) as the first playable demo. |
| Video | PAL only. |

## Size of the original

- 43 room scenes, all single-screen (no scrolling). The analysis of every room is in [ROOMS.md](ROOMS.md): 21 simple, 17 need engine work, 6 mini-games.
- 6 mini-games: CRAPTCHA digits, asteroid flight, Space-Wrex lunar lander, cheat code terminal, teleporter calibration, hot water in the crew bathroom.
- 35 kinds of inventory items, about 72 KB of English text.

## Milestones

Milestones 0 to 7 are ported; 8 is open.

0. Analysis and graphics
1. Engine for the full game
2. Chapter 1: Home on Planet Earth (first release)
3. Chapter 2: Space flight
4. Chapter 3: Orbital Station E-17
5. Chapter 4: Moon
6. Chapters 5 and 6: Back on E-17, back home (full game)
7. Sound
8. Disk version (bonus)
