#!/usr/bin/env python3
"""Small editor for the room scenes in godot/ (text .tscn), for C64 simplifications.

The scenes stay normal Godot scenes: everything done here can also be done (and checked)
in the Godot editor. Only the changed lines are touched, so git diffs stay readable.

    tscn.py show <scene.tscn> [Layer]      print a tile layer as a grid (default TileMapFloor)
    tscn.py bake <scene.tscn>              rebake the walk area from the scene's own outline

In Python (see the docstrings): Scene(path).tiles/set_tiles/position/move/bake_nav/save.

Map geometry (tileset.tres: isometric, diamond-right, 32x16): one step along map x moves
(16,-8) pixels, along map y (16,8). A cell's centre in the layer's own coordinates is
(16*(x+y)+16, 8*(y-x)+8); add the layer node's position to get PositioningNode coordinates.
"""
import base64
import json
import os
import re
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GODOT_PROJECT = os.path.join(ROOT, "godot")
GODOT = os.environ.get("GODOT", "/Applications/Godot.app/Contents/MacOS/Godot")
EX, EY = (16, -8), (16, 8)


def fmt(v):
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


class Scene:
    def __init__(self, path):
        self.path = os.path.abspath(path)
        self.text = open(self.path).read()

    @property
    def res(self):
        return "res://" + os.path.relpath(self.path, GODOT_PROJECT)

    def save(self):
        open(self.path, "w").write(self.text)

    # ---------------------------------------------------------------- nodes
    def _node(self, name):
        """(start, end) of the node block [node name="name" ...] up to the next section."""
        m = re.search(r'^\[node name="%s"[^\n]*\n' % re.escape(name), self.text, re.M)
        if not m:
            raise KeyError(name)
        nxt = re.search(r"^\[", self.text[m.end():], re.M)
        return m.start(), m.end() + (nxt.start() if nxt else len(self.text) - m.end())

    def prop(self, name, key):
        a, b = self._node(name)
        m = re.search(r"^%s = (.*)$" % key, self.text[a:b], re.M)
        return m.group(1) if m else None

    def set_prop(self, name, key, value):
        a, b = self._node(name)
        block = self.text[a:b]
        line = f"{key} = {value}"
        if re.search(r"^%s = " % key, block, re.M):
            block = re.sub(r"^%s = .*$" % key, line, block, count=1, flags=re.M)
        else:
            head, rest = block.split("\n", 1)
            block = head + "\n" + line + "\n" + rest
        self.text = self.text[:a] + block + self.text[b:]

    def position(self, name):
        v = self.prop(name, "position")
        if v is None:
            return 0.0, 0.0
        x, y = re.match(r"Vector2\(([^,]+), ([^)]+)\)", v).groups()
        return float(x), float(y)

    def set_position(self, name, x, y):
        self.set_prop(name, "position", f"Vector2({fmt(x)}, {fmt(y)})")

    def move(self, name, dx=0, dy=0):
        """Move a node by whole (or fractional) floor tiles along map x / map y."""
        x, y = self.position(name)
        self.set_position(name, x + dx * EX[0] + dy * EY[0], y + dx * EX[1] + dy * EY[1])

    # ---------------------------------------------------------------- tiles
    def tiles(self, layer):
        """{(x, y): (source, atlas_x, atlas_y, alternative)}"""
        raw = base64.b64decode(re.match(r'PackedByteArray\("([^"]*)"\)', self.prop(layer, "tile_map_data")).group(1))
        cells = {}
        for i in range(2, len(raw), 12):
            x, y, src, ax, ay, alt = struct.unpack("<hhHHHH", raw[i:i + 12])
            cells[(x, y)] = (src, ax, ay, alt)
        return cells

    def set_tiles(self, layer, cells):
        raw = b"\x00\x00" + b"".join(struct.pack("<hhHHHH", x, y, *c) for (x, y), c in cells.items())
        self.set_prop(layer, "tile_map_data", 'PackedByteArray("%s")' % base64.b64encode(raw).decode())

    def cell_point(self, layer, x, y):
        """PositioningNode coordinates of map point (x, y); x.5 values are cell edges/corners."""
        lx, ly = self.position(layer)
        return 16 * (x + y) + 16 + lx, 8 * (y - x) + 8 + ly

    def show(self, layer="TileMapFloor"):
        cells = self.tiles(layer)
        xs = [c[0] for c in cells]
        ys = [c[1] for c in cells]
        print(f"{layer}: {len(cells)} cells, x {min(xs)}..{max(xs)}, cell = source:atlas_x,atlas_y")
        for y in range(min(ys), max(ys) + 1):
            row = []
            for x in range(min(xs), max(xs) + 1):
                c = cells.get((x, y))
                row.append(f"{c[0]}:{c[1]},{c[2]}" if c else ".")
            print(f"y{y:4d}  " + " ".join(f"{r:>7}" for r in row))

    # ---------------------------------------------------------------- walk area
    def bake_nav(self, outline=None, hide=(), show=()):
        """Save, rebake the NavigationPolygon in Godot (outline: list of (x, y) in
        PositioningNode coordinates, or None for the scene's own outline), write it back.
        hide, show: objects to treat as not in / in the room, whatever the scene says."""
        self.save()
        cmd = [GODOT, "--headless", "--path", GODOT_PROJECT, "-s", os.path.join(HERE, "bake_nav.gd"), "--", self.res]
        if outline:
            cmd.append(";".join(f"{x},{y}" for x, y in outline))
        if hide:
            cmd.append("hide=" + ",".join(hide))
        if show:
            cmd.append("show=" + ",".join(show))
        out = subprocess.run(cmd, capture_output=True, text=True).stdout
        line = next((l for l in out.splitlines() if l.startswith("NAV ")), None)
        if not line:
            raise SystemExit("bake failed:\n" + out)
        nav = json.loads(line[4:])
        verts = ", ".join(f"{fmt(x)}, {fmt(y)}" for x, y in nav["vertices"])
        polys = ", ".join("PackedInt32Array(%s)" % ", ".join(map(str, p)) for p in nav["polygons"])
        outs = ", ".join("PackedVector2Array(%s)" % ", ".join(f"{fmt(x)}, {fmt(y)}" for x, y in o)
                         for o in nav["outlines"])
        m = re.search(r'\[sub_resource type="NavigationPolygon"[^\n]*\n(.*?)(?=\n\[)', self.text, re.S)
        body = m.group(1)
        if not re.search(r"^vertices = ", body, re.M):   # never baked (only the outline)
            body = "vertices = \npolygons = \n" + body
        body = re.sub(r"^vertices = .*$", f"vertices = PackedVector2Array({verts})", body, flags=re.M)
        body = re.sub(r"^polygons = .*$", f"polygons = Array[PackedInt32Array]([{polys}])", body, flags=re.M)
        body = re.sub(r"^outlines = .*$", f"outlines = Array[PackedVector2Array]([{outs}])", body, flags=re.M)
        self.text = self.text[:m.start(1)] + body + self.text[m.end(1):]
        self.save()
        return nav


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    cmd, path = sys.argv[1], sys.argv[2]
    s = Scene(path)
    if cmd == "show":
        s.show(sys.argv[3] if len(sys.argv) > 3 else "TileMapFloor")
    elif cmd == "bake":
        nav = s.bake_nav()
        print(f"baked: {len(nav['polygons'])} polygons, {len(nav['vertices'])} vertices")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
