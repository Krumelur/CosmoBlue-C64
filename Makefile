# Cosmo Blue for the Commodore 64
#
#   make setup      Python venv with Pillow (once)
#   make game       build build/game.prg + build/cosmoblue.d64 and start VICE
#   make gametest   automated play-through in VICE (screenshots build/st_*.png)
#   make deploy     send the game to a C64 Ultimate over the network and run it
#
# Needs: cc65 (ca65/ld65), VICE 3.9, Godot 4.7, Python 3,
# and the Godot project cloned next to this repo (../CosmoBlue-Godot-OSS).

VICE    ?= /Applications/vice-arm64-gtk3-3.9/bin/x64sc
C1541   ?= /Applications/vice-arm64-gtk3-3.9/bin/c1541
GODOT   ?= /Applications/Godot.app/Contents/MacOS/Godot
COSMOBLUE_GODOT ?= $(abspath ../CosmoBlue-Godot-OSS/Godot)
export GODOT COSMOBLUE_GODOT

PY = .venv/bin/python
VICEFLAGS = -config vicerc -pal -autostartprgmode 1
# Port 2 = cursor keys + space, port 1 = first gamepad/joystick on the Mac (the game reads both).
JOY1 ?= 4

all: build/game.prg build/cosmoblue.d64

setup:
	python3 -m venv .venv
	$(PY) -m pip install -q -r requirements.txt

build/player.spr: tools/playerspr.py tools/c64lib.py
	mkdir -p build
	$(PY) tools/playerspr.py $(COSMOBLUE_GODOT)/assets/player/player.png build

build/game.prg: src/engine/main.s src/engine/game.cfg scripts/home.py tools/build_game.py tools/cbscript.py tools/lz.py tools/mcstyle.py tools/capture_room.gd build/player.spr
	./build.sh

build/cosmoblue.d64: build/game.prg
	rm -f $@
	$(C1541) -format "cosmoblue,c6" d64 $@ -write build/game.prg cosmoblue > /dev/null

game: build/game.prg build/cosmoblue.d64
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -autostart build/game.prg &

gametest: build/game.prg
	$(PY) tools/story_test.py

deploy: build/game.prg
	tools/c64u.sh run build/game.prg

# Review pass: convert all rooms/objects/icons into build/review (previews only).
review:
	$(PY) tools/convert_all.py
	$(PY) tools/object_sheet.py

# Toolchain smoke test: text + a joystick-driven sprite.
build/hello.prg: src/hello.s src/prg.cfg
	mkdir -p build
	ca65 -o build/hello.o src/hello.s
	ld65 -C src/prg.cfg -o $@ build/hello.o

hello: build/hello.prg
	$(VICE) $(VICEFLAGS) -joydev2 2 -autostart $< &

clean:
	rm -rf build

.PHONY: all setup game gametest deploy review hello clean
