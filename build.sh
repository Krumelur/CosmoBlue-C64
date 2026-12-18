#!/bin/sh
# Build the EasyFlash cartridge build/cosmoblue.crt (see tools/make_crt.py), or CRT_OUT.
# SKIP_TUTORIAL=1: start with the tutorial passed (the dev build, see the Makefile).
set -e
cd "$(dirname "$0")"
.venv/bin/python tools/build_game.py scripts/home.py scripts/bedroom.py scripts/bathroom.py scripts/office.py scripts/garage.py scripts/frame.py scripts/intro.py
rm -f build/gen/room_*.bin build/gen/mg_*.bin
ca65 -g $CA65FLAGS -I build/gen -I src/minigames --bin-include-dir build -o build/game.o src/engine/main.s
ld65 -C build/gen/game.cfg -o build/engine.bin -m build/game.map -Ln build/game.lbl build/game.o
# mini-games (#28): one block each, linked to run at MG_BASE (src/minigames/mgapi.inc)
MGS=""
while read -r id name src data; do
    if [ "$data" != "-" ]; then
        .venv/bin/python "$data" "build/gen/$name.inc"
    fi
    ca65 -g -I build/gen -I src/minigames -o "build/gen/mg_$id.o" "src/minigames/$src"
    cfg="src/minigames/${src%.s}.cfg"       # its own linker config, if it has one
    [ -f "$cfg" ] || cfg=src/minigames/minigame.cfg
    ld65 -C "$cfg" -o "build/gen/mg_$id.bin" -m "build/gen/mg_$id.map" \
         -Ln "build/gen/mg_$id.lbl" "build/gen/mg_$id.o"
    MGS="$MGS build/gen/mg_$id.bin"
done < build/gen/minigames.txt
.venv/bin/python tools/make_crt.py build/engine.bin build/game.lbl build/gen/room_*.bin --mg $MGS "${CRT_OUT:-build/cosmoblue.crt}"
