#!/usr/bin/env python3
"""Hand-designed C64 versions of objects the automatic conversion cannot do well.
Designs are fills in MC pixels ('.' empty, hex = C64 colour, 'F'/'S' = frame/seat colour of
the variant); a black outline is added. Writes art/objects/fixed/<name>.png (MC-native width)."""
import os, sys
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c64lib import PAL

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Chair, back on the left. Slats: the black outline between the posts shows the gaps.
CHAIR = """
...FF....
..F00F...
.F0.0F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.0.F...
F0.00F...
F0.0FFF..
F00FSSFF.
F0FSSSSF.
FFSSSSSSF
FSSSSSSSF
.FFSSSFF.
F..FFF..F
F...F...F
F...F...F
F...F...F
F...F...F
....F....
....F....
"""
CHAIRS = {
    "object_chair_1": ("8", "9", False),
    "object_chair_1_remapped": ("8", "9", False),
    "object_chair_1_rotated": ("8", "9", False),
    "object_chair_1_metal": ("f", "b", False),
    "object_chair_1_rotated_metal": ("f", "b", False),
}


# Water / Space Cola dispenser (Moon party area), the American office kind: an upside-down
# water bottle (rounded end with two ridges, cyan water, neck into the box),
# a box with a light left side, a grey right side with a door, thin black legs.
DISPENSER = """
..111..
.11111.
.fffff.
.11111.
.fffff.
.33333.
.33333.
.33333.
.33333.
.33333.
..333..
fffffff
fff0ccc
fff0ccc
fff0ccc
fff0cbb
fff0cbb
fff0cbb
fff0cbb
fff0c1b
fff0cbb
fff0cbb
fff0cbb
fff0cbb
fff0ccc
fff0ccc
fffcccc
.ffccc.
0..0..0
0..0..0
0..0..0
0..0..0
0..0..0
0..0..0
"""
SINGLE = {"object_water_dispenser": (DISPENSER, 7)}


def outline(rows, w):
    rows = [list(r.ljust(w, ".")) for r in rows]
    rows = [["."] * w] + rows + [["."] * w]
    rows = [["."] + r + ["."] for r in rows]
    h, w2 = len(rows), w + 2
    out = [r[:] for r in rows]
    for y in range(h):
        for x in range(w2):
            if rows[y][x] == "." and any(0 <= y + dy < h and 0 <= x + dx < w2 and rows[y + dy][x + dx] not in ".0"
                                         for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                out[y][x] = "0"
    return out


def save(name, rows):
    h, w = len(rows), len(rows[0])
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != ".":
                im.putpixel((x, y), PAL[int(ch, 16)] + (255,))
    im.save(os.path.join(ROOT, "art", "objects", "fixed", name + ".png"))


def main():
    for name, (f, s, mirror) in CHAIRS.items():
        rows = [r.replace("F", f).replace("S", s) for r in CHAIR.strip("\n").split("\n")]
        if mirror:
            rows = [r[::-1] for r in rows]
        save(name, outline(rows, 9))
    for name, (design, w) in SINGLE.items():
        save(name, outline(design.strip("\n").split("\n"), w))
    print("ok", len(CHAIRS) + len(SINGLE))


if __name__ == "__main__":
    main()
