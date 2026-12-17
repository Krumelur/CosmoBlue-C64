"""Helper for hand-drawing isometric boxes at C64 multicolor resolution.

Geometry (MC pixel coordinates): top apex at (apex, 0), left corner at (0, apex), right corner at
(w-1, w-1-apex), near corner at (near, ...). Faces: top, left (darker), front (lit).
"""


def iso_box(w, h, apex, near, top="f", left="c", front="f"):
    """Returns (grid, info). w = width in MC pixels incl. outline, h = rows.
    apex: column of the top apex; near: column of the near vertical edge."""
    g = [["."] * w for _ in range(h)]
    right = w - 1

    def ytop(c):            # top silhouette
        return apex - c if c <= apex else c - apex

    def efront(c):          # front edges of the top face
        return ytop(0) + c if c <= near else ytop(right) + (right - c)

    left_bottom0 = h - 1 - near          # outline column 0 ends here
    front_bottom_right = h - 1 - (right - near)

    def ybot(c):            # bottom silhouette
        return left_bottom0 + c if c <= near else (h - 1) - (c - near)

    for c in range(w):
        for y in range(ytop(c), min(h, ybot(c) + 1)):
            if y == ytop(c) or y == ybot(c) or c in (0, right) or (c == near and y >= efront(c)) or y == efront(c):
                ch = "0"
            elif y < efront(c):
                ch = top
            elif c < near:
                ch = left
                if len(left) == 2:          # two colours = checkerboard shading
                    ch = left[(c + y) & 1]
            else:
                ch = front
            g[y][c] = ch
    info = dict(ytop=ytop, efront=efront, ybot=ybot, right=right, front_bottom_right=front_bottom_right)
    return g, info


def save(g, path):
    with open(path, "w") as f:
        f.write("\n".join("".join(r) for r in g) + "\n")
    print("\n".join("".join(r) for r in g))
