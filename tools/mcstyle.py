#!/usr/bin/env python3
"""Stylised room conversion 320x200 -> C64 multicolor 160x200.

Inputs (from capture_room.gd): <prefix>_env.png (walls/floor only), <prefix>_bg.png (room without player).
Output: <out>.kla, <out>_c64.png, <out>_c64_3x.png

Usage: mcstyle.py <prefix> <out>
"""
import sys
from collections import Counter
from c64lib import (DARKER, LIGHTER, dither, load_indexed, reduce_cells,
                    save_preview, write_koala)

W, H = 160, 200
WALL, FLOOR, CARPET, VOID = 12, 11, 15, 0


FAMILY = {}
for fam, cols in enumerate(((0, 11, 12, 15, 1), (6, 4, 14), (3,), (9, 2, 8, 10, 7), (5, 13))):
    for c in cols:
        FAMILY[c] = fam


def shade(c, d):
    """Re-shading may only change brightness, not hue: d if it is in c's colour family
    (black only for greys), else c. Keeps e.g. purple walls from turning cyan and
    blue floors from turning black."""
    return d if FAMILY.get(c) == FAMILY.get(d) else c


def band(t, x, y, base, other):
    """Calm C64-style shading: solid base, a checkerboard transition band, solid other."""
    if t < 0.4:
        return base
    if t < 0.75:
        return other if (x + y) & 1 else base
    return other


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def main():
    prefix, out = sys.argv[1], sys.argv[2]
    pre = "--pre" in sys.argv      # objects are already C64 art (pixel pairs identical)
    flatwalls = "--flatwalls" in sys.argv or "--noshade" in sys.argv   # walls keep flat colours
    noshade = "--noshade" in sys.argv                                  # no re-shading at all
    plainwalls = "--plainwalls" in sys.argv     # wall texture (stripes, panels) -> main wall colour
    env = load_indexed(prefix + "_env.png")
    full = load_indexed(prefix + "_bg.png")
    hw = 320
    from PIL import Image
    oim = Image.open(prefix + "_obj.png").convert("RGB").load()
    mask = [[oim[x, y] != (255, 0, 255) for x in range(hw)] for y in range(H)]

    def layer(name):
        im = Image.open(prefix + name).convert("RGB").load()
        return [[im[x, y] != (255, 0, 255) for x in range(hw)] for y in range(H)]
    wallm, floorm = layer("_wallmask.png"), layer("_floormask.png")

    # --- room geometry -------------------------------------------------------
    wall_cols = Counter(env[y][x] for y in range(H) for x in range(hw) if wallm[y][x] and env[y][x])
    WALLC = wall_cols.most_common(1)[0][0] if wall_cols else WALL
    corner = None
    for y in range(4, 60):
        for x in range(1, hw - 1):
            if wallm[y][x] and env[y][x] == 0 and env[y][x - 1] == WALLC and env[y][x + 1] == WALLC:
                corner = x // 2
                break
        if corner:
            break
    corner = corner or W // 2
    wall_x = [x // 2 for y in range(H) for x in range(hw) if wallm[y][x]]
    left_x, right_x = (min(wall_x), max(wall_x)) if wall_x else (0, W - 1)   # VR rooms have no walls

    # --- 1) environment, re-shaded at 160 ---------------------------------------
    kind = [[None] * W for _ in range(H)]     # "wall", "floor", "carpet" or None
    base = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            a, b = env[y][2 * x], env[y][2 * x + 1]
            if a == b:
                c = a
            elif 0 in (a, b):
                # hires dither with black (e.g. 50 % floor stripes): keep it as an MC
                # checkerboard instead of turning the whole area black
                # (a checkerboard flips between rows; a vertical 1-px line does not)
                flipped = lambda yy: 0 <= yy < H and (env[yy][2 * x], env[yy][2 * x + 1]) == (b, a)
                c = (a or b) if (flipped(y - 1) or flipped(y + 1)) and (x + y) & 1 else 0
            else:
                c = a
            base[y][x] = c
            if plainwalls and wallm[y][2 * x] and c not in (0, WALLC) and not floorm[y][2 * x]:
                c = base[y][x] = WALLC
            if wallm[y][2 * x] and c == WALLC:
                kind[y][x] = "wall"
            elif floorm[y][2 * x] and c != 0:
                carpetish = c == CARPET or (c == WALL and (CARPET in (a, b) or (
                    0 < y < H - 1 and env[y - 1][2 * x] == CARPET and env[y + 1][2 * x] == CARPET)))
                kind[y][x] = "carpet" if carpetish else "floor"

    if plainwalls:    # single texture pixels left inside a wall (where floor tiles reach under it)
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if kind[y][x] != "wall" and wallm[y][2 * x] and kind[y - 1][x] == kind[y + 1][x] == \
                        kind[y][x - 1] == kind[y][x + 1] == "wall":
                    kind[y][x], base[y][x] = "wall", WALLC

    pts = [(x, y) for y in range(H) for x in range(W) if kind[y][x] == "carpet"] or \
          [(x, y) for y in range(H) for x in range(W) if kind[y][x] == "floor"] or \
          [(W // 2, H // 2)]          # no floor at all (e.g. VR rooms)
    ccx = sum(p[0] for p in pts) / len(pts)
    ccy = sum(p[1] for p in pts) / len(pts)
    dmax = max([abs(x - ccx) + abs(y - ccy) for y in range(H) for x in range(W)
                if kind[y][x] == "floor"] or [1])

    lo = [[0] * W for _ in range(H)]
    for y in range(H):
        for x in range(W):
            k, c = kind[y][x], base[y][x]
            if k == "wall" and flatwalls:
                lo[y][x] = c
            elif k == "floor" and noshade:
                lo[y][x] = c
            elif k == "wall":
                if x <= corner:   # left wall: in shadow, only its far end darkens
                    t = (corner - x) / max(1, corner - left_x)
                    lo[y][x] = band((t - 0.55) / 0.45 * 0.9, x, y, c, shade(c, DARKER[c]))
                else:             # right wall: lit
                    t = (x - corner) / max(1, right_x - corner)
                    lo[y][x] = band(1 - t * 1.4 + 0.2, x, y, c, shade(c, LIGHTER[c]))
            elif k == "floor":
                d = abs(x - ccx) + abs(y - ccy)
                t = (d / dmax - 0.72) / 0.28 if y > ccy - 8 else 0
                if any(0 <= y - j and kind[y - j][x] == "wall" for j in (1, 2)):
                    t = max(t, 0.5)               # contact shadow along the walls
                lo[y][x] = band(t, x, y, c, shade(c, DARKER[c]))
            elif k == "carpet":
                dot = (y % 4 == 1) and ((x + (y // 4) * 2) % 4 == 0)
                lo[y][x] = WALL if dot else CARPET
            else:
                lo[y][x] = c

    # --- 2) object shadows on the floor (light from the upper left) -------------
    omask = [[mask[y][2 * x] or mask[y][2 * x + 1] for x in range(W)] for y in range(H)]
    for x in range(W if not noshade else 0):
        bottom = None
        for y in range(H - 1, -1, -1):
            if omask[y][x]:
                bottom = y if bottom is None else bottom
            elif bottom is not None:
                bottom = None
            if bottom is not None and bottom - y < 6:   # only the lowest rows cast a shadow
                for dy, dx in ((2, 1), (3, 2)):
                    sx, sy = x + dx, y + dy
                    if 0 <= sx < W and 0 <= sy < H and not omask[sy][sx]:
                        if kind[sy][sx] == "carpet":
                            lo[sy][sx] = WALL
                        elif kind[sy][sx] == "floor" and (sx + sy) & 1:
                            lo[sy][sx] = shade(base[sy][sx], DARKER[base[sy][sx]])

    # --- 3) objects: silhouette stays black, inner lines become darker shades ----
    def is_sil(y, x):
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                yy, xx = y + dy, x + dx
                if 0 <= yy < H and 0 <= xx < hw and not mask[yy][xx]:
                    return True
        return False

    def local_fill(y, x):
        cnt = Counter()
        for dy in range(-2, 3):
            for dx in range(-3, 4):
                yy, xx = y + dy, x + dx
                if 0 <= yy < H and 0 <= xx < hw and mask[yy][xx] and full[yy][xx] != 0:
                    cnt[full[yy][xx]] += 1
        return cnt.most_common(1)[0][0] if cnt else 0

    for y in range(H):
        for x in range(W):
            ma, mb = mask[y][2 * x], mask[y][2 * x + 1]
            if not (ma or mb):
                continue
            a, b = full[y][2 * x], full[y][2 * x + 1]
            if pre:
                lo[y][x] = a if ma else b
                continue
            if ma and mb:
                if a == b:
                    c = a
                    if c == 0 and not is_sil(y, 2 * x) and not is_sil(y, 2 * x + 1):
                        fill = local_fill(y, 2 * x)
                        c = DARKER.get(fill, 0) if fill else 0
                elif 0 in (a, b):
                    other = b if a == 0 else a
                    bx = 2 * x if a == 0 else 2 * x + 1
                    ox = 2 * x + 1 if a == 0 else 2 * x      # position of the coloured pixel
                    nx = ox + 1 if a == 0 else ox - 1          # its neighbour outside the pair
                    thin = not (0 <= nx < hw) or not mask[y][nx] or full[y][nx] == 0
                    if thin:
                        c = other                              # thin part: keep its colour
                    else:
                        c = 0 if is_sil(y, bx) else DARKER.get(other, 0)
                else:
                    cnt = Counter(full[yy][xx] for yy in range(max(0, y - 3), min(H, y + 4))
                                  for xx in range(max(0, 2 * x - 3), min(hw, 2 * x + 5)))
                    c = a if cnt[a] <= cnt[b] else b
            else:
                c = a if ma else b
            lo[y][x] = c

    before = [row[:] for row in lo]
    bitmap, screen, colram, clash = reduce_cells(lo)
    # pixels the 4-colours-per-cell limit changed: where objects look different in this room
    from PIL import Image as _I
    save_preview(lo, out + "_c64.png")
    im = _I.open(out + "_c64.png").convert("RGB").resize((W * 2, H))
    px = im.load()
    for y in range(H):
        for x in range(W):
            if before[y][x] != lo[y][x]:
                px[2 * x, y] = px[2 * x + 1, y] = (255, 0, 0)
    im.save(out + "_clash.png")
    write_koala(out + ".kla", bitmap, screen, colram)
    print(f"{out}: wallcolour={WALLC} corner={corner} walls={left_x}..{right_x} centre=({ccx:.0f},{ccy:.0f}) clashes={clash}")


if __name__ == "__main__":
    main()
