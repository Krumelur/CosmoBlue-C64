#!/usr/bin/env python3
"""Data of the asteroid flight (#30, src/minigames/spaceflight.s): sprites and road from the
original's pictures, texts, and the tuning values and asteroid table of
src/minigames/spaceflight.tune.

  spaceflight_gfx.py <out.inc>          also writes <out>Defs.inc (constants) (called by build.sh; preview in build/review)

It also plays the whole flight on paper: does every asteroid get its hardware sprites, and is
there a way through without a hit?
"""
import math
import os
import random
import sys
import textwrap

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
from cbscript import to_screen                                 # noqa: E402

ASSETS = os.path.join(ROOT, "godot", "assets")
TUNE = os.path.join(ROOT, "src", "minigames", "spaceflight.tune")
FPS = 50
KINDS = ["small", "medium", "big"]
FILES = {k: f"asteroids/asteroid_{k}.png" for k in KINDS}
# collision circles of the asteroids and the capsule of the shuttle (Asteroid/*.tscn,
# playershuttle.tscn): radius; the capsule stands upright, 3 pixels above the centre
RADIUS = {"small": 7.64, "medium": 10.0, "big": 18.59}
CAPSULE_R, CAPSULE_H, CAPSULE_DY = 8.983, 24.832, -3
HALF = {"small": 8, "medium": 10, "big": 20}      # half the height: "touches the top edge"
BIAS = 56                      # y in the program = pixel line + BIAS
ROAD_ROWS = 22                 # character rows of the road (as in the original); below them the display
CLIP = 51 + 8 * ROAD_ROWS - 3  # raster line where the sprites are cut off
PERIOD = 44                    # the road repeats after this many lines
SPRITE0 = 0x80                 # first sprite pointer: $E000 in VIC bank 3
MORE = 0x1F                    # the engine's "more follows" triangle (MORECHR in main.s)
NSTARS = 12
NEXH, EXH_LEN = 6, 18          # exhaust: pictures, frames until it repeats

BLACK, WHITE, GREY = (0, 0, 0), (255, 255, 255), (173, 173, 173)
RED, PINK, CYAN = (159, 78, 68), (203, 126, 117), (106, 191, 198)

TEXTS = {      # translations.csv, column en
    "start": "Ah, nothing like a smooth ride on Astro Beltway 42! Just me, the stars, and hopefully "
             "no asteroids. Or, if there are any, let’s keep them on the shoulder, yeah?",
    "memo": "Phew, looks like the asteroids got the memo! Staying right on the shoulder. Let’s hope "
            "they keep their distance.",
    "buckle": "Great. Buckle up!",
    "made": "Made it! That was intense! I think my reactions are officially on a-steroids now!",
}
TOTAL_DISTANCE = 1008          # spaceflight.gd:16


# ------------------------------------------------------------------ tuning file ---------
def read_tune(path=TUNE):
    t, table, evading, quiet, in_table = {}, [], None, None, False
    for n, line in enumerate(open(path), 1):
        w = line.split("#")[0].split()
        if not w:
            continue
        try:
            if w[0] == "asteroids":
                in_table = True
            elif w[0] == "evading":
                evading = len(table)
            elif w[0] == "quiet":
                quiet = len(table)
            elif in_table:
                table.append((round(float(w[0]) * FPS), KINDS.index(w[1]), int(w[2])))
            else:
                t[w[0]] = [float(v) for v in w[1:]]
        except (ValueError, IndexError):
            raise SystemExit(f"{path}:{n}: cannot read {line.strip()!r}")
    need = {"pace": 1, "road": 1, "stars": 2, "big": 1, "medium": 1, "small": 1, "shuttle": 1, "start": 2,
            "limits": 4, "forgive": 1, "safe": 1, "page": 1, "retry": 1}
    for k, c in need.items():
        if len(t.get(k, ())) != c:
            raise SystemExit(f"{path}: {k} needs {c} value(s)")
    if not t.get("damage") or evading is None or quiet is None:
        raise SystemExit(f"{path}: damage, evading or quiet is missing")
    pace = t["pace"][0]
    if not 0.5 <= pace <= 2:
        raise SystemExit(f"{path}: pace must be 0.5-2")
    for k in KINDS + ["road", "stars"]:         # (not the shuttle)
        t[k] = [v * pace for v in t[k]]
    table = [(round(f / pace), k, x) for f, k, x in table]
    if [a[0] for a in table] != sorted(a[0] for a in table):
        raise SystemExit(f"{path}: the asteroids must be in the order of their times")
    if not 0 < evading < quiet < len(table) < 250:
        raise SystemExit(f"{path}: evading and quiet must stand inside the table (at most 249)")
    if any(not 12 <= x <= 300 for _, _, x in table):
        raise SystemExit(f"{path}: x of an asteroid must be 12-300")
    x0, x1, y0, y1 = t["limits"]
    if not (24 <= x0 < x1 <= 243 and 12 <= y0 < y1 <= 160):
        raise SystemExit(f"{path}: limits must stay inside x 24-243, y 12-160")
    if max(t[k][0] for k in KINDS + ["road", "shuttle"]) > 200 or t["stars"][1] >= 50:
        raise SystemExit(f"{path}: a speed is too high (at most 200, stars 49)")
    return t, table, evading, quiet


def fix(pps):
    """Pixels per second -> pixels per frame, 8.8 fixed point."""
    return round(pps * 256 / FPS)


# ------------------------------------------------------------------ pictures ------------
def load(name):
    return Image.open(os.path.join(ASSETS, name)).convert("RGBA")


def colour(im, x, y):
    if not (0 <= x < im.width and 0 <= y < im.height):
        return None
    p = im.getpixel((x, y))
    return p[:3] if p[3] else None


def multicolor(im, w, h, dx):
    """Picture -> w x h double-wide pixels: 0 clear, 1 black, 2 grey, 3 white. Every second
    column is taken, but a white highlight or a black line of one pixel stays visible."""
    out = [[0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            a, b = (colour(im, 2 * x + i - dx, y) for i in (0, 1))
            if WHITE in (a, b):
                v = 3
            elif a is None or b is None:
                v = 0 if a is b else 1          # the outline
            elif a == b:
                v = 1 if a == BLACK else 2
            else:           # one pixel each: a thin line stays, else every second time
                g = 2 * x - dx + (a == BLACK)       # the grey one
                thin = colour(im, g - 1, y) != GREY and colour(im, g + 1, y) != GREY
                v = 2 if thin or x % 2 else 1
            out[y][x] = v
    return out


def mc_sprite(px, x0, y0):
    b = []
    for y in range(21):
        for c in range(3):
            v = 0
            for x in range(4):
                v = v << 2 | (px[y0 + y][x0 + c * 4 + x])
            b.append(v)
    return b + [0]


def hires_sprite(points):
    b = [0] * 64
    for x, y in points:
        b[y * 3 + x // 8] |= 0x80 >> (x % 8)
    return b


def exhaust():
    """The white dots behind the shuttle (Exhausts in spaceflight.tscn: 0.75 s, 25-35 px/s,
    pushed apart), as NEXH pictures that repeat."""
    rnd = random.Random(42)
    parts = [(rnd.uniform(-4, 4), rnd.uniform(-1, 3), rnd.uniform(25, 35), rnd.uniform(0, 1),
              rnd.uniform(0.6, 0.75)) for _ in range(9)]
    out = []
    for f in range(NEXH):
        pts = set()
        for x, y, v, ph, life in parts:
            for again in range(3):          # every dot is born again after EXH_LEN frames
                age = ((f / NEXH + ph) % 1 + again) * EXH_LEN / FPS
                if age < life:
                    px, py = round(12 + x * (1 + 1.5 * age)), round(1 + y + v * age)
                    if 0 <= px < 24 and 0 <= py < 18:      # (see `events` in spaceflight.s)
                        pts.add((px, py))
        out.append(hires_sprite(pts))
    return out


def sprites():
    """-> list of (name, 64 bytes)"""
    big = multicolor(load(FILES["big"]), 24, 42, 2)
    out = [("BIG", mc_sprite(big, 0, 0)), ("BIG_TR", mc_sprite(big, 12, 0)),
           ("BIG_BL", mc_sprite(big, 0, 21)), ("BIG_BR", mc_sprite(big, 12, 21))]
    for k, dx in (("medium", 0), ("small", 4)):
        out.append((k.upper(), mc_sprite(multicolor(load(FILES[k]), 12, 21, dx), 0, 0)))
    # the shuttle: two hires sprites, the second one cyan above line 11 and light red below;
    # line 11 of it stays empty (two cyan pixels less), so the colour change has a line's time.
    # The black lines inside the shuttle become red: as holes they would show the road's lines.
    im = load("objects/object_shuttle_top_view.png")
    px = {(x, y): colour(im, x, y) for y in range(im.height) for x in range(im.width)}
    def inside(x, y):
        lit = [any(px.get((x + dx * i, y + dy * i)) not in (None, BLACK) for i in range(1, 20))
               for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))]
        return lit[0] and lit[1] or lit[2] and lit[3]

    out.append(("SHIP_R", hires_sprite([(x + 2, y) for (x, y), c in px.items()
                                        if c == RED or (c == BLACK and inside(x, y)) or (c == CYAN and y == 11)])))
    out.append(("SHIP_C", hires_sprite([(x + 2, y) for (x, y), c in px.items()
                                        if (c == CYAN and y < 11) or (c == PINK and y > 11)])))
    out += [("EXHAUST" if i == 0 else f"EXHAUST{i}", s) for i, s in enumerate(exhaust())]
    out.append(("BLANK", [0] * 64))
    return out


def road():
    """Four columns of one repeat of the road: the edge (multicolor: 1 red, 2 white) and the
    three dashed lines (hires). -> [(name, bytes, screen columns)]"""
    im = load("asteroids/spacehighway.png")
    edge = []
    for y in range(PERIOD):
        v = 0
        for i in range(3):              # the 5 inner pixels (77-81) as 3 double-wide ones
            c = colour(im, 77 + 2 * i if i < 2 else 80, y)
            v = v << 2 | {RED: 1, WHITE: 2}.get(c, 0)
        edge.append(v << 2)
    out = [("edge", edge, (9, 30))]
    for x in (116, 158, 200):
        bits = 0xC0 >> (x % 8)
        out.append((f"dash{x}", [bits if colour(im, x, y) == WHITE else 0 for y in range(PERIOD)],
                    (x // 8,)))
    return out


# ------------------------------------------------------------------ rules ---------------
def reach_tables(forgive):
    """kind -> for dy = asteroid - shuttle, -48..47: a hit if |dx| is smaller than this."""
    out = []
    for k in KINDS:
        r = RADIUS[k] + CAPSULE_R - forgive
        row = []
        for dy in range(-48, 48):
            d = max(0.0, abs(dy - CAPSULE_DY) - (CAPSULE_H / 2 - CAPSULE_R))
            row.append(math.ceil(math.sqrt(r * r - d * d)) if d < r else 0)
        out.append(row)
    return out


def positions(t, table):
    """Every frame: the asteroids on the screen as (number, kind, x, y), as the program
    moves them."""
    speed = [fix(t[k][0]) for k in KINDS]
    f, n, act = 0, 0, []
    while n < len(table) or act:
        while n < len(table) and table[n][0] <= f:
            act.append([n, table[n][1], table[n][2], (BIAS - HALF[KINDS[table[n][1]]]) << 8])
            n += 1
        for a in act:
            a[3] += speed[a[1]]
        act = [a for a in act if (a[3] >> 8) < BIAS + 8 * ROAD_ROWS + HALF[KINDS[a[1]]]]
        yield f, [(a[0], a[1], a[2], (a[3] >> 8) - BIAS) for a in act]
        f += 1


def check_sprites(t, table):
    """The multiplexer on paper: sprites sorted by height take the 6 hardware sprites in
    turn. -> (most asteroids, most sprites, smallest spare time in lines, problems)"""
    most_a = most_v = 0
    spare, bad = 999, {}
    for f, act in positions(t, table):
        v = []
        for n, k, x, y in act:
            if k == 2:
                v += [(y + 30, n)] * 2 + [(y + 51, n)] * 2
            else:
                v.append((y + (42 if k == 0 else 40), n))
        v = sorted(a for a in v if a[0] < CLIP)
        most_a, most_v = max(most_a, len(act)), max(most_v, len(v))
        for i in range(6, len(v)):
            y, n = v[i]
            left = y - (v[i - 6][0] + 22)      # lines to set it: up to 3 for each of a pair
            spare = min(spare, left)
            if left < 6:
                bad[n] = f
    return most_a, most_v, spare, bad


def winnable(t, table, evading, margin=0):
    """Is there a way through without a hit? All places the shuttle can be in, every 4th
    frame, on a grid of 2 pixels (one bit per place). margin: pixels to keep away. -> True, the smallest part of the road
    that stays reachable, the way (x, y for every 4 frames, for make flighttest), or
    False, the time where it ends, None."""
    reach = reach_tables(t["forgive"][0] - margin)
    x0, x1, y0, y1 = (int(v) for v in t["limits"])
    w, h = (x1 - x0) // 2 + 1, (y1 - y0) // 2 + 1
    full = (1 << w) - 1
    can = [full] * h
    worst = w * h
    hist = []                       # (frame, can) before every move
    step = max(1, int(t["shuttle"][0] / FPS * 4 / 2 * 0.71))     # diagonal speed, both axes
    for f, act in positions(t, table):
        if f < table[evading][0]:
            continue
        if f % 4 == 0:
            hist.append((f, can))
            for _ in range(step):
                g = [r | r << 1 | r >> 1 for r in can]
                can = [(g[i] | (g[i - 1] if i else 0) | (g[i + 1] if i + 1 < h else 0)) & full
                       for i in range(h)]
        for n, k, x, y in act:
            for i in range(h):
                dy = y - (y0 + 2 * i)
                r = reach[k][dy + 48] if -48 <= dy < 48 else 0
                if r:
                    lo, hi = max(0, (x - r - x0) // 2 + 1), min(w - 1, (x + r - x0 - 1) // 2)
                    if lo <= hi:
                        can[i] &= ~(((1 << (hi - lo + 1)) - 1) << lo)
        worst = min(worst, sum(bin(r).count("1") for r in can))
        if not worst:
            return False, f / FPS, None
    # back from the end, as near to the middle of the road as possible
    mid = (w // 2, h * 3 // 4)
    cost = lambda p: abs(p[0] - mid[0]) + abs(p[1] - mid[1])
    p = min(((i, j) for j in range(h) for i in range(w) if can[j] >> i & 1), key=cost)
    way = []
    for f, c in reversed(hist):
        p = min(((i, j) for j in range(max(0, p[1] - step), min(h, p[1] + step + 1))
                 for i in range(max(0, p[0] - step), min(w, p[0] + step + 1)) if c[j] >> i & 1),
                key=cost)
        way.append((x0 + 2 * p[0], y0 + 2 * p[1]))
    way.reverse()
    return True, worst / (w * h), way


# ------------------------------------------------------------------ output --------------
def by(b):
    return ", ".join(str(v) for v in b)


def rows(name, data, n=24):
    return [f"{name}:"] + ["  .byte " + by(data[i:i + n]) for i in range(0, len(data), n)]


def text_pages(s, waits):
    """-> pages of 2 lines of 40 characters, like the text window of the rooms. waits:
    every page waits for fire and shows the triangle; else it goes on by itself."""
    lines = textwrap.wrap(s, 38, break_on_hyphens=False)
    pages = []
    for i in range(0, len(lines), 2):
        p = []
        for ln in (lines[i:i + 2] + [""])[:2]:
            p += to_screen((" " + ln).ljust(40))
        if waits:
            p[79] = MORE
        pages.append(p)
    return pages


def preview(spr, path):
    d = dict(spr)
    pal = {0: (40, 40, 70), 1: BLACK, 2: GREY, 3: WHITE}
    im = Image.new("RGB", (220, 50), pal[0])

    def mc(name, x0, y0):
        for y in range(21):
            for x in range(12):
                v = d[name][y * 3 + x // 4] >> (6 - 2 * (x % 4)) & 3
                if v:
                    im.putpixel((x0 + 2 * x, y0 + y), pal[v])
                    im.putpixel((x0 + 2 * x + 1, y0 + y), pal[v])

    def hi(name, x0, y0, col):
        for y in range(21):
            for x in range(24):
                if d[name][y * 3 + x // 8] >> (7 - x % 8) & 1:
                    im.putpixel((x0 + x, y0 + y), col(y))
    mc("BIG", 2, 2), mc("BIG_TR", 26, 2), mc("BIG_BL", 2, 23), mc("BIG_BR", 26, 23)
    mc("MEDIUM", 54, 2), mc("SMALL", 82, 2)
    hi("SHIP_R", 110, 2, lambda y: RED)
    hi("SHIP_C", 110, 2, lambda y: CYAN if y < 11 else PINK)
    hi("EXHAUST", 110, 24, lambda y: WHITE)
    for i in range(1, 4):
        hi(f"EXHAUST{i}", 110 + 26 * i, 24, lambda y: WHITE)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.resize((880, 200), Image.NEAREST).save(path)


def main():
    t, table, evading, quiet = read_tune()
    spr = sprites()
    out = ["; generated by tools/spaceflight_gfx.py - do not edit", ""]
    const = {
        "SF_ROAD": fix(t["road"][0]),
        "SF_START_X": int(t["start"][0]), "SF_START_Y": int(t["start"][1]) + BIAS,
        "SF_X0": int(t["limits"][0]), "SF_X1": int(t["limits"][1]),
        "SF_Y0": int(t["limits"][2]) + BIAS, "SF_Y1": int(t["limits"][3]) + BIAS,
        "SF_SPEED": fix(t["shuttle"][0]), "SF_DIAG": fix(t["shuttle"][0] * math.sqrt(0.5)),
        "SF_SAFE": min(255, round(t["safe"][0] * FPS)), "SF_PAGE": min(255, round(t["page"][0] * FPS)),
        "SF_LIVES": len(t["damage"]), "SF_N": len(table), "SF_EVADING": evading, "SF_QUIET": quiet,
        "SF_RETRY_T": max(0, table[evading][0] - round(t["retry"][0] * FPS)),
        "SF_BIAS": BIAS, "SF_ROWS": ROAD_ROWS, "SF_CLIP": CLIP, "SF_PERIOD": PERIOD,
        "SF_NSTARS": NSTARS, "SF_NEXH": NEXH, "SF_EXH_FR": EXH_LEN // NEXH,
        "SF_NSPR": len(spr)}
    defs = [f"{k} = {v}" for k, v in const.items()]
    defs += [f"SPR_{n} = {SPRITE0 + i}" for i, (n, _) in enumerate(spr)]
    out.append("sf_sprites:")
    for n, b in spr:
        out += rows(f"sf_spr_{n.lower()}", b, 32)
    for i, (n, b, cols) in enumerate(road()):
        out += rows(f"sf_road{i}", b * 2, 44)      # any 44 lines from any start
    # asteroids: frame, kind, x
    out += rows("sf_t_lo", [a[0] & 255 for a in table] + [255])
    out += rows("sf_t_hi", [a[0] >> 8 for a in table] + [255])      # never comes
    out += rows("sf_kind", [a[1] for a in table])
    out += rows("sf_x_lo", [a[2] & 255 for a in table])
    out += rows("sf_x_hi", [a[2] >> 8 for a in table])
    speed = [fix(t[k][0]) for k in KINDS]
    out += rows("sf_sp_lo", [s & 255 for s in speed]) + rows("sf_sp_hi", [s >> 8 for s in speed])
    out += rows("sf_y_in", [BIAS - HALF[k] for k in KINDS])
    out += rows("sf_y_out", [BIAS + 8 * ROAD_ROWS + HALF[k] for k in KINDS])
    reach = reach_tables(t["forgive"][0])
    for i in range(3):
        out += rows(f"sf_reach{i}", reach[i])
    # distance after n asteroids: 4 characters (spaceflight.gd:62, int() cuts)
    dist = [f"{int(TOTAL_DISTANCE - n / len(table) * TOTAL_DISTANCE)} miles".ljust(10)
            for n in range(len(table) + 1)]
    for i in range(4):
        out += rows(f"sf_dist{i}", [to_screen(d)[i] for d in dist])
    out += rows("sf_dlen", [d.index(" ") for d in dist])
    out += rows("sf_damage", sum((to_screen(f"{d}%".ljust(4))
                                  for d in [0] + [int(v) for v in t["damage"]] + [100]), []))
    pages = []
    for k, s in TEXTS.items():
        p = text_pages(s, k in ("start", "made"))
        defs.append(f"PG_{k.upper()} = {len(pages)}")
        defs.append(f"PG_{k.upper()}_END = {len(pages) + len(p) - 1}")
        pages += p
    for i, p in enumerate(pages):
        out += rows(f"sf_page{i}", p, 40)
    out.append("sf_page_lo: .byte " + ", ".join(f"<sf_page{i}" for i in range(len(pages))))
    out.append("sf_page_hi: .byte " + ", ".join(f">sf_page{i}" for i in range(len(pages))))
    # stars: free columns (not on the road's lines), start rows, speeds
    used = {c for _, _, cols in road() for c in cols}
    free = [c for c in range(40) if c not in used]
    rnd = random.Random(7)
    out += rows("sf_starcol", [rnd.choice(free) for _ in range(64)])
    out += rows("sf_starbit", [0x80 >> rnd.randrange(8) for _ in range(64)])
    lo, hi = (fix(v) for v in t["stars"])
    out += rows("sf_starspd", [rnd.randint(lo, hi) & 255 for _ in range(64)])
    out += rows("sf_starrow", [i * ROAD_ROWS // NSTARS for i in rnd.sample(range(NSTARS), NSTARS)])
    with open(sys.argv[1], "w") as f:
        f.write("\n".join(out) + "\n")
    with open(sys.argv[1].replace(".inc", "Defs.inc"), "w") as f:       # constants, included first
        f.write("\n".join(out[:1] + defs) + "\n")

    preview(spr, os.path.join(ROOT, "build", "review", "spaceflight.png"))
    na, nv, spare, bad = check_sprites(t, table)
    ok, val, _ = winnable(t, table, evading)
    way = winnable(t, table, evading, 4)[2]
    with open(sys.argv[1].replace(".inc", "Way.inc"), "w") as f:        # FLIGHT_DEBUG only
        w4 = [v for x, y in way or [(160, 100)] for v in (x, y + BIAS)]
        f.write("\n".join(["; a way through without a hit: x, y every 4 frames"] +
                          rows("sf_way", w4) + ["sf_way_end:"]) + "\n")
    print(f"  SpaceFlight: {len(table)} asteroids in {table[-1][0] / FPS:.0f} s, at most {na} at once "
          f"= {nv} sprites, {spare} lines to spare")
    for n, f in bad.items():
        print(f"  WARNING: asteroid {n + 1} of spaceflight.tune ({table[n][0] / FPS:.2f} s) flickers at "
              f"{f / FPS:.1f} s: too many asteroids at the same height")
    if ok:
        print(f"  SpaceFlight: can be won without a hit (at least {val:.0%} of the road stays reachable)")
    else:
        print(f"  WARNING: spaceflight.tune: no way through without a hit at {val:.1f} s")


if __name__ == "__main__":
    main()
