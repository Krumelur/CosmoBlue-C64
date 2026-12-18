"""Test the script VM's game-state commands in VICE (#9): flags, variables (LET, ADD,
JMPV with = <> < >=), has()/taken() and the compound conditions ~, all_, any_.

    make vmtest            (after make; uses build/cosmoblue.crt, build/game.lbl)

Every case is a small script compiled with tools/cbscript.py, written to free RAM
together with a stub that calls vm_run, and started from the VICE monitor; the result
lands in a variable. The game itself is not played.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import cbscript                                       # noqa: E402
from cbscript import Script, Room, Has, Taken, all_, any_, COND_OBJ, COND_HAS  # noqa: E402
import state as S                                     # noqa: E402
from vicetest import Vice                             # noqa: E402

STUB, CODE = 0x7700, 0x7800      # free RAM ($7200-$BFFF), below the cartridge window

lbl = {}
for line in open(os.path.join(ROOT, "build", "game.lbl")):
    m = re.match(r"al ([0-9A-F]+) \.(\w+)", line)
    if m:
        lbl[m.group(2)] = int(m.group(1), 16)
FLAGS, VARS, OSTATE, VM_RUN = lbl["FLAGS"], lbl["VARS"], lbl["OSTATE"], lbl["vm_run"]
gid = {}
for line in open(os.path.join(ROOT, "scripts", "object_ids.txt")):
    if not line.startswith("#") and line.strip():
        n, key = line.split()
        gid[key] = int(n)
WIRE = gid["LivingRoom/ElectricWire"]

R = S.SNACK_INDEX               # result register of every case: 1 = then, 2 = else
ROOM = Room("VmTest", "")


def assemble(s):
    """Script code -> bytes at CODE (labels resolved; conditions as in build_game)."""
    addr, labels = CODE, {}
    for kind, v in s.code:
        if kind == "label":
            labels[v] = addr
        else:
            addr += 1 if kind == "b" else 2
    out = []
    for kind, v in s.code:
        if kind == "b":
            out.append(v & 0xFF)
        elif kind == "w":
            a = labels[v]
            out += [a & 0xFF, a >> 8]
        elif kind == "cond":
            if isinstance(v, Taken):
                w = COND_OBJ | gid[f"{v.room}/{v.obj}"]
            elif isinstance(v, Has):
                w = COND_HAS | gid[f"{v.room}/{v.obj}"]
            else:
                w = v.num
            out += [w & 0xFF, w >> 8]
    return out


def if_script(cond):
    s = Script(ROOM, f"t{len(cases)}")
    with s.if_(cond) as i:
        s.let(R, 1)
    with i.else_():
        s.let(R, 2)
    s.end()
    return s


cases = []      # (name, setup pokes [(addr, val)], script, var to check, expected)


def case(name, setup, cond, expect):
    cases.append((name, setup, if_script(cond), R, 1 if expect else 2))


A38 = S.A38_STATUS
for val in range(5):
    st = [(VARS + A38.num, val)]
    name = A38.values[val]
    case(f"A38={name} == CREATED", st, A38 == "CREATED", val == 2)
    case(f"A38={name} != CREATED", st, A38 != "CREATED", val != 2)
    case(f"A38={name} < CREATED", st, A38 < "CREATED", val < 2)
    case(f"A38={name} >= CREATED", st, A38 >= "CREATED", val >= 2)
    case(f"A38={name} > CREATED", st, A38 > "CREATED", val > 2)
    case(f"A38={name} <= CREATED", st, A38 <= "CREATED", val <= 2)
    case(f"A38={name} not(== CREATED)", st, ~(A38 == "CREATED"), val != 2)

T, P = S.HAS_COMPLETED_TUTORIAL, S.HAS_CHECKED_PHONE
for t in (0, 1):
    for p in (0, 1):
        st = [(FLAGS + T.num, t), (FLAGS + P.num, p)]
        case(f"T={t} P={p} T", st, T, t)
        case(f"T={t} P={p} ~T", st, ~T, not t)
        case(f"T={t} P={p} all(T,P)", st, all_(T, P), t and p)
        case(f"T={t} P={p} any(T,P)", st, any_(T, P), t or p)
        case(f"T={t} P={p} ~all(T,~P)", st, ~all_(T, ~P), not (t and not p))
        case(f"T={t} P={p} any(all(T,P),~T)", st, any_(all_(T, P), ~T), (t and p) or not t)
        case(f"T={t} P={p} all(T, A38>=1)", st + [(VARS + A38.num, 1)], all_(T, A38 >= 1), t)

for owner in range(3):
    st = [(OSTATE + WIRE, owner)]
    case(f"wire owner {owner} has", st, Has("LivingRoom", "ElectricWire"), owner == 1)
    case(f"wire owner {owner} taken", st, Taken("LivingRoom", "ElectricWire"), owner != 0)
    case(f"wire owner {owner} ~has", st, ~Has("LivingRoom", "ElectricWire"), owner != 1)

# LET / ADD / INC / DEC (wrap around)
B = S.BOOKS_CHECKED
for name, ops, expect in [("let 7", [("let", 7)], 7),
                          ("let 7, inc", [("let", 7), ("inc",)], 8),
                          ("let 0, dec", [("let", 0), ("dec",)], 255),
                          ("let 250, add 10", [("let", 250), ("add", 10)], 4),
                          ("let 9, add -3", [("let", 9), ("add", -3)], 6)]:
    s = Script(ROOM, f"t{len(cases)}")
    for op in ops:
        getattr(s, op[0])(B, *op[1:])
    s.end()
    cases.append((name, [], s, B, expect))
# SET / CLR
for name, op, expect in [("set", "set", 1), ("clr", "clr", 0)]:
    s = Script(ROOM, f"t{len(cases)}")
    getattr(s, op)(S.HAS_USED_TOILET)
    s.end()
    cases.append((name, [(FLAGS + S.HAS_USED_TOILET.num, 1 - expect)], s, S.HAS_USED_TOILET, expect))

v = Vice("build/cosmoblue.crt", warp=True)
v.wait(2)
v.fire()                       # load screen (#17)
v.wait(2)
v.fire()                       # intro (#20)
v.wait(2)
v.fire()                       # main menu (#17): "Start New Game"
v.wait(2)
# stub: JSR vm_run with sp = CODE, then loop here
v.poke(STUB, 0xA9, CODE & 0xFF, 0x85, lbl.get("sp", 0x12),
       0xA9, CODE >> 8, 0x85, lbl.get("sp", 0x12) + 1,
       0x20, VM_RUN & 0xFF, VM_RUN >> 8,
       0x4C, (STUB + 11) & 0xFF, (STUB + 11) >> 8)
fails = 0
# start values (var_init): REACTOR2 starts with Chuck 2, the others at 0
for var in (S.REACTOR1, S.REACTOR2, S.A38_STATUS):
    got, want = v.peek(VARS + var.num)[0], var.start
    fails += got != want
    print(f"{'ok  ' if got == want else 'FAIL'} start {var.name}: {got} (want {want})")
for name, setup, s, var, expect in cases:
    code = assemble(s)
    pokes = [f"> {CODE:04x} " + " ".join(f"{b:02x}" for b in code)]
    for a, val in setup:
        pokes.append(f"> {a:04x} {val:02x}")
    is_flag = isinstance(var, cbscript.Flag)
    res = (FLAGS if is_flag else VARS) + var.num
    pokes.append(f"> {res:04x} {0x55:02x}")
    v.mon(*pokes, f"g {STUB:04x}")
    v.wait(0.1)
    got = v.peek(res)[0]
    ok = got == expect
    fails += not ok
    print(f"{'ok  ' if ok else 'FAIL'} {name}: {got} (want {expect})")
v.quit()
print(f"{fails} failed, {len(cases) + 3 - fails} passed")
sys.exit(1 if fails else 0)
