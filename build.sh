#!/bin/sh
set -e
cd "$(dirname "$0")"
.venv/bin/python tools/build_game.py scripts/home.py
ca65 -I build/gen --bin-include-dir build -o build/game.o src/engine/main.s
ld65 -C src/engine/game.cfg -o build/game.prg -m build/game.map build/game.o
