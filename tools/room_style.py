"""Per-room conversion options (used by build_game.capture and convert_all).

wallshade=False  walls keep their flat colours (no light/shadow bands), as in the original
plainwalls=True  wall texture (stripes, panels) becomes the main wall colour
shade=False      no re-shading at all (walls, floor, object shadows): flat colours only
retile=...       replace floor tiles before rendering, "Layer:ax,ay>bx,by;...". Fixes tiles
                 that are wrong in the original scene data.
"""
MOON = {"wallshade": False}
STYLE = {
    "MoonPartyArea": MOON, "MoonSecretCave": MOON, "MoonSecretCave2": MOON,
    "MoonStorageTunnel": MOON, "MoonTeleporter": MOON,
    # a few floor cells use another atlas tile than the rest (a dark "crack" through the figure)
    "ChompChampVR": {"retile": "TileMapFloor:2,0>0,4"},
    "control_room": {"plainwalls": True},
    "OrbitalInvadersVR": {"shade": False, "retile": "TileMapFloor:4,0>3,4"},
}


def style(name):
    return STYLE.get(name, {})


def capture_args(name):
    s = style(name)
    return ["retile=" + s["retile"]] if "retile" in s else []


def mcstyle_args(name):
    s = style(name)
    a = ["--plainwalls"] if s.get("plainwalls") else []
    if s.get("shade") is False:
        a.append("--noshade")
    elif s.get("wallshade") is False:
        a.append("--flatwalls")
    return a
