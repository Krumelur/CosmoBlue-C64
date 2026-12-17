#!/usr/bin/env python3
"""Text <-> PNG for pixel editing. One character per pixel:
'.' = transparent, 0-9 a-f = C64 colour (hex).

  asciiart.py dump <png> [--hires]   print a PNG as text (--hires: original sprite, full width)
  asciiart.py build <txt> <png>      write an MC-native PNG from text
"""
import sys
from PIL import Image
from c64lib import PAL, to_index


def dump(path):
    im = Image.open(path).convert("RGBA")
    print(f"# {path} {im.width}x{im.height}")
    print("   " + "".join(str(x % 10) for x in range(im.width)))
    for y in range(im.height):
        row = ""
        for x in range(im.width):
            p = im.getpixel((x, y))
            row += "." if p[3] < 128 else "%x" % to_index(p[:3])
        print(f"{y:2d} {row}")


def build(txt, png):
    rows = []
    for line in open(txt):
        line = line.rstrip("\n")
        if not line or line.startswith("#"):
            continue
        rows.append(line)
    w = max(len(r) for r in rows)
    im = Image.new("RGBA", (w, len(rows)), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch not in ". ":
                im.putpixel((x, y), PAL[int(ch, 16)] + (255,))
    im.save(png)


if __name__ == "__main__":
    if sys.argv[1] == "dump":
        dump(sys.argv[2])
    else:
        build(sys.argv[2], sys.argv[3])
