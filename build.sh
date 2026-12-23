#!/bin/sh
# Build the EasyFlash cartridge build/cosmoblue.crt (see tools/make_crt.py), or CRT_OUT.
# SKIP_TUTORIAL=1: start with the tutorial passed (the dev build, see the Makefile).
# FLIGHT=1: start right in the asteroid flight (make flight). AFTERMOON=1: start in the teleporter
# room, back from the Moon (make aftermoon). MOON=1: start on the Moon (make moon).
# THEEND=1: start in the kitchen of the ending (make theend). MGFLAGS: ca65 options for the mini-games, e.g. -D FLIGHT_DEBUG (make flighttest).
set -e
cd "$(dirname "$0")"
.venv/bin/python tools/build_game.py scripts/home.py scripts/bedroom.py scripts/bathroom.py scripts/office.py scripts/station1.py scripts/station2.py scripts/moon.py scripts/station3.py scripts/theend.py scripts/garage.py scripts/frame.py scripts/intro.py
rm -f build/gen/room_*.bin build/gen/mg_*.bin
# sound effects (#71): the player, linked at $7A00 (src/sfx/sfx.cfg), and the block of all
# effects, which stays on the cartridge (sfx_data.bin)
.venv/bin/python tools/sfxc.py src/sfx/effects.sfx build/gen
ca65 -g -I build/gen -I src/minigames -o build/gen/sfx.o src/sfx/player.s
ld65 -C src/sfx/sfx.cfg -o build/gen/sfx.bin -m build/gen/sfx.map -Ln build/gen/sfx.lbl build/gen/sfx.o
ca65 -g $CA65FLAGS -I build/gen -I src/minigames -I src/rooms --bin-include-dir build -o build/game.o src/engine/main.s
ld65 -C build/gen/game.cfg -o build/engine.bin -m build/game.map -Ln build/game.lbl build/game.o
# the music service (#72): player, tune and entry points at $7200 (src/music/music.cfg)
.venv/bin/python tools/sidtune.py src/music/cosmo.tune build/gen/music_data.s
ca65 -g -D WITH_SFX -I build/gen -I src/minigames -o build/gen/mus_player.o src/music/player.s
ca65 -g -I build/gen -I src/minigames -o build/gen/mus_service.o src/music/service.s
ld65 -C src/music/music.cfg -o build/gen/music.bin -m build/gen/music.map -Ln build/gen/music.lbl \
     build/gen/mus_service.o build/gen/mus_player.o
# mini-games (#28): one block each, linked to run at MG_BASE (src/minigames/mgapi.inc)
MGS=""
while read -r id name src data; do
    if [ "$data" != "-" ]; then
        .venv/bin/python "$data" "build/gen/$name.inc"
    fi
    ca65 -g $MGFLAGS -I build/gen -I src/minigames -o "build/gen/mg_$id.o" "src/minigames/$src"
    cfg="src/minigames/${src%.s}.cfg"       # its own linker config, if it has one
    [ -f "$cfg" ] || cfg=src/minigames/minigame.cfg
    ld65 -C "$cfg" -o "build/gen/mg_$id.bin" -m "build/gen/mg_$id.map" \
         -Ln "build/gen/mg_$id.lbl" "build/gen/mg_$id.o"
    MGS="$MGS build/gen/mg_$id.bin"
done < build/gen/minigames.txt
.venv/bin/python tools/make_crt.py build/engine.bin build/game.lbl --music build/gen/music.bin build/gen/room_*.bin --mg $MGS --sfx build/gen/sfx.bin --fx build/gen/sfx_data.bin --player build/player.spr --player2 build/player_hat.spr --hi build/gen/hicode.bin --global build/gen/global.bin "${CRT_OUT:-build/cosmoblue.crt}"
