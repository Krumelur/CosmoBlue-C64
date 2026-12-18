"""CosmoBlue C64 script language: a small Python DSL that compiles to bytecode for src/engine/vm.s.

Example:
    LIVING = room("LivingRoom", "res://scenes/rooms/HomeOnPlanetEarth/living_room/living_room.tscn")
    LIVING.visible("Phone", when="HAS_CHECKED_PHONE")

    @LIVING.on_interact("Lamp")
    def _(s):
        s.say("There's enough light in here.")

Builder ops: say(*texts), sayq(text), set(flag), clr(flag), if_(cond) / if_not(cond) (context
managers, with .else_()), goroom(room, marker), give(item), take(item), pickup(item),
default(), end().

A condition (cond) is a flag name or taken(item): true once the item's object has left its
room (the player has it, or it is gone). Every object of the game has a global ID and one
state byte in the engine (owner: in its room / player / gone, and an "inspected" bit);
give/take/pickup change the owner, like SCUMM's object owner.
"""
import re

# ---- opcodes (keep in sync with src/engine/vm.s) ----------------------------------------
OP_END, OP_SAY, OP_SAYQ, OP_SET, OP_CLR, OP_JMPF, OP_JMPNF, OP_JMP = range(8)
OP_GOROOM, OP_GIVE, OP_TAKE, OP_DEFAULT, OP_ACTIVE = 8, 9, 10, 11, 12

EV_ENTER, EV_ARRIVE, EV_INSPECT, EV_INTERACT, EV_USE = 1, 2, 3, 4, 5
ANY = "*"

ESC_ITEM, ESC_OBJ = 0xF0, 0xF1

COND_OBJ = 0x8000      # condition word: flag number, or COND_OBJ | object ID ("not in its room")


class Taken:
    """Condition: the object has left its room (picked up, given or gone)."""
    def __init__(self, room, obj):
        self.room, self.obj = room, obj
        self.key = f"TAKEN_{obj}"       # name of the render variant

    def __eq__(self, o):
        return isinstance(o, Taken) and (self.room, self.obj) == (o.room, o.obj)

    def __hash__(self):
        return hash((self.room, self.obj))


def taken(it):
    return Taken(it.room.name, it.obj)


def cond_key(c):
    return c.key if isinstance(c, Taken) else c


class Game:
    def __init__(self):
        self.rooms = []
        self.items = []
        self.flags = {}
        self.texts = {}

    def flag(self, name):
        if name not in self.flags:
            self.flags[name] = len(self.flags)
            assert len(self.flags) < 250
        return self.flags[name]

    def text(self, s):
        if s not in self.texts:
            self.texts[s] = f"txt_{len(self.texts)}"
        return self.texts[s]


GAME = Game()


def to_screen(s):
    """Text -> C64 screen codes (lower/upper case charset). Escapes: {item} {obj}."""
    rep = {"’": "'", "‘": "'", "“": '"', "”": '"', "…": "...",
           "–": "-", "—": "-", "é": "e", "ô": "o", "è": "e", "à": "a"}
    for a, b in rep.items():
        s = s.replace(a, b)
    out = []
    i = 0
    while i < len(s):
        if s.startswith("{item}", i):
            out.append(ESC_ITEM)
            i += 6
            continue
        if s.startswith("{obj}", i):
            out.append(ESC_OBJ)
            i += 5
            continue
        ch = s[i]
        o = ord(ch)
        if "a" <= ch <= "z":
            out.append(o - 96)
        elif "A" <= ch <= "Z":
            out.append(o)              # 65..90 = upper case in charset 2
        elif 32 <= o <= 63 and ch != "@":
            out.append(o)
        elif ch == "\n":
            out.append(32)
        else:
            out.append(32)
        i += 1
    return out


class Script:
    def __init__(self, room, label):
        self.room, self.label = room, label
        self.code = []          # list of ("b", int) / ("w", label) / ("label", name)
        self.n = 0

    def _new(self):
        self.n += 1
        return f"{self.label}_l{self.n}"

    def emit(self, *parts):
        self.code.extend(parts)

    # ---- ops ----
    def say(self, *texts):
        for t in texts:
            self.emit(("b", OP_SAY), ("w", GAME.text(t)))

    def sayq(self, text):
        self.emit(("b", OP_SAYQ), ("w", GAME.text(text)))

    def set(self, flag):
        self.emit(("b", OP_SET), ("b", GAME.flag(flag)))

    def clr(self, flag):
        self.emit(("b", OP_CLR), ("b", GAME.flag(flag)))

    def goroom(self, room, marker):
        self.emit(("b", OP_GOROOM), ("room", room), ("marker", (room, marker)))

    def give(self, item):
        """Owner of the item's object becomes the player (it leaves its room)."""
        self.emit(("b", OP_GIVE), ("item", item))

    def take(self, item):
        """Owner becomes "gone" (out of the inventory, not back in the room)."""
        self.emit(("b", OP_TAKE), ("item", item))

    def pickup(self, item):
        """Godot's pickup(): item into the inventory, object leaves the scene."""
        self.give(item)

    def active(self, obj):
        """Make obj the object the player is standing at (like setting active_room_object)."""
        self.emit(("b", OP_ACTIVE), ("obj", obj))

    def default(self):
        self.emit(("b", OP_DEFAULT))

    def end(self):
        self.emit(("b", OP_END))

    def if_(self, flag):
        return _If(self, flag, True)

    def if_not(self, flag):
        return _If(self, flag, False)


class _If:
    def __init__(self, s, flag, positive):
        self.s, self.flag, self.positive = s, flag, positive
        self.l_else = s._new()
        self.l_end = None

    def __enter__(self):
        # jump to else-part if condition does not hold
        op = OP_JMPNF if self.positive else OP_JMPF
        if not isinstance(self.flag, Taken):
            GAME.flag(self.flag)
        self.s.emit(("b", op), ("cond", self.flag), ("w", self.l_else))
        return self

    def __exit__(self, *a):
        if self.l_end is None:
            self.s.emit(("label", self.l_else))
        return False

    def else_(self):
        return _Else(self)


class _Else:
    def __init__(self, if_):
        self.if_ = if_

    def __enter__(self):
        s = self.if_.s
        self.if_.l_end = s._new()
        # the if-body was closed by _If.__exit__ placing l_else; we must move it:
        # remove that label and put JMP end + label else instead.
        assert s.code[-1] == ("label", self.if_.l_else)
        s.code.pop()
        s.emit(("b", OP_JMP), ("w", self.if_.l_end), ("label", self.if_.l_else))
        return self

    def __exit__(self, *a):
        self.if_.s.emit(("label", self.if_.l_end))
        return False


class Room:
    def __init__(self, name, scene, shift="auto"):
        # shift: the room picture moves this many pixels down, so the text window at
        # the top covers nothing of it (the bottom may be cut off). "auto": the build
        # puts the top of the room right below the window (build_game.resolve_shift).
        self.name, self.scene, self.shift = name, scene, shift
        self.id = len(GAME.rooms)
        GAME.rooms.append(self)
        self.events = []        # (type, a, b, Script)
        self.vis = {}           # object -> ("when"/"unless", cond)

    def visible(self, obj, when=None, unless=None):
        self.vis[obj] = ("when", when) if when else ("unless", unless)
        c = when or unless
        if not isinstance(c, Taken):
            GAME.flag(c)

    def _handler(self, ev, a=ANY, b=ANY):
        def deco(fn):
            s = Script(self, f"scr_{self.name}_{len(self.events)}")
            fn(s)
            s.end()
            self.events.append((ev, a, b, s))
            return fn
        return deco

    def on_enter(self, fn):
        return self._handler(EV_ENTER)(fn)

    def on_arrive(self, obj=ANY):
        return self._handler(EV_ARRIVE, obj)

    def on_inspect(self, obj=ANY):
        return self._handler(EV_INSPECT, obj)

    def on_interact(self, obj=ANY):
        return self._handler(EV_INTERACT, obj)

    def on_use(self, item=ANY, obj=ANY):
        """obj=None: item used while standing at no object."""
        return self._handler(EV_USE, item, obj)


class Item:
    def __init__(self, name, icon, room, obj=None):
        self.name, self.icon, self.room, self.obj = name, icon, room, obj or name
        self.id = len(GAME.items)
        GAME.items.append(self)


def room(name, scene, shift="auto"):
    return Room(name, scene, shift)


def item(name, icon, room=None, obj=None):
    return Item(name, icon, room, obj)
