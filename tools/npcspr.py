"""Moving and animated characters (#13): frames of an original sprite sheet -> C64 sprites.

A character is drawn with two hardware sprites on top of each other: a hires one for the black
outline and a multicolor one for the body (three colours: its own one, the shared orange or light
red, and green). Each of the two is used twice, one above the other, so a character is up to
24 pixels wide and 22 to 41 lines high.

A frame is one page: the lines of the outline from +0 and those of the body from +128, three
bytes per line, from top to bottom. The engine (npc_compose in src/engine/main.s) copies
them into the sprites, cut by what stands in front.
"""
from PIL import Image
from c64lib import PAL, to_index

GREEN = 5                       # $d025, shared with the player


def convert(img, own, shared, blink=None):
    """img: one frame, RGBA. own, shared: the C64 colours of the body. blink: colour that stands
    for white (there is no white left), or None. -> (outline[h][24], body[h][12] bit pairs)"""
    w, h = img.size
    assert w <= 24 and w % 2 == 0 and 22 <= h <= 41, (w, h)
    x0 = 12 - w // 2
    x0 -= x0 % 2 if w % 4 == 0 else 0
    outline = [[0] * 24 for _ in range(h)]
    body = [[0] * 12 for _ in range(h)]
    pair = {own: 2, shared: 3, GREEN: 1}
    if blink is not None:
        pair[1] = pair[blink]
    for y in range(h):
        for x in range(w):
            r, g, b, a = img.getpixel((x, y))
            if a < 128:
                continue
            c = to_index((r, g, b))
            if c == 0:
                outline[y][x0 + x] = 1
            elif c in pair:                 # anything else (grey dust) is dropped
                p = (x0 + x) // 2
                body[y][p] = max(body[y][p], pair[c])
    return outline, body


def page(outline, body):
    out = bytearray(256)
    for y, row in enumerate(outline):
        out[3 * y:3 * y + 3] = sum(b << (23 - i) for i, b in enumerate(row)).to_bytes(3, "big")
    for y, row in enumerate(body):
        out[128 + 3 * y:131 + 3 * y] = sum(p << (22 - 2 * i) for i, p in enumerate(row)).to_bytes(3, "big")
    return bytes(out)


def frames(sheet, size, places, own, shared, blink=None, preview=None):
    """sheet: path of the original's PNG; places: (x, y) of the frames in it -> bytes"""
    im = Image.open(sheet).convert("RGBA")
    w, h = size
    data = bytearray()
    prev = Image.new("RGB", (28 * len(places), 2 * h + 6), PAL[6])
    for n, (x, y) in enumerate(places):
        img = im.crop((x, y, x + w, y + h))
        outline, body = convert(img, own, shared, blink)
        data += page(outline, body)
        prev.paste(img.convert("RGB"), (28 * n + 2 + 12 - w // 2, 2), img)
        col = {1: PAL[GREEN], 2: PAL[own], 3: PAL[shared]}
        for yy in range(h):
            for xx in range(24):
                c = PAL[0] if outline[yy][xx] else col.get(body[yy][xx // 2])
                if c:
                    prev.putpixel((28 * n + 2 + xx, h + 4 + yy), c)
    if preview:
        prev.resize((prev.width * 6, prev.height * 6), Image.NEAREST).save(preview)
    return bytes(data)
