#!/usr/bin/env python3
"""Review pass: convert every object texture, render every room and convert all icons.

Makes preview images only (the game build is not affected). Re-runnable; Godot renders are cached.

  art/objects/auto/<name>.png      object textures used by any room that have no C64 version yet
  art/icons/auto/<name>.png        item icons that have no C64 version yet
  build/review/rooms/<Room>/       orig.png (Godot), c64.png (C64 conversion), .kla
  build/review/rooms_<chapter>.png contact sheets, Godot left, C64 right, 2x
  build/review/icons.png           contact sheet of all item icons as they look in the bar
  build/review/skipped.txt         what was skipped and why

Usage: convert_all.py [--force] [Room ...]     (--force re-renders everything)
"""
import os
import re
import sys
import subprocess
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_game as bg
import objconv

ROOT = bg.ROOT
REVIEW = os.path.join(ROOT, "build", "review")
ROOMS_OUT = os.path.join(REVIEW, "rooms")
bg.GEN = os.path.join(REVIEW, "cache")          # render cache, separate from the game build
GP = bg.GODOT_PROJECT

MINIGAMES = {"craptcha", "spaceflight", "lunarlander", "disablevacuumbot", "teleporterminigame"}
NO_PICTURE = {"garage_dark", "power_core_dark"}
SKIP_ROOMS = {"closet"}
UI_ICONS = {"background", "dialog_ninepatch", "no", "yes", "quit", "retry", "settings", "push",
            "finger", "raster", "inspect", "interact"}


def read_rooms():
    """[(chapter, scene_res_path)] from ROOMS.md, in order."""
    chap, out = None, []
    for line in open(os.path.join(ROOT, "ROOMS.md"), encoding="utf-8"):
        m = re.match(r"## (Chapter \d+)", line)
        if m:
            chap = m.group(1).lower().replace(" ", "")
        m = re.search(r"`(scenes/rooms/[^`]+\.tscn)`", line)
        if m and chap:
            p = m.group(1)
            if (chap, p) not in out and line.startswith("|"):
                out.append((chap, p))
    return out


def room_name(path, seen):
    parts = path[len("scenes/rooms/"):-5].split("/")
    n = parts[-2] if len(parts) > 1 else parts[-1]
    n = re.sub(r"[^A-Za-z0-9_]", "", n)
    if n in seen and seen[n] != path:
        n = re.sub(r"[^A-Za-z0-9_]", "", parts[0]) + "_" + n
    seen[n] = path
    return n


def convert_objects(scenes):
    names = set()
    for p in scenes:
        txt = open(os.path.join(GP, p), encoding="utf-8").read()
        for m in re.finditer(r'path="res://assets/objects/([^"]+)\.png"', txt):
            names.add(m.group(1))
    todo = []
    for n in sorted(names):
        have = [os.path.join(ROOT, "art", "objects", s, n + ".png") for s in ("fixed", "auto")]
        if not any(os.path.exists(h) for h in have):
            todo.append(n)
    os.makedirs(os.path.join(objconv.ART, "auto"), exist_ok=True)
    for n in todo:
        src = os.path.join(GP, "assets", "objects", n + ".png")
        try:
            objconv.save_mc(objconv.convert(src), os.path.join(objconv.ART, "auto", n + ".png"))
        except Exception as e:  # noqa
            print("object failed:", n, e)
    print(f"objects: {len(names)} used by rooms, {len(todo)} newly converted")
    return names, todo


def convert_icons():
    d = os.path.join(GP, "assets", "icons")
    allicons = sorted(f[:-4] for f in os.listdir(d) if f.endswith(".png"))
    todo, skipped = [], []
    for n in allicons:
        if n.replace("icon_", "", 1) in UI_ICONS:
            skipped.append(n)
            continue
        have = any(os.path.exists(os.path.join(ROOT, "art", "icons", s, n + ".png")) for s in ("fixed", "auto"))
        if not have:
            todo.append(n)
    ico = objconv.ART
    objconv.ART = os.path.join(ROOT, "art", "icons")
    for n in todo:
        objconv.save_mc(objconv.convert(os.path.join(d, n + ".png")),
                        os.path.join(objconv.ART, "auto", n + ".png"))
    objconv.ART = ico
    items = [n for n in allicons if n not in skipped]
    print(f"icons: {len(items)} item icons, {len(todo)} newly converted, skipped UI: {skipped}")
    return items, todo, skipped


def render_orig(scene, name, force, shift):
    d = os.path.join(REVIEW, "cache", name)
    os.makedirs(d, exist_ok=True)
    prefix = os.path.join(d, f"orig_s{shift}")
    if force or not os.path.exists(prefix + "_full.png"):
        bg.run([bg.GODOT, "--path", GP, "-s", os.path.join(bg.HERE, "capture_room.gd"), "--",
                "res://" + scene, prefix, "", f"shift={shift}"])
    return prefix + "_full.png"


def render_c64(scene, name, force):
    """C64 render at the shift the game build would choose (room(..., shift="auto"), #76)."""
    if force:
        subprocess.run(["rm", "-rf", os.path.join(bg.GEN, name)])
    room = SimpleNamespace(name=name, scene="res://" + scene, shift="auto")
    bg.resolve_shift(room, [], [])
    prefix = bg.capture(room, "base", [], [])
    bg.check_window(room, prefix)
    return prefix, room.shift


def font(sz=14):
    for f in ("/System/Library/Fonts/Menlo.ttc", "/System/Library/Fonts/Helvetica.ttc"):
        try:
            return ImageFont.truetype(f, sz)
        except Exception:
            pass
    return ImageFont.load_default()


def sheet(chapter, entries, dest):
    S, lab = 2, 22
    cw, ch = 2 * 320 * S + 30, 200 * S + lab + 10
    cols = 2
    rows = (len(entries) + cols - 1) // cols
    im = Image.new("RGB", (cols * cw, rows * ch), (40, 40, 40))
    dr = ImageDraw.Draw(im)
    f = font(16)
    for i, (name, a, b) in enumerate(entries):
        x, y = (i % cols) * cw, (i // cols) * ch
        dr.text((x + 6, y + 3), name, fill=(255, 255, 255), font=f)
        for k, p in enumerate((a, b)):
            if p and os.path.exists(p):
                t = Image.open(p).convert("RGB").resize((320 * S, 200 * S), Image.NEAREST)
                im.paste(t, (x + k * (320 * S + 10), y + lab))
    im.save(dest)


def icon_sheet(items, dest):
    S, cols = 3, 8
    cw, ch = 11 * S + 70, 24 * S + 40
    rows = (len(items) + cols - 1) // cols
    im = Image.new("RGB", (cols * cw, rows * ch), (40, 40, 40))
    dr = ImageDraw.Draw(im)
    f = font(11)
    pal = bg.PAL if hasattr(bg, "PAL") else None
    for i, n in enumerate(items):
        x, y = (i % cols) * cw + 30, (i // cols) * ch + 6
        lo = Image.new("RGB", (11, 24), (0, 0, 0))
        px = lo.load()
        for yy in range(1, 23):
            for xx in range(11):
                px[xx, yy] = (150, 150, 150)
        for sub in ("fixed", "auto"):
            p = os.path.join(ROOT, "art", "icons", sub, n + ".png")
            if os.path.exists(p):
                ic = Image.open(p).convert("RGBA")
                for yy in range(ic.height):
                    for xx in range(ic.width):
                        c = ic.getpixel((xx, yy))
                        if c[3] > 127:
                            px[xx + (10 - ic.width) // 2, 2 + yy] = c[:3]
                break
        lo = lo.resize((11 * S * 1, 24 * S), Image.NEAREST)
        # C64 multicolor pixels are twice as wide as high
        lo = lo.resize((11 * S * 2, 24 * S), Image.NEAREST)
        im.paste(lo, (x - 10, y))
        dr.text((x - 22, y + 24 * S + 4), n.replace("icon_", "")[:14], fill=(255, 255, 255), font=f)
    im.save(dest)


def main():
    args = sys.argv[1:]
    force = "--force" in args
    bg.ensure_project()
    only = [a.lower() for a in args if not a.startswith("--")]
    os.makedirs(ROOMS_OUT, exist_ok=True)
    rooms = read_rooms()
    objconv_names, newobj = convert_objects([p for _, p in rooms])
    items, newicons, skipped_ui = convert_icons()

    seen, skipped, failed = {}, [], []
    chapters = {}
    for chap, scene in rooms:
        name = room_name(scene, seen)
        key = os.path.basename(scene)[:-5].lower()
        if key in MINIGAMES or name.lower() in MINIGAMES:
            skipped.append((name, "mini-game scene"))
            continue
        if name.lower() in NO_PICTURE or key in NO_PICTURE or os.path.basename(os.path.dirname(scene)) in NO_PICTURE:
            skipped.append((name, "dark room, no picture needed"))
            continue
        if name.lower() in SKIP_ROOMS:
            skipped.append((name, "closet, skipped"))
            continue
        if only and name.lower() not in only:
            # keep the sheets complete: reuse this room's last conversion
            out = os.path.join(ROOMS_OUT, name)
            if os.path.exists(os.path.join(out, "c64.png")):
                chapters.setdefault(chap, []).append(
                    (name, os.path.join(out, "orig.png"), os.path.join(out, "c64.png")))
            continue
        try:
            pre, shift = render_c64(scene, name, force)
            orig = render_orig(scene, name, force, shift)
        except SystemExit as e:
            print("FAILED", name, e)
            failed.append((name, str(e)))
            continue
        out = os.path.join(ROOMS_OUT, name)
        os.makedirs(out, exist_ok=True)
        for src, dst in ((orig, "orig.png"), (pre + "_c64.png", "c64.png"), (pre + ".kla", "room.kla")):
            if os.path.exists(src):
                subprocess.run(["cp", src, os.path.join(out, dst)])
        chapters.setdefault(chap, []).append((name, os.path.join(out, "orig.png"), os.path.join(out, "c64.png")))
        print("ok", name)

    for chap, ents in chapters.items():
        sheet(chap, ents, os.path.join(REVIEW, f"rooms_{chap}.png"))
    icon_sheet(items, os.path.join(REVIEW, "icons.png"))

    with open(os.path.join(REVIEW, "skipped.txt"), "w") as f:
        f.write("Skipped rooms:\n" + "".join(f"  {n}: {w}\n" for n, w in skipped))
        f.write("Failed rooms:\n" + "".join(f"  {n}: {w}\n" for n, w in failed))
        f.write("Skipped UI icons: " + ", ".join(skipped_ui) + "\n")
        f.write("Newly converted objects: " + ", ".join(newobj) + "\n")
        f.write("Newly converted icons: " + ", ".join(newicons) + "\n")
    print("skipped:", skipped, "failed:", failed)


if __name__ == "__main__":
    main()
