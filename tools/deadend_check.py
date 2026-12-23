"""Dead end check of the station (chapter 3): can a player get stuck on the way to the Moon?

    make deadends        (or: .venv/bin/python tools/deadend_check.py [size of the bar, default 12])

Translates the compiled room scripts (not a model of them) to C (search: tools/deadend_check.c), compiles
it with cc and runs every order of actions (a few seconds). Exit code 0 = no dead end.

Start: the four states of save point 3 ("Power restored"), a bottleneck: before it nobody gets off
floor 1. End: the teleporter's trip to the Moon (OP_GOROOM MoonTeleporter, "Moon, here I come!"). A state is every flag and
variable that a condition reads, the owner of every item and, while the icicle or the magazine from the
shelf is in the bar, the room the player is in (they change when rooms are entered or left); otherwise
all open rooms can be walked to freely. Mini-games (bot terminal, Space-Wrex, calibration) can be won at any
time in their rooms; the calibration can be lost too. Left out, because they only choose texts: SEEN_*,
READ_ABOUT_KINAMO_CHEAT_CODE, KINAMO_MAINFRAME_STATUS, VACUUMBOT_MODE and _CODE_STATUS, the hiscore; the six
snacks before the gummies are already out.

Checked: the Moon stays in reach from every state; a "My pockets are full." leaves no half change.
Printed: what can differ once the security lock is open (save point 4) and at the teleport.

From the arrival on the Moon to the ending: tools/deadend_moon.py.

New rooms or commands: add them to LOCS / F1, OPEN and the moves; an unknown command or flag stops with
an assert.
"""
import os, subprocess, sys, tempfile
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path[:0] = [ROOT + "/tools", ROOT + "/scripts"]
import cbscript as C
import home, bedroom, bathroom, station1 as s1, station2 as s2, station3 as s3, state as S
CAP = int(sys.argv[1]) if len(sys.argv) > 1 else 12
R = C.GAME.rooms if not isinstance(C.GAME.rooms, dict) else C.GAME.rooms.values()
R = {r.name: r for r in R}
F1 = ["Hangar", "Aisle1", "WasteProcessing", "UnfinishedRoom", "PersonalPod", "MainAisleFloor1", "ControlRoom", "PowerCore"]
LOCS = ["MainAisleFloor2", "MessHall", "MedicalBay", "RecreationRoom", "Dormitory", "CrewBathroom", "MasterCabin",
        "Reception", "SecurityLock", "MainAisleFloor3", "SpaceStationTeleporterRoom", "Floor1"]
ROOMS = LOCS[:-1] + F1
IGNORE = {n for n in C.GAME.flags if n.startswith("SEEN_")} | {"READ_ABOUT_KINAMO_CHEAT_CODE", "POWER_CODE_SHOWN", "SCIENCE_CODE_SHOWN",
                                                                       "RETURN_CODE_SHOWN"}
IGNVAR = {"SNACK_INDEX", "KINAMO_MAINFRAME_STATUS", "VACUUMBOT_MODE", "VACUUMBOT_CODE_STATUS", "SAVE_POINT"}
VCONST = {"SNACK_INDEX": 6, "SAVE_POINT": 3, "VACUUMBOT_CODE_STATUS": 0}
VBITS = {"A38_STATUS": 3, "BOOKS_CHECKED": 3, "ICICLE_MELT_COUNT": 2, "SPACE_STATION_TELEPORTER_STATUS": 2}
NEVER = {"MOON_HAS_FOUND_NOTE", "BIOMETRIC_SCANNER_UNLOCKED"}       # set after the Moon only
NO_ITEM = {"Pixel"}                                                 # from there too
ITEMS = [i for i in C.GAME.items if i.name not in {"Badge", "Towel"} | NO_ITEM]     # these two never leave the bar
FN = {f.num: n for n, f in C.GAME.flags.items()}
VN = {v.num: n for n, v in C.GAME.vars.items()}
NI, KEY, FB, VB = {}, {}, {}, {}
used_f, used_i = set(), {"Badge", "Towel"}
SIZE = {C.OP_END: 1, C.OP_SAY: 2, C.OP_SAYQ: 2, C.OP_SFX: 2, C.OP_ACTIVE: 2, C.OP_SET: 2, C.OP_CLR: 2, C.OP_LET: 3, C.OP_ADD: 3,
        C.OP_JMP: 2, C.OP_JMPF: 3, C.OP_JMPNF: 3, C.OP_JMPV: 5, C.OP_GIVE: 2, C.OP_TAKE: 2, C.OP_DEFAULT: 1, C.OP_ACT: 1,
        C.OP_GOROOM: 3, C.OP_MINIGAME: 3, C.OP_DIE: 4, C.OP_BUSY: 5, C.OP_MENU: 1, C.OP_SHAKE: 2}
def ops(s):
    pc, c = 0, s.code
    while pc < len(c):
        k, x = c[pc]
        if k == "label": yield "label", x, []; pc += 1; continue
        assert k == "b" and x in SIZE, (k, x)
        yield "op", x, [v for _, v in c[pc + 1:pc + SIZE[x]]]; pc += SIZE[x]
EVENTS = [(rn, ev, a, b, s) for rn in ROOMS for ev, a, b, s in R[rn].events
          if ev in (C.EV_ENTER, C.EV_ARRIVE, C.EV_INTERACT, C.EV_USE)]
for rn, ev, a, b, s in EVENTS:
    if ev == C.EV_USE and a != "*": used_i.add(a)
    for k, x, p in ops(s):
        if k == "op" and x in (C.OP_JMPF, C.OP_JMPNF) and isinstance(p[0], C.Flag): used_f.add(p[0].name)
        if k == "op" and x in (C.OP_GIVE, C.OP_TAKE): used_i.add(p[0])
for r in ROOMS:
    for m, c in R[r].vis.values():
        if isinstance(c, C.Flag): used_f.add(c.name)
used_f |= {"WON_NASA_MEDAL", "SECURITY_DOOR_OPEN", "TELEPORTED"}; used_f -= IGNORE | NEVER   # TELEPORTED: only here
ITEMS = [i for i in ITEMS if i.name in used_i]
CONSTF = {f.name for f in s1.POWER_RESTORED.change.flags}
for n in sorted(used_f - CONSTF): FB[n] = len(FB)
pos = 0
for i in ITEMS:
    NI[i.name] = len(NI); KEY[i.room.name, i.obj] = i.name
KEY.update({(i.room.name, i.obj): i.name for i in C.GAME.items if i.name in ("Badge", "Towel")})
pos = 2 * len(NI)
for v, n in VBITS.items(): VB[v] = (pos, (1 << n) - 1); pos += n
LOCPOS = pos; assert pos + 4 <= 64 and len(FB) <= 32, (pos, len(FB))
own = lambda n: f"(o>>{2 * NI[n]}&3)" if n in NI else "0" if n in NO_ITEM else "1"
var = lambda v: str(VCONST[v]) if v in VCONST else f"(o>>{VB[v][0]}&{VB[v][1]})" if v in VB else "0"
flg = lambda n: f"(f>>{FB[n]}&1)" if n in FB else "1" if n in CONSTF else "0"
def cond(c):
    if isinstance(c, C.Flag): return flg(c.name)
    n = KEY[c.room, c.obj]
    return f"({own(n)}!=0)" if isinstance(c, C.Taken) else f"({own(n)}==1)"
setv = lambda v, e: f"o=(o&~({VB[v][1]}ull<<{VB[v][0]}))|((u64)(({e})&{VB[v][1]})<<{VB[v][0]});"
setown = lambda n, k: f"o=(o&~(3ull<<{2 * NI[n]}))|({k}ull<<{2 * NI[n]});"
out = []; w = out.append
w("""#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
typedef uint64_t u64; typedef uint32_t u32; typedef struct {u64 o; u32 f; u32 g;} St;""")
w(f"#define CAP {CAP}\n#define NI {len(NI)}\n#define LP {LOCPOS}\n#define ANY 15")
w("#define ODD 0x%xull" % sum(1 << 2 * i for i in range(len(NI))))
w("static inline int held(u64 o){return 2+__builtin_popcountll(o&~(o>>1)&ODD);} /* badge, towel; owner 1 */")
w("static int full,dflt; static u64 O; static u32 F;")
for n, (rn, ev, a, b, s) in enumerate(EVENTS):
    w(f"static void h{n}(void){{u64 o=O;u32 f=F; /* {rn} {ev} {a} {b} */")
    lab = {}
    for k, x, p in ops(s):
        L = lambda q: lab.setdefault(q, f"L{len(lab)}")
        if k == "label": w(f"{L(x)}:;"); continue
        if x == C.OP_GOROOM and p[0] == "MoonTeleporter": w(f"f|=1u<<{FB['TELEPORTED']};goto done;")
        elif x == C.OP_END or x in (C.OP_GOROOM, C.OP_MINIGAME): w("goto done;")
        elif x == C.OP_DIE: w("return;")               # Retry: as on entering the room (or earlier)
        elif x in (C.OP_SET, C.OP_CLR):
            m = FN[p[0]]
            if m in FB: w(f"f{'|=' if x == C.OP_SET else '&=~'}(1u<<{FB[m]});")
            else: assert m in IGNORE or m in CONSTF or m in NEVER and rn == "MainAisleFloor3" and a == "Pixel" or m not in used_f | NEVER, m
        elif x in (C.OP_LET, C.OP_ADD):
            m = VN[p[0]]
            if m in VB: w(setv(m, p[1] if x == C.OP_LET else f"{var(m)}+{p[1]}"))
            else: assert m in IGNVAR or m == "BOOKS_CHECKED", m
        elif x == C.OP_JMP: w(f"goto {L(p[0])};")
        elif x == C.OP_JMPF: w(f"if({cond(p[0])})goto {L(p[1])};")
        elif x == C.OP_JMPNF: w(f"if(!{cond(p[0])})goto {L(p[1])};")
        elif x == C.OP_JMPV:
            m = VN[p[0]]; assert m in VB or m in VCONST or m in IGNVAR, m
            w(f"if(!({var(m)}{ {C.CMP_EQ: '==', C.CMP_NE: '!=', C.CMP_LT: '<', C.CMP_GE: '>='}[p[1]]}{p[2]}))goto {L(p[3])};")
        elif x == C.OP_GIVE:
            if p[0] in NI: w(f"if({own(p[0])}!=1){{if(held(o)>=CAP){{full=1;goto done;}}{setown(p[0], 1)}}}")
        elif x == C.OP_TAKE: w(setown(p[0], 2) if p[0] not in NO_ITEM else "")
        elif x == C.OP_DEFAULT: w("dflt=1;")
    w("done:O=o;F=f;}")
idx = {(rn, ev, a, b): n for n, (rn, ev, a, b, s) in enumerate(EVENTS)}
loc = lambda rn: LOCS.index("Floor1" if rn in F1 else rn)
def enter(rn):
    n = idx.get((rn, C.EV_ENTER, "*", "*")); return f"h{n}();" if n is not None else ""
BASE = "O=o;F=f;full=dflt=0;"
w(f"#define TELE(f) (f>>{FB['TELEPORTED']}&1)")
w("""static int H1,H2; static char*NAME[400];
static inline u64 fix(u64 o,int r){return (o&~(15ull<<LP))|((u64)((HOLD(o))?r:ANY)<<LP);}""".replace("HOLD(o)", f"{own('Icicle')}==1||{own('UninterestingMagazine')}==1"))
w("static int next(u64 o,u32 f,St*S,int*half){int l=o>>LP&15,n=0; if(TELE(f))return 0;\n#define PUT(a,r) {O=fix(O,r); if(O!=o||F!=f){if(full)half[a]++; S[n].o=O;S[n].f=F;S[n++].g=a;}}")
names = []
def act(name, guard, body, r):
    w(f"if({guard}){{{BASE}{body} PUT({len(names)},{loc(r)})}}"); names.append(name)
cabin = "(" + flg("CABIN_UNLOCKED") + ")"; lock = f"({var('A38_STATUS')}==4)"
A3, TP = "MainAisleFloor3", "SpaceStationTeleporterRoom"
door, status = flg("SECURITY_DOOR_OPEN"), var("SPACE_STATION_TELEPORTER_STATUS")
OPEN = {"MasterCabin": cabin, "SecurityLock": lock, A3: door, TP: door}
for n, (rn, ev, a, b, s) in enumerate(EVENTS):
    here = f"(l=={loc(rn)}||(l==ANY&&{OPEN.get(rn, '1')}))"
    o_ = b if ev == C.EV_USE else a
    if ev == C.EV_ENTER: 
        if rn in F1: act(f"{rn}: enter", here, f"h{n}();", rn)
        else: act(f"{rn}: enter", f"l==ANY&&{OPEN.get(rn, '1')}", f"h{n}();", rn)
        continue
    if ev == C.EV_ARRIVE: continue                    # doors: the moves below
    if o_ in ("ElevatorButtonUp", "ElevatorButtonDown") and ev == C.EV_INTERACT: continue
    g = here
    if o_ in R[rn].vis:
        m, c = R[rn].vis[o_]; g += f"&&{'' if m == 'when' else '!'}{cond(c)}"
    if o_ in R[rn].far: g += "&&" + flg("SECRETARY_DISTRACTED")
    if ev == C.EV_USE and a != "*": g += f"&&{own(a)}==1"
    act(f"{rn}: {a}" + (f" on {b}" if ev == C.EV_USE else ""), g, f"h{n}();", rn)
act("bot terminal solved", f"l=={loc('ControlRoom')}||l==ANY", f"F|=1u<<{FB['VACUUMBOT_DISABLED']};", "ControlRoom")
act("Space-Wrex won", f"l=={loc('RecreationRoom')}||l==ANY", f"F|=1u<<{FB['WON_NASA_MEDAL']};{enter('RecreationRoom')}", "RecreationRoom")
at_console = f"(l=={loc(TP)}||(l==ANY&&{door}))&&{status}!=2"
for what, k in ("lost", 1), ("won", 2):
    act("calibration " + what, at_console, "{u64 o=O;" + setv("SPACE_STATION_TELEPORTER_STATUS", k) + "O=o;}" + enter(TP), TP)
A2 = "MainAisleFloor2"
for rn in LOCS[1:7]:                                   # moves with the icicle or the magazine in the bar
    act(f"{A2} -> {rn}", f"l=={loc(A2)}&&{OPEN.get(rn, '1')}", enter(rn), rn)
    leave = f"h{idx['RecreationRoom', C.EV_ARRIVE, 'DoorToMainAisleFloor2', '*']}();" if rn == "RecreationRoom" else ""
    act(f"{rn} -> {A2}", f"l=={loc(rn)}", leave + enter(A2), A2)
act(f"{A2} -> Reception", f"l=={loc(A2)}", enter("Reception"), "Reception")
act(f"Reception -> {A2}", f"l=={loc('Reception')}", enter(A2), A2)
act("Reception -> SecurityLock", f"l=={loc('Reception')}&&{lock}", enter("SecurityLock"), "SecurityLock")
act("SecurityLock -> Reception", f"l=={loc('SecurityLock')}", enter("Reception"), "Reception")
for a, b, g in ("SecurityLock", A3, door), (A3, "SecurityLock", "1"), (A3, TP, "1"), (TP, A3, "1"):
    act(f"{a} -> {b}", f"l=={loc(a)}&&{g}", enter(b), b)
act(f"{A2} -> Floor1", f"l=={loc(A2)}", f"h{idx[A2, C.EV_INTERACT, 'ElevatorButtonDown', '*']}();" + enter("MainAisleFloor1"), "MainAisleFloor1")
act(f"Floor1 -> {A2}", f"l=={loc('MainAisleFloor1')}", enter(A2), A2)
w("return n;}")
w("static const char*AN[]={" + ",".join('"%s"' % n for n in names) + "};\n#define NA %d" % len(names))
w("static const char*IN[]={" + ",".join('"%s"' % n for n in NI) + "};static const char*FNm[]={" + ",".join('"%s"' % n for n in FB) + "};\n#define NF %d" % len(FB))
start = []
for bits in range(4):
    o = 15 << LOCPOS; f = 0
    o |= 1 << 2 * NI["CoffeeMug"] | 2 << 2 * NI["ChuckThePlant1"] | 2 << 2 * NI["ChuckThePlant3"]
    if bits & 1: f |= 1 << FB["VACUUMBOT_DISABLED"]
    if bits & 2: f |= 1 << FB["FOUND_RUBBER_BALL"]; o |= 1 << 2 * NI["RubberBall"]
    start.append((o, f))
w("static St START[]={" + ",".join(f"{{{o}ull,{f}u,0}}" for o, f in start) + "};")
w(f"#define DOOR(f) (f>>{FB['SECURITY_DOOR_OPEN']}&1)")
w(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "deadend_check.c")).read())
d = tempfile.mkdtemp(); open(d + "/x.c", "w").write("\n".join(out))
subprocess.check_call(["cc", "-O2", "-w", "-o", d + "/x", d + "/x.c"]); print(f"{len(names)} actions, {len(NI)} items + 2, {len(FB)} flags", flush=True)
sys.exit(subprocess.call([d + "/x"]))
