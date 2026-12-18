#!/bin/sh
# Build the EasyFlash cartridge build/cosmoblue.crt (see tools/make_crt.py), or CRT_OUT.
# SKIP_TUTORIAL=1: start with the tutorial passed (the dev build, see the Makefile).
set -e
cd "$(dirname "$0")"
.venv/bin/python tools/build_game.py scripts/home.py scripts/bedroom.py scripts/bathroom.py scripts/office.py scripts/garage.py
rm -f build/gen/room_*.bin
ca65 -g $CA65FLAGS -I build/gen --bin-include-dir build -o build/game.o src/engine/main.s
ld65 -C build/gen/game.cfg -o build/engine.bin -m build/game.map -Ln build/game.lbl build/game.o
.venv/bin/python tools/make_crt.py build/engine.bin build/game.lbl build/gen/room_*.bin "${CRT_OUT:-build/cosmoblue.crt}"
