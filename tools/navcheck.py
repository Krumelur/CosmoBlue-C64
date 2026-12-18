"""Check that every object's walk target and every marker of a room is reachable from the room's
first marker (flood fill over the walk grid the build makes). Usage: navcheck.py <Room> [...]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
import build_game as bg

ROOT = os.path.join(os.path.dirname(__file__), "..")
SH = json.load(open(os.path.join(ROOT, "build", "gen", "shifts.json")))
for R in sys.argv[1:]:
    d = SH[R]
    j = bg.shift_json(json.load(open(os.path.join(ROOT, "build", "gen", R, f"s{d}", "base_room.json"))), d)
    W, H, CW, CH = bg.GRID_W, bg.GRID_H, bg.CELL_W, bg.CELL_H
    walk = [[any(bg.point_in_poly(x * CW + CW / 2, y * CH + CH / 2, p) for p in j["nav"]) for x in range(W)] for y in range(H)]

    def near(x, y):
        return min(((gx * CW + 4 - x) ** 2 + ((gy * CH + 2 - y) * 2) ** 2, gx, gy)
                   for gy in range(H) for gx in range(W) if walk[gy][gx])[1:]
    start = near(*list(j["markers"].values())[0])
    seen, todo = {start}, [start]
    while todo:
        x, y = todo.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                n = (x + dx, y + dy)
                if 0 <= n[0] < W and 0 <= n[1] < H and walk[n[1]][n[0]] and n not in seen:
                    seen.add(n); todo.append(n)
    print(R, "walkable cells", sum(map(sum, walk)), "reachable", len(seen))
    for k, (x, y) in j["markers"].items():
        c = near(x, y)
        print(f"  marker {k:28s} cell {c} in area {walk[int(y) // CH][int(x) // CW] if 0 <= int(y) // CH < H else '?'}  reachable {c in seen}")
    for o in j["objects"]:
        x, y = o.get("shape_center", o["origin"])
        c = near(x, y)
        print(f"  object {o['name']:28s} target {c} reachable {c in seen}")
