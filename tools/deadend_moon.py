"""Dead end check of the last part of the station (chapter 5): from the return from the Moon to the ending.

    make deadends        (or: .venv/bin/python tools/deadend_moon.py)

The second half of the check, after tools/deadend_check.py. It has few states, so it interprets the
compiled room scripts directly: every click and every item on every object, from AFTER_MOON
(scripts/station3.py) in the teleporter room to the_end() in the crew galley (OP_MENU). A state is the
room, all flags and variables (without SEEN_*, which only choose texts) and the owner of every item.
Handlers are looked up as the engine does it (find_event: exact ones first), hidden objects cannot be
clicked, the death in the VR loop goes on with Retry.

Checked: the ending stays in reach from every state, and how full the bar can get. A player can bring more
than AFTER_MOON has (a spare rock from the crater, an icicle): the free tiles printed are for these.
"""
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path[:0] = [ROOT + "/tools", ROOT + "/scripts"]
import cbscript as C
import home, bedroom, bathroom, station1, station2, station3 as s3    # all rooms, for the object names
BAR = 12
START = "SpaceStationTeleporterRoom"
R = {r.name: r for r in (C.GAME.rooms.values() if isinstance(C.GAME.rooms, dict) else C.GAME.rooms)}
ROOMS = [START, "MainAisleFloor3", "VRDeck", "ChompChampVR", "OrbitalInvadersVR", "CrewGalleyRoom"]
DOORS = {START: ["MainAisleFloor3"], "VRDeck": ["MainAisleFloor3"], "CrewGalleyRoom": ["MainAisleFloor3"],
         "MainAisleFloor3": [START, "VRDeck", "CrewGalleyRoom", "SecurityLock"]}
FN = {f.num: n for n, f in C.GAME.flags.items()}
VN = {v.num: n for n, v in C.GAME.vars.items()}
ITEM = {i.name: i for i in C.GAME.items}
OBJ = {(i.room.name if i.room else None, i.obj): i.name for i in C.GAME.items}
SIZE = {C.OP_END: 1, C.OP_SAY: 2, C.OP_SAYQ: 2, C.OP_SFX: 2, C.OP_ACTIVE: 2, C.OP_SET: 2, C.OP_CLR: 2, C.OP_LET: 3,
        C.OP_ADD: 3, C.OP_JMP: 2, C.OP_JMPF: 3, C.OP_JMPNF: 3, C.OP_JMPV: 5, C.OP_GIVE: 2, C.OP_TAKE: 2, C.OP_PUT: 2,
        C.OP_DEFAULT: 1, C.OP_ACT: 1, C.OP_GOROOM: 3, C.OP_MINIGAME: 3, C.OP_DIE: 4, C.OP_BUSY: 5, C.OP_MENU: 1}
TEXT = {C.OP_SAY, C.OP_SAYQ, C.OP_SFX, C.OP_ACTIVE, C.OP_BUSY}


def compile_(script):
    prog, labels, pc, c = [], {}, 0, script.code
    while pc < len(c):
        k, x = c[pc]
        if k == "label":
            labels[x] = len(prog); pc += 1; continue
        assert k == "b" and x in SIZE, (script.label, k, x)
        prog.append((x, [v for _, v in c[pc + 1:pc + SIZE[x]]])); pc += SIZE[x]
    return prog, labels


EVENTS = {rn: [(ev, a, b, compile_(s)) for ev, a, b, s in
               sorted(R[rn].events, key=lambda e: (e[1] == C.ANY) + (e[2] == C.ANY))] for rn in ROOMS}


def find(rn, ev, a, b=C.ANY):
    return next((p for e, x, y, p in EVENTS[rn] if e == ev and x in (C.ANY, a) and y in (C.ANY, b)), None)


class World:
    """One state while a script runs."""
    def __init__(self, st):
        self.room, f, v, o = st
        self.f, self.v, self.o, self.full, self.end = set(f), dict(v), dict(o), False, False

    def key(self):
        return self.room, frozenset(self.f), tuple(sorted(self.v.items())), tuple(sorted(self.o.items()))

    def cond(self, c):
        if isinstance(c, C.Flag):
            return c.name in self.f
        own = self.o.get(OBJ[c.room, c.obj], 0)
        return own != 0 if isinstance(c, C.Taken) else own == 1

    def shown(self, obj):
        if obj not in R[self.room].vis:
            return True
        m, c = R[self.room].vis[obj]
        return self.cond(c) == (m == "when")

    def go(self, rn):
        if rn == "TheEndKitchen":           # the ending (scripts/theend.py): nothing in it can get stuck
            self.end = True
            return
        assert rn in ROOMS, f"{self.room} -> {rn}: not part of this search"
        self.room = rn
        self.run(C.EV_ENTER, C.ANY)

    def default(self, ev, a):
        if ev == C.EV_ARRIVE and a.startswith("DoorTo"):
            self.go(next(d for d in DOORS[self.room] if d.startswith(a[6:]) or a[6:] in d))
            return True
        return False

    def run(self, ev, a, b=C.ANY, act=None):
        p = find(self.room, ev, a, b)
        if p is None:
            return self.default(ev, a)
        prog, labels = p
        pc = 0
        while pc < len(prog):
            x, q = prog[pc]; pc += 1
            if x in TEXT: continue
            if x == C.OP_END: return
            if x == C.OP_SET: self.f |= {FN[q[0]]} - SEEN
            elif x == C.OP_CLR: self.f -= {FN[q[0]]}
            elif x == C.OP_LET: self.v[VN[q[0]]] = q[1]
            elif x == C.OP_ADD: self.v[VN[q[0]]] = self.v.get(VN[q[0]], 0) + q[1] & 255
            elif x == C.OP_JMP: pc = labels[q[0]]
            elif x == C.OP_JMPF: pc = labels[q[1]] if self.cond(q[0]) else pc
            elif x == C.OP_JMPNF: pc = pc if self.cond(q[0]) else labels[q[1]]
            elif x == C.OP_JMPV:
                w = self.v.get(VN[q[0]], 0)
                if not {C.CMP_EQ: w == q[2], C.CMP_NE: w != q[2], C.CMP_LT: w < q[2], C.CMP_GE: w >= q[2]}[q[1]]:
                    pc = labels[q[3]]
            elif x == C.OP_GIVE:
                if self.o.get(q[0]) != 1 and self.held() >= BAR:
                    self.full = True
                    return
                self.o[q[0]] = 1
            elif x == C.OP_TAKE: self.o[q[0]] = 2
            elif x == C.OP_PUT: self.o.pop(q[0], None)          # 0: in its room
            elif x == C.OP_GOROOM: return self.go(q[0])
            elif x == C.OP_DIE:
                assert q[1] != 0xFF, "Retry as on entering the room: add it here"
                return self.go(q[1])
            elif x == C.OP_MENU: self.end = True; return
            elif x == C.OP_DEFAULT:
                if self.default(ev, a): return
            elif x == C.OP_ACT: return self.run(act, a, b)
            else: raise AssertionError(f"{self.room}: opcode {x}")

    def held(self):
        return sum(k == 1 for k in self.o.values())


SEEN = {n for n in C.GAME.flags if n.startswith("SEEN_")}


def actions(st):
    """(name, state after it, is it the ending?, was the bar full?)"""
    rn = st[0]
    objs = {a for ev, a, _, _ in EVENTS[rn] if ev in (C.EV_INSPECT, C.EV_INTERACT, C.EV_ARRIVE)}
    objs |= {b for ev, _, b, _ in EVENTS[rn] if ev == C.EV_USE} | {"DoorTo" + d for d in DOORS.get(rn, ())}
    objs = {o for o in objs if o not in (C.ANY, None)}
    if rn == START:
        objs = {("DoorToMainAisleFloor3" if o.startswith("DoorTo") else o) for o in objs}
    w0 = World(st)
    for o in sorted(objs):
        if not w0.shown(o):
            continue
        door = o.startswith("DoorTo")
        for ev in (C.EV_INSPECT, C.EV_INTERACT):
            w = World(st)
            w.run(C.EV_ARRIVE, o, act=ev) if door else w.run(ev, o)
            yield f"{rn}: {'look at' if ev == C.EV_INSPECT else 'hand on'} {o}", w
        for i, own in w0.o.items():
            if own == 1:
                w = World(st)
                w.run(C.EV_USE, i, o)
                yield f"{rn}: {i} on {o}", w


def main():
    c = s3.AFTER_MOON
    v = {k.name: k.val(x) for k, x in c.vars.items()}
    w = World((START, {f.name for f in c.flags}, v, {**{i.name: 1 for i in c.items}, **{i.name: 2 for i in c.gone}}))
    w.run(C.EV_ENTER, C.ANY)
    first = w.key()
    succ, how, todo, ends, most = {}, {first: None}, [first], set(), (0, None)
    while todo:
        k = todo.pop()
        held = [i for i, own in k[3] if own == 1]
        most = max(most, (len(held), tuple(held)))
        succ[k] = []
        for name, w in actions(k):
            assert not w.full, "My pockets are full: " + name
            if w.end:
                ends.add(k); continue
            n = w.key()
            succ[k].append(n)
            if n not in how:
                how[n] = (k, name); todo.append(n)
    good, pred = set(ends), {}
    for k, ns in succ.items():
        for n in ns: pred.setdefault(n, []).append(k)
    todo = list(ends)
    while todo:
        for p in pred.get(todo.pop(), ()):
            if p not in good: good.add(p); todo.append(p)
    print(f"after the Moon: {len(succ)} states, the ending can start from {len(ends)}")
    for rn in ROOMS:
        print(f"  {rn}: {sum(k[0] == rn for k in succ)} states")
    print(f"  most items at once {most[0]} ({', '.join(most[1])}), {BAR - most[0]} tiles free for what else comes along")
    bad = [k for k in succ if k not in good]
    print(f"the ending is out of reach from {len(bad)} states")
    for k in bad[:3]:
        way = []
        while how[k]: k, a = how[k]; way.append(a)
        print("   " + " > ".join(reversed(way)))
    assert ends, "the ending is never reached"
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
