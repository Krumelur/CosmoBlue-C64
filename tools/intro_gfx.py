#!/usr/bin/env python3
"""Graphics and scroll text of the intro (#20) -> build/gen/Intro.inc.

  intro_gfx.py <out.inc>

The original (godot/scenes/Intro/intro.tscn) shows the title picture over a star field,
the top-view shuttle that flies up and hovers, a scroll text over the dithered floor of
the title picture and a raster bar. Here:

- rows 0-16 (y 0-135): the title picture (godot/assets/title.png) as a multicolor
  bitmap. Its transparent pixels are the background colour, so the flashes and the
  stars show there. Near the shuttle's path the picture's colours get the bit pairs
  %10/%11, so the shuttle sprite flies behind the picture as in the original.
- row 17: the subtitle in the C64 font (hires text, purple); the picture's own
  subtitle loses too much in multicolor (René).
- rows 18-24 (y 144-199): multicolor text. The floor's dither (%01, $d022) is part of
  the characters; the scroller's glyphs (tools/introfont.py) sit in rows 21-22. The
  zone scrolls as a whole with $d016; two charsets (phase 0 and 1) keep the dither
  still while it scrolls by one multicolor pixel per frame.
- sprites: the shuttle (hires outline + multicolor body) and its exhaust (12 frames,
  dots flying outward like the original's particles).
- the raster bar's colours (godot/assets/rasterbar.png), the scroll text (intro.tscn),
  the bar's path and the shuttle's bobbing.

Everything the intro copies to its place at the start is in the segment CART (stays on
the cartridge, fetched with MG_FLASH_READ); the rest is resident (RODATA).
Also writes build/review/intro.png, the first frame.
"""
import math
import os
import random
import sys

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from c64lib import PAL, to_index, dist  # noqa: E402
import introfont  # noqa: E402
from cbscript import to_screen  # noqa: E402

ASSETS = os.path.join(ROOT, "godot", "assets")
BM_ROWS = 17                  # bitmap rows 0-16, text rows 17-24
ZONE_Y = BM_ROWS * 8          # 136
SUB_TOP = 129                 # the picture's subtitle (y 132-145) is left out:
SUB_ROW = 17                  # it is a hires text row in the C64 font (René)
SUB_TEXT = "A SPACE-ODOR MYSTERY"
SUB_COLOUR = 4                # purple
FLOOR_ROWS = (18, 19, 20, 23, 24)
SCROLL_ROW = 21               # glyph rows 21 and 22
DITHER = 11                   # floor dither colour ($d022), dark grey
OUTLINE = 6                   # glyph outline ($d023), blue like the original's outline
LETTER = 1                    # glyph colour (colour RAM), white

# intro.tscn
SCROLL_TEXT = ("*** It's time to press play on tape *** Respect to all retro game lovers *** "
               "COSMO BLUE - A SPACE ODOR MYSTERY *** Another fine release by Krumelur in the "
               "year 2026 *** This game took almost five years in the making - and then Claude "
               "Code ported it to the C64 in less than a week. Kudos, silicon friend! *** Enjoy "
               "pure retro feeling and teleport yourself back to the 1980s *** Experience "
               "unfair puzzles and die unexpected deaths - but all with a smile on your face. "
               "*** Special greetz to the crew: HK, L!A, R@pHi *** Press fire to continue or "
               "stay around until the beat stops! ***")
SHUTTLE_X = 51.4318           # ObjectShuttleTopView (centre)
EXHAUST_OFS = (0, 12.8952)   # x: under the nozzle (René; the original has 2.9)

# Raster bar (simplified, René): from the start it swings over the scroll text, in front
# of it on the way down and behind it on the way up. Top line between BAR_TOP and BAR_BOT.
BAR_TOP, BAR_BOT, BAR_PERIOD = 151, 181, 150   # centred on the scroll text
BOB_PERIOD = 125              # shuttle_bob_speed 0.4 Hz at 50 frames per second
BOB_AMP = 2.0


def by(seq):
    return ", ".join(f"${b & 0xff:02x}" for b in seq)


def emit(out, label, data, per=24):
    out.append(f"{label}:")
    for i in range(0, len(data), per):
        out.append("  .byte " + by(data[i:i + per]))


# ---------------------------------------------------------------- title bitmap
def title_bitmap():
    im = Image.open(os.path.join(ASSETS, "title.png")).convert("RGBA")
    px = im.load()

    def col(x, y):
        p = px[x, y]
        return None if p[3] < 128 else to_index(p[:3])

    bitmap = bytearray(BM_ROWS * 320)
    screen = bytearray(BM_ROWS * 40)
    colram = bytearray(BM_ROWS * 40)
    star = bytearray(BM_ROWS * 40)
    lo = [[None] * 160 for _ in range(BM_ROWS * 8)]
    for cy in range(BM_ROWS):
        for cx in range(40):
            fat = [[None] * 4 for _ in range(8)]
            count = {}
            for y in range(8):
                for f in range(4):
                    for k in range(2):
                        c = col(cx * 8 + f * 2 + k, cy * 8 + y)
                        if cy * 8 + y >= SUB_TOP:
                            c = None
                        if c is not None:
                            count[c] = count.get(c, 0) + 1
            for y in range(8):
                for f in range(4):
                    a = col(cx * 8 + f * 2, cy * 8 + y)
                    b = col(cx * 8 + f * 2 + 1, cy * 8 + y)
                    if cy * 8 + y >= SUB_TOP:
                        a = b = None
                    if a is None or b is None:
                        fat[y][f] = a if b is None else b
                    else:
                        fat[y][f] = (a, b)[f & 1]     # a hires checkerboard stays one
            used = {}
            for row in fat:
                for c in row:
                    if c is not None:
                        used[c] = used.get(c, 0) + 1
            cols = sorted(used, key=lambda c: -used[c])[:3]
            # bit pairs: the most frequent colours get %11 and %10 (in front of sprites)
            slots = {}
            for c, bits in zip(cols, (3, 2, 1)):
                slots[bits] = c
            if 1 not in slots and LETTER not in slots.values():
                slots[1] = LETTER                   # a free slot: white for the stars
            for y in range(8):
                v = 0
                for f in range(4):
                    c = fat[y][f]
                    bits = 0
                    if c is not None:
                        bits = min(slots, key=lambda s: dist(PAL[slots[s]], PAL[c]))
                    lo[cy * 8 + y][cx * 4 + f] = slots[bits] if bits else None
                    v = (v << 2) | bits
                bitmap[cy * 320 + cx * 8 + y] = v
            i = cy * 40 + cx
            screen[i] = (slots.get(1, 0) << 4) | slots.get(2, 0)
            colram[i] = slots.get(3, 0)
            star[i] = next((s for s in (1, 2, 3) if slots.get(s) == LETTER), 0)
    return bitmap, screen, colram, star, lo


# ---------------------------------------------------------------- zone charsets
def floor_pattern():
    """W(fx, y) for y in the zone: the title picture's floor dither, one multicolor
    pixel per hires pixel of the original (its period is two pixels)."""
    im = Image.open(os.path.join(ASSETS, "title.png")).convert("RGBA")
    return {y: [im.getpixel((x, y))[3] >= 128 for x in (0, 1)] for y in range(ZONE_Y, 200)}


def charsets():
    glyphs = introfont.load()
    order = [" "] + [c for c in glyphs if c != " "]
    W = floor_pattern()
    sets = []
    for phase in (0, 1):
        data = bytearray()

        def char(cell_rows, row):
            for line in range(8):
                y = row * 8 + line
                v = 0
                for f in range(4):
                    g = cell_rows[line][f] if cell_rows else 0
                    if g == 0 and W[y][(f + phase) & 1]:
                        g = 1
                    v = (v << 2) | g
                data.append(v)

        for ch in order:
            cell = glyphs[ch]
            for half, row in ((0, SCROLL_ROW), (1, SCROLL_ROW + 1)):
                rows = cell[half * 8:half * 8 + 8]
                char([r[0:4] for r in rows], row)
                char([r[4:8] for r in rows], row)
        for row in FLOOR_ROWS:                      # the rows without text
            char(None, row)
        sets.append(data)
    return order, sets


# ---------------------------------------------------------------- sprites
def sprites():
    im = Image.open(os.path.join(ASSETS, "objects", "object_shuttle_top_view.png")).convert("RGBA")
    w, h = im.size
    px = im.load()
    outline = bytearray(64)
    body = bytearray(64)
    mc = {2: 1, 10: 2, 3: 3}     # red -> $d025, light red -> own colour, cyan -> $d026
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if p[3] >= 128 and to_index(p[:3]) == 0:
                outline[y * 3 + x // 8] |= 0x80 >> (x % 8)
        for f in range(12):
            cs = []
            for x in (f * 2, f * 2 + 1):
                if x < w and px[x, y][3] >= 128:
                    c = to_index(px[x, y][:3])
                    if c in mc:
                        cs.append(c)
            if cs:
                body[y * 3 + f // 4] |= mc[cs[0]] << (6 - 2 * (f % 4))
    return outline, body, exhaust_frames(), (w, h)


def exhaust_frames():
    """The shuttle's exhaust as 12 hires sprites (64 bytes each), the particles' centre at
    sprite pixel (12, 10); shown for 3 video frames each. Also used by the main menu."""
    # exhaust: 15 particles (intro.tscn, Exhausts), emitted in a sphere of radius 4 and
    # pushed outward (radial_accel 23.66-77.86) for 0.75 s; 12 frames of 3 video frames
    rnd = random.Random(20)
    parts = []
    for i in range(15):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(0.5, 4)
        parts.append((math.cos(a), math.sin(a), r, rnd.uniform(23.66, 77.86), i / 15))
    frames = []
    for k in range(12):
        spr = bytearray(64)
        t = k * 3 / 50
        for dx, dy, r, acc, ph in parts:
            age = ((t / 0.75 + ph) % 1.0) * 0.75
            d = r + 0.5 * acc * age * age
            x, y = round(12 + dx * d), round(10 + dy * d)
            if 0 <= x < 24 and 0 <= y < 21:
                spr[y * 3 + x // 8] |= 0x80 >> (x % 8)
        frames.append(spr)
    return frames


# ---------------------------------------------------------------- tables
def bar_colours():
    im = Image.open(os.path.join(ASSETS, "rasterbar.png")).convert("RGB")
    return [to_index(im.getpixel((160, y))) for y in range(im.height)]


# Fake C64 boot screen (godot/scenes/LoadScreen/load_screen.tscn and load_screen.gd), shown
# before the intro (cold start only). Rows and columns as on a real C64 after power-on, with the original's
# header; then the original's lines: (row, typed, delay in s after the line, cursor after).
# Typed lines: 0.15 s per char (load_screen.gd char_delay). As on a real C64 there is an
# empty line after the LOAD command, and no cursor while it searches and loads.
BOOT_HEADER = ["*** CHILDHOOD MEMORIES 1986 ****",
               "64K RAM SYSTEM  38911 BASIC BYTES FREE"]
BOOT_LINES = [(5, False, 0.0, True, "READY."),
              (6, True, 0.0, False, 'LOAD "COSMO BLUE",8,1'),
              (8, False, 1.0, False, "SEARCHING FOR COSMO BLUE"),
              (9, False, 2.5, False, "LOADING"),
              (10, False, 0.0, True, "READY."),
              (11, True, 1.5, True, "RUN")]
BOOT_CHAR_FRAMES = 8        # 0.15 s at 50 Hz (7.5)


def boot_records():
    """-> assembler lines: per line .word screen address, cursor after; .byte flags
    (bit 0 typed, bit 1 cursor after), frames to wait; screen codes, 0. $ff,$ff ends."""
    recs = [(1, 4, False, 0.0, False, BOOT_HEADER[0]),        # centred like the original's
            (3, 1, False, 0.0, False, BOOT_HEADER[1])]        # BootHeader label
    recs += [(r, 0, ani, d, cur, t) for r, ani, d, cur, t in BOOT_LINES]
    out = ["in_boot:"]
    for row, col, ani, delay, cur, text in recs:
        assert col + len(text) <= 40
        addr = 0xC400 + row * 40 + col
        nxt = 0xC400 + (row + 1) * 40
        out.append(f"  .word ${addr:04x}, ${nxt:04x}")
        out.append(f"  .byte {int(ani) | int(cur) << 1}, {round(delay * 50)}, {by(to_screen(text) + [0])}")
    out.append("  .byte $ff, $ff")
    out.append(f"IN_BOOT_CHAR = {BOOT_CHAR_FRAMES}")
    return out


def main():
    out_path = sys.argv[1]
    bitmap, screen, colram, star, lo = title_bitmap()
    order, (cs0, cs1) = charsets()
    outline, body, exhaust, (sw, sh) = sprites()
    bar = bar_colours()
    gi = {c: i for i, c in enumerate(order)}
    text = [gi.get(c.upper(), 0) for c in SCROLL_TEXT]
    missing = sorted({c for c in SCROLL_TEXT if c.upper() not in gi})
    if missing:
        raise SystemExit(f"intro font lacks {missing}")
    text += [0] * 20 + [0xFF]                       # a gap, then from the start again
    bar_y = [round((BAR_TOP + BAR_BOT) / 2 - (BAR_BOT - BAR_TOP) / 2 *
                   math.cos(2 * math.pi * k / BAR_PERIOD)) for k in range(BAR_PERIOD)]
    bob = [round(BOB_AMP * math.sin(2 * math.pi * k / BOB_PERIOD)) for k in range(BOB_PERIOD)]

    out = ["; generated by tools/intro_gfx.py - do not edit"]
    out.append(f"IN_BM_ROWS = {BM_ROWS}")
    out.append(f"IN_NCHARS = {len(cs0) // 8}")
    out.append(f"IN_FLOOR = {len(order) * 4}        ; floor chars of rows {FLOOR_ROWS}")
    # subtitle: the needed characters of the C64 font (charset 2, upper case), copied
    # at run time from the engine's charset to the codes after the scroller's
    sub_rom = sorted({ord(c) if c in " -" else ord(c) - ord("A") + 65 for c in SUB_TEXT})
    sub_code = {r: len(cs0) // 8 + i for i, r in enumerate(sub_rom)}
    out.append(f"IN_SUB_FIRST = {len(cs0) // 8}")
    out.append(f"IN_SUB_N = {len(sub_rom)}")
    out.append(f"IN_SUB_COLOUR = {SUB_COLOUR}")
    out.append(f"IN_SUB_ROW = {SUB_ROW}")
    out.append(f"IN_SCROLL_ROW = {SCROLL_ROW}")
    out.append(f"IN_DITHER = {DITHER}")
    out.append(f"IN_OUTLINE = {OUTLINE}")
    out.append(f"IN_LETTER = {LETTER}")
    out.append(f"IN_BAR_LINES = {len(bar)}")
    out.append(f"IN_BAR_PERIOD = {BAR_PERIOD}")
    out.append(f"IN_BOB_PERIOD = {BOB_PERIOD}")
    out.append(f"IN_SPR_X = {24 + round(SHUTTLE_X - sw / 2)}")
    out.append(f"IN_EXH_DX = {round(SHUTTLE_X + EXHAUST_OFS[0] - 12) - round(SHUTTLE_X - sw / 2)}")
    out.append(f"IN_EXH_DY = {round(EXHAUST_OFS[1] - 10 + sh / 2)}   ; exhaust top - shuttle top")
    out.append(f"IN_SHUTTLE_H = {sh}")
    out.append('.segment "RODATA"')
    emit(out, "in_text", text)
    emit(out, "in_sub_rom", sub_rom)
    row = [32] * 40
    x0 = (40 - len(SUB_TEXT)) // 2
    for i, c in enumerate(SUB_TEXT):
        row[x0 + i] = ord(c) if c in " -" else ord(c) - ord("A") + 65
    emit(out, "in_sub_row", [sub_code[r] for r in row], 40)
    emit(out, "in_bar_col", bar)
    emit(out, "in_bar_y", bar_y)
    emit(out, "in_bob", bob)
    out += boot_records()
    out.append('.segment "CART"')
    emit(out, "in_bitmap", bitmap)
    emit(out, "in_screen", screen)
    emit(out, "in_colram", colram)
    emit(out, "in_star", star)
    emit(out, "in_chars0", cs0)
    emit(out, "in_chars1", cs1)
    emit(out, "in_sprites", outline + body + b"".join(exhaust))
    out.append("in_cart_end:")
    zc, _ = zone_code()
    out.append('.segment "CODE"')
    out.append(f"IN_ZONE_Y = {ZONE_Y}")
    out.append(f"IN_ZONE_N = {ZONE_LAST + 1 - ZONE_FIRST}     ; table entries, lines {ZONE_FIRST}-{ZONE_LAST}")
    out.append(f"IN_SYNC_RASTER = {raster_line(Y_SYNC)}")
    out.append(f"IN_CLIP_Y = {Y_SYNC - 1}        ; sprites end above this line")
    out.append(f"IN_BAR_FIRST = {BAR_TOP}")
    out.append("zone_body:")
    out += zc[1:]
    out.append('.segment "RODATA"')
    # constants (IN_...) -> IntroDefs.inc beside it, included at the top of intro.s
    defs = [l for l in out if l.startswith("IN_")]
    body = [l for l in out if not l.startswith("IN_")]
    with open(out_path, "w") as f:
        f.write("\n".join(body) + "\n")
    with open(os.path.join(os.path.dirname(out_path), "IntroDefs.inc"), "w") as f:
        f.write("; generated by tools/intro_gfx.py - do not edit\n" + "\n".join(defs) + "\n")

    # review picture: the first frame (zone without the bar, empty scroller)
    rev = Image.new("RGB", (320, 200), PAL[0])
    for y in range(BM_ROWS * 8):
        for f in range(160):
            c = lo[y][f]
            if c is not None:
                rev.putpixel((f * 2, y), PAL[c])
                rev.putpixel((f * 2 + 1, y), PAL[c])
    msg = [gi.get(c, 0) for c in "COSMO BLUE 64"]
    for row in range(BM_ROWS + 1, 25):
        for col in range(40):
            if row in (SCROLL_ROW, SCROLL_ROW + 1) and 3 <= col < 3 + 2 * len(msg):
                code = msg[(col - 3) // 2] * 4 + (row - SCROLL_ROW) * 2 + (col - 3) % 2
            elif row in (SCROLL_ROW, SCROLL_ROW + 1):
                code = (row - SCROLL_ROW) * 2 + col % 2
            else:
                code = len(order) * 4 + FLOOR_ROWS.index(row)
            for line in range(8):
                v = cs0[code * 8 + line]
                for f in range(4):
                    bits = (v >> (6 - 2 * f)) & 3
                    c = (None, DITHER, OUTLINE, LETTER)[bits]
                    if c is not None:
                        for k in range(2):
                            rev.putpixel((col * 8 + f * 2 + k, row * 8 + line), PAL[c])
    os.makedirs(os.path.join(ROOT, "build", "review"), exist_ok=True)
    rev.resize((960, 600), Image.NEAREST).save(os.path.join(ROOT, "build", "review", "intro.png"))
    print(f"intro: {len(order)} glyphs, {len(cs0) // 8} chars, text {len(text)} bytes, bar {bar}")



# ---------------------------------------------------------------- the raster zone
# The bottom of the screen (y 146-199) gets its colours line by line: for every line L
# the code writes $d021, $d022 and $d018 for line L+1 in the border at the end of line
# L. The code is cycle-exact: it starts in the second of two raster IRQs (irq2 in
# intro.s, line Y_SYNC, entered with one cycle of jitter, which lda/cmp/beq at the end
# of that line removes) and is generated here, with a model of the VIC's bad lines
# (the CPU stops at its first read from cycle 12 to 54). No sprite may be on these lines
# (intro.s keeps the shuttle above CLIP_Y).
ZONE_FIRST = ZONE_Y       # first line with table values
ZONE_LAST = 199
Y_SYNC = ZONE_Y - 2       # irq2's line (raster Y_SYNC + 51); no sprite from here on
IRQ2_ENTRY = 9            # cycle of irq2's first instruction (or one later)
WRITE1 = 61               # target cycle of the first colour write (end of the line)
WINDOW = (56, 63 + 14)    # writes there are in the border


def raster_line(y):
    return y + 51


def badline(y):
    return 0 <= y <= 199 and raster_line(y) & 7 == 3


class Sim:
    """Cycle model: t = absolute cycle, line = t // 63 is a screen y (0 = raster 51)."""
    def __init__(self, t):
        self.t = t

    def run(self, kinds):
        """kinds: 'r' (read) or 'w' (write) per cycle; returns the cycle of the last."""
        last = self.t - 1
        for k in kinds:
            y, c = divmod(self.t, 63)
            if badline(y) and ((k == "r" and 12 <= c <= 54) or (k == "w" and 15 <= c <= 54)):
                self.t = y * 63 + 55
            last = self.t
            self.t += 1
        return last


def zone_code():
    lines = ["; generated by tools/intro_gfx.py (zone_code) - do not edit"]
    ok = {}
    for entry in (IRQ2_ENTRY, IRQ2_ENTRY + 1):
        sims = Sim(Y_SYNC * 63 + entry)
        sims.run("rr")                                      # txs
        ok[entry] = sims
    # delay so that lda $d012 / cmp $d012 read at cycles 58/62 (entry) or 59/63 (entry+1)
    s = ok[IRQ2_ENTRY]
    d = Y_SYNC * 63 + 58 - 3 - s.t                         # lda abs reads in its 4th cycle
    code = ["        txs"]
    code += delay_code(d)
    for e in ok:
        ok[e].run(delay_kinds(d))
    r1 = ok[IRQ2_ENTRY].run("rrrr")
    r2 = ok[IRQ2_ENTRY].run("rrrr")
    assert r1 == Y_SYNC * 63 + 58 and r2 == Y_SYNC * 63 + 62, (r1, r2)
    ok[IRQ2_ENTRY].run("rrr")                               # beq taken (same line)
    ok[IRQ2_ENTRY + 1].run("rrrr" "rrrr" "rr")              # not taken: next line
    assert ok[IRQ2_ENTRY].t == ok[IRQ2_ENTRY + 1].t
    code += ["        lda $d012", "        cmp $d012", "        beq :+", ":"]
    sim = ok[IRQ2_ENTRY]
    report = []
    for L in range(ZONE_FIRST - 1, ZONE_LAST):
        n = L + 1 - ZONE_FIRST
        pre = []
        body = [f"        lda z21+{n}", f"        ldx z22+{n}", f"        ldy z18+{n}"]
        loads = "rrrr" * 3
        stores = ["        sta $d021", "        stx $d022", "        sty $d018"]
        if L == ZONE_Y - 1:     # text mode ($d016 stays $18: the subtitle's colour RAM
            #                     is < 8, so it is hires; $d021 and $d022 as above)
            body = ["        lda #$1b", f"        ldy z18+{n}"]
            loads = "rr" "rrrr"
            stores = ["        sta $d011", "        sty $d018"]
        post = []
        if L == ZONE_Y + 6:     # 38 columns and x scroll from the subtitle's last line,
            post = [("lda zone_d016", "rrr", "sta $d016")]  # which is empty

        # delay: the first write at WRITE1 of line L, or as early as possible after it
        def first_write(dl):
            pr = Sim(sim.t)
            pr.run(loads + delay_kinds(dl))
            if pre:
                pr.run(pre[0][1])
            return pr.run("rrrw") - L * 63
        dl = 0
        while first_write(dl) < WRITE1 or dl == 1:
            dl += 1
        code += body
        sim.run(loads)
        code += delay_code(dl)
        sim.run(delay_kinds(dl))
        writes = []
        for ld, k, st in pre:
            code += [f"        {ld}", f"        {st}"]
            sim.run(k)
            writes.append(sim.run("rrrw"))
        code += stores
        for _ in stores:
            writes.append(sim.run("rrrw"))
        for ld, k, st in post:
            code += [f"        {ld}", f"        {st}"]
            sim.run(k)
            w = sim.run("rrrw") - L * 63
            assert w < 63 + 55 and not badline(L + 1), (L, w)
        rel = [w - L * 63 for w in writes]
        assert all(WINDOW[0] <= r <= WINDOW[1] for r in rel), (L, rel)
        report.append((L, rel))
    lines += code
    return lines, report


def delay_kinds(d):
    """the cycles of delay_code(d)"""
    return ("rrr" + "rr" * ((d - 3) // 2)) if d % 2 else "rr" * (d // 2)


def delay_code(d):
    """d cycles (not 1) of nop and bit zp"""
    assert d != 1
    out = []
    if d % 2:
        out.append("        bit $ea")
        d -= 3
    out += ["        nop"] * (d // 2)
    return out


if __name__ == "__main__":
    main()
