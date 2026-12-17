"""Shared C64 multicolor helpers: palette, colour-cell reduction, Koala output, previews."""
from collections import Counter
from PIL import Image

# CosmoBlue's own C64 palette (as used in the Godot assets), index = C64 colour number.
PAL = [
    (0, 0, 0), (255, 255, 255), (159, 78, 68), (106, 191, 198),
    (160, 87, 163), (92, 171, 94), (80, 69, 155), (201, 212, 135),
    (161, 104, 60), (109, 84, 18), (203, 126, 117), (98, 98, 98),
    (137, 137, 137), (154, 226, 155), (136, 126, 203), (173, 173, 173),
]
ALIASES = {(20, 20, 20): 0, (176, 176, 176): 15}

# Hue-preserving one-step-darker / lighter ramps.
DARKER = {1: 15, 15: 12, 12: 11, 11: 0, 7: 8, 13: 5, 5: 11, 3: 14, 14: 6, 6: 0,
          10: 2, 2: 9, 8: 9, 9: 0, 4: 6, 0: 0}
LIGHTER = {0: 11, 11: 12, 12: 15, 15: 1, 9: 8, 8: 10, 6: 14, 14: 3, 2: 10, 10: 7,
           5: 13, 13: 1, 4: 14, 3: 1, 7: 1, 1: 1}

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def dist(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b))


def to_index(rgb):
    if rgb in ALIASES:
        return ALIASES[rgb]
    return min(range(16), key=lambda i: dist(PAL[i], rgb))


def load_indexed(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    cache = {}
    out = []
    for y in range(h):
        row = []
        for x in range(w):
            rgb = px[x, y]
            if rgb not in cache:
                cache[rgb] = to_index(rgb)
            row.append(cache[rgb])
        out.append(row)
    return out


def dither(level, x, y):
    """True if a pixel at (x, y) should take the 'other' colour for level 0..16."""
    return BAYER4[y & 3][x & 3] < level


def reduce_cells(lo, bg=0):
    """Fit a 160x200 index image into multicolor cells (in place). Returns (bitmap, screen, colram, clashes)."""
    bitmap, screen, colram = bytearray(8000), bytearray(1000), bytearray(1000)
    clash = 0
    for cy in range(25):
        for cx in range(40):
            cells = [(cy * 8 + r, cx * 4 + c) for r in range(8) for c in range(4)]
            cnt = Counter(lo[y][x] for y, x in cells)
            cnt.pop(bg, None)
            chosen = [c for c, _ in cnt.most_common(3)]
            if len(cnt) > 3:
                clash += 1
            while len(chosen) < 3:
                chosen.append(0)
            slots = [bg] + chosen
            screen[cy * 40 + cx] = (slots[1] << 4) | slots[2]
            colram[cy * 40 + cx] = slots[3]
            for r in range(8):
                byte = 0
                for c in range(4):
                    y, x = cy * 8 + r, cx * 4 + c
                    col = lo[y][x]
                    idx = slots.index(col) if col in slots else \
                        min(range(4), key=lambda i: dist(PAL[slots[i]], PAL[col]))
                    lo[y][x] = slots[idx]
                    byte = (byte << 2) | idx
                bitmap[cy * 320 + cx * 8 + r] = byte
    return bitmap, screen, colram, clash


def write_koala(path, bitmap, screen, colram, bg=0):
    with open(path, "wb") as f:
        f.write(bytes([0x00, 0x60]) + bitmap + screen + colram + bytes([bg]))


def save_preview(lo, path, scale=3):
    h, w = len(lo), len(lo[0])
    im = Image.new("RGB", (w * 2, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            px[2 * x, y] = px[2 * x + 1, y] = PAL[lo[y][x]]
    im.save(path)
    if scale > 1:
        im.resize((w * 2 * scale, h * scale), Image.NEAREST).save(path.replace(".png", f"_{scale}x.png"))
