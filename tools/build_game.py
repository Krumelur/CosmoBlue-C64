#!/usr/bin/env python3
"""Build all game data for the C64 engine from the Godot project and the scripts.

  build_game.py <script module>...      e.g. build_game.py scripts/home.py

Writes build/gen/game_data.s (included by src/engine/main.s) and preview images.
Godot renders are cached in build/gen/<room>/s<shift>/; delete that folder to re-render.
"""
import importlib.util
import itertools
import json
import os
import re
import subprocess
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)

from PIL import Image, ImageChops                                         # noqa: E402
import cbscript                                               # noqa: E402
from cbscript import GAME, ANY, Taken, Has, Flag, cond_key, to_screen        # noqa: E402
import room_style  # noqa: E402
from c64lib import load_indexed, reduce_cells, to_index, PAL  # noqa: E402
import lz                                                     # noqa: E402
import chaptercode                                            # noqa: E402
import npcspr                                                 # noqa: E402
import tscn                                                   # noqa: E402

GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
# The C64 working copy of the Godot project (godot/, see godot/SOURCE.md). The rooms are rendered from it.
GODOT_PROJECT = os.path.join(ROOT, "godot")
PY = sys.executable
GEN = os.path.join(ROOT, "build", "gen")
# RAM area the resident part of the current room is copied to from the cartridge
# (see src/engine/main.s). The engine (code + global data) lives below ROOMBUF, the
# engine buffers start at ROOMEND. The packed pictures and the texts stay on the
# cartridge; the pictures are unpacked through SCRATCH on a room change.
ROOMBUF, ROOMEND = 0x4000, 0x5800
SCRATCH, SCRATCH_END = 0x4000, 0x6200
WALKMAP, MAPW = 0x5800, 41     # walk map in RAM (src/engine/main.s): blocked parts per condition
NPC_FRAMES = 28                # frames of a character that fit into $a000-$bbff (NPCFR)
BLOCK_MAX = 0x8000             # a whole room block, as linked from ROOMBUF
ROOM_H = 176
# The text window at the top has at most TEXT_ROWS rows (TEXTROWS in main.s, #76). The room
# room(..., shift="auto") centres the room picture vertically between the window and the bar
# (rows WIN_H..ROOM_H-1); a room that is too high loses the same number of lines at the top
# (under the window, visible while no text is shown) and at the bottom. A number instead of
# "auto" sets the shift in pixels. PROBE_SHIFT is the shift of the render that finds the room.
TEXT_ROWS = 2
WIN_H = 8 * TEXT_ROWS
PROBE_SHIFT = 48
# Global object IDs ("Room/Object" -> ID), kept in git so IDs stay the same between builds.
# New objects get the next free ID; an ID is never reused.
OBJECT_IDS = os.path.join(ROOT, "scripts", "object_ids.txt")
sys.path.insert(0, os.path.join(ROOT, "scripts"))   # room scripts import scripts/state.py
STATE, STATE_SIZE = 0x6E00, 0x3E0   # global game state block (src/engine/game.cfg)
GRID_W, GRID_H, CELL_W, CELL_H = 40, 44, 8, 4

DEFAULT_INTERACT = [
    "I don't know what to do with it.", "That doesn't seem useful right now.",
    "I can't figure out how to use this.", "Hmm...", "No idea what to do with this.",
    "That won't work.", "I'm not sure what to do.", "Use? But how?", "I don't care about it."]
DEFAULT_COMBINE = [
    "I don't know how to use {item} and {obj} together.", "Hmm, {item} and {obj}? That doesn't seem right.",
    "I don't think combining {item} with {obj} will work.", "{item} and {obj}? That's not a good idea.",
    "Not sure how to make {item} fit with {obj}.", "That's a strange combo... {item} with {obj}?",
    "{item} and {obj} don't seem to go together.", "Nope, I can't think of how {item} would work with {obj}.",
    "What would I even do with {item} and {obj} together?", "I don't see how {item} would help with {obj}.",
    "No idea how {item} and {obj} would interact."]
# Test build (make fullinv, issue #77): the bar starts full with 12 items, the most a player
# can hold (see #9 and #35): the worst case of chapter 3. Wire and clip stand in for EmptyGlass
# and Uniform, which have no icon of their own yet.
FULLINV_ITEMS = [
    ("Badge", "icon_badge"), ("Towel", "icon_towel"), ("CoffeeMug", "icon_coffee_mug"),
    ("RubberBall", "icon_rubber_ball"), ("NasaMedal", "icon_medal"),
    ("AstralBodyNote", "icon_note_astral_body"), ("PortraitOfCommander", "icon_portrait"),
    ("Fingerprint", "icon_finger"), ("ZeroGummiesBag", "icon_gummibear_torn_open"),
    ("Icicle", "icon_icicle"), ("ElectricWire2", "icon_wire"), ("Clip", "icon_clip")]
# Test build (make flight, #30): the game starts in the garage, which starts the asteroid
# flight at once, with the four things the garage asks for in the bar.
FLIGHT = os.environ.get("FLIGHT") == "1"
FLIGHT_ITEMS = ["CoffeeMug", "ChuckThePlant1", "Badge", "Towel"]
# Test build (make aftermoon, #64 to #67): starts in the teleporter room, just back from the Moon, with
# what everybody has then (AFTER_MOON in scripts/station3.py).
AFTERMOON = os.environ.get("AFTERMOON") == "1"
# Test build (make moon, #58 to #62): starts at the arrival on the Moon, save point 5 with the empty glass.
MOON = os.environ.get("MOON") == "1"
# Test build (make theend, #68): starts in the kitchen of the ending, with some of the things from the
# station in the bar, which the kitchen has to empty.
THEEND = os.environ.get("THEEND") == "1"
THEEND_ITEMS = ["Badge", "Clip", "FlipPhone"]
MSG = {
    "goto": "go to {obj}",
    "nothing_here": "I don't see anything interesting here.",
    "what_use": "What should I use?",
    "no_room": "(This room is not part of the C64 prototype yet.)",
    "pockets_full": "My pockets are full.",
    "look_at": "Look at ",          # status line (#86): the mode while pointing at an object
    "use": "Use ",
    "with": " with ",
    "quit": cbscript.dialog_text("Quit to main menu?", "", "Yes", "No"),    # RUN/STOP (#87)
}


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout, r.stderr)
        raise SystemExit("failed: " + " ".join(cmd))
    return r.stdout


# ------------------------------------------------------------------ rendering ------------
def capture(room, tag, hide, show, objects=False, second=None):
    """second: the object of Room.animate() that shows its second picture; every other one
    stands on its first, so a render does not depend on the moment it is taken."""
    d = os.path.join(GEN, room.name, f"s{room.shift}")
    os.makedirs(d, exist_ok=True)
    prefix = os.path.join(d, tag)
    if not os.path.exists(prefix + "_bg.png") or (objects and not os.path.exists(prefix + "_room.json")):
        cmd = [GODOT, "--path", GODOT_PROJECT, "-s",
               os.path.join(HERE, "capture_room.gd"), "--", room.scene, prefix,
               os.path.join(ROOT, "art", "objects")]
        if hide:
            cmd.append("hide=" + ",".join(hide))
        if show:
            cmd.append("show=" + ",".join(show))
        if objects:
            cmd.append("objects")
        if room.anims:
            cmd.append("frame=" + ",".join(f"{a[0]}:{int(a[0] == second)}" for a in room.anims))
        cmd.append(f"shift={room.shift}")
        run(cmd)
    kla = prefix + ".kla"
    if not os.path.exists(kla) or os.path.getmtime(kla) < os.path.getmtime(prefix + "_bg.png"):
        run([PY, os.path.join(HERE, "mcstyle.py"), prefix, prefix, "--pre"] + room_style.mcstyle_args(room.name))
    return prefix


def write_label_sprites():
    """art/text/please_be_patient.txt (48x42, # = black) -> 4 hires sprites for op_busy:
    top left, top right, bottom left, bottom right."""
    rows = open(os.path.join(ROOT, "art", "text", "please_be_patient.txt")).read().split()
    assert len(rows) == 42 and all(len(r) == 48 for r in rows)
    with open(os.path.join(GEN, "label_spr.inc"), "w") as f:
        for y0 in (0, 21):
            for x0 in (0, 24):
                data = [sum(0x80 >> b for b in range(8) if rows[y][x + b] == "#")
                        for y in range(y0, y0 + 21) for x in range(x0, x0 + 24, 8)] + [0]
                f.write("  .byte " + ",".join(map(str, data)) + "\n")


def content_rows(prefix):
    """First and last line of the room in a rendered picture: anything but black where there is
    floor, wall or an object, so the stars around the station do not count (None if empty)."""
    im = Image.open(prefix + "_c64.png").convert("L").point(lambda v: 255 if v else 0)
    room = Image.new("L", im.size, 0)
    for part in ("floormask", "wallmask", "obj"):       # magenta = nothing there
        m = Image.open(f"{prefix}_{part}.png").convert("RGB")
        diff = ImageChops.difference(m, Image.new("RGB", m.size, (255, 0, 255)))
        r, g, b = (c.point(lambda v: 255 if v else 0) for c in diff.split())
        room = ImageChops.lighter(room, ImageChops.lighter(r, ImageChops.lighter(g, b)))
    im = ImageChops.multiply(im, room)
    rows = [y for y in range(im.height) if im.crop((0, y, im.width, y + 1)).getextrema()[1] > 0]
    return (rows[0], rows[-1]) if rows else (None, None)


def resolve_shift(room, hide, show):
    """shift="auto": centre the room vertically between the text window and the bar, so a
    room that is too high loses the same number of lines at the top and at the bottom."""
    if room.shift != "auto":
        return
    room.shift = PROBE_SHIFT
    top, bottom = content_rows(capture(room, "base", hide, show))
    if top is None or top == 0:
        raise SystemExit(f"{room.name}: cannot find the top of the room in the probe render")
    if bottom == 199:                    # the probe cuts the room off: probe again, top at 0
        room.shift = PROBE_SHIFT - top
        top, bottom = content_rows(capture(room, "base", hide, show))
    height = bottom - top + 1
    room.shift = room.shift - top + WIN_H + (ROOM_H - WIN_H - height) // 2


def check_window(room, prefix):
    """The text window must cover nothing of the room; report what the bar hides at the bottom."""
    top, bottom = content_rows(prefix)
    under = max(0, WIN_H - top) if top is not None else 0
    hidden = max(0, bottom - (ROOM_H - 1)) if bottom is not None else 0
    print(f"  {room.name}: shift {room.shift}, {under} lines under the text window, {hidden} hidden by the bar"
          + (" (or more: the render ends there)" if bottom == 199 else ""))


def vis_lists(room, conds_set):
    hide, show = [], []
    for obj, (mode, cond) in room.vis.items():
        on = (cond_key(cond) in conds_set) == (mode == "when")
        (show if on else hide).append(obj)
    for obj, on in room.force.items():
        (show if on else hide).append(obj)
    if room.asm:
        hide += room.asm[2]
        show = [o for o in show if o not in room.asm[2]]    # it draws them itself
    if room.npc:
        hide.append(room.npc.name)          # drawn with sprites, not part of the picture
    return hide, show


def scene_file(room):
    return os.path.join(GODOT_PROJECT, room.scene.replace("res://", ""))


def nav_grid(nav):
    """Walkable cells {(gx, gy)} of a list of polygons."""
    return {(gx, gy) for gy in range(GRID_H) for gx in range(GRID_W)
            if any(point_in_poly(gx * CELL_W + CELL_W / 2, gy * CELL_H + CELL_H / 2, p) for p in nav)}


def baked_grid(room, tag, hide, show):
    """Walkable cells of the room with these objects out of / in it (tools/bake_nav.gd),
    cached next to the renders."""
    path = os.path.join(GEN, room.name, f"s{room.shift}", f"nav_{tag}.json")
    if not os.path.exists(path):
        out = run([GODOT, "--headless", "--path", GODOT_PROJECT, "-s", os.path.join(HERE, "bake_nav.gd"), "--",
                   room.scene, "hide=" + ",".join(hide), "show=" + ",".join(show)])
        line = next((ln for ln in out.splitlines() if ln.startswith("NAV ")), None)
        if not line:
            raise SystemExit(f"{room.name}: baking the walk area failed\n{out}")
        with open(path, "w") as f:
            f.write(line[4:])
    nav = json.load(open(path))
    ox, oy = tscn.Scene(scene_file(room)).position("PositioningNode")
    pts = [(x + ox, y + oy + room.shift) for x, y in nav["vertices"]]
    return nav_grid([[pts[i] for i in p] for p in nav["polygons"]])


def connected(cells):
    """{cell: representative of its connected part} (8 neighbours, as the engine walks)"""
    area = {}
    for c in sorted(cells, key=lambda c: (c[1], c[0])):
        if c not in area:
            area[c] = c
            todo = [c]
            while todo:
                x, y = todo.pop()
                for n in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                    if n in cells and n not in area:
                        area[n] = c
                        todo.append(n)
    return area


# ------------------------------------------------------------------ helpers --------------
def point_in_poly(x, y, poly):
    inside = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y):
            xi = x1 + (y - y1) * (x2 - x1) / (y2 - y1)
            if x < xi:
                inside = not inside
    return inside


def object_mask(*paths):
    """x, y, width, height, bytes per line, mask, click area of the outline in these renders together."""
    on = [[False] * 160 for _ in range(ROOM_H)]
    for path in paths:
        px = Image.open(path).convert("RGB").load()
        for y in range(ROOM_H):
            for x in range(160):
                on[y][x] |= px[2 * x, y] != (255, 0, 255) or px[2 * x + 1, y] != (255, 0, 255)
    xs = [x for y in range(ROOM_H) for x in range(160) if on[y][x]]
    ys = [y for y in range(ROOM_H) for x in range(160) if on[y][x]]
    if not xs:
        return None
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    w, h = x1 - x0 + 1, y1 - y0 + 1
    rb = (w + 7) // 8
    data = bytearray()
    for y in range(y0, y1 + 1):
        row = bytearray(rb)
        for x in range(x0, x1 + 1):
            if on[y][x]:
                row[(x - x0) // 8] |= 0x80 >> ((x - x0) % 8)
        data += row
    hit = bytearray()
    for y in range(y0, y1 + 1):
        xs_row = [x for x in range(x0, x1 + 1) if on[y][x]]
        row = bytearray(rb)
        if xs_row:
            for x in range(min(xs_row), max(xs_row) + 1):
                row[(x - x0) // 8] |= 0x80 >> ((x - x0) % 8)
        hit += row
    return x0, y0, w, h, rb, bytes(data), bytes(hit)


def bfs_queue_max(walk):
    """Longest BFS queue the engine needs in this room, over every possible target.
    The engine's queue is a ring of 256 entries (src/engine/main.s, bfs)."""
    cells = [(x, y) for y in range(GRID_H) for x in range(GRID_W) if walk(x, y)]
    key = os.path.join(GEN, "bfs_" + "%x" % hash(tuple(cells)))
    if os.path.exists(key):
        return int(open(key).read())
    mx = 0
    for t in cells:
        seen = {t}
        q = deque([t])
        while q:
            mx = max(mx, len(q))
            x, y = q.popleft()
            for n in ((x - 1, y - 1), (x, y - 1), (x + 1, y - 1), (x - 1, y), (x + 1, y),
                      (x - 1, y + 1), (x, y + 1), (x + 1, y + 1)):
                if n not in seen and walk(*n):
                    seen.add(n)
                    q.append(n)
    open(key, "w").write(str(mx))
    return mx


def shift_json(j, d):
    """Move all exported coordinates d pixels down, like the rendered pictures."""
    sh = lambda p: [p[0], p[1] + d]
    j["markers"] = {k: sh(v) for k, v in j["markers"].items()}
    j["nav"] = [[sh(p) for p in poly] for poly in j["nav"]]
    for o in j["objects"]:
        for k in ("origin", "shape_center"):
            if k in o:
                o[k] = sh(o[k])
        if "shape_bbox" in o:
            b = o["shape_bbox"]
            o["shape_bbox"] = [b[0], b[1] + d, b[2], b[3] + d]
        if "markers" in o:
            o["markers"] = {k: sh(v) for k, v in o["markers"].items()}
    return j


def kla_parts(path):
    d = open(path, "rb").read()[2:]
    return d[:8000], d[8000:9000], d[9000:10000]


def cell_blocks(bm, scr, col, i):
    cy, cx = divmod(i, 40)
    off = cy * 320 + cx * 8
    return bm[off:off + 8] + bytes([scr[i], col[i]])


def same_dots(cell, other):
    """The cell `other` with its colours in the places that give the same bitmap as `cell`
    (the same picture in other colours), else None."""
    slots = [other[8] >> 4, other[8] & 15, other[9] & 15]
    for p in itertools.permutations(range(3)):          # old colour p[k] moves to place k
        code = [0] * 4
        for new, old in enumerate(p):
            code[old + 1] = new + 1
        if bytes(sum(code[b >> s & 3] << s for s in (0, 2, 4, 6)) for b in other[:8]) == cell[:8]:
            return cell[:8] + bytes([slots[p[0]] << 4 | slots[p[1]], slots[p[2]]])
    return None


def cell_animations(room, base, patch_cells):
    """Lines for the room's block: Room.animate(), see src/rooms/cellanim.inc.
    patch_cells: condition -> cells its patch changes."""
    R, tab, lists = room.name, {k: [] for k in ("ticks", "cond", "want", "rest", "full", "cnt")}, []
    for n, (obj, ticks, mode, cond) in enumerate(room.anims):
        # an object that is only there while the flag is set: both pictures with the flag
        on = {cond_key(cond)} if mode == "when" and room.vis.get(obj, (0, 0))[1] is cond else set()
        hide, show = vis_lists(room, on)
        second = kla_parts(capture(room, f"frame_{obj}", hide, show, second=obj) + ".kla")
        first = kla_parts(room.variants[cond] + ".kla") if on else base
        cells = []
        for i in range(ROOM_H // 8 * 40):
            a, b = cell_blocks(*first, i), cell_blocks(*second, i)
            if a != b:
                c = same_dots(a, b)
                if c != a:
                    cells.append((i, bytes(x ^ y for x, y in zip(a, c or b)), c is not None))     # the difference
        # when it stops: either the object goes away, and the patch of the condition repaints its
        # cells (the few it leaves out differ by a single dot of the second picture: not animated),
        # or it stays, and the first picture has to come back
        hit = [c for c in cells if c[0] in patch_cells.get(cond, ())]
        if mode == "when" and hit and 5 * len(hit) < 4 * len(cells) and not any(
                ("b", cbscript.OP_CLR) == a and ("b", cond.num) == b
                for r in GAME.rooms for *_, s in r.events for a, b in zip(s.code, s.code[1:])):
            hit = []                    # the flag is set for good: it never stops, so all cells move
        assert not hit or 5 * len(hit) >= 4 * len(cells), \
            f"{R}.animate({obj}): the patch of {cond_key(cond)} covers {len(hit)} of {len(cells)} cells"
        gone = bool(hit)
        cells = hit or cells
        assert cells and len(cells) < 256, f"{R}.animate({obj}): {len(cells)} cells change"
        assert min(i for i, _, _ in cells) >= 40 * TEXT_ROWS, f"{R}.animate({obj}): under the text window"
        full = not all(c for _, _, c in cells)
        lists.append(f"ca_l{n}:")
        for i, b, _ in cells:
            y, x = divmod(i, 40)
            if full:
                lists.append(f"  .word BITMAP+{y * 320 + x * 8 - 4}, SCRBM+{i}-12\n  .byte {by(b)}")
            else:
                lists.append(f"  .word SCRBM+{i}-2\n  .byte {by(b[8:])}")
        for k, v in (("ticks", ticks), ("cond", 255 if cond is None else cond.num), ("want", int(mode == "when")),
                     ("rest", int(not gone)), ("full", int(full)), ("cnt", len(cells))):
            tab[k].append(v)
        print(f"  {R}: {obj} animated, {len(cells)} cells" + ("" if full else " (colours only)"))
    n = len(room.anims)
    return ([f".scope ca_{R}", f"CA_N = {n}", '.include "cellanim.inc"']
            + [f"ca_{k}: .byte {', '.join(map(str, v))}" for k, v in tab.items()]
            + ["ca_lo: .byte " + ", ".join(f"<ca_l{i}" for i in range(n)), "ca_hi: .byte " + ", ".join(f">ca_l{i}" for i in range(n))]
            + lists + [".endscope"]
            + ([] if room.asm else [f"room_code_{R}_frame = ca_{R}::ca_frame", f"room_code_{R}_irq = ca_{R}::ca_irq"]))


def by(b):
    return ", ".join("$%02x" % v for v in b)


# ------------------------------------------------------------------ icons ----------------
def icon_tile(name):
    """3x3-cell bar tile: grey slot with the icon, as 72 bitmap + 9 screen + 9 colour bytes."""
    lo = [[0] * 160 for _ in range(200)]
    for y in range(1, 23):
        for x in range(0, 11):
            lo[y][x] = 11
    if name:
        for sub in ("fixed", "auto"):
            p = os.path.join(ROOT, "art", "icons", sub, name + ".png")
            if os.path.exists(p):
                im = Image.open(p).convert("RGBA")
                break
        else:
            raise SystemExit("icon missing: " + name)
        for y in range(im.height):
            for x in range(im.width):
                c = im.getpixel((x, y))
                if c[3] > 127:
                    lo[2 + y][x + (10 - im.width) // 2] = to_index(c[:3])
    bm, scr, col, _ = reduce_cells(lo)
    out = bytearray()
    for cy in range(3):
        for cx in range(3):
            out += bm[cy * 320 + cx * 8: cy * 320 + cx * 8 + 8]
    out += bytes(scr[cy * 40 + cx] for cy in range(3) for cx in range(3))
    out += bytes(col[cy * 40 + cx] for cy in range(3) for cx in range(3))
    return bytes(out)


# ------------------------------------------------------------------ object IDs -----------
def load_object_ids(rd):
    ids = {}
    if os.path.exists(OBJECT_IDS):
        for line in open(OBJECT_IDS):
            line = line.split("#")[0].strip()
            if line:
                n, key = line.split()
                ids[key] = int(n)
    new = [f"{r}/{o['name']}" for r in rd for o in rd[r]["objects"] if f"{r}/{o['name']}" not in ids]
    if new:
        nxt = max(ids.values(), default=-1) + 1
        for key in new:
            ids[key] = nxt
            nxt += 1
        assert nxt < 0x8000
        with open(OBJECT_IDS, "w") as f:
            f.write("# Global object IDs, written by tools/build_game.py (new objects are appended).\n"
                    "# Keep this file in git: the IDs must not change between builds.\n")
            for key, n in sorted(ids.items(), key=lambda kv: kv[1]):
                f.write(f"{n:4d} {key}\n")
        print(f"new object IDs: {len(new)} (scripts/object_ids.txt)")
    return ids


# ------------------------------------------------------------------ action lines (#95) ---
def check_action_lines(rd, item_names):
    """The status line of every object with every item (no items in a room with no_items()), broken as
    stat_show in main.s does it: at most two rows of 40. The longest ones of the game go to
    build/gen/action_lines.txt."""
    empty = {r.name for r in GAME.rooms if r.empty_bar}
    lines = {}
    for r, j in rd.items():
        for o in j["objects"]:
            n = o["display_name"].strip() or o["name"]
            for t in [MSG["look_at"] + n, MSG["use"] + n] + [MSG["use"] + i + MSG["with"] + n for i in item_names if r not in empty]:
                lines.setdefault(t, r)
    for i in item_names:
        lines.setdefault(MSG["look_at"] + i, "bar")
    for t, r in lines.items():
        k = len(t) if len(t) <= 40 else t.rfind(" ", 0, 41)
        assert k > 0 and len(t) - k - 1 <= 40, f"{r}: action line too long: {t}"
    long = sorted(lines, key=lambda t: -len(t))
    with open(os.path.join(GEN, "action_lines.txt"), "w") as f:
        f.write("".join(f"{len(t):3d}  {t}   ({lines[t]})\n" for t in long if len(t) > 40))
    print(f"action lines: {sum(len(t) > 40 for t in long)} of {len(long)} need two rows, the longest has "
          f"{len(long[0])} characters: {long[0]}")


# ------------------------------------------------------------------ chapter codes (#10) ---
def code_test_point():
    """make codevicetest: save point 31, never in a release, with options of every kind."""
    S = sys.modules["state"]
    it = {i.name: i for i in GAME.items}
    has, taken, option = cbscript.has, cbscript.taken, cbscript.option
    cbscript.save_point(
        31, "Test", next(r for r in GAME.rooms if r.name == "Kitchen"), "MarkerDoorToLivingRoom",
        flags=S.TUTORIAL_DONE, vars={S.MOON_DJ_STATUS: "ENABLED_MAX_VOLUME"}, items=[it["CoffeeMug"]], gone=[it["ElectricWire"]],
        options=[option(S.HAS_USED_TOILET, flags=[S.HAS_USED_TOILET]),
                 option(S.A38_STATUS >= "CREATED", vars={S.A38_STATUS: "CREATED"}),
                 option(S.A38_STATUS == "HANDED_OVER", vars={S.A38_STATUS: "HANDED_OVER"}),
                 option(has(it["Towel"]), items=[it["Towel"]], otherwise=dict(items=[it["Badge"]])),
                 option(taken(it["ChuckThePlant1"]), gone=[it["ChuckThePlant1"]]),
                 option(S.VR_VISIT_COUNTER != 0, vars={S.VR_VISIT_COUNTER: 7}),
                 option(S.SNACK_INDEX < 3, otherwise=dict(vars={S.SNACK_INDEX: 3}))]
        + [option(S.BOOKS_CHECKED >= n, vars={S.BOOKS_CHECKED: n}) for n in range(1, 7)])


def play_test_point():
    """Dev build: save point 30, never in a release. René's place in the game of 2026-12-23: Jerrick
    asleep, the form handed in, the plunger not built yet. Change it for the next test."""
    S = sys.modules["state"]
    it = {i.name: i for i in GAME.items}
    cbscript.save_point(
        30, "Test: Jerrick is asleep", next(r for r in GAME.rooms if r.name == "Dormitory"), "MarkerDoorToMainAisleFloor2",
        flags=S.TUTORIAL_DONE + [
            S.HAS_BELONGINGS, S.HAS_CLONED_CHUCK, S.REACTOR1_ACTIVE, S.REACTOR3_ACTIVE, S.POWER_CORE_FIXED,
            S.POWER_CODE_SHOWN, S.VACUUMBOT_DISABLED, S.FOUND_RUBBER_BALL, S.DRANK_COFFEE, S.JERRICK_SLEEPING,
            S.BALL_HALVES_ON_FLOOR, S.WON_NASA_MEDAL, S.FOUND_OUT_ABOUT_BADGE_NOT_WORKING, S.SECRETARY_DISTRACTED,
            S.PUNCHCARD_MACHINE_FIXED],
        vars={S.A38_STATUS: "HANDED_OVER", S.BOOKS_CHECKED: 5, S.SNACK_INDEX: 6},
        items=[it[n] for n in ("Badge", "Towel", "ZeroGummies", "NasaMedal", "LeverArm", "EmptyGlass")],
        gone=[it[n] for n in ("CoffeeMug", "ChuckThePlant1", "ChuckThePlant3", "RubberBall", "RetroMagazine",
                                 "UninterestingMagazine", "PunchCardTemplate", "PunchCardA38", "Icicle")])


def test_start(point):
    """make moon, make aftermoon: the ENTER event of the save point's room sets its state first, once
    (with all options off). Returns the room and the marker."""
    st, S = sys.modules["station3"], sys.modules["state"]
    done = GAME.flag("TEST_START_SET", "test build only")
    enter = next(s for ev, _, _, s in point.room.events if ev == cbscript.EV_ENTER)
    first = cbscript.Script(point.room, enter.label + "_test")
    with first.if_not(done):
        for f in [done] + point.change.flags + [GAME.flags["SEEN_" + r.name] for r in (st.AISLE_F3, st.TELEPORTER)]:
            first.set(f)
        for v, x in {**point.change.vars, S.SAVE_POINT: point.num}.items():
            first.let(v, x)
        changes = [point.change] + [o.otherwise for o in point.options]
        for i in [i for c in changes for i in c.items]:
            first.give(i.name)
        for i in [i for c in changes for i in c.gone]:
            first.take(i.name)
    enter.code[:0] = first.code
    return point.room.name, point.marker


def write_save_points(gid, rd, marker_index):
    """build/gen/ChapterCodes.inc for src/minigames/chaptercode.s: the tables of the code
    format and the save points; build/gen/savepoints.json for tools/code_test.py.

    A save point: room, marker, title (word), change, number of options, options.
    A change: number of items, items; number of bytes to set, (offset in STATE, value)...
    An option: offset in STATE (word), mask, compare (CMP_*), value: the test;
    then the change for bit 1 and the change for bit 0."""
    nf, nv = max(1, len(GAME.flags)), max(1, len(GAME.vars))
    shown = GAME.vars["SAVE_POINT"]

    def owner(room, obj):
        return nf + nv + gid[f"{room}/{obj}"]

    def change(c, extra=()):
        pokes = [(f.num, 1) for f in c.flags] + [(nf + v.num, v.val(x)) for v, x in c.vars.items()]
        pokes += [(owner(i.room.name, i.obj), 1) for i in c.items]       # OWN_PLAYER
        pokes += [(owner(i.room.name, i.obj), 2) for i in c.gone]        # OWN_GONE
        pokes += extra
        rows = ["  .byte " + ", ".join(str(n) for n in [len(c.items)] + [i.id for i in c.items]),
                f"  .byte {len(pokes)}"]
        return rows + [f"  .word {o}\n  .byte {v}" for o, v in pokes]

    def test(c):
        if isinstance(c, Flag):
            return c.num, 0xFF, cbscript.CMP_EQ, 1
        if isinstance(c, cbscript.VarCond):
            return nf + c.var.num, 0xFF, c.cmp, c.value
        return owner(c.room, c.obj), 3, *((cbscript.CMP_EQ, 1) if isinstance(c, Has) else (cbscript.CMP_NE, 0))

    room_id = {r.name: r.id for r in GAME.rooms}
    out = ["; generated by tools/build_game.py - do not edit"] + chaptercode.asm_tables()
    top = max(GAME.save_points, default=0)
    labels = [f"cc_p{n}" if n in GAME.save_points else "0" for n in range(top + 1)]
    out += ["; ---- save points ----", f"CC_NPOINTS = {top + 1}           ; numbers 0 (none) to the highest",
            "cc_point_lo: .byte " + ", ".join(f"<{x}" for x in labels),
            "cc_point_hi: .byte " + ", ".join(f">{x}" for x in labels)]
    info = []
    for n, p in sorted(GAME.save_points.items()):
        seen = [f.name for c in [p.change] + [x for o in p.options for x in (o.then, o.otherwise)]
                for f in c.flags if f.name.startswith("SEEN_")]
        assert not seen, f"save point {n}: first-visit flags are not stored ({seen})"
        most = len(p.change.items) + sum(max(len(o.then.items), len(o.otherwise.items)) for o in p.options)
        assert most <= 12, f"save point {n}: up to {most} items (the bar holds 12)"
        out += [f"cc_p{n}: .byte {room_id[p.room.name]}, {marker_index(p.room.name, p.marker)}",
                f"  .word cc_t{n}"]
        out += change(p.change, [(nf + shown.num, n)])      # the page is not shown again
        out.append(f"  .byte {len(p.options)}")
        for o in p.options:
            off, mask, cmp, val = test(o.cond)
            out += [f"  .word {off}", f"  .byte {mask}, {cmp}, {val}"] + change(o.then) + change(o.otherwise)
        out.append(f"cc_t{n}: .byte " + by(to_screen(p.title) + [0]))
        info.append({"num": n, "title": p.title, "options": len(p.options), "room": p.room.name})
        print(f"  save point {n}: {p.title}, {len(p.options)} options, code without options "
              f"{chaptercode.show(chaptercode.encode(n))}")
    with open(os.path.join(GEN, "ChapterCodes.inc"), "w") as f:
        f.write("\n".join(out) + "\n")
    with open(os.path.join(GEN, "savepoints.json"), "w") as f:
        json.dump(info, f)


# ------------------------------------------------------------------ main -----------------
START_ROOM_NAME, START_MARKER_NAME = "Bedroom", "DefaultPlayerPosition"


def ensure_project():
    if not os.path.exists(os.path.join(GODOT_PROJECT, "project.godot")):
        raise SystemExit(f"Godot project not found at {GODOT_PROJECT}")
    if not os.path.isdir(os.path.join(GODOT_PROJECT, ".godot", "imported")):
        print("importing the Godot project once (textures for the room renders)...")
        subprocess.run([GODOT, "--headless", "--path", GODOT_PROJECT, "--import"],
                       capture_output=True, text=True)


def main():
    ensure_project()
    for path in sys.argv[1:]:
        name = os.path.basename(path)[:-3]
        if name in sys.modules:        # already imported by another room script
            continue
        spec = importlib.util.spec_from_file_location(name, path)
        mod = importlib.util.module_from_spec(spec)
        sys.modules[name] = mod        # so room scripts can import items from each other
        spec.loader.exec_module(mod)

    if os.environ.get("CODETEST") == "1":
        code_test_point()
    if os.environ.get("SKIP_TUTORIAL") == "1":
        play_test_point()
    out = []                       # assembler lines
    rd = {}                        # room name -> exported json
    room_by_name = {r.name: r for r in GAME.rooms}
    start_items = []
    if FLIGHT:
        start_items = [next(i.id for i in GAME.items if i.name == n) for n in FLIGHT_ITEMS]
        GAME.vars["FLIGHT_STATUS"].start = GAME.vars["FLIGHT_STATUS"].val("START")
    if AFTERMOON or MOON:
        st = sys.modules["station3"]
        test_at = test_start(st.BACK_FROM_MOON if AFTERMOON else st.ON_THE_MOON)
    if THEEND:
        start_items = [next(i.id for i in GAME.items if i.name == n) for n in THEEND_ITEMS]
    if os.environ.get("FULLINV"):
        start_items = [cbscript.item(name, icon).id for name, icon in FULLINV_ITEMS]

    # pass 1: renders and json
    for room in GAME.rooms:
        hide, show = vis_lists(room, set())
        resolve_shift(room, hide, show)
        base = capture(room, "base", hide, show, objects=True)
        check_window(room, base)
        rd[room.name] = shift_json(json.load(open(base + "_room.json")), room.shift)
        objs = rd[room.name]["objects"]
        unknown = (set(room.force) | room.scenery) - {o["name"] for o in objs} - set(rd[room.name]["markers"])
        if unknown:
            raise SystemExit(f"{room.name}: no such object: {', '.join(sorted(unknown))}")
        for o in objs:
            o["is_in_scene"] = room.force.get(o["name"], o["is_in_scene"])
        rd[room.name]["objects"] = [o for o in objs if o["name"] not in room.scenery]
        rd[room.name]["markers"] = {k: v for k, v in rd[room.name]["markers"].items() if k not in room.scenery}
        room.base = base
        room.variants = {}
        assert not (room.npc and (room.asm or room.anims)), f"{room.name}: no room code and animate() next to a character"
        # a condition that implies others comes after them: its patch goes over theirs
        for cond in sorted({c for _, c in room.vis.values()}, key=lambda c: (len(room.implied.get(c, ())), cond_key(c))):
            h, s = vis_lists(room, {cond_key(c) for c in (cond, *room.implied.get(cond, ()))})
            room.variants[cond] = capture(room, "var_" + cond_key(cond), h, s)

    write_label_sprites()
    with open(os.path.join(GEN, "shifts.json"), "w") as f:   # for tools/story_test.py
        json.dump({r.name: r.shift for r in GAME.rooms}, f)
    gid = load_object_ids(rd)
    for it in GAME.items:              # items without a room (not ported yet, or of the full-inventory
        if it.room is None:            # build): IDs after the real ones, not in scripts/object_ids.txt
            gid[f"test/{it.name}"] = max(gid.values()) + 1

    def cond_value(c):
        """Condition word: flag number, $8000 | object ID ("has left its room") or
        $C000 | object ID ("the player has it")."""
        if isinstance(c, Taken):
            return cbscript.COND_OBJ | gid[f"{c.room}/{c.obj}"]
        if isinstance(c, Has):
            return cbscript.COND_HAS | gid[f"{c.room}/{c.obj}"]
        assert isinstance(c, Flag), c
        return c.num

    def marker_index(room_name, marker):
        names = list(rd[room_name]["markers"].keys())
        return names.index(marker)

    # Texts the engine itself uses are in the global store on the cartridge (segment GLOBAL);
    # every other text is copied into each room block that uses it.
    item_texts = []
    for it in GAME.items:
        if it.room is None:                         # its room is not ported yet, or a test item
            nt, dt = it.texts or (it.name, it.name + " (test item)")     # of the full-inventory build
            item_texts.append((GAME.text(nt), GAME.text(dt)))
            continue
        o = next(o for o in rd[it.room.name]["objects"] if o["name"] == it.obj)
        desc = (o.get("inventory_description") or o.get("inspect_message") or "").strip() or o["display_name"]
        item_texts.append((GAME.text(o["display_name"]), GAME.text(desc)))
    check_action_lines(rd, [t for t, lab in GAME.texts.items() for n, _ in item_texts if lab == n])
    msg_texts = {k: GAME.text(v) for k, v in MSG.items()}
    phr_i = [GAME.text(t) for t in DEFAULT_INTERACT]
    phr_c = [GAME.text(t) for t in DEFAULT_COMBINE]
    global_texts = set(msg_texts.values()) | set(phr_i) | set(phr_c) | {t for p in item_texts for t in p}
    room_out = {}

    # pass 2: data (one ld65 segment per room, linked to run at ROOMBUF)
    for room in GAME.rooms:
        j = rd[room.name]
        R = room.name
        out = room_out[R] = []
        local = {}

        def T(lab, R=R, local=local):
            """Label of text lab as seen from room R's block."""
            if lab in global_texts:
                return lab
            local[lab] = f"{lab}_{R}"
            return local[lab]
        # descriptor first: the engine finds it at ROOMBUF
        rname = T(GAME.text(room.name))
        out.append(f'.segment "ROOM_{R}"')
        out.append(f"room_{R}:")
        out.append(f"  .word room_{R}_bm, room_{R}_scr, room_{R}_col")
        out.append(f"  .byte {len(j['objects'])}")
        out.append(f"  .word room_{R}_objs, room_{R}_grid")
        out.append(f"  .byte {len(j['markers'])}")
        out.append(f"  .word room_{R}_markers, room_{R}_events, room_{R}_patches, {rname}")
        out.append(f"  .word room_{R}_resend - ROOMBUF, room_{R}_picend - room_{R}_bm")
        out.append("  .word " + (f"npc_{R}" if room.npc else "0"))
        out.append("  .word " + (f"room_code_{R}_frame, room_code_{R}_irq" if room.asm or room.anims else "0, 0"))
        objs = j["objects"]
        room.objidx = {o["name"]: i for i, o in enumerate(objs)}
        bm, scr, col = kla_parts(room.base + ".kla")
        out.append(f"; ---------------- room {R}")
        pics = []                  # packed pictures: after the resident part
        for part, data in (("bm", bm), ("scr", scr), ("col", col)):
            packed = lz.pack(data)
            pics.append(f"room_{R}_{part}:")
            for k in range(0, len(packed), 32):
                pics.append("  .byte " + by(packed[k:k + 32]))
        # walk grid
        grid = bytearray(GRID_H * 5)
        for gy in range(GRID_H):
            for gx in range(GRID_W):
                cx, cy = gx * CELL_W + CELL_W / 2, gy * CELL_H + CELL_H / 2
                if any(point_in_poly(cx, cy, p) for p in j["nav"]):
                    grid[gy * 5 + gx // 8] |= 0x80 >> (gx % 8)
        out.append(f"room_{R}_grid:")
        grid_at = len(out)
        for k in range(0, len(grid), 20):
            out.append("  .byte " + by(grid[k:k + 20]))
        room.grid = grid
        walk = lambda gx, gy: 0 <= gx < GRID_W and 0 <= gy < GRID_H and grid[gy * 5 + gx // 8] & (0x80 >> (gx % 8))
        qmax = bfs_queue_max(walk)
        if qmax > 250:
            raise SystemExit(f"{R}: the walk area needs a BFS queue of {qmax} entries (engine: 255)")

        # connected parts of the walk area: the engine drops a click on an object it cannot
        # reach (#94), so a part without a marker makes its objects unusable
        area = {}
        for c in ((x, y) for y in range(GRID_H) for x in range(GRID_W) if walk(x, y)):
            if c not in area:
                area[c] = c
                todo = [c]
                while todo:
                    x, y = todo.pop()
                    for n in ((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                        if n not in area and walk(*n):
                            area[n] = c
                            todo.append(n)

        # parts of the walk area no marker leads to (gaps inside the waste room's trash
        # pile) go: nobody gets there, and an object next to one would be out of reach
        used = set()
        for mx, my in j["markers"].values():
            gx, gy = int(mx) // CELL_W, int(my) // CELL_H
            near = [(gx, gy)] if walk(gx, gy) else [(gx + dx, gy + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
            used |= {area[c] for c in near if c in area}
        cut_off = {c for c, a0 in area.items() if a0 not in used}
        for (x, y), a0 in area.items():
            if a0 not in used:
                grid[y * 5 + x // 8] &= ~(0x80 >> (x % 8))
        out[grid_at:] = ["  .byte " + by(grid[k:k + 20]) for k in range(0, len(grid), 20)]
        # objects with a collider that come and go (visible(..., barrier=True)): the cells each
        # condition blocks or opens. A target must be walkable in every case.
        def marker_cells(cells):
            for mx, my in j["markers"].values():
                gx, gy = int(mx) // CELL_W, int(my) // CELL_H
                yield {c for c in ([(gx, gy)] if (gx, gy) in cells else
                                   [(gx + dx, gy + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]) if c in cells}
        base_cells = {(x, y) for y in range(GRID_H) for x in range(GRID_W) if walk(x, y)}
        always = set(base_cells)
        room.walk_changes = {}
        for cond in room.variants:
            if not any(room.vis[o][1] is cond or cond_key(room.vis[o][1]) == cond_key(cond) for o in room.barriers):
                continue
            before = baked_grid(room, "base", *vis_lists(room, set()))
            after = baked_grid(room, "var_" + cond_key(cond), *vis_lists(room, {cond_key(cond)}))
            # (what was cut off without the condition may be connected with it: the space behind
            # the reception desk, once the laser barrier has gone)
            cells = (base_cells - (before - after)) | (after - before) | (after & cut_off)
            part = connected(cells)
            used = {part[c] for cs in marker_cells(cells) for c in cs}
            cells = {c for c in cells if part[c] in used}
            for other, (b0, f0) in room.walk_changes.items():
                assert not (b0 | f0) & ((base_cells - cells) | (cells - base_cells)), f"{R}: two conditions change the same cells"
            room.walk_changes[cond] = (base_cells - cells, cells - base_cells)
            always &= cells
            if bfs_queue_max(lambda gx, gy: (gx, gy) in cells) > 250:
                raise SystemExit(f"{R}: the walk area with {cond} needs too long a BFS queue")
            print(f"  {R}: {cond_key(cond)} blocks {len(base_cells - cells)} and opens {len(cells - base_cells)} walk cells")

        if os.environ.get("SHOW_WALK") == R:            # . always, o opened by a barrier
            op = set().union(*(f for _, f in room.walk_changes.values())) if room.walk_changes else set()
            for y in range(GRID_H):
                print("  %2d " % y + "".join("." if (x, y) in always else "o" if (x, y) in op else " " for x in range(GRID_W)))
        opened = set().union(*(free for _, free in room.walk_changes.values()))     # by a barrier that goes
        assert not room.far or opened, f"{R}.behind(): no barrier opens anything"

        def near_cell(x, y, cells=always):
            return min(((gx * CELL_W + 4 - x) ** 2 + ((gy * CELL_H + 2 - y) * 2) ** 2, gy, gx) for gx, gy in cells)[:0:-1]
        # objects
        recs = []
        seen_masks = {}            # mask bytes -> label
        zeros = 0                  # size of the zero mask of objects with hidden sprites
        for i, o in enumerate(objs):
            name = o["name"]
            mpath = room.base + f"_o_{name}.png"
            m = object_mask(mpath, *([room.base + f"_o_{room.above[name]}.png"] if name in room.above else []))
            ox, oy = o["origin"]
            if m is None or ox > 330 or oy > 200 + room.shift:
                m = (0, 0, 0, 0, 0, b"", b"")
            x0, y0, w, h, rb, mdata, hdata = m
            if mdata and o.get("hidden_sprite"):
                # clickable, but hides nothing: the mask points to zero bytes
                zeros = max(zeros, len(mdata))
                out.append(f"mask_{R}_{name} = zeros_{R}")
                out.append(f"hit_{R}_{name}:")
                for k in range(0, len(hdata), 32):
                    out.append("  .byte " + by(hdata[k:k + 32]))
            elif mdata:
                # the same bytes only once: the versions of one machine look alike in shape
                for lab, data in ((f"mask_{R}_{name}", mdata), (f"hit_{R}_{name}", hdata)):
                    if data in seen_masks:
                        out.append(f"{lab} = {seen_masks[data]}")
                        continue
                    seen_masks[data] = lab
                    out.append(f"{lab}:")
                    for k in range(0, len(data), 32):
                        out.append("  .byte " + by(data[k:k + 32]))
            tx, ty = o.get("shape_center", o["origin"])
            if name in room.vis:
                mode, cond = room.vis[name]
                vmode, vflag = (1 if mode == "when" else 2), cond_value(cond)
            else:
                vmode, vflag = (0 if o["is_in_scene"] else 3), 0
            door_room, door_marker = 0xFF, 0
            if name.startswith("DoorTo"):
                dest = name[6:]
                if dest in room_by_name and "MarkerDoorTo" + R not in rd[dest]["markers"]:
                    # e.g. GarageDark -> LivingRoom, which has only MarkerDoorToGarage:
                    # the room script must catch the arrival and use goroom()
                    if not any(e[0] == cbscript.EV_ARRIVE and e[1] == name for e in room.events):
                        raise SystemExit(f"{R}/{name}: {dest} has no MarkerDoorTo{R}; "
                                         f"add an on_arrive({name!r}) handler with goroom()")
                    door_room = 0xFE
                elif dest in room_by_name:
                    door_room = room_by_name[dest].id
                    door_marker = marker_index(dest, "MarkerDoorTo" + R)
                else:
                    door_room = 0xFE
            ntext = T(GAME.text(o["display_name"].strip() or name))
            # with a handler of its own the scene's text is never shown (and may be too long),
            # unless the handler falls back to it with s.default()
            own = any(e[0] == cbscript.EV_INSPECT and e[1] == name and
                      ("b", cbscript.OP_DEFAULT) not in e[3].code for e in room.events)
            itext = None if own or not (o["inspect_message"] or "").strip() else T(GAME.text(o["inspect_message"].strip()))
            recs.append((ntext, itext, vmode, vflag, int(oy), x0, y0, w, h,
                         *near_cell(tx, ty, opened if name in room.far else always),
                         f"mask_{R}_{name}" if mdata else None, door_room, door_marker, rb,
                         gid[f"{R}/{name}"]))
        if zeros:
            out.append(f"zeros_{R}:  .res {zeros}, 0")
        # object record: field order = the O_* tables in src/engine/main.s
        out.append(f"room_{R}_objs:")
        for o, (nt, it, vm, vf, sy, x0, y0, w, h, tx, ty, ml, dr, dm, rb, g) in zip(objs, recs):
            out.append(f"  .word {nt}, {it or 0}")
            out.append(f"  .byte {vm}, {vf & 255}, {min(sy, 255)}, {x0}, {y0}, {w}, {h}, {tx}, {ty}")
            out.append(f"  .word {ml or 0}")
            out.append(f"  .byte {dr}, {dm}, {rb}")
            out.append(f"  .word {ml.replace('mask_', 'hit_') if ml else 0}")
            out.append(f"  .byte {vf >> 8}")
            out.append(f"  .word {g}   ; object ID of {o['name']}")
        # markers
        out.append(f"room_{R}_markers:")
        for mname, (mx, my) in j["markers"].items():
            out.append(f"  .byte {max(0, min(159, int(mx) // 2))}, {int(my)}   ; {mname}")
        # can the player get to every object? (the engine starts from the marker's cell or a neighbour)
        starts = []
        for mx, my in j["markers"].values():
            gx, gy = int(mx) // CELL_W, int(my) // CELL_H
            near = [(gx, gy)] if walk(gx, gy) else [(gx + dx, gy + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
            starts.append({area[c] for c in near if c in area})
        for o, rec in zip(objs, recs):
            missed = [] if o["name"] in room.far else [
                m for m, st in zip(j["markers"], starts) if area[rec[9], rec[10]] not in st]
            for _, free in room.walk_changes.items():
                part = connected((base_cells - free[0]) | free[1])
                if (rec[9], rec[10]) not in part:       # behind() another barrier
                    continue
                missed += [m for m, st in zip(j["markers"], marker_cells(set(part)))
                           if part[rec[9], rec[10]] not in {part[c] for c in st} and m not in missed]
            if missed:
                print(f"  {R}: {o['name']} cannot be reached from {', '.join(missed)}")
        # patches (one per visibility condition)
        out.append(f"room_{R}_patches:")
        plabels = []
        for cond, prefix in room.variants.items():
            vbm, vscr, vcol = kla_parts(prefix + ".kla")
            before = [[cell_blocks(bm, scr, col, i) for i in range(22 * 40)]]
            if cond in room.implied:         # what the others' patches leave, in any order
                before = []
                for order in itertools.permutations(room.implied[cond]):
                    before.append([cell_blocks(bm, scr, col, i) for i in range(22 * 40)])
                    for c in order:
                        for i in next(p[2] for p in plabels if p[0] == c):
                            before[-1][i] = cell_blocks(*kla_parts(room.variants[c] + ".kla"), i)
            cells = [i for i in range(22 * 40)
                     if any(b[i] != cell_blocks(vbm, vscr, vcol, i) for b in before)]
            lab = f"patch_{R}_{cond_key(cond)}"
            plabels.append((cond, lab, cells, vbm, vscr, vcol))
            out.append(f"  .word {cond_value(cond)}, {lab}")
        out.append("  .word $ffff")
        for cond, lab, cells, vbm, vscr, vcol in plabels:
            out.append(f"{lab}:  .byte {len(cells)}")
            for i in cells:
                out.append(f"  .byte {i // 40}, {i % 40}")
                out.append("  .byte " + by(cell_blocks(vbm, vscr, vcol, i)) + ", " + by(cell_blocks(bm, scr, col, i)))
            for change in room.walk_changes.get(cond, ((), ())):     # walk map cells: blocked, opened
                out.append(f"  .byte {len(change)}")
                for x, y in sorted(change, key=lambda c: (c[1], c[0])):
                    out.append(f"  .word ${WALKMAP + 1 + (y + 1) * MAPW + x:04x}")
        # events (specific handlers first, wildcards last)
        evs = sorted(room.events, key=lambda e: (e[1] == ANY) + (e[2] == ANY))
        out.append(f"room_{R}_events:")
        for ev, a, b, s in evs:
            def oid(x, is_item=False):
                if x == ANY:
                    return 0xFF
                if x is None:
                    return 0xFE
                if is_item:
                    return next(it.id for it in GAME.items if it.name == x)
                return room.objidx[x]
            if ev == cbscript.EV_USE:
                aa, bb = oid(a, True), oid(b)
            else:
                aa, bb = oid(a), 0xFF
            out.append(f"  .byte {ev}, {aa}, {bb}")
            out.append(f"  .word {s.label}")
        out.append("  .byte 0")
        assert len(objs) <= 32, R

        # scripts
        out.append("; scripts")
        for _, _, _, s in room.events:
            out.append(f"{s.label}:")
            for kind, v in s.code:
                if kind == "b":
                    out.append(f"  .byte {v}")
                elif kind == "w":
                    out.append(f"  .word {T(v) if v.startswith('txt_') else v}")
                elif kind == "label":
                    out.append(f"{v}:")
                elif kind == "room":
                    out.append(f"  .byte {room_by_name[v].id}")
                elif kind == "marker":
                    out.append(f"  .byte {marker_index(*v)}")
                elif kind == "item":
                    out.append(f"  .byte {next(it.id for it in GAME.items if it.name == v)}")
                elif kind == "obj":
                    out.append(f"  .byte {room.objidx[v]}")
                elif kind == "mg":
                    out.append(f"  .byte {next(m.id for m in GAME.minigames if m.name == v)}")
                elif kind == "cond":
                    out.append(f"  .word {cond_value(v)}")
        # the moving character (#13): record (N_* in main.s), its frames stay on the cartridge
        if room.npc:
            c = room.npc
            sc = tscn.Scene(scene_file(room))
            (px0, py0), (nx, ny) = sc.position("PositioningNode"), sc.position(c.name)
            nx, ny = int(nx + px0) // 2, int(ny + py0 + room.shift)
            data = npcspr.frames(os.path.join(GODOT_PROJECT, c.sheet.replace("res://", "")), c.size, c.frames,
                                 c.own, c.shared, c.blink, os.path.join(GEN, f"npc_{c.name}.png"))
            assert len(c.frames) <= NPC_FRAMES, c.name
            assert min(gy for _, gy in base_cells) >= 12, f"{R}: the walk area is too near to the text window for a character"
            assert (nx // 4, ny // 4) in base_cells or c.mode is None, f"{R}: {c.name} starts outside the walk area"
            gx, gy = near_cell(*j["markers"][c.goto]) if c.goto else (0, 0)
            out.append(f"npc_{R}:")
            out.append(f"  .byte {c.vmode}\n  .word {cond_value(c.cond) if c.cond is not None else 0}")
            out.append(f"  .byte {nx}, {ny}, {c.size[1]}, {len(c.frames)}, {c.ticks}, {c.mode.num if c.mode else 255}")
            out.append(f"  .byte {gx}, {gy}, {c.own}, {c.shared}")
            out.append(f"  .word npcfr_{R}, {len(data)}")
        if room.anims:                  # before the room's own code, which calls ca_<room>::ca_frame
            out += cell_animations(room, (bm, scr, col), {c: set(cells) for c, _, cells, *_ in plabels})
        # code of the room's own (#47)
        if room.asm:
            source, data, _ = room.asm
            if data:
                run([PY, os.path.join(ROOT, data), os.path.join(GEN, source[:-4] + "_data.inc")])
            out.append(f'.include "{source}"')
        # end of the resident part (copied to ROOMBUF), then pictures and texts,
        # which stay on the cartridge
        out.append(f"room_{R}_resend:")
        out.append(f'.assert room_{R}_resend <= ROOMEND, error, "room {R}: resident part does not fit below ROOMEND"')
        out.append("; packed pictures (unpacked through SCRATCH on a room change)")
        out += pics
        out.append(f"room_{R}_picend:")
        out.append(f'.assert room_{R}_picend - room_{R}_bm <= SCRATCH_END - SCRATCH, error, '
                   f'"room {R}: packed pictures do not fit into SCRATCH"')
        if room.npc:
            out.append(f"npcfr_{R}:")
            out += ["  .byte " + by(data[k:k + 32]) for k in range(0, len(data), 32)]
        # texts of this room
        out.append("; texts (copied from the cartridge when shown)")
        for t, lab in GAME.texts.items():
            if lab in local:
                out.append(f"{local[lab]}:  .byte " + by(to_screen(t) + [0]))

    # ---------------- global data (stays in RAM)
    out = ['.include "state.inc"        ; FLAG_..., VAR_...: for room code', '.segment "RODATA"']

    # items + icon tiles; the tiles stay on the cartridge (global store, see flash_read)
    out.append("; ---------------- items")
    out.append('.segment "GLOBAL"')
    tiles = {"empty": icon_tile(None), "interact": icon_tile("icon_interact")}
    for it in GAME.items:
        tiles[it.name] = icon_tile(it.icon)
    for k, t in tiles.items():
        out.append(f"tile_{k}:")
        for q in range(0, len(t), 30):
            out.append("  .byte " + by(t[q:q + 30]))
    out.append('.segment "RODATA"')
    out.append(f"TILE_BYTES = {len(tiles['empty'])}")
    # per item number, a table of bytes each (there are more than 32 items): name, description,
    # tile, object ID
    items = [(nt, dt, f"tile_{it.name}", gid[f"{it.room.name}/{it.obj}" if it.room else f"test/{it.name}"])
             for it, (nt, dt) in zip(GAME.items, item_texts)]
    out += ["; item " + ", ".join(map(str, row)) for row in items]      # (the tests read these lines)
    for k, name in enumerate("ndto"):
        out.append(f"item_{name}l: .byte " + ", ".join(f"<{row[k]}" for row in items))
        out.append(f"item_{name}h: .byte " + ", ".join(f">{row[k]}" for row in items))
    start_flags = []
    if os.environ.get("SKIP_TUTORIAL") == "1":       # dev build: the tutorial is passed
        start_flags = [f.num for f in sys.modules["state"].TUTORIAL_DONE]
        print("SKIP_TUTORIAL: start flags", [f.name for f in sys.modules["state"].TUTORIAL_DONE])
    out.append("start_flags:               ; count, then the flags set at boot (SKIP_TUTORIAL=1)")
    out.append("  .byte " + ", ".join(str(i) for i in [len(start_flags)] + start_flags))
    out.append("start_items:")
    out.append("  .byte " + ", ".join(str(i) for i in start_items + [0xFF]))
    out.append(f"quickstart: .byte {int(FLIGHT or AFTERMOON or MOON or THEEND)}         ; 1: no intro and menu at boot (make flight, moon, aftermoon, theend)")
    out.append(f"NUM_ROOMS = {len(GAME.rooms)}")
    out.append(f"NUM_MINIGAMES = {max(1, len(GAME.minigames))}")
    for m in GAME.minigames:                       # e.g. MG_MENU, started at boot (#17)
        out.append(f"MG_{m.name.upper()} = {m.id}")
    # sound effects of the mini-games (#71): what the engine fetches before it starts one
    import sfxc
    effects = sfxc.parse(os.path.join(ROOT, "src", "sfx", "effects.sfx"))
    sets = {}
    for m in GAME.minigames:
        src = re.sub(r";.*", "", open(os.path.join(ROOT, "src", "minigames", m.source), encoding="utf-8").read())
        used = set(re.findall(r"\bSFX_([A-Z0-9_]+)\b", src))
        sets[m] = [(i + 1, len(e.code)) for i, e in enumerate(effects) if e.name in used]
    out.append("mg_fx:                     ; mini-game, effect; $ff at the end")
    for m, fx in sets.items():
        for n, _ in fx:
            out.append(f"  .byte {m.id}, {n}    ; {m.name}: {effects[n - 1].name}")
    out.append("  .byte $ff")
    out.append(f"MG_FX_BYTES = {max([sum(k for _, k in fx) for fx in sets.values()] or [0])}")
    out.append(f"MG_FX_COUNT = {max([len(fx) for fx in sets.values()] or [0])}")
    out.append(f"ROOMBUF = ${ROOMBUF:04x}")
    out.append(f"ROOMEND = ${ROOMEND:04x}")
    # A new game starts in the bedroom at its first marker (ingame_main.gd:150 loads
    # HomeOnPlanetEarth/Bedroom; room.gd:211 puts the player at the first Marker2D).
    start_room, start_marker = ("Garage", "MarkerDoorToLivingRoom") if FLIGHT else (START_ROOM_NAME, START_MARKER_NAME)
    if AFTERMOON or MOON:
        start_room, start_marker = test_at
    if THEEND:
        start_room, start_marker = "TheEndKitchen", "MarkerDoorToLivingRoom"
    start = room_by_name[start_room]
    out.append(f"START_ROOM = {GAME.rooms.index(start)}")
    out.append(f"START_MARKER = {marker_index(start_room, start_marker)}")
    out.append(f"NUM_FLAGS = {max(1, len(GAME.flags))}")
    out.append(f"NUM_VARS = {max(1, len(GAME.vars))}")
    out.append(f"PLAYER2_FLAG = {GAME.flags['PLAYER_WEARS_TIN_FOIL_HAT'].num}      ; the player's second set of frames (player_look)")
    out.append("var_init:                  ; start values of the variables (VARS)")
    out.append("  .byte " + ", ".join([str(v.start) for v in GAME.vars.values()] or ["0"]))
    out.append(f"NUM_OBJECT_IDS = {max(gid.values()) + 1}")
    for k, v in msg_texts.items():
        out.append(f"msg_{k} = {v}")
    out.append("phr_interact:")
    out.append("  .word " + ", ".join(phr_i))
    out.append(f"PHR_INTERACT_N = {len(DEFAULT_INTERACT)}")
    out.append("phr_combine:")
    out.append("  .word " + ", ".join(phr_c))
    out.append(f"PHR_COMBINE_N = {len(DEFAULT_COMBINE)}")

    # texts
    out.append("; ---------------- global texts (global store)")
    out.append('.segment "GLOBAL"')
    tbytes = 0
    for t, lab in GAME.texts.items():
        sc = to_screen(t) + [0]
        # TXTSRC (main.s); dialogs: checked in dialog_text()
        assert len(sc) <= (256 if "{" in t else 384) or cbscript.DLG_SEP in t, t
        tbytes += len(sc)
        if lab in global_texts:
            out.append(f"{lab}:  .byte " + by(sc))
    for room in GAME.rooms:
        out += room_out[room.name]
    out.append('.segment "RODATA"')

    os.makedirs(GEN, exist_ok=True)
    with open(os.path.join(GEN, "game_data.s"), "w") as f:
        f.write("; generated by tools/build_game.py - do not edit\n")
        f.write("\n".join(out) + "\n")
    # linker config: the engine at $0800, every room block at ROOMBUF in its own file
    tmpl = open(os.path.join(ROOT, "src", "engine", "game.cfg")).read()
    mem = "\n".join(f'    ROOM{r.id:02d}: start = ${ROOMBUF:04x}, size = ${BLOCK_MAX:04x}, '
                    f'file = "build/gen/room_{r.id:02d}.bin";' for r in GAME.rooms)
    seg = "\n".join(f"    ROOM_{r.name}: load = ROOM{r.id:02d}, type = ro;" for r in GAME.rooms)
    with open(os.path.join(GEN, "game.cfg"), "w") as f:
        f.write(tmpl.replace("@ROOMBUF@", f"${ROOMBUF:04x}").replace("@ROOMS_MEMORY@", mem)
                .replace("@ROOMS_SEGMENTS@", seg))
    # map of the STATE block ($6E00, see main.s): for tools/story_test.py and debugging
    nobj = max(gid.values()) + 1
    with open(os.path.join(GEN, "state.txt"), "w") as f:
        a = STATE
        f.write(f"; STATE block: flags at ${a:04x}, vars at ${a + len(GAME.flags):04x}, "
                f"object states at ${a + len(GAME.flags) + len(GAME.vars):04x}\n")
        for k, v in GAME.flags.items():
            f.write(f"${a + v.num:04x} flag {v.num:3d} {k}\n")
        a += max(1, len(GAME.flags))
        for k, v in GAME.vars.items():
            f.write(f"${a + v.num:04x} var  {v.num:3d} {k} {' '.join(v.values)}\n")
        a += max(1, len(GAME.vars))
        f.write(f"${a:04x} ostate {nobj} objects\n")
    # for the mini-games (#28): flag and variable numbers, and the list build.sh assembles
    with open(os.path.join(GEN, "state.inc"), "w") as f:
        f.write("; generated by tools/build_game.py - flag and variable numbers (scripts/state.py)\n")
        for k, v in GAME.flags.items():
            f.write(f"FLAG_{k} = {v.num}\n")
        for k, v in GAME.vars.items():
            f.write(f"VAR_{k} = {v.num}\n")
    with open(os.path.join(GEN, "minigames.txt"), "w") as f:
        for m in GAME.minigames:
            f.write(f"{m.id:02d} {m.name} {m.source} {m.data or '-'}\n")
    write_save_points(gid, rd, marker_index)
    used = max(1, len(GAME.flags)) + max(1, len(GAME.vars)) + nobj
    assert used <= STATE_SIZE, f"game state {used} bytes > {STATE_SIZE}"
    print(f"rooms={len(GAME.rooms)} items={len(GAME.items)} flags={len(GAME.flags)} "
          f"vars={len(GAME.vars)} objects={nobj} state={used}/{STATE_SIZE} bytes "
          f"texts={len(GAME.texts)} ({tbytes} bytes)")


if __name__ == "__main__":
    main()
