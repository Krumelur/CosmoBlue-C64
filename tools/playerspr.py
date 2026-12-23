#!/usr/bin/env python3
"""Convert the player sprite sheet into C64 hardware sprites.

Each frame = 4 sprites (64 bytes each):
  0: multicolor, top half    1: multicolor, bottom half
  2: hires black outline, top 3: hires black outline, bottom
Colours: $d025 (bit pair 01) = green shirt, $d026 (11) = orange hair/hands,
individual (10) = light red skin (top) / dark grey trousers (bottom); outline sprites black.

Writes build/player.spr (raw sprite data), build/player_hat.spr (the same frames with the tin foil
hat), build/player_frames.txt and preview sheets.
Usage: playerspr.py <player.png> <out_dir>
"""
import os
import sys
from PIL import Image
from c64lib import PAL, to_index

SHEET_W, SHEET_H = 18, 37
ROWS = {"south": 1, "north": 39, "west": 77, "east": 115}
STOPS = {"south": (1, 1), "north": (1, 39), "west": (1, 153), "east": (20, 153)}
WALK = [0, 2, 4, 6]               # every second frame of the 8-frame cycle
X0, Y0 = 1, 42 - SHEET_H          # frame position inside the 24x42 double-sprite (hires x / rows)

SHIRT, HAIR, SKIN, PANTS = 5, 8, 10, 11
MC1, MC2 = SHIRT, HAIR            # shared multicolour registers


def slot_for(col, half):
    """Bit pair (0..3) for a source colour in the top (0) or bottom (1) sprite."""
    if col in (5, 13):
        return 1
    if col in (8, 9, 2):
        return 3
    if col == 10:
        return 2 if half == 0 else 3      # hands in the bottom half use the hair colour
    if col in (11, 12, 15):
        return 2 if half == 1 else 1
    return 0


PRIORITY = {2: 3, 3: 2, 1: 1, 0: 0}       # skin/trousers win over hair over shirt


def convert_frame(img):
    """img: 18x37 RGBA. Returns (mc[42][12] slots, hr[42][24] bits)."""
    mc = [[0] * 12 for _ in range(42)]
    hr = [[0] * 24 for _ in range(42)]
    px = img.load()
    for y in range(SHEET_H):
        for x in range(SHEET_W):
            r, g, b, a = px[x, y]
            if a < 128:
                continue
            c = to_index((r, g, b))
            if c in (0, 1):                 # black outline and white shoes -> outline sprite
                hr[Y0 + y][X0 + x] = 1
    for y in range(42):
        half = 0 if y < 21 else 1
        for mx in range(12):
            slots = []
            for hx in (2 * mx, 2 * mx + 1):
                sx, sy = hx - X0, y - Y0
                if 0 <= sx < SHEET_W and 0 <= sy < SHEET_H:
                    r, g, b, a = px[sx, sy]
                    if a >= 128:
                        c = to_index((r, g, b))
                        if c not in (0, 1):
                            slots.append(slot_for(c, half))
            if slots:
                mc[y][mx] = max(slots, key=lambda s: PRIORITY[s])
    return mc, hr


def sprite_bytes(rows, multicolor):
    data = bytearray()
    for row in rows:
        bits = 0
        if multicolor:
            for s in row:
                bits = (bits << 2) | s
        else:
            for b in row:
                bits = (bits << 1) | b
        data += bits.to_bytes(3, "big")
    return data + b"\x00"


def preview(mc, hr, colors):
    img = Image.new("RGBA", (24, 42), (0, 0, 0, 0))
    for y in range(42):
        col_ind = colors["top"] if y < 21 else colors["bottom"]
        pal = {1: PAL[MC1], 2: PAL[col_ind], 3: PAL[MC2]}
        for mx in range(12):
            s = mc[y][mx]
            if s:
                img.putpixel((2 * mx, y), pal[s] + (255,))
                img.putpixel((2 * mx + 1, y), pal[s] + (255,))
        for x in range(24):
            if hr[y][x]:
                img.putpixel((x, y), PAL[0] + (255,))
    return img


def main():
    sheet = Image.open(sys.argv[1]).convert("RGBA")
    out = sys.argv[2]
    frames = []
    for d in ("south", "north", "west", "east"):
        sx, sy = STOPS[d]
        frames.append((f"{d}_stop", sheet.crop((sx, sy, sx + SHEET_W, sy + SHEET_H))))
        for i in WALK:
            x = 1 + 19 * i
            frames.append((f"{d}_{i // 2}", sheet.crop((x, ROWS[d], x + SHEET_W, ROWS[d] + SHEET_H))))

    data = bytearray()
    colors = {"top": SKIN, "bottom": PANTS}
    cell = 30
    prev = Image.new("RGB", (cell * 5 * 2, 46 * 4), PAL[12])
    for n, (name, img) in enumerate(frames):
        mc, hr = convert_frame(img)
        data += sprite_bytes(mc[:21], True) + sprite_bytes(mc[21:], True)
        data += sprite_bytes(hr[:21], False) + sprite_bytes(hr[21:], False)
        row, col = divmod(n, 5)
        orig = Image.new("RGBA", (24, 42), (0, 0, 0, 0))
        orig.alpha_composite(img, (X0, Y0))
        prev.paste(orig.convert("RGB"), (col * cell, row * 46), orig)
        p = preview(mc, hr, colors)
        prev.paste(p.convert("RGB"), ((col + 5) * cell, row * 46), p)
    with open(os.path.join(out, "player.spr"), "wb") as f:
        f.write(data)
    with open(os.path.join(out, "player_frames.txt"), "w") as f:
        for n, (name, _) in enumerate(frames):
            f.write(f"{n:2d} {name}\n")
    prev.resize((prev.width * 5, prev.height * 5), Image.NEAREST).save(os.path.join(out, "player_preview.png"))
    print(f"{len(frames)} frames, {len(data)} bytes")
    hat(sys.argv[1], out, frames, colors)


# Tin foil hat (VR rooms, #64): the torn-open gummy bag on the head (player.tscn, IconGummibearTornOpen).
# A second set of all frames, build/player_hat.spr: player_look in src/engine/main.s loads it instead of
# player.spr, so furniture hides the hat like the rest of him. An upper body has three colours, and with
# the hat they are shirt, skin (light red, now the shared colour $d026, so the hands are light red
# too) and hat (HAT_FILL, the sprite's own colour). The bag is as big as the head in the original, so it
# covers all the hair here: what the drawing below leaves free takes the colour of the bag.
# '.' keeps what is there, '#' black outline, 'o' bag, 'x' nothing. HAT_DX: shift per direction (even).
HAT = """
......##......
.....#oo#.....
....#oooo#....
...#oooooo#...
..#oooooooo#..
.#oooooooooo#.
.#oooooooooo#.
..#.#.#.#.#...
"""
HAT_X, HAT_Y, HAT_FILL = 3, 5, 14
HAT_DX = {"south": 0, "north": 0, "west": 2, "east": -2}


def head_top(img):
    return next(y for y in range(img.height) if any(img.getpixel((x, y))[3] > 127 for x in range(img.width)))


def hat(player_png, out, frames, colors):
    art = HAT.strip("\n").split("\n")
    data, top0 = bytearray(), head_top(next(f for f in frames if f[0] == "south_stop")[1])
    prev = Image.new("RGB", (5 * 30, 4 * 46), PAL[6])     # VR deck floor
    for n, (name, img) in enumerate(frames):
        mc, hr = convert_frame(img)
        for y in range(20, -1, -1):                 # 2 = skin -> shared colour, 3 = hair -> bag,
            mc[y] = [{2: 3, 3: 3 if y and mc[y - 1][x] == 2 else 2}.get(s, s)    # but not the mouth
                     for x, s in enumerate(mc[y])]
        x0, y0 = HAT_X + HAT_DX[name.split("_")[0]], HAT_Y + head_top(img) - top0
        for y, row in enumerate(art[:-1] if name.startswith("north") else art):     # no edge at the back
            for x, ch in enumerate(row):
                if ch != "." and 0 <= y0 + y < 21:
                    hr[y0 + y][x0 + x] = ch == "#"
                    if ch == "o":
                        mc[y0 + y][(x0 + x) // 2] = 2
        data += sprite_bytes(mc[:21], True) + sprite_bytes(mc[21:], True)
        data += sprite_bytes(hr[:21], False) + sprite_bytes(hr[21:], False)
        for y in range(42):
            pal = {1: PAL[SHIRT], 2: PAL[HAT_FILL if y < 21 else PANTS], 3: PAL[SKIN]}
            for x in range(24):
                c = PAL[0] if hr[y][x] else pal.get(mc[y][x // 2])
                if c:
                    prev.putpixel((n % 5 * 30 + 3 + x, n // 5 * 46 + 2 + y), c)
    with open(os.path.join(out, "player_hat.spr"), "wb") as f:
        f.write(data)
    prev.resize((prev.width * 5, prev.height * 5), Image.NEAREST).save(os.path.join(out, "hat_preview.png"))
    print(f"hat: {len(frames)} frames, {len(data)} bytes")


if __name__ == "__main__":
    main()
