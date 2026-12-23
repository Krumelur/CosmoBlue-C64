# Cosmo Blue for the Commodore 64
#
#   make setup      Python venv with Pillow (once)
#   make            build the EasyFlash cartridge build/cosmoblue.crt (the release build)
#   make dev        build/cosmoblue_dev.crt: starts with the tutorial passed (SKIP_TUTORIAL=1)
#   make game       build and start VICE with the cartridge (for now the dev build)
#   make gametest   automated play-through in VICE (screenshots build/st_*.png)
#   make vmtest     script VM test of the game state commands in VICE
#   make codetest   the chapter code format (codevicetest: the C64 side, in VICE)
#   make deadends   can a player get stuck in the station? (every order of actions, a few seconds)
#   make deploy     send the game to a C64 Ultimate over the network and run it (dev build)
#                   make game/deploy TUTORIAL=1: the release build, with the tutorial
#   make sfx        the sound effects as build/cosmoblue_sfx.sid (sfx-mp3: record it)
#   make fullinv    test build that starts with a full inventory bar (fullinv-game, fullinv-deploy)
#   make flight     test build that starts right in the asteroid flight (flight-game, flight-deploy)
#   make moon       test build that starts at the arrival on the Moon (moon-game, moon-deploy)
#   make moontest   automated test of the Moon in VICE, about a minute (tools/moon_test.py)
#   make aftermoon  test build that starts back from the Moon (aftermoon-game, aftermoon-deploy)
#   make aftermoontest  automated test of that part in VICE, less than two minutes (tools/aftermoon_test.py)
#   make theend     test build that starts in the kitchen of the ending (theend-game, theend-deploy)
#   make theendtest     automated test of the ending in VICE, about a minute (tools/theend_test.py)
#   make music      the title theme as build/cosmoblue_theme.sid (music-mp3: record it, ~100 s)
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
DEV_CRT = build/cosmoblue_dev.crt
# What make game and make deploy run. For now the dev build, which skips the tutorial;
# TUTORIAL=1 (or 1 here) switches them to the release build.
TUTORIAL ?= 0
ifeq ($(TUTORIAL),1)
PLAY_CRT = $(CRT)
else
PLAY_CRT = $(DEV_CRT)
endif

all: $(CRT)

setup:
	python3 -m venv .venv
	$(PY) -m pip install -q -r requirements.txt

# (and build/player_hat.spr)
build/player.spr: tools/playerspr.py tools/c64lib.py
	mkdir -p build
	$(PY) tools/playerspr.py godot/assets/player/player.png build

GAME_DEPS = build.sh src/engine/main.s src/engine/npc.inc $(wildcard src/rooms/*) tools/waterjets.py tools/npcspr.py tools/tscn.py tools/bake_nav.gd $(wildcard src/minigames/*) $(wildcard src/sfx/*) tools/sfxc.py tools/craptcha_gfx.py tools/spaceflight_gfx.py tools/spacewrex_gfx.py $(wildcard godot/assets/lunarlander/*.png) tools/calibration_gfx.py $(wildcard godot/assets/teleporterminigame/*.png) $(wildcard godot/assets/asteroids/*.png) tools/menu_gfx.py tools/capture_menu.gd tools/intro_gfx.py tools/introfont.py $(wildcard src/music/*) tools/sidtune.py $(wildcard art/font/*.txt art/text/*.txt) src/engine/game.cfg src/engine/boot.s src/engine/boot.cfg $(wildcard scripts/*.py) tools/build_game.py tools/make_crt.py tools/cbscript.py tools/chaptercode.py tools/lz.py tools/mcstyle.py tools/capture_room.gd build/player.spr $(wildcard art/icons/fixed/*.png art/icons/auto/*.png)

$(CRT): $(GAME_DEPS)
	./build.sh

# Dev build: the flags of TUTORIAL_DONE (scripts/state.py) are set at boot.
$(DEV_CRT): $(GAME_DEPS)
	SKIP_TUTORIAL=1 CRT_OUT=$@ ./build.sh

dev: $(DEV_CRT)

game: $(PLAY_CRT)
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(PLAY_CRT) &

# Test build for issue #77: starts with a full bar (12 items) as build/cosmoblue_fullinv.crt.
fullinv:
	FULLINV=1 ./build.sh
	cp $(CRT) build/cosmoblue_fullinv.crt
	rm -f $(CRT)

fullinv-game: fullinv
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt build/cosmoblue_fullinv.crt &

fullinv-deploy: fullinv
	tools/c64u.sh crt build/cosmoblue_fullinv.crt

# Test build for the asteroid flight (#30): starts right in it, as build/cosmoblue_flight.crt.
FLIGHT_CRT = build/cosmoblue_flight.crt
flight:
	FLIGHT=1 CRT_OUT=$(FLIGHT_CRT) ./build.sh
	rm -f $(CRT) $(DEV_CRT)     # build/gen is the test build's now

flight-game: flight
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(FLIGHT_CRT) &

flight-deploy: flight
	tools/c64u.sh crt $(FLIGHT_CRT)

# Test build for the Moon (#58 to #62): starts at the arrival, as build/cosmoblue_moon.crt.
MOON_CRT = build/cosmoblue_moon.crt
moon: build/player.spr
	MOON=1 CRT_OUT=$(MOON_CRT) ./build.sh
	rm -f $(CRT) $(DEV_CRT)     # build/gen is the test build's now

moon-game: moon
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(MOON_CRT) &

moon-deploy: moon
	tools/c64u.sh crt $(MOON_CRT)

# The way through the Moon in several VICEs at once (tools/moon_test.py, about a minute),
# screenshots build/mo_*.png. AM_PORT: the first monitor port.
moontest: moon
	$(PY) tools/moon_test.py all $(AM_PORT)

# Test build for the end of the station (#64 to #67): starts in the teleporter room, back from the Moon,
# as build/cosmoblue_aftermoon.crt.
AFTERMOON_CRT = build/cosmoblue_aftermoon.crt
aftermoon: build/player.spr
	AFTERMOON=1 CRT_OUT=$(AFTERMOON_CRT) ./build.sh
	rm -f $(CRT) $(DEV_CRT)     # build/gen is the test build's now

aftermoon-game: aftermoon
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(AFTERMOON_CRT) &

aftermoon-deploy: aftermoon
	tools/c64u.sh crt $(AFTERMOON_CRT)

# Test build of the ending (#68): starts in the kitchen at home, as build/cosmoblue_theend.crt.
THEEND_CRT = build/cosmoblue_theend.crt
theend: build/player.spr
	THEEND=1 CRT_OUT=$(THEEND_CRT) ./build.sh
	rm -f $(CRT) $(DEV_CRT)     # build/gen is the test build's now

theend-game: theend
	$(VICE) $(VICEFLAGS) -joydev1 $(JOY1) -joydev2 2 -cartcrt $(THEEND_CRT) &

theend-deploy: theend
	tools/c64u.sh crt $(THEEND_CRT)

# From entering the kitchen to the main menu in VICE (tools/theend_test.py), screenshots build/te_*.png
theendtest: theend
	$(PY) tools/theend_test.py

# The way from the return to the ending in four VICEs at once (tools/aftermoon_test.py, less than two
# minutes), screenshots build/am_*.png. AM_PORT: the first of four monitor ports.
AM_PORT ?= 6580
aftermoontest: aftermoon
	$(PY) tools/aftermoon_test.py all $(AM_PORT)

# Plays the flight in VICE: introduction, hits, death, Retry, Give up, arrival; measures
# the frame time (screenshots build/fl_*.png)
flighttest:
	FLIGHT=1 MGFLAGS="-D FLIGHT_DEBUG" CRT_OUT=build/cosmoblue_flighttest.crt ./build.sh
	rm -f $(CRT) $(DEV_CRT)
	$(PY) tools/flight_test.py

gametest: $(CRT)
	$(PY) tools/story_test.py
	$(MAKE) moontest            # the Moon and the part after it, each on its own cartridge
	$(MAKE) aftermoontest
	$(MAKE) $(CRT)

# Script VM test of the game-state commands (#9): flags, variables, has/taken, all_/any_
vmtest: $(CRT)
	$(PY) tools/vm_test.py

# Chapter codes (#10): the format, on this computer; then the C64 side in VICE, with a test
# save point that has options of every kind (screenshots build/cc_*.png)
codetest: $(CRT)
	$(PY) tools/code_test.py

deadends:
	$(PY) tools/deadend_check.py
	$(PY) tools/deadend_moon.py

codevicetest:
	CODETEST=1 CRT_OUT=build/cosmoblue_codetest.crt ./build.sh
	rm -f $(CRT) $(DEV_CRT)     # build/gen is the test build's now
	$(PY) tools/code_test.py vice

deploy: $(PLAY_CRT)
	tools/c64u.sh crt $(PLAY_CRT)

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

.PHONY: all dev setup game gametest vmtest codetest deadends codevicetest deploy review hello clean fullinv fullinv-game fullinv-deploy flight flight-game flight-deploy flighttest moon moon-game moon-deploy moontest aftermoon aftermoon-game aftermoon-deploy aftermoontest theend theend-game theend-deploy theendtest

# Title theme (#72): standalone PSID of src/music/player.s with src/music/cosmo.tune.
MUSIC_TUNE = src/music/cosmo.tune
build/cosmoblue_theme.sid: $(MUSIC_TUNE) src/music/player.s src/music/psid.s src/music/psid.cfg src/music/loadaddr.s tools/sidtune.py
	mkdir -p build/gen build/music
	python3 tools/sidtune.py $(MUSIC_TUNE) build/gen/music_data.s
	ca65 -I build/gen -o build/music/player.o src/music/player.s
	ca65 -o build/music/psid.o src/music/psid.s
	ca65 -o build/music/loadaddr.o src/music/loadaddr.s
	ld65 -C src/music/psid.cfg -o build/music/theme.bin -m build/music/theme.map build/music/loadaddr.o build/music/psid.o build/music/player.o
	python3 tools/sidtune.py $(MUSIC_TUNE) build/gen/music_data.s --psid build/music/theme.bin $@

music: build/cosmoblue_theme.sid

# Records the tune with vsid in real time (one loop and a bit) to build/cosmoblue_theme.mp3.
music-mp3: build/cosmoblue_theme.sid
	tools/render_sid.sh $< 101 build/cosmoblue_theme

.PHONY: music music-mp3

# Sound effects (#71): all effects one after another as a PSID, and a recording of it.
build/cosmoblue_sfx.sid: src/sfx/effects.sfx src/sfx/player.s src/sfx/preview.s src/sfx/preview.cfg tools/sfxc.py
	mkdir -p build/gen build/sfx
	python3 tools/sfxc.py src/sfx/effects.sfx build/gen
	ca65 -D PREVIEW -I build/gen -o build/sfx/player.o src/sfx/player.s
	ca65 -I build/gen -o build/sfx/preview.o src/sfx/preview.s
	ld65 -C src/sfx/preview.cfg -o build/sfx/preview.prg -m build/sfx/preview.map build/sfx/preview.o build/sfx/player.o
	python3 tools/sfxc.py --psid build/sfx/preview.prg $@

sfx: build/cosmoblue_sfx.sid

# Records the preview with vsid in real time to build/cosmoblue_sfx.mp3 (~60 s).
sfx-mp3: build/cosmoblue_sfx.sid
	tools/render_sid.sh $< 62 build/cosmoblue_sfx

.PHONY: sfx sfx-mp3
