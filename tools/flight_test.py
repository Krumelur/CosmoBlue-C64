"""Test of the asteroid flight (#30) in VICE: `make flighttest` (build/cosmoblue_flighttest.crt:
starts in the flight, built with FLIGHT_DEBUG). Two VICEs run at the same time, on the ports
VICE_PORT (6540) and the next one:

  crash   introduction, steering, hits, death, Retry (without introduction), Give up
  win     flies by itself along the way the build has found (tools/spaceflight_gfx.py), without
          a hit; arrival, empty inventory; measures the frame time over the whole flight

Screenshots: build/fl_<test>_NN_tag.png.   flight_test.py [crash|win]: only this one.
"""
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
from vicetest import Vice                              # noqa: E402

CRT = "build/cosmoblue_flighttest.crt"
TIME, PASSED, HITS, STATE, SX, SY, TPAGE = 0x44, 0x47, 0x48, 0x49, 0x4c, 0x4e, 0x53
NINV = 0x5a                                            # engine (not during the flight)
DBGJOY = 0x2f0
fails = 0
T0 = time.time()


def labels(path):
    out = {}
    for line in open(os.path.join(ROOT, path)):
        _, a, n = line.split()
        out[n[1:]] = int(a, 16)
    return out


def check(what, ok):
    global fails
    fails += not ok
    print(f"{time.time() - T0:5.1f} s  {'ok  ' if ok else 'FAIL'}  {what}", flush=True)


class Test:
    def __init__(self, name, port):
        self.name, self.n = name, 0
        self.v = Vice(CRT, port=port)
        time.sleep(2)
        self.until(lambda: self.v.peek(0x4000, 4)[2:] == [0x78, 0xa9] and self.v.peek(0xd015)[0] == 0xff and self.v.peek(TPAGE)[0] in (0, 0xff), "the flight starts")

    def warp(self, on):
        self.warped = on
        self.v.mon("warp " + ("on" if on else "off"), timeout=0.05)

    def word(self, a):
        lo, hi = self.v.peek(a, 2)
        return lo | hi << 8

    def until(self, cond, what, t=40):
        end = time.time() + t
        while time.time() < end:
            try:
                ok = cond()
            except (OSError, ValueError, IndexError):      # the monitor is busy: again
                ok = False
            if ok:
                check(what, True)
                return True
            time.sleep(0.1 if self.warped else 0.05)       # the C64 stands while the monitor talks
        check(what, False)
        return False

    def read_intro(self):
        n = 0
        while self.v.peek(TPAGE)[0] < 0x80 and n < 6:
            self.v.fire()
            time.sleep(0.3)
            n += 1
        check(f"introduction read with {n} presses, the flight begins", self.word(TIME) > 0)

    def shot(self, tag):
        self.n += 1
        self.v.shot(f"build/fl_{self.name}_{self.n:02d}_{tag}.png")

    def joy(self, bits, sec=0.0):
        self.v.poke(DBGJOY, bits)
        time.sleep(sec)

    def text_row(self, row, scr=0xc400):
        return "".join(chr(c + 96) if 1 <= c <= 26 else chr(c) if 32 <= c < 96 else "?"
                       for c in self.v.peek(scr + row * 40, 40))


def crash(port):
    t = Test("crash", port)
    v = t.v
    time.sleep(0.5)
    t.shot("intro")
    check("introduction: " + t.text_row(0, 0xc000).strip(), v.peek(TPAGE)[0] == 0)
    check("the engine hums", v.peek(0x7a0c)[0] == 2)          # SFX_STATE: an effect plays
    for bits, want, what in ((5, (90, 40), "up left"), (10, (230, 160), "down right")):
        t.joy(bits, 3.0)
        x, y = v.peek(SX)[0], v.peek(SY)[0] - 56
        check(f"steering {what}: {x}, {y}", (x, y) == want)
    t.joy(0)
    t.shot("steering")
    check("nothing comes before the text is read", t.word(TIME) == 0 and v.peek(TPAGE)[0] == 0)
    t.read_intro()
    t.warp(True)
    t.until(lambda: v.peek(STATE)[0] >= 1, "past the first asteroid")
    t.warp(False)
    time.sleep(0.4)
    t.shot("memo")
    v.poke(SX, 160)
    v.poke(SY, 100 + 56)
    t.warp(True)
    t.until(lambda: t.word(TIME) >= 500, "before the first asteroid on the road")
    t.warp(False)
    t.until(lambda: v.peek(STATE)[0] >= 2, "evading")
    time.sleep(0.4)
    t.shot("evading")
    t.until(lambda: v.peek(HITS)[0] >= 1, "a hit")
    t.shot("hit")
    row = t.text_row(23).strip()
    check("display: " + row, row.endswith(f"amage: {25 * v.peek(HITS)[0]}%"))
    v.poke(HITS, 4)                                   # (the second flight takes all five)
    t.until(lambda: v.peek(STATE)[0] == 4, "dead after the fifth hit")
    t.shot("explosion")
    check("display: " + t.text_row(23).strip(), "100%" in t.text_row(23))
    t.until(lambda: v.peek(0xd015)[0] == 3 and v.peek(0xd018)[0] & 0xfe == 8, "the death dialog")
    time.sleep(0.5)
    t.shot("dialog")
    v.click(80, v.peek(0x36)[0])                      # Retry: the left button
    t.until(lambda: v.peek(0xd015)[0] == 0xff and v.peek(STATE)[0] == 2, "Retry: the flight, evading at once")
    time.sleep(0.4)
    t.shot("retry")
    check("Retry: no introduction, no damage", v.peek(TPAGE)[0] == 0xff and v.peek(HITS)[0] == 0)
    t.warp(True)
    t.until(lambda: v.peek(0xd015)[0] == 3 and v.peek(0xd018)[0] & 0xfe == 8, "dead again, by five hits")
    t.warp(False)
    time.sleep(0.5)
    v.click(240, v.peek(0x36)[0])                     # Give up: the right button
    time.sleep(4)
    t.shot("give_up_menu")
    v.quit()


def win(port):
    sym = labels("build/gen/mg_01.lbl")
    eng = labels("build/game.lbl")
    t = Test("win", port)
    v = t.v
    v.poke(sym["dbg_auto"], 1)
    check("autopilot on", v.peek(sym["dbg_auto"])[0] == 1)
    time.sleep(1.2)
    t.read_intro()
    t.warp(True)
    for passed in (12, 24, 36, 48, 58):
        t.until(lambda: v.peek(PASSED)[0] >= passed, f"{passed} asteroids passed, hits: {v.peek(HITS)[0]}")
        t.warp(False)
        t.shot(f"passed{passed}")
        t.warp(True)
    t.until(lambda: v.peek(STATE)[0] == 3, "arrived")
    t.warp(False)
    time.sleep(0.5)
    t.shot("arrived")
    check(f"no hit on the way ({v.peek(HITS)[0]})", v.peek(HITS)[0] == 0)
    check("display: " + t.text_row(23).strip(), "0 miles" in t.text_row(23))
    lines = v.peek(sym["dbg_max"], 2)
    lines = lines[0] | lines[1] << 8
    check(f"frame time: at most {lines} of 312 raster lines", 0 < lines < 312)
    check(f"at most {v.peek(sym['dbg_maxvn'])[0]} asteroid sprites", True)
    check(f"{v.peek(sym['dbg_late'])[0]} sprites set too late, {v.peek(sym['dbg_slip'])[0]} frames missed (last late: sprite {v.peek(sym['dbg_lhw'])[0]})",
          v.peek(sym["dbg_late"])[0] == 0 and v.peek(sym["dbg_slip"])[0] == 0)
    time.sleep(4.5)
    check("the last text waits", v.peek(STATE)[0] == 3 and v.peek(TPAGE)[0] < 0x80)
    for _ in range(2):
        v.fire()
        time.sleep(0.3)
    time.sleep(3)
    t.shot("chapter3_code")                           # the page with the code (#10), then the Hangar
    v.fire()
    time.sleep(3)
    t.shot("hangar")
    n = v.peek(NINV)[0]
    check(f"inventory: {n} items", n == 0)
    own = v.peek(eng["OSTATE"], 64)
    ids = [int(ln.split()[0]) for ln in open(os.path.join(ROOT, "scripts", "object_ids.txt"))
           if ln.split()[1:] in (["Kitchen/CoffeeMug"], ["Bedroom/ChuckThePlant1"], ["Bedroom/Badge"], ["Bathroom/Towel"])]
    check(f"owner of the items: {[own[i] & 3 for i in ids]} (2 = gone)", all(own[i] & 3 == 2 for i in ids))
    v.quit()


if __name__ == "__main__":
    port = int(os.environ.get("VICE_PORT", 6540))
    if len(sys.argv) > 1:
        {"crash": crash, "win": win}[sys.argv[1]](port)
        sys.exit(fails > 0)
    runs = [subprocess.Popen([sys.executable, __file__, name], stdout=subprocess.PIPE, text=True,
                             env=dict(os.environ, VICE_PORT=str(port + i)))
            for i, name in enumerate(("crash", "win"))]
    bad = 0
    try:
        for name, p in zip(("crash", "win"), runs):
            out = p.communicate()[0]
            print(f"--- {name}\n{out}", end="")
            bad += p.returncode != 0
    finally:                                          # stopped early: the two runs quit their VICE
        for p in runs:
            p.terminate()
    sys.exit(bad)
