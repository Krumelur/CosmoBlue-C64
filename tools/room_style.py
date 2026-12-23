"""Per-room colour options for the multicolor conversion (mcstyle.py).

Changes to a room's content (tiles, object positions, walk area) are not made here but in
the scene itself in godot/ (see tools/tscn.py and CLAUDE.md).

wallshade=False  walls keep their flat colours (no light/shadow bands), as in the original
plainwalls=True  wall texture (stripes, panels) becomes the main wall colour
thinlines=True   double tile outlines (2 px) on the floor become single ones (VR rooms)
shade=False      no re-shading at all (walls, floor, object shadows): flat colours only
"""
MOON = {"wallshade": False}
STYLE = {
    "MoonPartyArea": MOON, "MoonSecretCave": MOON, "MoonSecretCave1": MOON, "MoonSecretCave2": MOON,
    "MoonStorageTunnel": MOON, "MoonTeleporter": MOON,
    "control_room": {"plainwalls": True},
    "ChompChampVR": {"thinlines": True},
    "OrbitalInvadersVR": {"shade": False, "thinlines": True},
}


def style(name):
    return STYLE.get(name, {})


def mcstyle_args(name):
    s = style(name)
    a = ["--plainwalls"] if s.get("plainwalls") else []
    if s.get("thinlines"):
        a.append("--thinlines")
    if s.get("shade") is False:
        a.append("--noshade")
    elif s.get("wallshade") is False:
        a.append("--flatwalls")
    return a
