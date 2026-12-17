#!/usr/bin/env python3
"""Contact sheets of all object graphics: original (Godot assets/objects) next to the C64
version (art/objects/fixed, else auto), 2x scaled, for reviewing objects one by one.
Writes build/review/objects_<n>.png, and build/review/clashes.png: every room with the pixels
that the 4-colours-per-cell limit changed in red (where an object looks different in that room).
Usage: object_sheet.py [per_page]"""
import os, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.abspath(os.environ.get("COSMOBLUE_GODOT", os.path.join(ROOT, "..", "CosmoBlue-Godot-OSS", "Godot")))
ART = os.path.join(ROOT, "art", "objects")
OUT = os.path.join(ROOT, "build", "review")
S, PAD, LABEL = 2, 6, 10


def c64_version(name):
    for sub in ("fixed", "auto"):
        p = os.path.join(ART, sub, name + ".png")
        if os.path.exists(p):
            return p, sub
    return None, None


def main():
    per_page = int(sys.argv[1]) if len(sys.argv) > 1 else 30
    src = os.path.join(GODOT, "assets", "objects")
    names = sorted(n[:-4] for n in os.listdir(src) if n.endswith(".png"))
    tiles = []
    for n in names:
        p, sub = c64_version(n)
        if not p:
            continue
        o = Image.open(os.path.join(src, n + ".png")).convert("RGBA")
        c = Image.open(p).convert("RGBA")
        c = c.resize((c.width * 2, c.height), Image.NEAREST)
        w = (o.width + c.width) * S + PAD * 3
        h = max(o.height, c.height) * S + PAD * 2 + LABEL
        t = Image.new("RGB", (w, h), (40, 40, 40))
        bg = Image.new("RGBA", (o.width * S, o.height * S), (90, 90, 90, 255))
        t.paste(Image.alpha_composite(bg, o.resize((o.width * S, o.height * S), Image.NEAREST)), (PAD, LABEL + PAD))
        bg = Image.new("RGBA", (c.width * S, c.height * S), (90, 90, 90, 255))
        t.paste(Image.alpha_composite(bg, c.resize((c.width * S, c.height * S), Image.NEAREST)), (PAD * 2 + o.width * S, LABEL + PAD))
        ImageDraw.Draw(t).text((PAD, 0), n + ("" if sub == "auto" else " (fixed)"), fill=(255, 255, 0))
        tiles.append(t)
    os.makedirs(OUT, exist_ok=True)
    for page in range(0, len(tiles), per_page):
        chunk = tiles[page:page + per_page]
        W, x, y, rowh, pos = 1400, 0, 0, 0, []
        for t in chunk:
            if x + t.width > W:
                x, y, rowh = 0, y + rowh, 0
            pos.append((x, y))
            x += t.width
            rowh = max(rowh, t.height)
        sheet = Image.new("RGB", (W, y + rowh), (20, 20, 20))
        for t, p in zip(chunk, pos):
            sheet.paste(t, p)
        path = os.path.join(OUT, f"objects_{page // per_page + 1}.png")
        sheet.save(path)
        print(path, len(chunk), sheet.size)


def clash_sheet():
    import glob
    tiles = []
    for f in glob.glob(os.path.join(OUT, "cache", "*", "s*", "base_clash.png")):
        name = f.split(os.sep)[-3]
        im = Image.open(f).convert("RGB").crop((0, 24, 320, 200))
        n = sum(1 for y in range(im.height) for x in range(im.width) if im.getpixel((x, y)) == (255, 0, 0))
        t = Image.new("RGB", (320, 188))
        t.paste(im, (0, 12))
        ImageDraw.Draw(t).text((2, 0), f"{name}  ({n} px changed)", fill=(255, 255, 0))
        tiles.append((n, t))
    tiles.sort(key=lambda x: -x[0])
    cols = 4
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 324, rows * 190), (30, 30, 30))
    for i, (_, t) in enumerate(tiles):
        sheet.paste(t, ((i % cols) * 324, (i // cols) * 190))
    sheet.save(os.path.join(OUT, "clashes.png"))
    print(os.path.join(OUT, "clashes.png"), len(tiles))


if __name__ == "__main__":
    main()
    clash_sheet()
