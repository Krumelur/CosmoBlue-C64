# Cosmo Blue for the Commodore 64
#
#   make setup      Python venv with Pillow (once)
#   make            build the EasyFlash cartridge build/cosmoblue.crt
#   make game       build it and start VICE with the cartridge
#   make gametest   automated play-through in VICE (screenshots build/st_*.png)
#   make vmtest     script VM test of the game state commands in VICE
#   make deploy     send the game to a C64 Ultimate over the network and run it
#   make fullinv    test build that starts with a full inventory bar (fullinv-game, fullinv-deploy)
#
# Needs: cc65 (ca65/ld65), VICE 3.9, Godot 4.7, Python 3,
# The rooms are rendered from the Godot working copy in godot/.

VICE    ?= /Applications/vice-arm64-gtk3-3.9/bin/x64sc
GODOT   ?= /Applications/Godot.app/Contents/MacOS/Godot
export GODOT

PY = .venv/bin/python
VICEFLAGS = -config vicerc -pal
# Port 2 = cursor keys + space, port 1 = first gamepad/joystick on the Mac (the game reads both).
JOY1 ?= 4

CRT = build/cosmoblue.crt

all: $(CRT)

setup:
	python3 -m venv .venv
	$(PY) -m pip install -q -r requirements.txt

build/player.spr: tools/playerspr.py tools/c64lib.py
	mkdir -p build
	$(PY) tools/playerspr.py godot/assets/player/player.png build

$(CRT): build.sh src/engine/main.s src/engine/game.cfg src/engine/boot.s src/engine/boot.cfg $(wildcard scripts/*.py) tools/build_game.py tools/make_crt.py tools/cbscript.py tools/lz.py tools/mcstyle.py tools/capture_room.gd build/player.spr $(wildcard art/icons/fixed/*.png art/icons/auto/*.png)
	./build.sh

game: $(CRT)
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(CRT) &

# Test build for issue #77: starts with a full bar (12 items) as build/cosmoblue_fullinv.crt.
fullinv:
	FULLINV=1 ./build.sh
	cp $(CRT) build/cosmoblue_fullinv.crt
	rm -f $(CRT)

fullinv-game: fullinv
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt build/cosmoblue_fullinv.crt &

fullinv-deploy: fullinv
	tools/c64u.sh crt build/cosmoblue_fullinv.crt

gametest: $(CRT)
	$(PY) tools/story_test.py

# Script VM test of the game-state commands (#9): flags, variables, has/taken, all_/any_
vmtest: $(CRT)
	$(PY) tools/vm_test.py

deploy: $(CRT)
	tools/c64u.sh crt $(CRT)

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

.PHONY: all setup game gametest vmtest deploy review hello clean fullinv fullinv-game fullinv-deploy
