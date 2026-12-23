"""Automated playthrough of the last part of the station (chapter 5, #64 to #67, #101) in VICE.

    make aftermoontest      (all four parts at once, less than two minutes, ports AM_PORT (6580) to 6583)
    .venv/bin/python tools/aftermoon_test.py loop|hat|galley|ending

Uses build/cosmoblue_aftermoon.crt (make aftermoon; build/gen must be from that build).
loop: teleporter room, aisle, VR deck, lost in the VR loop, Retry, the hat, which stays on this floor.
hat: through the VR rooms with the hat, the glitched pixel, the scanner, into the galley.
galley, ending: straight to the galley (the second one with the first half done), to the ending.
Screenshots build/am_<part>_NN_<tag>.png. Stops with an assert when a room, flag or the bar is wrong.
"""
import json, os, re, subprocess, sys, time
from vicetest import Vice
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GEN = ROOT + "/build/gen/"
ROOM, IN_TEXT, WALKING, INV = 0x50, 0x52, 0x40, 0x6600
SH = json.load(open(GEN + "shifts.json"))
STATE = {f[3]: int(f[0][1:], 16) for f in map(str.split, open(GEN + "state.txt")) if len(f) >= 4 and f[0][0] == "$"}
ITEMS = re.findall(r"tile_(\w+), \d+", open(GEN + "game_data.s").read())
OSTATE = int(re.search(r"object states at \$(\w+)", open(GEN + "state.txt").read())[1], 16)
OWNER = {f[1]: OSTATE + int(f[0]) for f in map(str.split, open(ROOT + "/scripts/object_ids.txt"))
         if len(f) == 2 and f[0].isdigit()}
A3, TP, VR, CC, OI, CG = ("MainAisleFloor3", "SpaceStationTeleporterRoom", "VRDeck", "ChompChampVR", "OrbitalInvadersVR",
                          "CrewGalleyRoom")
HIT = {(A3, "DoorToCrewGalleyRoom"): (116, 95), (A3, "BiometricScannerLocked"): (135, 92),
       (CC, "ExitButton"): (38, 75), (OI, "ExitButton"): (110, 62),     # the picture; the scene's shape is below it
       (CG, "Sandwich"): (270, 114)}


class Fast(Vice):
    """Vice with a shorter wait for the monitor's answer, and peek until it is there."""
    def mon(self, *cmds, timeout=0.08):
        return super().mon(*cmds, timeout=timeout)

    def peek(self, addr, n=1):
        for _ in range(50):
            got = super().peek(addr, n)
            if len(got) == n:
                return got
        raise AssertionError("no answer from the monitor")


class Game:
    CRT, SHOTS = "build/cosmoblue_aftermoon.crt", "am"          # tools/moon_test.py has others

    def __init__(self, part):
        self.part, self.n = part, 0
        self.v = Fast(self.CRT)
        time.sleep(2)                                   # the monitor answers nothing at first
        self.until(lambda: self.v.peek(IN_TEXT) == [1], "the first text", 20)

    def until(self, ok, what, t=15):
        end = time.time() + t
        while not ok():
            assert time.time() < end, "waited in vain for " + what
            time.sleep(0.2)

    def shot(self, tag):
        self.n += 1
        self.v.shot(f"build/{self.SHOTS}_{self.part}_{self.n:02d}_{tag}.png")

    def text(self):
        """Close the text, all pages; on the text window, where a click does nothing else."""
        if self.v.peek(IN_TEXT)[0]:
            self.v.cursor(160, 4)
            time.sleep(0.1)
        n = 0
        while self.v.peek(IN_TEXT)[0] and n < 40:
            for b in 0x10, 0:
                self.v.mon(f"> 02f0 {b:02x}", timeout=0.03)
                time.sleep(0.05)
            n += 1
        return n

    def at(self, obj):
        rn = list(SH)[self.v.peek(ROOM)[0]]
        if (rn, obj) in HIT:
            return HIT[rn, obj]
        j = json.load(open(f"{GEN}{rn}/s{SH[rn]}/base_room.json"))
        o = next(o for o in j["objects"] if o["name"] == obj)
        x, y = o.get("shape_center", o["origin"])
        return int(x), int(y) + SH[rn]

    def walk(self):
        time.sleep(0.4)
        self.until(lambda: not self.v.peek(WALKING)[0], "the end of the walk")
        time.sleep(0.3)

    def do(self, obj, use=None, tag=None, keep=False):
        """Click an object; use: None = look, "hand" or an item. keep: leave the text on the screen."""
        self.text()
        if use:
            k = 0 if use == "hand" else 1 + list(self.v.peek(INV, 12)).index(ITEMS.index(use))
            self.v.click(k * 24 + 12, 188)
            time.sleep(0.2)
        self.v.click(*self.at(obj))
        self.walk()
        if tag:
            self.shot(tag)
        return None if keep else self.text()

    def room(self, name, tag=None):
        want = list(SH).index(name)
        self.until(lambda: self.v.peek(ROOM)[0] == want, name)
        time.sleep(1.8)
        if tag:
            self.shot(tag)
        print(f"{self.part}: in {name}", flush=True)

    def check(self, **flags):
        got = {k: self.v.peek(STATE[k])[0] for k in flags}
        print(f"{self.part}: {got}", flush=True)
        assert got == flags, f"expected {flags}"

    def bar(self, *names):
        got = [ITEMS[i] for i in self.v.peek(INV, self.v.peek(0x5a)[0])]
        print(f"{self.part}: bar {got}", flush=True)
        assert sorted(got) == sorted(names), f"expected {names}"

    def lost(self):
        """Round the VR loop without the hat: the death dialog, then Retry."""
        self.do("VRDevice", "hand", keep=True); self.room(CC); self.text()
        self.do("Pixel", "hand"); self.bar("Badge", "Clip", "ZeroGummiesBag", "Crank", "Pixel")
        self.do("ExitButton", "hand", keep=True); self.room(OI); self.text()
        self.do("ExitButton", "hand", keep=True); self.room(CC, "deja_vu"); self.text()
        time.sleep(1.5)
        self.shot("lost_in_vr")
        self.v.click(80, self.v.peek(0x36)[0])          # Retry: the left button
        self.room(VR, "retry"); self.text()
        self.bar("Badge", "Clip", "ZeroGummiesBag", "Crank")


def loop(g):
    g.shot("back"); g.text()
    g.bar("Badge", "Clip", "ZeroGummiesBag", "Crank")
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3, "aisle"); g.text()
    g.do("DoorToSecurityLock", tag="stay_here")
    g.do("DoorToCrewGalleyRoom", tag="galley_locked")
    g.do("DoorToVRDeck", keep=True); g.room(VR, "vrdeck"); g.text()
    g.do("Terminal", tag="terminal")
    g.lost()
    g.do("VRDevice", "ZeroGummiesBag", tag="hat_text")
    g.shot("hat")
    g.check(PLAYER_WEARS_TIN_FOIL_HAT=1); g.bar("Badge", "Clip", "Crank")
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3, "hat_back_in_bar"); g.text()        # the hat stays on this floor
    g.check(PLAYER_WEARS_TIN_FOIL_HAT=0); g.bar("Badge", "Clip", "ZeroGummiesBag", "Crank")


def hat(g):
    g.text()
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3); g.text()
    g.do("DoorToVRDeck", keep=True); g.room(VR); g.text()
    g.do("VRDevice", "ZeroGummiesBag"); g.do("VRDevice", "hand", keep=True); g.room(CC, "chomp_hat"); g.text()
    g.do("Pixel", "hand", tag="pixel"); g.shot("pixel_gone")
    g.do("ExitButton", "hand", keep=True); g.room(OI, "invaders_hat"); g.text(); g.shot("invaders")
    g.do("ExitButton", "hand", keep=True); g.room(VR, "im_bag"); g.text(); g.shot("glitch_fixed")
    g.check(PLAYER_WEARS_TIN_FOIL_HAT=0, GLITCH_FIXED=1); g.bar("Badge", "Clip", "Crank", "Pixel")
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3); g.text()
    g.do("BiometricScannerLocked", "Pixel", tag="scanner"); g.shot("scanner_open")
    g.check(BIOMETRIC_SCANNER_UNLOCKED=1); g.bar("Badge", "Clip", "Crank")
    g.do("DoorToCrewGalleyRoom", keep=True); g.room(CG, "galley"); g.text()


def galley(g):
    g.text()
    g.v.poke(STATE["BIOMETRIC_SCANNER_UNLOCKED"], 1)
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3); g.text()
    g.do("DoorToCrewGalleyRoom", keep=True); g.room(CG, "galley"); g.text()
    g.do("DoorToMainAisleFloor3", tag="door_locked")
    g.do("StorageShelfWithPhone", "hand"); g.do("Cabinet", "hand", tag="manual"); g.shot("phone_gone")
    g.do("DoorToMainAisleFloor3", "FlipPhone", tag="call_too_early")
    g.do("RadioactiveWaste", "hand", tag="barrel")
    g.do("CoffeeMachine", "IconRadioactiveWaste", tag="funny_thought")
    g.do("CoffeeMachine", "Manual"); g.check(KNOWS_DIP_SWITCH_COMBO=0)
    g.do("CoffeeMachine", "Badge", tag="lid"); g.check(MACHINE_LID_OPEN=1)
    g.do("CoffeeMachine", "Clip"); g.check(GRINDER_DISABLED=0)
    g.do("CoffeeMachine", "Manual", tag="dip"); g.check(KNOWS_DIP_SWITCH_COMBO=1)


def ending(g):
    """The second half of the galley: starts with everything known and collected, and the lid open."""
    g.text()
    for f in ("BIOMETRIC_SCANNER_UNLOCKED", "SEEN_CrewGalleyRoom", "HAS_CHECKED_RADIOACTIVE_WASTE", "MACHINE_LID_OPEN",
              "HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE", "KNOWS_DIP_SWITCH_COMBO"):
        g.v.poke(STATE[f], 1)
    have = ["Badge", "Clip", "Crank", "FlipPhone", "Manual", "IconRadioactiveWaste"]
    g.v.poke(INV, *map(ITEMS.index, have)); g.v.poke(0x5a, len(have))
    for i in have[3:]:
        g.v.poke(OWNER["CrewGalleyRoom/" + i], 1)
    g.do("DoorToMainAisleFloor3", keep=True); g.room(A3); g.text()
    g.do("DoorToCrewGalleyRoom", keep=True); g.room(CG, "lid_open"); g.text()
    g.do("CoffeeMachine", "Clip"); g.shot("grinder_off"); g.check(GRINDER_DISABLED=1)
    g.do("PowerSupply", "Crank", tag="crank_not_yet"); g.check(POWER_SUPPLY_BROKEN=0)
    g.do("CoffeeMachine", "IconRadioactiveWaste"); g.shot("barrel_in"); g.check(BARREL_INSTALLED=1)
    for k in range(3):
        g.do("CoffeeMachine", "hand", tag=f"purge{k + 1}")
    g.shot("sandwich"); g.check(SANDWICH_EJECTED=1)
    g.do("Sandwich", "hand", tag="sandwich_taken"); g.bar("Badge", "Clip", "Crank", "FlipPhone", "Manual", "Sandwich")
    g.do("PowerSupply", "Crank", tag="broken"); g.shot("dark"); g.check(POWER_SUPPLY_BROKEN=1)
    g.do("DoorToMainAisleFloor3", "FlipPhone", keep=True)     # the last call, then the kitchen at home
    for _ in range(3):                                          # (tools/theend_test.py plays that)
        if g.v.peek(ROOM)[0] != list(SH).index("TheEndKitchen"):
            g.text()
            time.sleep(1)
    g.room("TheEndKitchen", "kitchen_at_home"); g.bar()


PARTS = {"loop": loop, "hat": hat, "galley": galley, "ending": ending}


if __name__ == "__main__":
    part = sys.argv[1]
    if part == "all":
        port = int(sys.argv[2])
        runs = [subprocess.Popen([sys.executable, __file__, p], env={**os.environ, "VICE_PORT": str(port + k)})
                for k, p in enumerate(PARTS)]
        sys.exit(max(abs(r.wait()) for r in runs))
    start, game = time.time(), Game(part)
    PARTS[part](game)
    game.v.quit()
    print(f"{part}: done, {time.time() - start:.0f} s")
