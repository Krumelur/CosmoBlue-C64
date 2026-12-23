"""Tests of the chapter codes (#10).

  code_test.py         make codetest: the format, on this computer (tools/chaptercode.py), for
                       the save points of the last build
  code_test.py vice    make codevicetest: the C64 program against the same rules, the input
                       screen, the page and the start from a code, in two VICEs one after the other (port
                       VICE_PORT). Screenshots build/cc_NN_tag.png
"""
import itertools
import json
import os
import random
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
import chaptercode as cc                               # noqa: E402

fails = 0


def check(what, ok):
    global fails
    fails += not ok
    print(f"{'ok  ' if ok else 'FAIL'}  {what}", flush=True)


def host():
    rnd = random.Random(64)
    with open(os.path.join(ROOT, "build", "gen", "savepoints.json")) as f:
        real = {p["num"]: p["options"] for p in json.load(f)}
    full = {n: cc.OPTION_BITS for n in range(1, 32)}      # every payload the format can hold
    # fixed for good: codes that players may have written down
    check("the code of chapter 2 is still CT5L 9HH2", cc.decode("CT5L 9HH2", real) == (1, 0))
    check("the code of chapter 3 is still CT5M MJ7T", cc.decode("CT5M MJ7T", real) == (2, 0))
    check("the code of the restored power is still CT5P YK2L", cc.decode("CT5P YK2L", real) == (3, 0))
    check("the same with the cleaning bot disabled is still CT63 DDLD", cc.decode("CT63 DDLD", real) == (3, 1))
    check("the same with the rubber ball taken too: " + cc.show(cc.encode(3, 3)), cc.decode(cc.encode(3, 3), real) == (3, 3))
    check("the code of the open science section is still CT5Q CLTD", cc.decode("CT5Q CLTD", real) == (4, 0))
    check("the same with the glass of cola is still CT64 QFD5", cc.decode("CT64 QFD5", real) == (4, 1))
    check("the code of the arrival on the Moon is still CT5R PML5", cc.decode("CT5R PML5", real) == (5, 0))
    check("the same with the glass of cola: " + cc.show(cc.encode(5, 1)), cc.decode(cc.encode(5, 1), real) == (5, 1))
    check("the code of the return to the station is still CT5T 2PDX", cc.decode("CT5T 2PDX", real) == (6, 0))
    check("a fixed code with options: 21, 4711 = " + cc.encode(21, 4711), cc.encode(21, 4711) == FIXED)

    codes = {cc.encode(n, o): (n, o) for n, k in real.items() for o in range(1 << k)}
    check(f"round trip of all {len(codes)} codes of the {len(real)} save points",
          all(cc.decode(c, real) == v for c, v in codes.items()))
    n = 0
    for p in full:
        for o in range(1 << cc.OPTION_BITS):
            n += cc.decode(cc.encode(p, o), full) == (p, o)
    check(f"round trip of all {31 << cc.OPTION_BITS} codes the format can hold", n == 31 << cc.OPTION_BITS)
    # linear code: the smallest number of different characters between any two codes is the
    # smallest number of digits that are not 0 in any code but the zero one
    least = min(sum(x != 0 for x in d) + sum(sum(m * x for m, x in zip(r, d)) % cc.P != 0 for r in cc.CHECK)
                for d in itertools.product(range(cc.P), repeat=4) if any(d))
    check(f"any two codes differ in at least {least} characters: up to {least - 1} wrong ones are always noticed",
          least == 5)

    def wrong(code, places):
        s = list(code)
        for i in places:
            s[i] = rnd.choice([c for c in cc.ALPHABET if c != s[i]])
        return "".join(s)
    bad = tried = 0
    for c in list(codes)[:2000] + [cc.encode(rnd.randint(1, 31), rnd.randrange(1 << 13)) for _ in range(500)]:
        for i in range(8):
            for x in cc.ALPHABET:
                if x != c[i]:
                    tried += 1
                    bad += cc.decode(c[:i] + x + c[i + 1:], full) is not None
    check(f"one wrong character: {bad} of {tried} accepted", bad == 0)
    bad = tried = 0
    for _ in range(20000):
        c = cc.encode(rnd.randint(1, 31), rnd.randrange(1 << 13))
        i = rnd.randrange(7)
        s = c[:i] + c[i + 1] + c[i] + c[i + 2:]
        tried += s != c
        bad += s != c and cc.decode(s, full) is not None
    check(f"two neighbours swapped: {bad} of {tried} accepted", bad == 0)
    n = 1000000
    rc = ["".join(rnd.choices(cc.ALPHABET, k=8)) for _ in range(n)]
    got = sum(cc.decode(c, real) is not None for c in rc)
    allp = sum(cc.decode(c, full) is not None for c in rc)
    check(f"random codes: {got} of {n} accepted (expected {len(codes)} in {cc.P ** 8:.1e}); "
          f"{allp} if every number and option were in use (about 1 in {n // max(allp, 1)})", got == 0 and allp < 20)


FIXED = "V65WLHV4"


def labels(path):
    out = {}
    for line in open(os.path.join(ROOT, path)):
        m = re.match(r"al ([0-9A-Fa-f]+) \.(\w+)", line)
        if m:
            out[m.group(2)] = int(m.group(1), 16)
    return out


def vice():
    from vicetest import Vice
    eng = labels("build/game.lbl")
    mgid = next(ln.split()[0] for ln in open(os.path.join(ROOT, "build/gen/minigames.txt")) if ln.split()[1] == "ChapterCode")
    prog = labels(f"build/gen/mg_{mgid}.lbl")
    with open(os.path.join(ROOT, "src/engine/main.s")) as f:           # zero page names of the engine
        for m in re.finditer(r"^(\w+)\s*=\s*\$([0-9a-f]{2})\b", f.read(), re.M):
            eng.setdefault(m.group(1), int(m.group(2), 16))
    prog.update(n=0xE0 + 14, i=0xE0 + 15, v=0x44, opt=0x4A)                         # chaptercode.s
    state = {}
    for line in open(os.path.join(ROOT, "build/gen/state.txt")):
        m = re.match(r"\$([0-9a-f]+) (?:flag|var) +\d+ (\w+)", line)
        if m:
            state[m.group(2)] = int(m.group(1), 16)
    gid = {ln.split()[1]: int(ln.split()[0]) for ln in open(os.path.join(ROOT, "scripts/object_ids.txt")) if ln[0] != "#"}
    own = {k: eng["OSTATE"] + n for k, n in gid.items()}
    FOUR = ["Kitchen/CoffeeMug", "Bedroom/ChuckThePlant1", "Bedroom/Badge", "Bathroom/Towel"]
    NINV, INV, CUR_ROOM, SNAP = eng["ninv"], 0x6600, eng["cur_room"], 0xBC00
    v = Vice("build/cosmoblue_codetest.crt")
    shots = 0

    def shot(tag):
        nonlocal shots
        shots += 1
        v.shot(f"build/cc_{shots:02d}_{tag}.png")

    def until(cond, what, t=25):
        end = time.time() + t
        while time.time() < end:
            try:
                if cond():
                    return check(what, True)
            except (OSError, ValueError, IndexError):
                pass
            time.sleep(0.2)
        shot("timeout")
        check(what, False)

    def running():                    # the program is in memory (its first code bytes)
        return v.peek(prog["loop"], 8) == code_loop
    data = open(os.path.join(ROOT, f"build/gen/mg_{mgid}.bin"), "rb").read()
    code_loop = list(data[prog["loop"] - 0x4000:prog["loop"] - 0x4000 + 8])

    def menu_enter():
        v.click(204, 33)
        until(running, "Enter Code opens the input screen")
        time.sleep(0.5)
        v.poke(HOOK, 0xBD, TAB & 255, TAB >> 8, 0x60)                 # lda TAB,x; rts
        v.poke(TAB, *[0xFF] * 8)
        v.poke(prog["kbd_read"], 0x20, HOOK & 255, HOOK >> 8)          # instead of lda $dc01

    HOOK, TAB = 0x5F00, 0x5F10
    GRID = "1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZ"                        # the buttons, 10 in a row
    KEYS = ["\x08\r......", "3WA4ZSE.", "5RD6CFTX", "7YG8BHUV", "9IJ0MKON", "+PL-.:@,", "#*;..=^/", "1<.2 .Q\x1b"]

    def key(ch):
        c = next(i for i, col in enumerate(KEYS) if ch in col)
        v.poke(TAB + c, 0xFF ^ 1 << KEYS[c].index(ch))
        time.sleep(0.08)
        v.poke(TAB + c, 0xFF)
        time.sleep(0.05)

    def pick(ch):                                                     # with the cursor
        k = GRID.index(ch)
        v.click((1 + k % 10 * 4) * 8 + 12, (9 + k // 10 * 4) * 8 + 12, settle=0.15)

    def entered():
        k = v.peek(prog["n"])[0]
        return "".join(map(chr, v.peek(prog["syms"], 8)[:k])) if k else ""

    in_flight = lambda: v.peek(0xD015)[0] == 0xFF and v.peek(0x4000, 4)[2:] == [0x78, 0xA9] and not running()  # noqa: E731

    time.sleep(3)
    v.fire()                                                          # load screen, intro
    time.sleep(2)
    v.fire()
    time.sleep(3)
    shot("menu")

    # --- input screen: joystick, wrong code, delete, back
    menu_enter()
    shot("enter")
    good = cc.encode(1)
    for ch in good[:-1]:
        pick(ch)
    check(f"picked with the joystick: {entered()}", entered() == good[:-1])
    shot("joystick")
    pick("X")
    time.sleep(0.3)
    shot("wrong")
    check("a wrong code is not accepted, the screen stays", running() and entered() == good[:-1] + "X")
    key("7")
    check("a ninth character is ignored", entered() == good[:-1] + "X")
    v.click(228, 180)                                                 # Delete
    check("Delete button", entered() == good[:-1])
    key("\x08")
    check("DEL key", entered() == good[:-2])
    key("O")
    pick("8")
    check("characters that no code has can be entered; the code is not valid", running() and entered() == good[:-2] + "O8")
    for _ in range(8):
        key("\x08")
    for part in (GRID[:7], GRID[7:14], GRID[14:21], GRID[21:28], GRID[28:35], GRID[35:]):
        for ch in part:
            key(ch)
        check(f"keys {part}: {entered()}", entered() == part)
        for _ in part:
            key("\x08")
    pick("0")
    pick("Z")
    check(f"first and last buttons: {entered()}", entered() == "0Z")
    v.click(292, 180)                                                 # Back
    until(lambda: not running(), "Back button")
    time.sleep(2)
    shot("back_in_menu")
    menu_enter()
    key("\x1b")
    until(lambda: not running(), "RUN/STOP goes back")
    time.sleep(2)

    # --- the right code by keyboard -> flight with four items, Retry, Give up, New Game
    menu_enter()
    for ch in good[:7]:
        key(ch)
    check(f"typed: {entered()}", entered() == good[:7])
    shot("keyboard")
    key(good[7])
    until(in_flight, "the right code starts the flight")
    time.sleep(1.5)
    shot("flight")
    check(f"introduction, no damage (page {v.peek(0x53)[0]})", v.peek(0x53)[0] == 0 and v.peek(0x48)[0] == 0)
    check("the four things belong to the player", [v.peek(own[k])[0] for k in FOUR] == [1] * 4)
    check(f"nothing else does; items in the bar: {v.peek(0x6D00 + NINV)[0]}",
          sum(b & 3 for b in v.peek(eng['OSTATE'], len(gid))) == 4 and v.peek(0x6D00 + NINV)[0] == 4)
    for _ in range(6):
        if v.peek(0x53)[0] < 0x80:
            v.fire()
            time.sleep(0.3)
    dialog = lambda: v.peek(0xD015)[0] == 3 and v.peek(0xD018)[0] & 0xFE == 8     # noqa: E731

    def crash():
        v.poke(0x48, 4)                                               # the next hit is the last
        v.mon("warp on")
        until(dialog, "dead: the dialog", 60)
        v.mon("warp off")
        time.sleep(1)
    crash()
    shot("death")
    v.click(80, v.peek(0x36)[0])
    until(in_flight, "Retry: the flight again")
    time.sleep(1)
    check("still four items", v.peek(0x6D00 + NINV)[0] == 4)
    crash()
    v.click(240, v.peek(0x36)[0])
    time.sleep(4)
    shot("give_up_menu")
    v.click(204, 62)                                                  # Start New Game
    time.sleep(4)
    shot("new_game")
    st = [state[k] for k in ("FLIGHT_STATUS", "SAVE_POINT", "SEEN_SpaceFlight")]
    check(f"New Game is clean: room {v.peek(CUR_ROOM)[0]}, {v.peek(NINV)[0]} items",
          v.peek(CUR_ROOM)[0] == 2 and v.peek(NINV)[0] == 0 and not any(v.peek(a)[0] for a in st)
          and not any(b & 3 for b in v.peek(eng["OSTATE"], len(gid))))

    for _ in range(12):                                               # the bedroom's introduction
        if v.peek(eng["topwin"])[0] == 2:
            v.fire()
            time.sleep(0.3)

    # --- the end of chapter 1: the page with the code, then the flight
    for k in ("MEMORY_CARD_IS_UPDATED", "HAS_USED_TOILET", "HAS_OPENED_GARAGE_DOOR", "HAS_ANNOUNCED_ELECTRICITY_BACK",
              "GARAGE_ELECTRICITY_BACK", "HAS_CHECKED_PHONE", "HAS_COMPLETED_TUTORIAL"):
        v.poke(state[k], 1)
    for i, k in enumerate(FOUR):
        v.poke(own[k], 1)
        v.poke(INV + i, items[k])
    v.poke(NINV, 4)
    with open(os.path.join(ROOT, "build/gen/shifts.json")) as f:
        shift = json.load(f)
    v.mon(f"> {eng['pend_marker']:04x} 00", f"> {eng['pend_room']:04x} {list(shift).index('Garage'):02x}")
    time.sleep(4)
    j = json.load(open(os.path.join(ROOT, f"build/gen/Garage/s{shift['Garage']}/base_room.json")))
    o = next(o for o in j["objects"] if o["name"] == "Teslol")
    x, y = o.get("shape_center", o["origin"])
    v.double(int(x), int(y) + shift["Garage"])
    time.sleep(6)
    shot("departure")
    v.fire()                                                          # two pages of text
    time.sleep(0.5)
    v.mon("> 02f0 10", timeout=0.02)
    time.sleep(0.1)
    v.mon("> 02f0 00", timeout=0.02)
    # ask quickly, so that the press comes before the page's wait is over
    want = " ".join(f"{b:02x}" for b in code_loop[:4])
    for _ in range(100):
        if want in v.mon(f"m {prog['loop']:04x} {prog['loop'] + 3:04x}", timeout=0.03):
            break
    v.mon("> 02f0 10", timeout=0.02)
    v.mon("> 02f0 00", timeout=0.02)
    left = v.peek(prog["i"])[0]
    check(f"fire pressed with {left} frames of the wait left: the page stays", 0 < left < 75 and running())
    time.sleep(2)
    shot("page")
    check(f"the page shows {entered()}", entered() == good)
    time.sleep(5)
    check("it waits", running())
    v.fire()
    until(in_flight, "then the flight")
    check("still four items", v.peek(0x6D00 + NINV)[0] == 4)
    v.quit()

    # a second VICE, after the first: the long run above slows the monitor down
    time.sleep(1)
    v = Vice("build/cosmoblue_codetest.crt")
    time.sleep(3)
    v.fire()
    time.sleep(2)
    v.fire()
    time.sleep(3)

    # --- a code that leads into a room; RUN/STOP there (test save point 31: the kitchen)
    menu_enter()
    for ch in cc.encode(31, 0b0111110010010):
        key(ch)
    until(lambda: v.peek(CUR_ROOM)[0] == list(shift).index("Kitchen") and v.peek(0xD015)[0] & 3 == 3 and not running(),
          "a code into a room")
    time.sleep(3)
    shot("kitchen")
    check(f"{v.peek(NINV)[0]} items: {v.peek(INV, 2)}", v.peek(INV, 2) == [items["Kitchen/CoffeeMug"], items["Bedroom/Badge"]] and v.peek(NINV)[0] == 2)
    rs = eng["read_stop"] + 5
    assert v.peek(rs, 3) == [0xAD, 0x01, 0xDC]
    v.poke(0x02F8, 0x7F)
    v.poke(rs + 1, 0xF8, 0x02)                                         # RUN/STOP pressed
    until(dialog, "RUN/STOP: the dialog")
    v.poke(0x02F8, 0xFF)
    time.sleep(0.5)
    shot("quit")
    v.click(240, v.peek(0x36)[0])                                      # No
    time.sleep(3)
    shot("kitchen_again")
    check("No: back in the kitchen with both items", v.peek(CUR_ROOM)[0] == list(shift).index("Kitchen") and v.peek(NINV)[0] == 2)
    v.poke(0x02F8, 0x7F)
    until(dialog, "RUN/STOP again")
    v.poke(0x02F8, 0xFF)
    time.sleep(0.5)
    v.click(80, v.peek(0x36)[0])                                       # Yes
    time.sleep(4)

    # --- the 6502 routines against tools/chaptercode.py, with test save point 31
    menu_enter()
    stub = 0x5F20

    def call(*code):
        """Run 6502 code, then hang; -> carry at its end."""
        end = stub + len(code) + 7
        v.poke(stub, *code, 0xA9, 0, 0x2A, 0x8D, 0x18, 0x5F, 0xEA, 0x4C, end & 255, end >> 8)
        v.poke(0x5F18, 0xFF)
        v.mon(f"r pc = {stub:04x}")                                   # ("g" can hang the monitor)
        for _ in range(10):                                           # the monitor may still be busy
            time.sleep(0.15)
            got = v.peek(0x5F18)
            if got and got[0] < 2:
                return got[0]
        raise SystemExit(f"no answer from the code at ${stub:04x}")
    jsr = lambda a: (0x20, a & 255, a >> 8)                            # noqa: E731
    syms = lambda: "".join(map(chr, v.peek(prog["syms"], 8)))   # noqa: E731
    rnd = random.Random(10)
    ok = 0
    cases = [(1, 0), (31, 8191), (1, 8191), (31, 0)] + [(rnd.randint(1, 31), rnd.randrange(8192)) for _ in range(12)]
    for p, opts in cases:
        v.poke(prog["opt"], opts & 255, opts >> 8)
        v.poke(prog["v"], p)
        call(*jsr(prog["enc_payload"]))
        ok += syms() == cc.encode(p, opts)
    check(f"encoder: {ok} of {len(cases)} payloads as in chaptercode.py", ok == len(cases))

    def put(code):
        v.poke(prog["syms"], *map(ord, code))
    bad = [good[:i] + cc.ALPHABET[(cc.ALPHABET.index(good[i]) + 5) % 23] + good[i + 1:] for i in range(8)]
    bad += [cc.encode(29), cc.encode(30), cc.encode(1, 1), cc.encode(1, 4096)]    # no such save point / option
    zero = "".join(cc.ALPHABET[m] for m in cc.MASK)                    # save point 0
    n = 0
    for c in bad + [zero]:
        put(c)
        n += call(*jsr(prog["decode"]))
    check(f"decoder: {n} of {len(bad) + 1} wrong codes accepted", n == 0)

    # options: state -> code -> state
    S = state
    base = v.peek(0x6E00, 0x100)

    def expect(o):
        """STATE after entering code (31, o), from a new game; items in the bar."""
        s = list(base)

        def put_(a, x):
            s[a - 0x6E00] = x
        for k in ("HAS_CHECKED_PHONE", "HAS_COMPLETED_TUTORIAL"):
            put_(S[k], 1)
        put_(S["MOON_DJ_STATUS"], 3)
        put_(S["SAVE_POINT"], 31)
        put_(own["Kitchen/CoffeeMug"], 1)
        put_(own["LivingRoom/ElectricWire"], 2)
        inv = [items["Kitchen/CoffeeMug"]]
        if o & 1:
            put_(S["HAS_USED_TOILET"], 1)
        if o & 2:
            put_(S["A38_STATUS"], 2)
        if o & 4:
            put_(S["A38_STATUS"], 3)
        k = "Bathroom/Towel" if o & 8 else "Bedroom/Badge"
        put_(own[k], 1)
        inv.append(items[k])
        if o & 16:
            put_(own["Bedroom/ChuckThePlant1"], 2)
        if o & 32:
            put_(S["VR_VISIT_COUNTER"], 7)
        if not o & 64:
            put_(S["SNACK_INDEX"], 3)
        for b in range(6):
            if o & 128 << b:
                put_(S["BOOKS_CHECKED"], b + 1)
        return s, inv
    ok = 0
    tests = [0, 0b1111110111011, 0b0000001000111, 0b0001111111101, 0b0111110010010]
    for o in tests:
        put(cc.encode(31, o))
        c = call(*jsr(prog["decode"]))
        s, inv = expect(o)
        same = c == 1 and v.peek(SNAP, 0x100) == s and v.peek(SNAP + 0x3E0, len(inv)) == inv \
            and v.peek(SNAP + 0x3F0)[0] == len(inv)
        ok += same
        if not same:
            print(f"      options {o:013b}: C={c}", [(hex(0x6E00 + i), a, b) for i, (a, b) in enumerate(zip(v.peek(SNAP, 0x100), s)) if a != b])
    check(f"options restored: {ok} of {len(tests)}", ok == len(tests))
    ok = 0
    # the other way round: a state -> its option bits
    sets = [({}, 0b0000001000000),
            ({"HAS_USED_TOILET": 1, "A38_STATUS": 3, "SNACK_INDEX": 5, "BOOKS_CHECKED": 2, "own:Bathroom/Towel": 1}, 0b0000110001111),
            ({"A38_STATUS": 4, "VR_VISIT_COUNTER": 2, "BOOKS_CHECKED": 6, "own:Bedroom/ChuckThePlant1": 2}, 0b1111111110010),
            ({"own:Bathroom/Towel": 2, "own:Bedroom/ChuckThePlant1": 1, "SNACK_INDEX": 3}, 0b0000000010000)]
    for pokes, o in sets:
        for a in range(0, 0x100, 32):
            v.poke(0x6E00 + a, *base[a:a + 32])
        for k, x in pokes.items():
            v.poke(own[k[4:]] if k.startswith("own:") else S[k], x)
        call(0xA9, 31, 0x85, prog["v"], 0xA2, 31, *jsr(prog["point_ptr"]), *jsr(prog["encode"]))
        ok += syms() == cc.encode(31, o)
        if syms() != cc.encode(31, o):
            print(f"      want {cc.encode(31, o)}, got {syms()} = {cc.decode(syms(), {31: 13})}, options {o}")
    check(f"options read from the state: {ok} of {len(sets)}", ok == len(sets))
    for a in range(0, 0x100, 32):
        v.poke(0x6E00 + a, *base[a:a + 32])

    v.quit()


# item numbers: the order in which the room scripts declare them
def item_numbers():
    import importlib
    sys.path.insert(0, os.path.join(ROOT, "scripts"))
    for m in ("home", "bedroom", "bathroom", "office", "garage"):
        importlib.import_module(m)
    from cbscript import GAME
    return {f"{i.room.name}/{i.obj}": i.id for i in GAME.items}


if __name__ == "__main__":
    if sys.argv[1:] == ["vice"]:
        items = item_numbers()
        vice()
    else:
        host()
    print(f"{fails} failed")
    sys.exit(fails > 0)
