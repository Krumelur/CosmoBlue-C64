#!/usr/bin/env python3
"""Graphics and texts of the main menu (#17, src/minigames/menu.s) -> build/gen/Menu.inc.

  menu_gfx.py <out.inc>

The original menu (godot/scenes/main_menu/main_menu.tscn) is rendered by Godot without its
buttons and texts (tools/capture_menu.gd, cached in build/gen/Menu/); 320x200 like the C64.
From that render:
  - the moon becomes 12 multicolor sprites (3 wide, 4 bands of 21 lines; the menu
    reuses the sprites per band). Colours: light grey ($D025), white (sprite colour),
    dark grey ($D026); the original's hires dither of white and light grey becomes
    double-wide pixels, the few grey pixels go to the nearest of the three.
  - the shuttle becomes 3 hires sprites, one per colour (red, light red, cyan); the menu
    lets it bob like main_menu.gd does.
  - everything else (stars, the shuttle's exhaust) and the three buttons
    (godot/assets/mainmenu/button_background.png at the buttons' places) is a hires
    bitmap with its colour screen.
The texts (button labels, copyright line, hint) are drawn at run time with the C64 font
into the bitmap; this script only reserves their colours (light grey text, white for the
button under the cursor, like the original's hover colour).

About: the original's About text (godot/assets/about_en.txt.json, by René), plus one section
on the C64 port, wrapped to 38 columns and split into text-mode pages (1000 screen codes
and 1000 colours each, read from the cartridge when shown).

Also writes build/review/menu.png (the menu as the C64 shows it) and
build/review/menu_about_<n>.png (the About pages, without the font: one block per char).
"""
import math
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from c64lib import PAL, to_index  # noqa: E402
from cbscript import to_screen  # noqa: E402

GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
GODOT_PROJECT = os.path.join(ROOT, "godot")
CACHE = os.path.join(ROOT, "build", "gen", "Menu")
ASSETS = os.path.join(GODOT_PROJECT, "assets")

VERSION = "0.1"             # version of the C64 port in the copyright line (René: own version)
ACUTE_E = 0x1C              # screen code that menu.s turns into an e with an acute accent

BLACK, WHITE, DGREY, LGREY = 0, 1, 11, 15
TEXTCOL, HOVERCOL = LGREY, WHITE    # Button font_color 0.875 / font_hover_color 0.95
FILL = DGREY                        # button_background.png (60, 60, 60)

# main_menu.tscn: MenuRoot (134, 23), buttons 30 px apart, 140x20. "Enter Code" takes the
# place of "Continue Game", "Language" is dropped (English only).
BTN_X, BTN_Y, BTN_DY, BTN_W, BTN_H = 134, 23, 30, 140, 20
BUTTONS = ["Enter Code", "Start New Game", "About"]
TEXT_DY = 5                         # the original's label: cap height from y+5 (measured)
COPYRIGHT = [(161, f"Cosmo Blue - A Space Odor Mystery v{VERSION}"),   # Copyright label,
             (177, "(c) 2025 René Ruppert")]                          # two lines from y 160
# Enter Code (#10 comes later): a hint below the buttons, where "Language" was
HINT = [(118, "Chapter codes are"), (128, "not available yet.")]

MOON_BOX = (8, 0, 100, 84)          # where the moon is in the render (with a margin)
SHUTTLE_BOX = (38, 84, 70, 112)
MOON_COLS = {0b01: LGREY, 0b10: WHITE, 0b11: DGREY}
SHUTTLE_COLS = [2, 10, 3]           # red, light red, cyan: one hires sprite each

ABOUT_W = 38                        # text columns (column 1-38)
ABOUT_TOP, ABOUT_ROWS = 2, 21       # text rows 2-22; row 0 title, row 24 page number
C64_SECTION = ["", "= C64 Version =",
               "Ported to the C64 by Claude Code (AI), github.com/Krumelur/CosmoBlue-C64"]


# Fake C64 boot screen (godot/scenes/LoadScreen/load_screen.tscn and load_screen.gd), shown
# before the menu. Rows and columns as on a real C64 after power-on, with the original's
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
    out = ["mn_boot:"]
    for row, col, ani, delay, cur, text in recs:
        assert col + len(text) <= 40
        addr = 0xC400 + row * 40 + col
        nxt = 0xC400 + (row + 1) * 40
        out.append(f"  .word ${addr:04x}, ${nxt:04x}")
        out.append(f"  .byte {int(ani) | int(cur) << 1}, {round(delay * 50)}, {by(scr(text) + [0])}")
    out.append("  .byte $ff, $ff")
    out.append(f"MN_BOOT_CHAR = {BOOT_CHAR_FRAMES}")
    return out


def scr(text):
    """Text -> screen codes (charset 2), with the e acute as ACUTE_E."""
    out = []
    for i, part in enumerate(text.split("é")):
        if i:
            out.append(ACUTE_E)
        out += to_screen(part)
    return out


def by(b):
    return ", ".join(f"${v:02x}" for v in b)


def render():
    bg = os.path.join(CACHE, "menu_bg.png")
    if not os.path.exists(bg):
        os.makedirs(CACHE, exist_ok=True)
        print("  menu: rendering godot/scenes/main_menu/main_menu.tscn")
        subprocess.run([GODOT, "--path", GODOT_PROJECT, "-s",
                        os.path.join(ROOT, "tools", "capture_menu.gd"), "--",
                        os.path.join(CACHE, "menu")], check=True, capture_output=True)
    im = Image.open(bg).convert("RGB")
    return [[to_index(im.getpixel((x, y))) for x in range(320)] for y in range(200)]


def bbox(pix, box, colours):
    x0, y0, x1, y1 = box
    pts = [(x, y) for y in range(y0, y1) for x in range(x0, x1) if pix[y][x] in colours]
    return (min(p[0] for p in pts), min(p[1] for p in pts),
            max(p[0] for p in pts), max(p[1] for p in pts))


def mix(a, b):
    return tuple((u + v) / 2 for u, v in zip(PAL[a], PAL[b]))


def moon_sprites(pix):
    """-> (x, y, [12 sprites of 63 bytes], band by band, left to right)"""
    x0, y0, x1, y1 = bbox(pix, MOON_BOX, {WHITE, LGREY, DGREY, 12})
    x0 &= ~1
    assert x1 - x0 < 72 and y1 - y0 < 84, (x0, y0, x1, y1)
    # grey levels: the average of each pixel pair, ordered dither between the two nearest
    # of black, dark grey, light grey and white (2x2 at the multicolor resolution)
    levels = [(0, 0)] + sorted(((PAL[c][0], bits) for bits, c in MOON_COLS.items()))
    bayer = [[0.125, 0.625], [0.875, 0.375]]
    sprites = []
    for band in range(4):
        for col in range(3):
            data = []
            for r in range(21):
                y = y0 + band * 21 + r
                for b in range(3):
                    v = 0
                    for p in range(4):
                        x = x0 + col * 24 + b * 8 + p * 2
                        g = mix(pix[y][x], pix[y][x + 1])[0] if y <= y1 else 0
                        i = max(k for k in range(len(levels)) if levels[k][0] <= g)
                        bits = levels[i][1]
                        if i + 1 < len(levels):
                            t = (g - levels[i][0]) / (levels[i + 1][0] - levels[i][0])
                            if t > bayer[y % 2][(x // 2) % 2]:
                                bits = levels[i + 1][1]
                        v = v << 2 | bits
                    data.append(v)
            sprites.append(data)
    for y in range(y0, y1 + 1):          # the moon is not part of the bitmap
        for x in range(x0, x1 + 1):
            pix[y][x] = 0
    return x0, y0, sprites


def shuttle_sprites(pix):
    x0, y0, x1, y1 = bbox(pix, SHUTTLE_BOX, set(SHUTTLE_COLS))
    assert x1 - x0 < 24 and y1 - y0 < 21
    sprites = []
    for col in SHUTTLE_COLS:
        data = []
        for r in range(21):
            for b in range(3):
                v = 0
                for p in range(8):
                    x, y = x0 + b * 8 + p, y0 + r
                    v = v << 1 | (y <= y1 and x <= x1 and pix[y][x] == col)
                data.append(v)
        sprites.append(data)
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if pix[y][x] in SHUTTLE_COLS:
                pix[y][x] = 0
    return x0, y0, sprites


def text_cells(x, y, n):
    """cells (row, col) covered by n chars drawn at pixel x, y"""
    return [(r, c) for r in range(y // 8, (y + 7) // 8 + 1) for c in range(x // 8, (x + 8 * n - 1) // 8 + 1)]


def bitmap(pix, texts):
    """pix (indexed, 320x200), texts [(x, y, n, fg)] -> bitmap (8000), colour screen (1000)"""
    btn = Image.open(os.path.join(ASSETS, "mainmenu", "button_background.png")).convert("RGBA")
    for k in range(len(BUTTONS)):
        for y in range(BTN_H):
            for x in range(BTN_W):
                r, g, b, a = btn.getpixel((x, y))
                if a > 127:
                    pix[BTN_Y + k * BTN_DY + y][BTN_X + x] = to_index((r, g, b))
    forced = {}
    for x, y, n, fg in texts:
        for cell in text_cells(x, y, n):
            forced[cell] = fg
    bm, col = [0] * 8000, [0] * 1000
    for row in range(25):
        for c in range(40):
            px = [pix[row * 8 + y][c * 8 + x] for y in range(8) for x in range(8)]
            cs = set(px)
            if (row, c) in forced:
                fg = forced[(row, c)]   # star pixels in a text cell take the text colour
                bgc = FILL if FILL in cs else BLACK
                assert BLACK not in cs or bgc == BLACK or row * 8 + 7 < BTN_Y, (row, c)
                cs = set()
            else:
                bgc = BLACK if BLACK in cs or len(cs) < 2 else min(cs)
                cs.discard(bgc)
                fg = cs.pop() if cs else BLACK
            assert not cs - {fg}, f"cell {row},{c}: colours {set(px)}"
            col[row * 40 + c] = fg << 4 | bgc
            for y in range(8):
                v = 0
                for x in range(8):
                    p = px[y * 8 + x]
                    if (row, c) in forced:
                        v = v << 1 | (p not in (bgc, BLACK))
                    else:
                        v = v << 1 | (p == fg and fg != bgc)
                bm[row * 320 + c * 8 + y] = v
    return bm, col


def wrap(text, width):
    lines = []
    for para in text.split("\n"):
        indent = "  " if para.startswith("- ") else ""
        line = ""
        for w in para.split():
            if line and len(line) + 1 + len(w) > width:
                lines.append(line)
                line = indent + w
            else:
                line = f"{line} {w}" if line else w
        lines.append(line)
    return lines


def about_pages():
    with open(os.path.join(ASSETS, "about_en.txt.json"), encoding="utf-8") as f:
        text = f.read().strip("\n")
    paras = text.split("\n")
    at = paras.index("= Inspiration =") - 1    # after "= Developer =" / René Ruppert
    paras[at:at] = C64_SECTION
    lines = wrap("\n".join(paras), ABOUT_W)
    pages, page = [], []
    for i, ln in enumerate(lines):
        if not page and not ln:
            continue
        heading = ln.startswith("= ")
        if len(page) == ABOUT_ROWS or (heading and len(page) >= ABOUT_ROWS - 3):
            pages.append(page)
            page = [] if not ln else [ln]
            continue
        page.append(ln)
    if page:
        pages.append(page)
    out = []
    for p, page in enumerate(pages):
        screen, colours = [32] * 1000, [LGREY] * 1000
        def put(row, colm, t, c):
            codes = scr(t)
            screen[row * 40 + colm: row * 40 + colm + len(codes)] = codes
            for i in range(len(codes)):
                colours[row * 40 + colm + i] = c
        put(0, 17, "About", WHITE)
        for r, ln in enumerate(page):
            put(ABOUT_TOP + r, 1, ln, WHITE if ln.startswith("= ") else LGREY)
        num = f"{p + 1}/{len(pages)}"
        put(24, 39 - len(num), num, DGREY)
        out.append((screen, colours, page))
    return out


def main():
    out_path = sys.argv[1]
    pix = render()
    mx, my, moon = moon_sprites(pix)
    sx, sy, shuttle = shuttle_sprites(pix)

    texts = []          # (x, y, screen codes, colour, kind)
    for k, t in enumerate(BUTTONS):
        texts.append((BTN_X + BTN_W // 2 - 4 * len(t), BTN_Y + k * BTN_DY + TEXT_DY, scr(t), TEXTCOL))
    for y, t in COPYRIGHT:
        texts.append((160 - 4 * len(scr(t)), y, scr(t), LGREY))
    for y, t in HINT:
        texts.append((BTN_X + BTN_W // 2 - 4 * len(t), y, scr(t), LGREY))
    bm, col = bitmap(pix, [(x, y, len(c), fg) for x, y, c, fg in texts])

    lines = ["; generated by tools/menu_gfx.py - do not edit", ""]
    lines.append(f"MN_MOON_X = {mx + 24}            ; sprite coordinates")
    lines.append(f"MN_MOON_Y = {my + 50}")
    lines.append(f"MN_SHUTTLE_X = {sx + 24}")
    lines.append(f"MN_SHUTTLE_Y = {sy + 50}")
    lines.append(f"MN_SHUTTLE_COL1 = {SHUTTLE_COLS[0]}")
    lines.append(f"MN_SHUTTLE_COL2 = {SHUTTLE_COLS[1]}")
    lines.append(f"MN_SHUTTLE_COL3 = {SHUTTLE_COLS[2]}")
    lines.append(f"MN_MC1 = {MOON_COLS[0b01]}")
    lines.append(f"MN_MOONCOL = {MOON_COLS[0b10]}")
    lines.append(f"MN_MC2 = {MOON_COLS[0b11]}")
    lines.append(f"MN_BTN_X = {BTN_X}")
    lines.append(f"MN_BTN_W = {BTN_W}")
    lines.append(f"MN_NBTN = {len(BUTTONS)}")
    lines.append(f"MN_ACUTE_E = ${ACUTE_E:02x}")
    lines.append(f"MN_COL_NORMAL = ${TEXTCOL << 4 | FILL:02x}")
    lines.append(f"MN_COL_HOVER = ${HOVERCOL << 4 | FILL:02x}")
    lines.append(f"mn_btn_y0: .byte {by([BTN_Y + k * BTN_DY for k in range(len(BUTTONS))])}")
    lines.append(f"mn_btn_y1: .byte {by([BTN_Y + k * BTN_DY + BTN_H - 1 for k in range(len(BUTTONS))])}")
    # colour cells of each button's label: rows of (address, length)
    runs = []
    for k in range(len(BUTTONS)):
        x, y, codes, _ = texts[k]
        cells = text_cells(x, y, len(codes))
        rows = sorted({r for r, _ in cells})
        r_runs = []
        for r in rows:
            cs = [c for rr, c in cells if rr == r]
            r_runs.append((0xC000 + r * 40 + min(cs), max(cs) - min(cs) + 1))
        runs.append(r_runs)
    lines.append("mn_hl:              ; per button: count, then (address, length) per row")
    for k, r_runs in enumerate(runs):
        lines.append(f"mn_hl_{k}: .byte {len(r_runs)}")
        for a, n in r_runs:
            lines.append(f"  .word ${a:04x}")
            lines.append(f"  .byte {n}")
    lines.append("mn_hl_lo: .byte " + ", ".join(f"<mn_hl_{k}" for k in range(len(BUTTONS))))
    lines.append("mn_hl_hi: .byte " + ", ".join(f">mn_hl_{k}" for k in range(len(BUTTONS))))
    # texts: x (word), y, screen codes, 0
    def text_rec(name, t):
        x, y, codes, _ = t
        return f"{name}: .word {x}\n  .byte {y}, {by(codes + [0])}"
    names = []
    for i, t in enumerate(texts):
        names.append(f"mn_t{i}")
        lines.append(text_rec(names[-1], t))
    nfix = len(BUTTONS) + len(COPYRIGHT)
    lines.append(f"MN_NTEXT = {nfix}               ; drawn at the start; then the hint")
    lines.append("mn_txt_lo: .byte " + ", ".join(f"<{n}" for n in names))
    lines.append("mn_txt_hi: .byte " + ", ".join(f">{n}" for n in names))
    lines.append(f"MN_HINT = {nfix}                ; the hint: texts MN_HINT.. to the end")
    lines.append(f"MN_ALLTEXT = {len(texts)}")
    # e acute (charset 2 'e' with an accent)
    # bob of the shuttle (main_menu.gd: amplitude 2, 0.5 per second): one entry per PAL frame
    lines.append("MN_BOBLEN = 100")
    lines.append("mn_bob: .byte " + ", ".join(str(round(2 * math.sin(2 * math.pi * i / 100)) & 0xFF)
                                             for i in range(100)))
    lines.append("mn_acute: .byte $0c, $18, $3c, $66, $7e, $60, $3c, $00")
    sprites = moon + shuttle
    lines.append(f"MN_NSPR = {len(sprites)}")
    lines.append("mn_sprites:          ; 12 moon (band by band), 3 shuttle; 64 bytes each")
    for s in sprites:
        lines.append(f"  .byte {by(s + [0])}")

    lines += boot_records()
    pages = about_pages()
    lines.append(f"MN_NPAGES = {len(pages)}")
    lines.append(".segment \"CART\"")
    lines.append(f"mn_bitmap: .byte {by(bm)}")
    lines.append(f"mn_colours: .byte {by(col)}")
    for p, (screen, colours, _) in enumerate(pages):
        lines.append(f"mn_page_{p}: .byte {by(screen)}")
        lines.append(f"  .byte {by(colours)}")
    lines.append(".segment \"RODATA\"")
    lines.append("mn_page_lo: .byte " + ", ".join(f"<mn_page_{p}" for p in range(len(pages))))
    lines.append("mn_page_hi: .byte " + ", ".join(f">mn_page_{p}" for p in range(len(pages))))
    with open(out_path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"  menu: moon at {mx},{my}, shuttle at {sx},{sy}, {len(pages)} About pages")

    # previews
    rev = os.path.join(ROOT, "build", "review")
    os.makedirs(rev, exist_ok=True)
    im = Image.new("RGB", (320, 200))
    for row in range(25):
        for c in range(40):
            v = col[row * 40 + c]
            for y in range(8):
                b = bm[row * 320 + c * 8 + y]
                for x in range(8):
                    im.putpixel((c * 8 + x, row * 8 + y), PAL[v >> 4 if b >> (7 - x) & 1 else v & 15])
    for i, s in enumerate(moon):
        bx, by_ = mx + (i % 3) * 24, my + (i // 3) * 21
        for r in range(21):
            for b in range(3):
                for p in range(4):
                    bits = s[r * 3 + b] >> (6 - 2 * p) & 3
                    if bits and by_ + r < 200:
                        for d in range(2):
                            im.putpixel((bx + b * 8 + p * 2 + d, by_ + r), PAL[MOON_COLS[bits]])
    for s, c in zip(shuttle, SHUTTLE_COLS):
        for r in range(21):
            for b in range(3):
                for p in range(8):
                    if s[r * 3 + b] >> (7 - p) & 1:
                        im.putpixel((sx + b * 8 + p, sy + r), PAL[c])
    im.resize((960, 600), Image.NEAREST).save(os.path.join(rev, "menu.png"))
    with open(os.path.join(rev, "menu_about.txt"), "w") as f:
        for p, (_, _, page) in enumerate(pages):
            f.write(f"--- page {p + 1}/{len(pages)}\n" + "\n".join(page) + "\n")


if __name__ == "__main__":
    main()
