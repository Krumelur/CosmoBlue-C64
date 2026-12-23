#!/usr/bin/env python3
"""Pack the engine and the room blocks into an EasyFlash cartridge image (.crt, up to 1 MB).

  make_crt.py <engine.bin> <labels> [--music <music.bin>] <room blocks...> [--mg <mini-game blocks...>]
              [--sfx <sound effect player>] [--fx <sound effects>] [--player <player.spr>] [--player2 <player_hat.spr>] [--hi <engine code at $9700>] [--global <global store>] <out.crt>

Bank layout (64 banks of 16K; ROML = $8000-$9fff, ROMH = $a000-$bfff in 16K mode):
  bank 0, ROMH   boot code (src/engine/boot.s, seen at $e000 in Ultimax mode after reset)
  bank 0, ROML   unused
  bank 1...      the engine image (RAM image from $0800, copied there at boot), the music
                 service (#72, RAM image from $7200, also copied at boot), then the
                 room blocks one after the other. Every block starts on a 256 byte page and
                 may run on into the next bank. The engine's room_dir table (bank and
                 page per room) is patched into the engine image here. The engine reads
                 the sizes of the block's parts from the block's descriptor.
                 The mini-game blocks (#28) follow the rooms in the same way; their
                 places go into the engine's mg_dir.
                 The sound effect player (#71, src/sfx/player.s), the effects (sfx_data.bin,
                 fetched one by one) and the player sprite frames (#7, build/player.spr; #64, player_hat.spr) come
                 last, then the engine code at $9700 and the global store (item tiles, global
                 texts); their places and lengths go into the engine's sfx_dir, fx_dir,
                 player_dir, player2_dir, hi_dir and glob_dir.

Prints how much RAM is free between the engine and the room buffer ($4000).
"""
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BANKS, BANK = 64, 0x4000
ENGINE_BASE = 0x0800
ROOMBUF = 0x4000                    # the engine must end below it (tools/build_game.py)
MUSIC_BASE = 0x7200                 # the music service (#72, src/music/music.cfg)


def pages(n):
    return (n + 255) // 256


def label(lbl_file, name):
    for line in open(lbl_file):
        m = re.match(r"al ([0-9A-Fa-f]+) \.(\w+)", line)
        if m and m.group(2) == name:
            return int(m.group(1), 16)
    raise SystemExit(f"label {name} not found in {lbl_file}")


def build_boot(engine_pages, music_pages):
    out = os.path.join(ROOT, "build", "boot.bin")
    obj = os.path.join(ROOT, "build", "boot.o")
    subprocess.run(["ca65", "-D", f"ENGINE_PAGES={engine_pages}", "-D", f"MUSIC_PAGES={music_pages}",
                    "-D", f"MUSIC_HI={MUSIC_BASE >> 8}", "-o", obj,
                    os.path.join(ROOT, "src", "engine", "boot.s")], check=True)
    subprocess.run(["ld65", "-C", os.path.join(ROOT, "src", "engine", "boot.cfg"), "-o", out, obj],
                   check=True)
    data = open(out, "rb").read()
    assert len(data) == 0x2000, len(data)
    return data


def crt(banks, name):
    """banks: list of 16K bytearrays (bank 0 first)."""
    head = bytearray(b"C64 CARTRIDGE   ")
    head += (0x40).to_bytes(4, "big") + (0x0100).to_bytes(2, "big") + (32).to_bytes(2, "big")
    head += bytes([1, 0])           # EXROM inactive, GAME active: Ultimax at reset
    head += bytes(6)
    head += name.encode("ascii")[:32].ljust(32, b"\0")
    out = bytes(head)
    for b, data in enumerate(banks):
        for half, addr in ((0, 0x8000), (1, 0xA000)):
            chunk = data[half * 0x2000:(half + 1) * 0x2000]
            if b > 0 and not any(c != 0xFF for c in chunk):
                continue
            out += b"CHIP" + (0x2010).to_bytes(4, "big") + (2).to_bytes(2, "big")
            out += b.to_bytes(2, "big") + addr.to_bytes(2, "big") + (0x2000).to_bytes(2, "big")
            out += bytes(chunk)
    return out


def main():
    eng_path, lbl, *blocks, out_path = sys.argv[1:]
    rooms, mgs = blocks, []
    music = b""
    if "--music" in blocks:                 # the music service (#72), copied to MUSIC_BASE at boot
        i = blocks.index("--music")
        music = open(blocks[i + 1], "rb").read()
        del blocks[i:i + 2]
    fixed = []                              # blocks the engine copies to a fixed address
    for opt, lab, what in (("--sfx", "sfx_dir", "sound effect player"), ("--fx", "fx_dir", "sound effects"), ("--player", "player_dir", "player sprites"), ("--player2", "player2_dir", "player with the hat"), ("--hi", "hi_dir", "engine code at $9700"),
                           ("--global", "glob_dir", "global store")):
        if opt in blocks:
            i = blocks.index(opt)
            fixed.append((blocks[i + 1], lab, what))
            del blocks[i:i + 2]
    if "--mg" in blocks:
        i = blocks.index("--mg")
        rooms, mgs = blocks[:i], blocks[i + 1:]
    engine = bytearray(open(eng_path, "rb").read())
    rdir = label(lbl, "room_dir") - ENGINE_BASE
    flash = bytearray(b"\xff" * (BANKS * BANK))
    pos = BANK                      # linear offset of bank 1, $8000

    def put(data):
        nonlocal pos
        start = pos
        flash[pos:pos + len(data)] = data
        pos += pages(len(data)) * 256
        return start

    epages = pages(len(engine))
    eng_at = pos
    pos += epages * 256
    mpages = pages(len(music))
    if mpages:
        put(music)                          # right after the engine: the boot code copies both
    for i, r in enumerate(rooms):
        data = open(r, "rb").read()
        at = put(data)
        bank, off = divmod(at, BANK)
        engine[rdir + 2 * i: rdir + 2 * i + 2] = bytes([bank, 0x80 + off // 256])
        print(f"  room {i:2d}: bank {bank:2d} ${0x8000 + off:04x}  {len(data):5d} bytes")
    mdir = label(lbl, "mg_dir") - ENGINE_BASE
    for i, m in enumerate(mgs):
        data = open(m, "rb").read()
        at = put(data)
        bank, off = divmod(at, BANK)
        engine[mdir + 2 * i: mdir + 2 * i + 2] = bytes([bank, 0x80 + off // 256])
        print(f"  mini-game {i:2d}: bank {bank:2d} ${0x8000 + off:04x}  {len(data):5d} bytes  {os.path.basename(m)}")
    for path, lab, what in fixed:
        data = open(path, "rb").read()
        at = put(data)
        bank, off = divmod(at, BANK)
        sdir = label(lbl, lab) - ENGINE_BASE
        engine[sdir:sdir + 4] = bytes([bank, 0x80 + off // 256, len(data) & 0xFF, len(data) >> 8])
        print(f"  {what}: bank {bank:2d} ${0x8000 + off:04x}  {len(data):5d} bytes")
    flash[eng_at:eng_at + len(engine)] = engine
    if pos > len(flash):
        raise SystemExit(f"cartridge full: {pos} bytes")
    flash[0x2000:0x4000] = build_boot(epages, mpages)
    used = (pos + BANK - 1) // BANK
    banks = [flash[b * BANK:(b + 1) * BANK] for b in range(used)]
    open(out_path, "wb").write(crt(banks, "COSMO BLUE 64"))
    print(f"{out_path}: engine {len(engine)} bytes ({epages} pages), music {len(music)} bytes, {len(rooms)} rooms, "
          f"{len(mgs)} mini-games, {pos} of {BANKS * BANK} bytes used ({used} of {BANKS} banks)")
    end = ENGINE_BASE + len(engine)
    print(f"engine RAM: ${ENGINE_BASE:04x}-${end - 1:04x}, {ROOMBUF - end} bytes free below ${ROOMBUF:04x}")


if __name__ == "__main__":
    main()
