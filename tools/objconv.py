#!/usr/bin/env python3
"""Convert object sprites (hires, transparent background) to C64 multicolor resolution.

Output PNGs are "MC-native": half the width, one pixel per C64 multicolor pixel, C64 palette,
transparent background. Edit them in Aseprite with a 2:1 pixel aspect ratio.

  art/objects/auto/<name>.png    automatic conversion (regenerated every run)
  art/objects/fixed/<name>.png   hand-corrected version; wins over auto when present

Usage: objconv.py <sprite.png>... [--sheet out.png]
"""
import os
import sys
from collections import Counter
from PIL import Image
from c64lib import DARKER, PAL, to_index
from mcstyle import FAMILY


def darker(c):
    """Darker shade of the same hue for inner lines, else black (cyan lines must not turn lilac)."""
    d = DARKER.get(c, 0)
    return d if d and FAMILY.get(d) == FAMILY.get(c) else 0

HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "art", "objects")


def convert(path):
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    px = im.load()
    hw = w + (w & 1)                      # pad to even width
    mask = [[x < w and px[x, y][3] > 127 for x in range(hw)] for y in range(h)]
    col = [[to_index(px[x, y][:3]) if mask[y][x] else -1 for x in range(hw)] for y in range(h)]

    def m(y, x):
        return 0 <= y < h and 0 <= x < hw and mask[y][x]

    def sil(y, x):
        return any(not m(y + dy, x + dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1))

    def fill(y, x):
        cnt = Counter(col[yy][xx] for yy in range(y - 2, y + 3) for xx in range(x - 3, x + 4)
                      if m(yy, xx) and col[yy][xx] > 0)
        return cnt.most_common(1)[0][0] if cnt else 0

    W = hw // 2
    out = [[-1] * W for _ in range(h)]
    for y in range(h):
        for x in range(W):
            ia, ib = 2 * x, 2 * x + 1
            ma, mb = mask[y][ia], mask[y][ib]
            if not (ma or mb):
                continue
            a, b = col[y][ia], col[y][ib]
            if ma and mb:
                if a == b:
                    c = a
                    if c == 0 and not sil(y, ia) and not sil(y, ib):
                        up = m(y - 1, ia) and col[y - 1][ia] != 0
                        dn = m(y + 1, ia) and col[y + 1][ia] != 0
                        if up and dn:                     # thin inner line -> darker shade
                            f = fill(y, ia)
                            c = darker(f) if f else 0
                elif 0 in (a, b):
                    other = b if a == 0 else a
                    ox = ib if a == 0 else ia
                    nx = ox + 1 if a == 0 else ox - 1
                    thin = not m(y, nx) or col[y][nx] == 0
                    bx = ia if a == 0 else ib
                    if thin:
                        c = other
                    else:
                        c = 0 if sil(y, bx) else darker(other)
                else:
                    cnt = Counter(col[yy][xx] for yy in range(y - 3, y + 4) for xx in range(ia - 3, ia + 5)
                                  if m(yy, xx))
                    c = a if cnt[a] <= cnt[b] else b
            else:
                c = a if ma else b
            out[y][x] = c

    # Grilles / spindles: runs of half-transparent black pairs ("0." or ".0") would merge into
    # a solid black block. Alternate bar and gap instead so the structure stays readable.
    for y in range(h):
        x = 0
        while x < W:
            def half_black(xx):
                ia, ib = 2 * xx, 2 * xx + 1
                return mask[y][ia] != mask[y][ib] and out[y][xx] == 0
            if half_black(x):
                start = x
                while x < W and half_black(x):
                    x += 1
                run = x - start
                if run >= 2:
                    for i in range(run):
                        if i % 2 == 0:
                            out[y][start + i] = -1
            else:
                x += 1
    return out


def save_mc(out, path):
    h, W = len(out), len(out[0])
    im = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    for y in range(h):
        for x in range(W):
            if out[y][x] >= 0:
                im.putpixel((x, y), PAL[out[y][x]] + (255,))
    im.save(path)


def load_mc(path):
    im = Image.open(path).convert("RGBA")
    return [[to_index(im.getpixel((x, y))[:3]) if im.getpixel((x, y))[3] > 127 else -1
             for x in range(im.width)] for y in range(im.height)]


def sheet(paths, dest, scale=4):
    """Contact sheet: original | C64 result (fixed if present), on magenta."""
    tiles = []
    for p in paths:
        name = os.path.splitext(os.path.basename(p))[0]
        orig = Image.open(p).convert("RGBA")
        fixed = os.path.join(ART, "fixed", name + ".png")
        mc = Image.open(fixed if os.path.exists(fixed) else os.path.join(ART, "auto", name + ".png"))
        mc = mc.resize((mc.width * 2, mc.height), Image.NEAREST)
        w, h = orig.width + mc.width + 6, max(orig.height, mc.height)
        t = Image.new("RGBA", (w, h), (255, 0, 255, 255))
        t.alpha_composite(orig, (0, 0))
        t.alpha_composite(mc, (orig.width + 6, 0))
        tiles.append((name, t))
    cols_w = min(330, sum(t.width + 10 for _, t in tiles))
    x = y = rowh = 0
    pos = []
    for name, t in tiles:
        if x + t.width > cols_w and x > 0:
            x, y, rowh = 0, y + rowh + 6, 0
        pos.append((x, y))
        x += t.width + 10
        rowh = max(rowh, t.height)
    total = Image.new("RGB", (cols_w, y + rowh), (40, 40, 40))
    for (name, t), (px_, py) in zip(tiles, pos):
        total.paste(t.convert("RGB"), (px_, py))
    total.resize((total.width * scale, total.height * scale), Image.NEAREST).save(dest)


def main():
    args = sys.argv[1:]
    dest = None
    scale = 4
    if "--scale" in args:
        i = args.index("--scale")
        scale = int(args[i + 1])
        del args[i:i + 2]
    if "--sheet" in args:
        i = args.index("--sheet")
        dest = args[i + 1]
        del args[i:i + 2]
    global ART
    if "--art" in args:
        i = args.index("--art")
        ART = os.path.join(HERE, "..", "art", args[i + 1])
        del args[i:i + 2]
    os.makedirs(os.path.join(ART, "auto"), exist_ok=True)
    os.makedirs(os.path.join(ART, "fixed"), exist_ok=True)
    for p in args:
        name = os.path.splitext(os.path.basename(p))[0]
        save_mc(convert(p), os.path.join(ART, "auto", name + ".png"))
    if dest:
        sheet(args, dest, scale)
    print(f"converted {len(args)} objects")


if __name__ == "__main__":
    main()
