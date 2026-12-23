#!/usr/bin/env python3
"""Data of the arcade game Space-Wrex (#44) for src/minigames/spacewrex.s.

  spacewrex_gfx.py build/gen/SpaceWrex.inc

Converts the original's pictures (godot/assets/lunarlander/) to a hires picture (two colours per
8x8 cell) and hires sprites on top of each other, reads src/minigames/spacewrex.tune, and flies the
landing with the program's own arithmetic: for every start push there must be a way to the medal.
Writes SpaceWrex.inc (data), SpaceWrexDefs.inc (constants, included first) and
build/review/spacewrex.png.
"""
import itertools
import os
import sys
import textwrap

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
from PIL import Image                                         # noqa: E402
from c64lib import PAL, dist, to_index                        # noqa: E402
from cbscript import to_screen                                # noqa: E402

ART = os.path.join(ROOT, "godot", "assets", "lunarlander", "lunarlander_%s.png")
TUNE = os.path.join(ROOT, "src", "minigames", "spacewrex.tune")
FPS = 50
BIAS = 16                   # added to the height, so that it is never negative
CROP = 2                    # the original's picture is 164 wide, here 160: 2 less on both sides
COLS, ROWS = 20, 22         # the picture in cells; its first column on the screen is 10
TOWER = (72, 124)           # top left corner of the tower in the original's picture
MAST_X = 18                 # columns of the tower's picture left of it are the catch-arm (sprites)
PUSHES = 64
SPRITE0 = 48                # first sprite slot ($CC00)

# the en column of godot/translations.csv; * = own wording for the C64
PAGE = ["Welcome to 'Space WreX Mars Lander'!", "",
        "- Use joystick to steer rocket.",                    # * "Use thrust buttons to steer rocket."
        "  Up/fire: engine. Left/right: steer.",          # *
        "  RUN/STOP: Retry or Quit.",                 # *
        "- Land it gently on the catch tower's arm.",
        "- Bonus points for minimum fuel consumption and smooth landings.",
        "- Score at least %d points to receive a N.A.S.A. platinum medal replica!"]
MESSAGES = {
    "NONE": "",
    "START": "Press fire to start!",                          # * "Tap to start!"
    "PAUSE": "Paused. Up: back to the flight.",               # *
    "CRASHED": "Crashed! Next time, try to land on the tower's catch arm.",
    "TOOFAST": "Too fast! Next time, decrease vertical speed for a smoother landing.",
    "WON": "Touchdown! You won the N.A.S.A. platinum medal replica! Congratulations!",
    "AGAIN": "Touchdown! You have already been awarded the N.A.S.A. platinum medal replica.",
    "DONE": "Touchdown! Well done! Get a score of %d or more points to receive the N.A.S.A. platinum medal replica.",
}
STATUS = {"READY": ("READY.", 15), "OK": ("SPEED OK.", 13), "FAST": ("TOO FAST.", 10),
          "CRASHED": ("CRASHED.", 10), "LANDED": ("LANDED.", 15)}


def tuning():
    t = {}
    for line in open(TUNE):
        f = line.split("#")[0].split()
        if f:
            t[f[0]] = [float(v) for v in f[1:]]
    return t


def rows(label, data, n=16):
    data = list(data)
    return [f"{label}:"] + ["  .byte " + ", ".join(str(int(v)) for v in data[k:k + n])
                            for k in range(0, len(data), n)]


# ------------------------------------------------------------------ pictures ------------
def image(name):
    """[[colour or None]]"""
    im = Image.open(ART % name).convert("RGBA")
    return [[to_index(im.getpixel((x, y))[:3]) if im.getpixel((x, y))[3] > 127 else None
             for x in range(im.width)] for y in range(im.height)]


def cells(px, cols, nrows):
    """Hires cells: the two colours that change least -> bitmap (cell by cell), colours."""
    bm, scr = bytearray(), bytearray()
    for cy in range(nrows):
        for cx in range(cols):
            c = [px[cy * 8 + r][cx * 8 + i] for r in range(8) for i in range(8)]
            used = sorted(set(c)) or [0]
            pairs = list(itertools.combinations(used, 2)) or [(used[0], used[0])]
            err = lambda p: sum(min(dist(PAL[v], PAL[q]) for q in p) for v in c)
            a, b = min(pairs, key=err)               # a: 0 bits, b: 1 bits
            scr.append(b << 4 | a)
            for r in range(8):
                bits = 0
                for v in c[r * 8:r * 8 + 8]:
                    one = dist(PAL[v], PAL[b]) < dist(PAL[v], PAL[a])
                    bits = bits << 1 | one
                bm.append(bits)
    return bm, scr


def picture():
    bg, tower = image("background"), image("tower_1")
    px = [row[CROP:CROP + COLS * 8] for row in bg[:ROWS * 8]]
    here = set()
    for y, row in enumerate(tower):
        for x, c in enumerate(row):
            if c is not None and (x >= MAST_X or y > 20):
                yy, xx = TOWER[1] + y, TOWER[0] - CROP + x
                px[yy][xx] = 0 if c == 0 else None
                here.add((yy // 8, xx // 8))
    # a cell has two colours: the tower is its black lines on the colour of the ground behind it
    for cy, cx in here:
        area = [(cy * 8 + r, cx * 8 + i) for r in range(8) for i in range(8)]
        behind = [bg[y][x + CROP] for y, x in area if bg[y][x + CROP] not in (0, 15)]
        ground = max(set(behind), key=behind.count)
        for y, x in area:
            if px[y][x] != 0 or bg[y][x + CROP] == 0:
                px[y][x] = 0 if px[y][x] == 0 else ground
    return cells(px, COLS, ROWS)


def button(name):
    """The sign on grey, the full 24 x 24 pixels. The original has 22 rows, round corners and a black edge,
    but black would be a third colour in the cells the sign touches, and cut off its ends."""
    im = image("button_" + name)
    px = [[15] * 24 for _ in range(24)]
    for y, x in itertools.product(range(22), range(24)):
        if im[y][x]:
            px[y + 1][x] = im[y][x]
    return cells(px, 3, 3)


def layer(im, colours, x0=0, y0=0):
    """Pixels of these colours -> a hires sprite."""
    out = bytearray()
    for y in range(21):
        v = 0
        for x in range(24):
            yy, xx = y + y0, x + x0
            on = yy < len(im) and xx < len(im[0]) and im[yy][xx] in colours
            v = v << 1 | bool(on)
        out += v.to_bytes(3, "big")
    return bytes(out) + b"\0"


def sprites():
    arms = [[[c if x < MAST_X and y <= 20 else None for x, c in enumerate(row)] for y, row in enumerate(image(n))]
            for n in ("tower_1", "tower_2")]
    r, r1, r2, cr = (image(n) for n in ("rocket", "rocket_1", "rocket_2", "rocket_crashed"))
    flame = lambda im: [row if y >= 19 else [None] * 9 for y, row in enumerate(im)]
    return [("LIGHT1", layer(arms[0], (1,))), ("LIGHT2", layer(arms[1], (1,))),
            ("ARM", layer(arms[0], (15, 1))), ("ARM_B", layer(arms[0], (0,))),
            ("ROCKET_W", layer(r, (1,))), ("ROCKET_G", layer(r, (15,))), ("ROCKET_B", layer(r, (0,))),
            ("FLAME1", layer(flame(r1), (0, 1), 0, 19)), ("FLAME2", layer(flame(r2), (0, 1), 0, 19)),
            ("CRASH_W", layer(cr, (1,), 1, 4)), ("CRASH_G", layer(cr, (15,), 1, 4)), ("CRASH_B", layer(cr, (0,), 1, 4))]


# ------------------------------------------------------------------ the flight on paper --
def fix(v, bits=16):
    return round(v * (1 << bits))


class Model:
    """The arithmetic of spacewrex.s: speed and place in 1/65536 pixel, fuel in 1/256 percent."""
    def __init__(self, t):
        one = lambda k: t[k][0]
        self.g, self.up, self.side = (fix(one(k) / FPS / FPS) for k in ("gravity", "thrust_up", "thrust_side"))
        self.fu, self.fs = fix(one("fuel_up") / FPS, 8), fix(one("fuel_side") / FPS, 8)
        self.gentle = int(one("gentle") / FPS * 256)            # first 1/256 pixel that is too fast
        push = one("push") / FPS
        self.push = [fix(push * (2 * i / (PUSHES - 1) - 1)) for i in range(PUSHES)]
        self.x0, self.y0 = fix(t["start"][0]), fix(t["start"][1] + BIAS)
        self.arm = [int(v) for v in t["arm"]]
        self.arm_y = [int(v + BIAS) for v in t["arm_y"]]
        self.ground = int(one("ground") + BIAS)
        self.bonus = [round(one("points_soft") * (1 - v / 256 * FPS / one("gentle"))) for v in range(self.gentle)]
        self.fuelpts = [int(one("points_fuel") * n) for n in range(101)]
        self.medal = int(one("medal"))

    def score(self, fuel, vy):
        return self.fuelpts[max(0, fuel) >> 8] + self.bonus[vy >> 8]

    def fall(self, start, target):
        """Down from the start: engine from frame `start` on, whenever faster than target.
        -> (frames, speed at the arm, fuel used, frames with the engine on) or None"""
        y, v, f, on = self.y0, 0, 0, []
        for n in range(1500):
            thrust = n >= start and v > target
            v += self.g - (self.up if thrust else 0)
            f += self.fu if thrust else 0
            on.append(thrust)
            y += v
            if y >> 16 >= self.arm_y[0]:
                return (n + 1, v, f, on) if 0 <= v >> 8 < self.gentle else None
        return None

    def drift(self, push, wait, burn, frames):
        """Steers against the push after `wait` frames for `burn` frames -> x at the end"""
        x, v = self.x0, push
        for n in range(frames):
            if wait <= n < wait + burn:
                v += -self.side if push > 0 else self.side
            x += v
        return x >> 16

    def best(self, waits, starts, targets):
        """Per push the best (score, wait, burn, fall) over these ways to fly."""
        falls = [f for f in (self.fall(s, g) for s in starts for g in targets) if f]
        out = []
        for p in self.push:
            top = (0, 0, 0, None)
            need = abs(p) // self.side
            for fr, v, f, on in sorted(falls, key=lambda f: -self.score(100 * 256 - f[2], f[1])):
                for w in waits:
                    for burn in range(max(0, need - 1), need + 4):
                        s = self.score(100 * 256 - f - burn * self.fs, v)
                        if s > top[0] and self.arm[0] <= self.drift(p, w, burn, fr) <= self.arm[1]:
                            top = (s, w, burn, (fr, v, f, on))
                if top[3]:
                    break
            out.append(top)
        return out


def main():
    t = tuning()
    m = Model(t)
    # a very good pilot, and an easy-going one: steers after 0.4 s, brakes early and often
    ideal = m.best((5, 10), range(150, 260, 3), [fix(v / FPS) for v in (1, 3, 6)])
    easy = m.best((20,), range(100, 140, 20), [fix(t["gentle"][0] * 0.75 / FPS)])
    low, n_easy = min(r[0] for r in ideal), sum(r[0] >= m.medal for r in easy)
    if low < m.medal:
        raise SystemExit(f"spacewrex.tune: the medal ({m.medal} points) cannot be won with every start "
                         f"(only {low} points with push {min(range(PUSHES), key=lambda i: ideal[i][0])})")
    print(f"  SpaceWrex: the medal ({m.medal}) can be won from every start: a perfect landing has {low} to "
          f"{max(r[0] for r in ideal)} points, an easy-going one {min(r[0] for r in easy)} to {max(r[0] for r in easy)}"
          f" ({n_easy} of {PUSHES} starts enough)")

    spr = sprites()
    b24 = lambda v: v & 0xFFFFFF
    const = {"SW_G": m.g, "SW_UP": m.up, "SW_SIDE": m.side, "SW_FU": m.fu, "SW_FS": m.fs,
             "SW_GENTLE": m.gentle, "SW_X0": m.x0, "SW_Y0": m.y0, "SW_BIAS": BIAS,
             "SW_XMIN": CROP, "SW_XMAX": CROP + COLS * 8 - 9, "SW_YMIN": BIAS - 5,
             "SW_ARM_L": m.arm[0], "SW_ARM_R": m.arm[1] + 1, "SW_ARM_T": m.arm_y[0], "SW_ARM_B": m.arm_y[1] + 1,
             "SW_GROUND": m.ground, "SW_LAND_X": 78, "SW_LAND_Y": 127 + BIAS, "SW_CRASH_Y": 145 + BIAS,
             "SW_TOWER_X": TOWER[0], "SW_TOWER_Y": TOWER[1], "SW_MEDAL": m.medal,
             "SW_COLS": COLS, "SW_ROWS": ROWS, "SW_NSPR": len(spr)}
    assert m.gentle < 256 and max(m.bonus) + max(m.fuelpts) < 65536
    defs = [f"{k} = {v}" for k, v in const.items()]
    defs += [f"SPR_{n} = {SPRITE0 + i}" for i, (n, _) in enumerate(spr)]
    out = ["; generated by tools/spacewrex_gfx.py - do not edit"]
    out.append("sw_sprites:")
    for n, b in spr:
        out += rows(f"sw_spr_{n.lower()}", b, 24)
    bm, scr = picture()
    out += rows("sw_pic_bm", bm, 32) + rows("sw_pic_scr", scr, 20)
    for n in ("retry", "quit"):
        b, s = button(n)
        out += rows(f"sw_{n}_bm", b, 24) + rows(f"sw_{n}_scr", s, 3)
    for i, n in enumerate(("lo", "mi", "hi")):
        out += rows(f"sw_push_{n}", [b24(p) >> (8 * i) & 255 for p in m.push])
    out += rows("sw_fp_lo", [v & 255 for v in m.fuelpts]) + rows("sw_fp_hi", [v >> 8 for v in m.fuelpts])
    out += rows("sw_bo_lo", [v & 255 for v in m.bonus]) + rows("sw_bo_hi", [v >> 8 for v in m.bonus])
    # messages: 3 rows of 40 characters, the text centred
    for i, (k, s) in enumerate(MESSAGES.items()):
        s = s % m.medal if "%d" in s else s
        ln = textwrap.wrap(s, 38)
        assert len(ln) <= 3, s
        ln = ([""] if len(ln) < 3 else []) + ln
        defs.append(f"MSG_{k} = {i}")
        out += rows(f"sw_msg{i}", sum((to_screen(x.center(40)) for x in (ln + ["", ""])[:3]), []), 40)
    for part, op in (("lo", "<"), ("hi", ">")):
        out.append(f"sw_msg_{part}: .byte " + ", ".join(f"{op}sw_msg{i}" for i in range(len(MESSAGES))))
    defs.append(f"ST_WIDTH = 9")
    for i, (k, (s, c)) in enumerate(STATUS.items()):
        defs.append(f"STAT_{k} = {i}")
    out += rows("sw_status", sum((to_screen(s.rjust(9)) for s, _ in STATUS.values()), []), 9)
    for part, op in (("lo", "<"), ("hi", ">")):
        out.append(f"sw_status_{part}: .byte " + ", ".join(f"{op}(sw_status+{9 * i})" for i in range(len(STATUS))))
    for k, v in (("fuel", "Fuel"), ("status", "Status"), ("score", "Score"), ("hiscore", "Hiscore"),
                 ("zero", "0000 "), ("retry", "Retry"), ("quit", "Quit "), ("stop", "RUN/STOP")):
        out += rows(f"sw_t_{k}", to_screen(v))
    out += rows("sw_status_col", [c << 4 for _, c in STATUS.values()])
    # the page before the first game: row, column, length, text; $ff at the end
    out.append("sw_page:")
    row = 3
    for p in PAGE:
        p = p % m.medal if "%d" in p else p
        ind = "" if p.startswith("Welcome") else "  "
        for ln in textwrap.wrap(p, 39, subsequent_indent=ind, drop_whitespace=True) if not p.startswith("  ") else [p]:
            assert len(ln) <= 39, ln
            col = (40 - len(ln)) // 2 if not ind else 1
            out += ["  .byte " + ", ".join(map(str, [row, col, len(ln)] + to_screen(ln)))]
            row += 1
        row += 1
    assert row <= 25, row
    out.append("  .byte $ff")
    # the landing with the strongest push, joystick bits per frame (only for -D WREX_DEBUG)
    s, w, burn, (fr, v, f, on) = ideal[PUSHES - 1]
    way = [(1 if on[n] else 0) | (4 if w <= n < w + burn else 0) for n in range(fr)]
    out.append(".ifdef WREX_DEBUG")
    out += rows("sw_way", way + [0] * 4)
    out.append(".endif")
    defs.append(f"SW_WAY_SCORE = {s}")
    with open(sys.argv[1], "w") as f:
        f.write("\n".join(out) + "\n")
    with open(sys.argv[1].replace(".inc", "Defs.inc"), "w") as f:
        f.write("\n".join(out[:1] + defs) + "\n")
    preview(bm, scr)


def preview(bm, scr):
    im = Image.new("RGB", (COLS * 8, ROWS * 8))
    for i in range(COLS * ROWS):
        for r in range(8):
            for x in range(8):
                on = bm[i * 8 + r] >> (7 - x) & 1
                im.putpixel((i % COLS * 8 + x, i // COLS * 8 + r), PAL[scr[i] >> 4 if on else scr[i] & 15])
    os.makedirs(os.path.join(ROOT, "build", "review"), exist_ok=True)
    im.resize((im.width * 4, im.height * 4), 0).save(os.path.join(ROOT, "build", "review", "spacewrex.png"))


if __name__ == "__main__":
    main()
