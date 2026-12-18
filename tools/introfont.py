#!/usr/bin/env python3
"""The intro's scroller font (#20): art/font/intro_font.txt -> 2x2-character glyphs.

Each glyph is 6x14 multicolor pixels; it goes into an 8x16 cell (one pixel of room on
every side) and gets an outline around it. Pixel values: 0 empty, 2 outline, 3 letter.

  introfont.py preview <png> [text]   picture of the font and a line of text
"""
import os
import sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "font", "intro_font.txt")
W, H = 6, 14            # drawn size
CW, CH = 8, 16          # cell size (2x2 characters)


def load(path=SRC):
    """-> {character: 16 rows of 8 pixel values}"""
    glyphs, cur, rows = {}, None, []
    for line in open(path):
        line = line.rstrip("\n")
        if line.startswith("# ") or line == "#" or not line.strip():
            continue
        if line.startswith("="):
            cur, rows = line[1:2], []
            glyphs[cur] = rows
            continue
        if len(line) != W:
            raise ValueError(f"{path}: glyph {cur!r}: row {line!r} is not {W} wide")
        rows.append(line)
    out = {}
    for ch, rows in glyphs.items():
        if len(rows) != H:
            raise ValueError(f"{path}: glyph {ch!r} has {len(rows)} rows, not {H}")
        cell = [[0] * CW for _ in range(CH)]
        for y, r in enumerate(rows):
            for x, c in enumerate(r):
                if c == "#":
                    cell[y + 1][x + 1] = 3
        for y in range(CH):
            for x in range(CW):
                if cell[y][x] == 0 and any(
                        0 <= y + dy < CH and 0 <= x + dx < CW and cell[y + dy][x + dx] == 3
                        for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                    cell[y][x] = 2
        out[ch] = cell
    return out


def preview(png, text):
    sys.path.insert(0, HERE)
    from c64lib import PAL
    g = load()
    cols = {0: PAL[0], 1: PAL[11], 2: PAL[6], 3: PAL[1]}
    chars = list(g)
    per_row = 18
    lines = [chars[i:i + per_row] for i in range(0, len(chars), per_row)]
    words, wrapped, cur = text.split(" "), [], ""
    for w in words:
        if len(cur) + len(w) + 1 > per_row + 2:
            wrapped.append(cur)
            cur = w
        else:
            cur = (cur + " " + w).strip()
    wrapped.append(cur)
    rows = lines + [[]] + [list(t) for t in wrapped]
    width = max(len(r) for r in rows) * CW
    im = Image.new("RGB", (width * 2, len(rows) * CH + 4), PAL[0])
    for ry, r in enumerate(rows):
        for i, ch in enumerate(r):
            cell = g.get(ch.upper(), g[" "])
            for y in range(CH):
                for x in range(CW):
                    v = cell[y][x]
                    sx, sy = (i * CW + x), ry * CH + y
                    if v == 0 and (sx + sy) % 2 == 0 and ry >= len(lines):
                        v = 1           # the floor's dither behind the scroll text
                    for k in range(2):
                        im.putpixel((sx * 2 + k, sy), cols[v])
    im = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
    im.save(png)


if __name__ == "__main__":
    if sys.argv[1] == "preview":
        preview(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else
                "*** COSMO BLUE - A SPACE ODOR MYSTERY *** Special greetz to the crew: HK, L!A, R@pHi ***")
