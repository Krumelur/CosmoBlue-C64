#!/usr/bin/env python3
"""Data of the teleporter calibration (#56) for src/minigames/calibration.s.

  calibration_gfx.py build/gen/Calibration.inc

Converts the original's pictures (godot/assets/teleporterminigame/) to hires cells and multicolor
sprites, reads src/minigames/calibration.tune, and plays all 64 starts with the program's own
arithmetic: a good pilot must win every one of them. Writes Calibration.inc (data),
CalibrationDefs.inc (constants, included first) and build/review/calibration.png.
"""
import functools
import math
import os
import sys
import textwrap

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
from PIL import Image                                         # noqa: E402
from c64lib import PAL, to_index                              # noqa: E402
from cbscript import to_screen                                # noqa: E402
from spacewrex_gfx import cells, rows                         # noqa: E402

ART = os.path.join(ROOT, "godot", "assets", "teleporterminigame", "teleporter_%s.png")
TUNE = os.path.join(ROOT, "src", "minigames", "calibration.tune")
FPS = 50
STARTS = 64
FIELD = 20                  # the picture: 20 x 20 cells, its centre is pixel 80, 80
MOON_COL, MOON_CELLS = 7, 6  # the cells the wobbling moon touches, across and down
KNOB_CELLS = 6
IDLE = (3.0, 50.0, 0.6, 10.0)   # the moon's wobble: radius, degrees/s, ratio, turn of the ellipse
JOY = [0, 1, 2, 4, 5, 6, 8, 9, 10]      # joystick bits of the nine pictures of the knob

# the en column of godot/translations.csv; * = own wording for the C64
INTRO = ["The calibration system sends a high powered laser beam into space for %d seconds before it has to cool "
         "down again. I need to keep the beam pointed at the Moon long enough to acquire a lock.",
         "The joystick allows me to move the crosshair.",       # * "Clicking and dragging the control knob allows ..."
         "Ready? Scott me up, Beamy! Press fire to start."]     # * "Tap to start."
MESSAGES = {
    "NONE": "",
    "PLAY": "Quit: fire twice or RUN/STOP",                     # * (a button in the original)
    "SURE": "Fire again: Quit",                                 # *
    "LOST": "Dang. That did not go as planned. I need to try harder.",
    "WON": "Success! Coordinates calibration done!",
}


def tuning():
    t = {}
    for line in open(TUNE):
        f = line.split("#")[0].split()
        if f:
            t[f[0]] = [float(v) for v in f[1:]]
    return t


# ------------------------------------------------------------------ the game on paper ----
def s16(v):
    return (v + 0x8000 & 0xFFFF) - 0x8000


def scaled(v, f):
    """`scale` in the program: v * f / 256, towards 0."""
    a = abs(v)
    a = ((a & 255) * f >> 8) + (a >> 8) * f
    return -a if v < 0 else a


class Model:
    """The arithmetic of calibration.s: speed in 1/32768 pixel per frame, place in 1/65536 pixel."""
    def __init__(self, t):
        one = lambda k: t[k][0]
        speed = lambda v: round(v / FPS * 32768)
        self.frames = int(one("time") * FPS)
        self.gain, self.loss = round(one("gain") / FPS * 256), round(one("loss") / FPS * 256)
        self.thrust = speed(one("thrust") / FPS)
        self.cap = speed(one("max_speed")) >> 8
        self.jerk = []
        lo, hi = t["jerk"]
        for i in range(64):                     # all directions, weak and strong ones mixed
            a, s = i * 2 * math.pi / 64, lo + (hi - lo) * (i * 5 % 8) / 7
            self.jerk.append((speed(math.cos(a) * s), speed(math.sin(a) * s)))
        lo, hi = t["jerk_every"]
        self.every = [round((lo + (hi - lo) * i / 63) * FPS) for i in range(64)]
        self.push = [speed(one("start_speed") * (2 * i / 63 - 1)) for i in range(64)]
        self.start = [int(v) for v in t["start"]]
        self.limit2, self.lock2 = int(one("limit") ** 2), int(one("radius") ** 2)
        self.mirror = [round(n * 8 * 256 * 2 / self.limit2) for n in range(int(one("limit")) + 2)]
        self.bounce = round(one("bounce") * 256)
        assert speed(one("max_speed")) + max(abs(v) for j in self.jerk for v in j) + self.thrust < 32768
        assert max(self.mirror) < 256 and self.cap < 128 and one("limit") < 60


class Play:
    def __init__(self, m, seed):
        self.m, self.rnd = m, 0xA500 | seed
        self.v = [m.push[self.random() & 63], m.push[self.random() & 63]]
        self.p = [(c << 16) + 0x8000 for c in m.start]
        self.t = m.every[self.random() & 63]
        self.lock, self.left = 0, m.frames

    def random(self):
        for _ in range(8):
            self.rnd = self.rnd >> 1 ^ (0xB400 if self.rnd & 1 else 0)
        return self.rnd & 255

    def where(self):
        return self.p[0] >> 16, self.p[1] >> 16

    def step(self, joy):
        """One frame -> None, "WON" or "LOST" (`play` in the program)"""
        m, v = self.m, self.v
        self.t -= 1
        if self.t == 0:
            j = m.jerk[self.random() & 63]
            v[0], v[1] = v[0] + j[0], v[1] + j[1]
            self.t = m.every[self.random() & 63]
        v[1] += (m.thrust if joy & 2 else 0) - (m.thrust if joy & 1 else 0)
        v[0] += (m.thrust if joy & 8 else 0) - (m.thrust if joy & 4 else 0)
        assert max(map(abs, v)) < 32768
        while (abs(v[0]) >> 8) ** 2 + (abs(v[1]) >> 8) ** 2 > m.cap ** 2:
            v[0], v[1] = scaled(v[0], 240), scaled(v[1], 240)
        new = [p + 2 * w for p, w in zip(self.p, v)]
        if (new[0] >> 16) ** 2 + (new[1] >> 16) ** 2 <= m.limit2:
            self.p = new
        else:                                   # the rim: mirrored, and slower
            off = self.where()
            dot = (v[0] >> 8) * off[0] + (v[1] >> 8) * off[1]
            if dot >= 0:
                for k in (0, 1):
                    d = (dot >> 3) * m.mirror[abs(off[k])]
                    v[k] = s16(v[k] - (d if off[k] >= 0 else -d))
            v[0], v[1] = scaled(v[0], m.bounce), scaled(v[1], m.bounce)
        x, y = self.where()
        inside = x * x + y * y <= m.lock2
        self.lock = min(25600, self.lock + m.gain) if inside else max(0, self.lock - m.loss)
        self.left -= 1
        return "WON" if self.lock >= 25600 else "LOST" if self.left == 0 else None


def pilot(m, seed, delay, every, dead):
    """Plays: sees the crosshair `delay` frames late, decides every `every` frames, brakes in time.
    -> (result, frames, joystick per frame, best lock)"""
    g, seen, joy, way, best = Play(m, seed), [], 0, [], 0
    acc = 2 * m.thrust
    while True:
        seen.append((g.p[0], g.p[1], *g.v))
        if every and len(way) % every == 0 and len(seen) > delay:
            s = seen[-1 - delay]
            joy = 0
            for k, neg, pos in ((0, 4, 8), (1, 1, 2)):
                w = 2 * s[2 + k]                # where it would come to rest with full thrust
                aim = s[k] - 0x8000 + w * delay + w * abs(w) // (2 * acc)
                if abs(aim) > dead * 65536:
                    joy |= neg if aim > 0 else pos
        way.append(joy)
        r = g.step(joy)
        best = max(best, g.lock)
        if r:
            return r, len(way), way, best


# ------------------------------------------------------------------ pictures -------------
@functools.lru_cache
def image(name):
    """[[colour or None]]; not to be changed"""
    im = Image.open(ART % name).convert("RGBA")
    return [[to_index(im.getpixel((x, y))[:3]) if im.getpixel((x, y))[3] > 127 else None
             for x in range(im.width)] for y in range(im.height)]


def field(moon=None):
    """The star field, 160 x 160; moon = its offset from the centre. White on black: the moon's grey
    dots become black, so it needs only the two colours of a cell."""
    px = [[int(c == 1) for c in row[:FIELD * 8]] for row in image("mini_game_background")[:FIELD * 8]]
    if moon:
        for y, row in enumerate(image("moon")):
            for x, c in enumerate(row):
                if c is not None:
                    px[80 - 14 + moon[1] + y][80 - 14 + moon[0] + x] = int(c == 1)
    return px


def bits(px, col, row, w, h):
    return bytes(sum(px[(row + cy) * 8 + r][(col + cx) * 8 + i] << 7 - i for i in range(8))
                 for cy in range(h) for cx in range(w) for r in range(8))


def moon_path():
    """The wobble of one turn of the ellipse -> places, [(frames, place)]"""
    r, speed, ratio, turn = IDLE
    n = round(360 / turn * FPS)
    assert (n * speed / FPS) % 360 == 0
    places, path = [], []
    for i in range(n):
        a, p = math.radians(i * speed / FPS), math.radians(i * turn / FPS)
        x, y = math.cos(a) * r, math.sin(a) * r * ratio
        at = round(x * math.cos(p) - y * math.sin(p)), round(x * math.sin(p) + y * math.cos(p))
        if at not in places:
            places.append(at)
        k = places.index(at)
        if path and path[-1][1] == k and path[-1][0] < 255:
            path[-1][0] += 1
        else:
            path.append([1, k])
    return places, path


def knob(joy):
    """The control pad with the knob where the stick is: grey shades by cell."""
    px = [[0 if c is None else c for c in row] for row in image("target_background")]
    d = 8                                       # one cell (18 pixels in the original), so that the knob
    dx, dy = d * (bool(joy & 8) - bool(joy & 4)), d * (bool(joy & 2) - bool(joy & 1))   # looks the same
    top = image("target")
    edge = lambda x, y: any(not (0 <= y + b < len(top) and 0 <= x + a < 24) or top[y + b][x + a] is None
                            for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0)))
    for y, row in enumerate(top):
        for x, c in enumerate(row):
            if c is not None and not (c == 0 and edge(x, y)):   # no outline: a third colour in the cells
                px[13 + dy + y][12 + dx + x] = c
    # where the knob touches an arrow, three colours meet: the arrow gives way
    for cy in range(6):
        for cx in range(6):
            area = [(cy * 8 + r, cx * 8 + i) for r in range(8) for i in range(8)]
            if {1, 15} <= {px[y][x] for y, x in area}:
                for y, x in area:
                    px[y][x] = 11 if px[y][x] == 1 else px[y][x]
    return cells(px, KNOB_CELLS, KNOB_CELLS)


def lines():
    """8 multicolor sprites: 0-3 the horizontal line (x-expanded, one line high), 4-7 the vertical one
    (y-expanded). White and the shared colour in turns, 4 pixels each, as the original."""
    out = []
    for n in range(4):
        w = 12 if n < 3 else 4                  # double-wide pixels of 4: 48 pixels per sprite, 160 in all
        v = sum((2 if x % 2 else 1) << 2 * (11 - x) for x in range(w))
        out.append(v.to_bytes(3, "big") + bytes(61))
    for n in range(4):
        h = 21 if n < 3 else 17
        at = lambda y: (n * 21 + y) // 2 % 2
        out.append(b"".join(bytes([(0x80 if at(y) else 0x40) if y < h else 0, 0, 0]) for y in range(21)) + b"\0")
    return out


# ------------------------------------------------------------------ main -----------------
def main():
    t = tuning()
    m = Model(t)
    good = [pilot(m, s, 8, 1, 1) for s in range(STARTS)]        # sees 0.16 s late
    easy = [pilot(m, s, 15, 10, 4) for s in range(STARTS)]      # 0.3 s late, five decisions a second
    idle = [pilot(m, s, 0, 0, 0) for s in range(0, STARTS, 4)]  # does not touch the stick
    sec = lambda r: [p[1] / FPS for p in r if p[0] == "WON"]
    lost = [s for s in range(STARTS) if good[s][0] != "WON"]
    if lost:
        raise SystemExit(f"calibration.tune: starts {lost} cannot be won")
    print(f"  Calibration: a good pilot wins all {STARTS} starts, after {min(sec(good)):.0f} to {max(sec(good)):.0f} of "
          f"{t['time'][0]:.0f} s; an easy-going one {len(sec(easy))} (after {min(sec(easy), default=0):.0f} to "
          f"{max(sec(easy), default=0):.0f} s); hands off: {len(sec(idle))} of {len(idle)}")

    out, defs = ["; generated by tools/calibration_gfx.py - do not edit"], []
    const = {"CA_FRAMES": m.frames, "CA_GAIN": m.gain, "CA_LOSS": m.loss, "CA_THRUST": m.thrust, "CA_CAP2": m.cap ** 2,
             "CA_LIMIT2": m.limit2, "CA_LOCK2": m.lock2, "CA_BOUNCE": m.bounce, "CA_X0": m.start[0], "CA_Y0": m.start[1],
             "CA_TIME": int(t["time"][0]), "CA_STARTS": STARTS, "CA_FIELD": FIELD, "CA_MOON_COL": MOON_COL}
    word = lambda name, vals: (rows(name + "_lo", [v & 255 for v in vals]) + rows(name + "_hi", [v >> 8 & 255 for v in vals]))
    out += word("ca_jx", [j[0] for j in m.jerk]) + word("ca_jy", [j[1] for j in m.jerk]) + word("ca_push", m.push)
    out += rows("ca_every", m.every) + rows("ca_mirror", m.mirror) + word("ca_sq", [i * i for i in range(128)])
    out += rows("ca_sprites", b"".join(lines()), 24)
    # the picture
    out += rows("ca_field", bits(field(), 0, 0, FIELD, FIELD), 32)
    b, s = cells([[0 if y >= 22 or c is None else c for c in (image("button_quit") + [[None] * 24] * 2)[y]]
                  for y in range(24)], 3, 3)
    out += rows("ca_quit_bm", b, 24) + rows("ca_quit_scr", s, 3)
    places, path = moon_path()
    out += rows("ca_path", [v for p in path for v in p] + [0], 24)
    # messages: 3 rows of 40 characters
    page = []
    for n, s in enumerate(INTRO):
        ln = textwrap.wrap(s % t["time"][0] if "%d" in s else s, 38)
        page += [ln[i:i + 3] for i in range(0, len(ln), 3)]
    defs.append(f"CA_PAGES = {len(page)}")
    for k, s in MESSAGES.items():
        defs.append(f"MSG_{k} = {len(page)}")
        page.append(textwrap.wrap(s, 38))
    for i, ln in enumerate(page):
        assert len(ln) <= 3, ln
        ln = ([""] if len(ln) < 3 else []) + ln
        out += rows(f"ca_msg{i}", sum((to_screen(x.center(40)) for x in (ln + ["", ""])[:3]), []), 40)
    for part, op in (("lo", "<"), ("hi", ">")):
        out.append(f"ca_msg_{part}: .byte " + ", ".join(f"{op}ca_msg{i}" for i in range(len(page))))
    for k, v in (("time", "Time"), ("lock", "Target Lock"), ("quit", "Quit")):
        out += rows(f"ca_t_{k}", to_screen(v)) + [f"CA_L_{k.upper()} = {len(v)}"]
    index = [JOY.index((v & 3 if v & 3 != 3 else 0) | (v & 12 if v & 12 != 12 else 0)) for v in range(16)]
    out += rows("ca_knob_of", index)            # joystick bits -> picture
    # a whole attempt for -D CALIB_DEBUG: start 0, the good pilot's joystick
    out.append(".ifdef CALIB_DEBUG")
    out += rows("ca_way", good[0][2] + [0] * 4, 32)
    out.append(".endif")
    defs.append(f"CA_WAY_FRAMES = {good[0][1]}")
    # stays on the cartridge until the start, then above $8000: the moon in all places, the knob
    out.append('.segment "CART"')
    out.append("ca_big:")
    for at in places:
        out += rows(f"ca_moon_{places.index(at)}", bits(field(at), MOON_COL, MOON_COL, MOON_CELLS, MOON_CELLS), 32)
    knobs = [knob(j) for j in JOY]
    out.append("ca_knob:")
    for b, s in knobs:
        out += rows(f"ca_knob_{knobs.index((b, s))}", b, 32) + rows(f"ca_knobs_{knobs.index((b, s))}", s, 6)
    size = MOON_CELLS ** 2 * 8
    const.update(CA_MOONS=len(places), CA_MOON_BYTES=size, CA_KNOB_BYTES=KNOB_CELLS ** 2 * 9)
    const["CA_BIG"] = len(places) * size + len(JOY) * KNOB_CELLS ** 2 * 9
    assert const["CA_BIG"] <= 0x3C00
    out.append(".segment \"RODATA\"")
    for nm, n, step, base in (("moon", len(places), size, 0), ("knob", len(JOY), KNOB_CELLS ** 2 * 9, len(places) * size)):
        for part, op in (("lo", "<"), ("hi", ">")):
            out.append(f"ca_{nm}at_{part}: .byte " + ", ".join(f"{op}(CA_HI+{base + i * step})" for i in range(n)))
    defs += [f"{k} = {v}" for k, v in const.items()]
    with open(sys.argv[1], "w") as f:
        f.write("\n".join(out) + "\n")
    with open(sys.argv[1].replace(".inc", "Defs.inc"), "w") as f:
        f.write("\n".join(out[:1] + defs) + "\n")
    preview(knobs)


def preview(knobs):
    im = Image.new("RGB", (160 + 3 * 52, 160))
    for y, row in enumerate(field((0, 0))):
        for x, v in enumerate(row):
            im.putpixel((x, y), PAL[v])
    for n, (bm, scr) in enumerate(knobs):
        for i in range(36):
            for r in range(8):
                for x in range(8):
                    on = bm[i * 8 + r] >> (7 - x) & 1
                    im.putpixel((162 + n % 3 * 52 + i % 6 * 8 + x, 2 + n // 3 * 52 + i // 6 * 8 + r),
                                PAL[scr[i] >> 4 if on else scr[i] & 15])
    os.makedirs(os.path.join(ROOT, "build", "review"), exist_ok=True)
    im.resize((im.width * 4, im.height * 4), 0).save(os.path.join(ROOT, "build", "review", "calibration.png"))


if __name__ == "__main__":
    main()
