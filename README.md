# Cosmo Blue 64

**Cosmo Blue – A Space Odor Mystery**, ported back to the machine that inspired it: a real Commodore 64.

It runs on a stock C64 (1 MHz, no RAM or CPU extensions) and on the C64 Ultimate in original C64 mode. Chapter 1 is complete and playable, from the load screen to the departure in the shuttle. The other chapters, up to the ending, are ported in this repository, but nobody has played them from start to end on a real C64 yet. You can download the chapter 1 cartridge or play the original in the browser on [itch.io](https://krumelursoft.itch.io/cosmo-blue).

![The living room in Godot (left) and on the C64 (right)](media/godot-vs-c64.png)

*Left: the original game in Godot, rendered from the unchanged scene (320×200, every pixel free). Right: the same room on the C64 in multicolor mode (160×200 with double-wide pixels, at most 4 colours per 4×8 cell), moved down a bit to make room for text at the top.*

[Play it](#play) · [How the port works](#how-the-port-works) · [Build it yourself](#build-it-yourself) · [The original game](https://github.com/Krumelur/CosmoBlue-Godot-OSS)

## Yes, this is an AI port. No, it is not AI slop.

*A personal note from René*

I spent countless days of my life in front of a C64. With friends I shook joysticks to pieces chasing new records in Track & Field, Summer Games and Decathlon. I cursed at brutally hard games when I once again failed to reach the next level, and I laughed at the funny puzzles of Maniac Mansion. My game collection was catalogued down to the last disk. I wrote simple games in BASIC, but I never touched machine code or the C64's internals. I was the typical kid who needed the C64 "really, really urgently for homework!"

Games never let go of me. Later, on the PC, I kept making games in Turbo Pascal, x86 assembler, C, C++, Java, C#, Python and Godot: at school, while studying computer science, and in my spare time. Today I am 50, and I still find it fascinating.

I made Cosmo Blue by hand over five years, from about 2020 until I finished it in December 2025: the story, the characters, the rooms, the puzzles, the code and the pixel art. AI played only a tiny part: it helped check the translations and produced a draft for the title screen. Partly that was because AI in early 2025 was not what it is at the end of 2026; back then I often found I could do it better myself. You can find the complete game in [CosmoBlue-Godot-OSS](https://github.com/Krumelur/CosmoBlue-Godot-OSS) and on [Steam](https://store.steampowered.com/app/4244430/Cosmo_Blue_A_Space_Odor_Mystery/).

Just as I finished Cosmo Blue, the C64 Ultimate came out, and I tried to get back into game programming on the breadbin, this time "properly": sprites, machine code and everything. Cosmo Blue already looks like a C64 game, so I wanted to bring it to the real thing. And I failed. I no longer had the time I had back then. I had to admit that I would either put all my energy into becoming a decent C64 coder and give up my other hobbies, or not do it at all.

Then one day I had an idea: let Claude look at the Godot project and tell me whether a port would be possible. A prototype was up quickly, and it worked.

I did not want to just throw a prompt at it and say "go!". I wanted to stay in control and be the producer, so to speak. I knew the limits of the old Commodore, I knew Maniac Mansion's SCUMM engine, and I had played enough games to tell what would work and what would not. After a lot of back and forth we ended up with an art style, a conversion pipeline and a way to port the rooms of my game one by one, repeatably and at a consistent quality.

So the port is written by **Claude Code** (Anthropic, Claude Opus 5.5): the 6502 engine, the conversion tools and the reworked C64 graphics. It works from my original game: the Godot scenes, the artwork, the logic and every line of text come from there. I test and question every decision. I am fascinated by all those lines of machine code I don't understand, and I have made my peace with that. I don't have to understand them. I have to be able to point out that something seems off with the raster interrupt, that there is a colour clash here or there, or that a feature should not be ported 1:1 because it would get too complex. I am happy with that role, and I hope other retro gamers enjoy the port as much as I do.

Is it AI slop? For some people it certainly is; the term is broad. For me it isn't. I try to find the balance: too much AI destroys my creativity, too little limits it. That's how I see it.

Happy retro gaming! – René

### The rules I set for the port

- It has to run on a **real C64**, not an accelerated emulator.
- 160×200 multicolor, the standard C64 font, English only, SID music and sound effects.
- A **joystick cursor** in the style of Maniac Mansion. There are no verbs: you click an object to look at it, or first choose the hand or an inventory item and then click the object.
- The player must be able to **walk behind things**. That mattered more to me than anything else. It completes the illusion of a 3D game using 2D technique and is what I find so fascinating about isometric games.
- It does not have to be a 1:1 copy. Simplifying is fine where the C64 needs it.

| The story start | The kitchen |
| --- | --- |
| ![The intro text in the living room](media/intro.png) | ![The player at the fridge in the kitchen](media/kitchen.png) |
| **The inventory bar** | **The answering machine** |
| ![The inventory bar with the wire and the coffee mug](media/inventory.png) | ![Jean-Claude's message on the answering machine](media/phone.png) |
| **Walking behind furniture** | |
| ![The player behind the TV and armchair, only the upper body is visible](media/occlusion.png) | |

## Play

The game is an **EasyFlash cartridge image**, `cosmoblue.crt`. Download it from the [releases](../../releases), or [build it yourself](#build-it-yourself).

- **On a C64 Ultimate or Ultimate II+:** open `cosmoblue.crt` in the Ultimate menu and choose *Run cartridge*, or [send it over the network](#send-it-to-a-c64-ultimate-over-the-network).
- **On a real C64:** write it to an EasyFlash cartridge (for example with EasyProg).
- **In VICE:** drag the CRT onto `x64sc`, or start `x64sc -cartcrt cosmoblue.crt`.

| Action | Control |
| --- | --- |
| Move the cursor | Joystick in port 1 or 2 (in VICE also cursor keys) |
| Walk to an object or spot / confirm / next text page | Fire (in VICE also Space) |
| Look at an object | Click it |
| Interact with an object | Click the hand at the bottom left, then the object (or double-click the object) |
| Use an item with an object | Click the item in the bar at the bottom, then the object |
| Look at an item | Click it twice |
| Cancel the hand or an item | Click it again, or click the floor |

When you point at an object, the cursor turns yellow and the line at the top says what a click will do: "Look at fridge", or after choosing the hand "Use fridge", or after choosing the towel "Use towel with sink". The chosen hand or item gets a light red frame. The player walks to the object and does it, then nothing is chosen any more; while he walks, the line at the top keeps showing what he is about to do. A click turns the page of a longer text (a small triangle says that more follows); on the last page a click on an object, an icon or the floor closes the text and is carried out at once. Point at an icon in the bar to see what it is. Items are never combined with each other: clicking a second item just chooses that one instead. The original game did it the other way round (walk to an object, then pick an item) because it was made for touch screens; with a joystick, Maniac Mansion's order is clearer.

## How the port works

The C64 has 64 KB of RAM, a 1 MHz CPU and 16 colors. In multicolor bitmap mode, each 4×8 pixel cell can show only 4 colors. The Godot version builds every room from tile maps and dozens of separate objects. Doing the same at runtime on a C64 would be far too slow, so the port uses the same approach as Maniac Mansion and the other classic C64 adventures: pre-rendered rooms, small state patches, hardware sprites for the player and a little script interpreter.

**Rooms are rendered by Godot itself.** [tools/capture_room.gd](tools/capture_room.gd) loads each room scene from the original project. It renders the full room, separate masks for floor, walls and objects, one image per object, and variants for objects that change state, such as the blinking phone. It also exports the object data, markers and the navigation polygon as JSON.

**Graphics are redrawn for multicolor, not just halved.** [tools/mcstyle.py](tools/mcstyle.py) shades walls and floors with calm C64-style patterns and adds contact shadows. Then it chooses the colors per 4×8 cell. Objects that did not survive halving were redrawn by hand in [art/objects](art/objects).

**The game runs from a cartridge.** All rooms together will not fit into 64 KB, so the game is built as a 1 MB EasyFlash cartridge. At power-on, [src/engine/boot.s](src/engine/boot.s) copies the engine into RAM and switches the cartridge off. Every room is a separate block in the cartridge's flash memory: picture, objects, walk area, scripts and texts. When you walk through a door, the engine copies that room's block into RAM, which takes about a tenth of a second. [tools/make_crt.py](tools/make_crt.py) packs the engine and the rooms into the `.crt` file.

**The player is four sprites.** Two multicolor sprites hold the body and two hires sprites draw the black outline on top. [tools/playerspr.py](tools/playerspr.py) converts the original sprite sheet.

**Walking behind things.** Every object has its own mask and the y position Godot uses to sort it. Each frame, the engine clears the player's sprite pixels wherever an object in front of him overlaps. That works like Godot's Y-sort, done in software on the sprite data.

**Path finding.** The navigation polygon becomes a 40×44 walk grid. A breadth-first search finds the way around furniture (see [docs/ENGINE.md](docs/ENGINE.md#path-finding)).

**The game logic is a small script language.** [scripts/home.py](scripts/home.py) is a nearly line-by-line translation of `livingroom.gd` and `kitchen.gd`. It is a Python DSL that [tools/cbscript.py](tools/cbscript.py) compiles into bytecode for the engine's interpreter.

**The screen is split.** The room and the inventory bar are a multicolor bitmap. For messages and object names, a raster interrupt switches the top of the screen to text mode, and back to bitmap mode below the text. The text window has at most two rows, and every room is centred between the text window and the inventory bar. Rooms are compressed with a small LZ packer, about 3 KB per picture, and unpacked when you enter.

The engine is about 6 KB of 6502 assembler in [src/engine/main.s](src/engine/main.s). All of chapter 1, with seven rooms, the intro, the menu, a mini-game and the sound, fits into eight of the cartridge's 64 banks of 16 KB.

## How the engine works

The engine knows nothing about Cosmo Blue: the rooms come from the Godot scenes, the logic from small Python scripts, and the build turns both into one block per room on the cartridge. With your own scenes and scripts you can build a new room, or a different game, without touching the engine.

[docs/ENGINE.md](docs/ENGINE.md) explains it with a diagram, an example room script, how to make your own room, and how the path finding works. [docs/SCUMM_NOTES.md](docs/SCUMM_NOTES.md) compares the engine with SCUMM, the engine of Maniac Mansion.

## Build it yourself

You need macOS or Linux with:

- [cc65](https://cc65.github.io/) (ca65/ld65)
- [VICE 3.9](https://vice-emu.sourceforge.io/)
- [Godot 4.7](https://godotengine.org/download/)
- Python 3

The rooms are rendered from [godot/](godot), a copy of the original Godot project that the C64 version changes where it needs to (see [godot/SOURCE.md](godot/SOURCE.md)). Nothing else has to be cloned:

```sh
git clone https://github.com/Krumelur/CosmoBlue-C64.git
cd CosmoBlue-C64
make setup     # Python venv with Pillow
make game      # builds build/cosmoblue.crt and starts VICE with it
```

The paths to Godot and VICE are variables in the [Makefile](Makefile) (`GODOT`, `VICE`).

- `make gametest` plays through the story start automatically in VICE, using its remote monitor, and saves screenshots to `build/st_*.png`.
- `make deploy` sends the game over the network to a **C64 Ultimate** and starts it. See [the next section](#send-it-to-a-c64-ultimate-over-the-network).

## Send it to a C64 Ultimate over the network

You don't need a USB stick. The C64 Ultimate (and the Ultimate 64 / Ultimate II+) has a small web API that takes a program or a cartridge image, resets the machine and runs it. That's how I test new versions: one command on the computer, and a second later the game runs on the C64.

**Set up the C64 Ultimate once:**

1. Connect it to your network (LAN or Wi-Fi) in the Ultimate menu, under the network settings.
2. In the same settings, turn on **Web Remote Control** (called *Network Services* or *REST API* in some firmware versions). The firmware must be 3.11 or later.
3. Note the **IP address** the menu shows, e.g. `192.168.178.142`. It helps to give the C64 a fixed address in your router.
4. Optional: if you set a **network password**, every request has to send it in an `X-Password` header (firmware 3.12 and later).

**Check the connection.** This should answer with HTTP 200 and a version number (403 means a password is set):

```sh
curl http://192.168.178.142/v1/version
```

**Send the cartridge and start it. On macOS or Linux:**

```sh
curl -X POST --data-binary @cosmoblue.crt http://192.168.178.142/v1/runners:run_crt
```

**On Windows**, in PowerShell or the command prompt (Windows 10 and 11 include curl, so type `curl.exe`):

```powershell
curl.exe -X POST --data-binary "@cosmoblue.crt" http://192.168.178.142/v1/runners:run_crt
```

With a network password, add `-H "X-Password: yourpassword"` to the command.

**From this repo:** put the IP address in a file named `.c64u` (git ignores it), then `make deploy` builds the game and sends it. For a password, set the variable `C64U_PASSWORD` first. `tools/c64u.sh reset` resets the C64, `tools/c64u.sh run <file.prg>` runs a program.

## Status

The first part of the game, chapter 1, is complete and fully playable on a real C64: from the load screen, the intro and the main menu through all seven rooms of René's home to the departure in the shuttle, with sound effects and an original SID title tune composed by Claude.

Version 1.0 is the first one with the whole game. The rest of it (the flight, the space station, the Moon and the ending) is ported too and passes automated tests in the VICE emulator, but it has not been played through on a real C64 yet. Expect bugs there.

The plan for the full game is in [PLAN.md](PLAN.md) and in the [milestones](https://github.com/Krumelur/CosmoBlue-C64/milestones): first an analysis of all rooms and one graphics pass for the whole game, then the engine for the full game on an EasyFlash cartridge, then one chapter after the other, each as its own release. A disk version is a bonus at the end.

## License

The code in this repository is available under the [MIT License](LICENSE). The graphics are derived from the original artwork by René Ruppert and are available under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), like the artwork of [CosmoBlue-Godot-OSS](https://github.com/Krumelur/CosmoBlue-Godot-OSS). The Godot project in [godot/](godot) keeps its own [LICENSE](godot/LICENSE) and [third-party notices](godot/THIRD_PARTY_NOTICES.md). Cosmo Blue's story and texts are mine as well. If you build something with this, I'd love a credit and a note.
