"""CosmoBlue C64 script language: a small Python DSL that compiles to bytecode for src/engine/vm.s.

Example:
    LIVING = room("LivingRoom", "res://scenes/rooms/HomeOnPlanetEarth/living_room/living_room.tscn")
    LIVING.visible("Phone", when="HAS_CHECKED_PHONE")

    @LIVING.on_interact("Lamp")
    def _(s):
        s.say("There's enough light in here.")

Builder ops: say(*texts), sayq(text), set(flag), clr(flag), let(var, value), inc(var),
dec(var), add(var, n), intro(*texts), if_(cond) / if_not(cond) (context managers, with .else_()),
goroom(room, marker), shake(frames), give(item), take(item), put_back(item), pickup(item), active(obj), default(), act(), end(),
die(title, message, retry=None), halt(text), main_menu(), music(), minigame(game, marker),
chapter_code(point, marker).

Save points of the chapter codes (#10) are declared with save_point() and option().

Game state (#9) is global, like in SCUMM; nothing is stored per room. It is declared once,
in scripts/state.py, and every room imports the names from there:
    TUTORIAL_DONE = flag("HAS_COMPLETED_TUTORIAL")          # 0 or 1
    A38 = var("A38_STATUS", "NONE", "INFORMED", "CREATED")  # a byte with named values
    BOOKS = var("BOOKS_CHECKED")                            # a byte counter
Flags and variables live in the engine's STATE block, next to one state byte per object
(owner: in its room / player / gone); give/take/pickup change the owner.

A condition (cond) is
    a flag                      set
    taken(item)                 the item's object has left its room (player has it, or gone)
    has(item)                   the player has it now (Godot's has_inventory_item)
    A38 == "CREATED", BOOKS >= 3, ... (==, !=, <, >=, >, <= on a variable)
    ~cond, all_(c1, c2, ...), any_(c1, c2, ...)
Visibility conditions (Room.visible) must be a flag or taken(item): the engine redraws a
room when one of those changes.
"""
import re

# ---- opcodes (keep in sync with src/engine/vm.s) ----------------------------------------
OP_END, OP_SAY, OP_SAYQ, OP_SET, OP_CLR, OP_JMPF, OP_JMPNF, OP_JMP = range(8)
OP_GOROOM, OP_GIVE, OP_TAKE, OP_DEFAULT, OP_ACTIVE = 8, 9, 10, 11, 12

EV_ENTER, EV_ARRIVE, EV_INSPECT, EV_INTERACT, EV_USE, EV_TOUCH = 1, 2, 3, 4, 5, 6
ANY = "*"

ESC_ITEM, ESC_OBJ = 0xF0, 0xF1
DLG_SEP = "\x1e"                   # between the fields of a dialog text; DLG_SEP in mgapi.inc
DLG_SEP_CODE = 0xFE
DLG_WIDTH, DLG_LINES, DLG_BUTTON = 36, 14, 16    # src/minigames/dialog.s

OP_LET, OP_ADD, OP_JMPV, OP_HALT, OP_MINIGAME, OP_SFX, OP_DIE, OP_BUSY, OP_CLRINV, OP_ACT, OP_MENU, OP_PUT, OP_SHAKE, OP_MUSIC = range(13, 27)
CMP_EQ, CMP_NE, CMP_LT, CMP_GE = range(4)      # JMPV jumps unless VARS[v] <cmp> value
CMP_NOT = {CMP_EQ: CMP_NE, CMP_NE: CMP_EQ, CMP_LT: CMP_GE, CMP_GE: CMP_LT}

# condition word: flag number, COND_OBJ | object ID ("not in its room"),
# COND_HAS | object ID ("the player has it")
COND_OBJ = 0x8000
COND_HAS = 0xC000

MAX_FLAGS = 256        # SET/CLR take a byte; the STATE block is 1 KB in all
MAX_VARS = 64


class Cond:
    """Base of all conditions: ~c, all_(...), any_(...)."""
    def __invert__(self):
        return Not(self)


class Flag(Cond):
    """A global flag (one byte in FLAGS, 0 or 1). Declare with flag()."""
    def __init__(self, name, num):
        self.name, self.num = name, num
        self.key = name                 # name of the render variant

    def __repr__(self):
        return f"flag({self.name})"


class Var:
    """A global byte variable (VARS). values: names for 0, 1, 2, ...; 0 is the start value."""
    def __init__(self, name, num, values):
        self.name, self.num, self.values = name, num, list(values)

    def val(self, v):
        if isinstance(v, str):
            if v not in self.values:
                raise ValueError(f"{self.name} has no value {v!r} (has {self.values})")
            return self.values.index(v)
        assert isinstance(v, int) and 0 <= v <= 255, (self.name, v)
        return v

    def __eq__(self, v):
        return VarCond(self, CMP_EQ, self.val(v))

    def __ne__(self, v):
        return VarCond(self, CMP_NE, self.val(v))

    def __lt__(self, v):
        return VarCond(self, CMP_LT, self.val(v))

    def __ge__(self, v):
        return VarCond(self, CMP_GE, self.val(v))

    def __gt__(self, v):
        n = self.val(v)
        assert n < 255
        return VarCond(self, CMP_GE, n + 1)

    def __le__(self, v):
        n = self.val(v)
        assert n < 255
        return VarCond(self, CMP_LT, n + 1)

    __hash__ = object.__hash__

    def __repr__(self):
        return f"var({self.name})"


class VarCond(Cond):
    def __init__(self, var, cmp, value):
        self.var, self.cmp, self.value = var, cmp, value


class Not(Cond):
    def __init__(self, c):
        self.c = c


class All(Cond):
    def __init__(self, cs):
        self.cs = cs


class Any(Cond):
    def __init__(self, cs):
        self.cs = cs


def all_(*cs):
    return All(cs)


def any_(*cs):
    return Any(cs)


class Taken(Cond):
    """Condition: the object has left its room (picked up, given or gone)."""
    def __init__(self, room, obj):
        self.room, self.obj = room, obj
        self.key = f"TAKEN_{obj}"       # name of the render variant

    def __eq__(self, o):
        return isinstance(o, Taken) and (self.room, self.obj) == (o.room, o.obj)

    def __hash__(self):
        return hash((self.room, self.obj))


class Has(Cond):
    """Condition: the player has the item now (owner = player)."""
    def __init__(self, room, obj):
        self.room, self.obj = room, obj


def taken(it):
    return Taken(it.room.name, it.obj)


def has(it):
    return Has(it.room.name, it.obj)


def cond_key(c):
    return c.key


class Game:
    def __init__(self):
        self.rooms = []
        self.items = []
        self.minigames = []
        self.save_points = {}   # number -> SavePoint
        self.flags = {}         # name -> Flag
        self.vars = {}          # name -> Var
        self.texts = {}

    def flag(self, name, note=""):
        """Declare a global flag (once, in scripts/state.py)."""
        if name in self.flags or name in self.vars:
            raise ValueError(f"state {name} declared twice")
        f = Flag(name, len(self.flags))
        f.note = note
        self.flags[name] = f
        assert len(self.flags) <= MAX_FLAGS
        return f

    def var(self, name, *values, start=0, note=""):
        if name in self.flags or name in self.vars:
            raise ValueError(f"state {name} declared twice")
        v = Var(name, len(self.vars), values)
        v.start = v.val(start)
        v.note = note
        self.vars[name] = v
        assert len(self.vars) <= MAX_VARS
        return v

    def text(self, s):
        if s not in self.texts:
            self.texts[s] = f"txt_{len(self.texts)}"
        return self.texts[s]


GAME = Game()


def flag(name, note=""):
    """Declare a global flag. note: where the original sets/reads it (file:line)."""
    return GAME.flag(name, note)


def var(name, *values, start=0, note=""):
    """Declare a global byte variable; values name 0, 1, 2, ...; start: its value at the
    start of the game (a name or a number, default 0)."""
    return GAME.var(name, *values, start=start, note=note)


def _flag(f):
    if not isinstance(f, Flag):
        raise TypeError(f"{f!r} is not a declared flag (declare it in scripts/state.py)")
    return f.num


def _var(v):
    if not isinstance(v, Var):
        raise TypeError(f"{v!r} is not a declared variable (declare it in scripts/state.py)")
    return v.num


def _simple(c):
    """A condition that is one condition word (flag, taken, has)."""
    if isinstance(c, (Flag, Taken, Has)):
        return c
    raise TypeError(f"{c!r} is not a condition (declare flags in scripts/state.py)")


_SFX_NAMES = None


def sfx_number(name):
    """Number of a sound effect (its place in src/sfx/effects.sfx, from 1)."""
    global _SFX_NAMES
    if _SFX_NAMES is None:
        import os
        from sfxc import effect_names
        _SFX_NAMES = effect_names(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                               "..", "src", "sfx", "effects.sfx"))
    if name not in _SFX_NAMES:
        raise SystemExit(f"unknown sound effect {name!r} (src/sfx/effects.sfx: {', '.join(_SFX_NAMES)})")
    return _SFX_NAMES.index(name) + 1


def to_screen(s):
    """Text -> C64 screen codes (lower/upper case charset). Escapes: {item} {obj}."""
    rep = {"’": "'", "‘": "'", "`": "'", "“": '"', "”": '"', "…": "...",
           "–": "-", "—": "-", "é": "e", "ô": "o", "è": "e", "à": "a"}
    for a, b in rep.items():
        s = s.replace(a, b)
    # characters the C64 has not: glyphs in the RAM charset (own_glyphs in src/engine/main.s)
    own = {"ü": 0x1B, "\u2122": 0x1C}
    out = []
    i = 0
    while i < len(s):
        if s[i] in own:
            out.append(own[s[i]])
            i += 1
            continue
        if s.startswith("{item}", i):
            out.append(ESC_ITEM)
            i += 6
            continue
        if s[i] == DLG_SEP:
            out.append(DLG_SEP_CODE)
            i += 1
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


def dialog_text(title, message, first, second):
    """Text of a full-screen dialog (#11, #87, src/minigames/dialog.s): title, message (may
    be ""), two answers. Checks that it fits on the screen."""
    import textwrap
    t = DLG_SEP.join((title, message, first, second))
    size = len(to_screen(t)) + 1
    lines = textwrap.wrap("".join(chr(c + 0x100) if c != 32 else " " for c in to_screen(message)),
                          DLG_WIDTH, break_on_hyphens=False)
    assert "{item}" not in t and "{obj}" not in t, f"no names in a dialog: {t}"
    assert t.count(DLG_SEP) == 3 and size <= 512, f"dialog text of {size} bytes (at most 512): {t}"
    assert len(to_screen(title)) <= 40, f"dialog title too long: {title}"
    assert len(lines) <= DLG_LINES, f"dialog message has {len(lines)} lines (at most {DLG_LINES}): {message}"
    assert max(len(first), len(second)) <= DLG_BUTTON - 2, (first, second)
    return t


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
        self.emit(("b", OP_SET), ("b", _flag(flag)))

    def clr(self, flag):
        self.emit(("b", OP_CLR), ("b", _flag(flag)))

    def let(self, var, value):
        self.emit(("b", OP_LET), ("b", _var(var)), ("b", var.val(value)))

    def add(self, var, n):
        self.emit(("b", OP_ADD), ("b", _var(var)), ("b", n & 0xFF))

    def inc(self, var):
        self.add(var, 1)

    def dec(self, var):
        self.add(var, -1)

    # ---- conditions: jump to label if cond is false / true ----
    def jump_false(self, c, label):
        if isinstance(c, Not):
            return self.jump_true(c.c, label)
        if isinstance(c, All):
            for x in c.cs:
                self.jump_false(x, label)
            return
        if isinstance(c, Any):
            ok = self._new()
            for x in c.cs[:-1]:
                self.jump_true(x, ok)
            self.jump_false(c.cs[-1], label)
            self.emit(("label", ok))
            return
        if isinstance(c, VarCond):
            self.emit(("b", OP_JMPV), ("b", c.var.num), ("b", c.cmp), ("b", c.value),
                      ("w", label))
            return
        self.emit(("b", OP_JMPNF), ("cond", _simple(c)), ("w", label))

    def jump_true(self, c, label):
        if isinstance(c, Not):
            return self.jump_false(c.c, label)
        if isinstance(c, Any):
            for x in c.cs:
                self.jump_true(x, label)
            return
        if isinstance(c, All):
            no = self._new()
            for x in c.cs[:-1]:
                self.jump_false(x, no)
            self.jump_true(c.cs[-1], label)
            self.emit(("label", no))
            return
        if isinstance(c, VarCond):
            self.emit(("b", OP_JMPV), ("b", c.var.num), ("b", CMP_NOT[c.cmp]), ("b", c.value),
                      ("w", label))
            return
        self.emit(("b", OP_JMPF), ("cond", _simple(c)), ("w", label))

    def goroom(self, room, marker):
        self.emit(("b", OP_GOROOM), ("room", room), ("marker", (room, marker)))

    def give(self, item):
        """Owner of the item's object becomes the player (it leaves its room)."""
        self.emit(("b", OP_GIVE), ("item", item))

    def take(self, item):
        """Owner becomes "gone" (out of the inventory, not back in the room)."""
        self.emit(("b", OP_TAKE), ("item", item))

    def put_back(self, item):
        """Owner becomes the room: out of the inventory, the object is where it was at first
        (set_is_in_scene(true) of something picked up, ChompChampVR.gd:18)."""
        self.emit(("b", OP_PUT), ("item", item))

    def clear_inventory(self):
        """Godot's context_menu.clear_inventory(): everything in the bar is gone (as after
        take()). A later room gives things back as objects of its own (hangar.gd:44)."""
        self.emit(("b", OP_CLRINV))

    def pickup(self, item):
        """Godot's pickup(): item into the inventory, object leaves the scene, with
        the "Take" sound (room.gd:285)."""
        self.give(item)
        self.sfx("TAKE")

    def sfx(self, name):
        """play_fx(): start a sound effect of src/sfx/effects.sfx (#71), e.g.
        s.sfx("CLICK"). It plays while the script goes on (a text shows at once)."""
        n = sfx_number(name)
        self.emit(("b", OP_SFX), ("b", n))

    def shake(self, frames):
        """The picture of the room trembles for some frames (50 per second, at most 255) and
        nothing else happens meanwhile. For the moonquake (moon_party_area.gd:76)."""
        self.emit(("b", OP_SHAKE), ("b", frames))

    def busy(self, text, frames, x, y):
        """Show a text of one page for some frames (50 per second, at most 255) without
        taking input. The player is not drawn meanwhile: his four sprites show the label
        art/text/please_be_patient.txt at screen position x, y (x at most 231)."""
        self.emit(("b", OP_BUSY), ("w", GAME.text(text)), ("b", frames), ("b", x + 24), ("b", y + 50))

    def intro(self, *texts):
        """say_room_introduction(): say texts on the first visit of the room only (in
        on_enter). Declares the flag SEEN_<room>; like every flag it is global."""
        name = f"SEEN_{self.room.name}"
        seen = GAME.flags.get(name) or GAME.flag(name, "room.gd:64 SKIP_INTRO (room memory)")
        with self.if_not(seen):
            self.set(seen)
            self.say(*texts)

    def die(self, title, message, retry=None):
        """Godot's die(): the full-screen death dialog with the original's title and
        message and "Retry" / "Give up" (#11). Ends the script. Retry does what the
        original does (load_savegame): the game state and the inventory go back to what
        they were on entering the room, the player is at the marker he came in at and
        ENTER runs again. retry=(room, marker): Retry goes there instead and keeps the
        state (ChompChampVR.gd:28). Give up: main menu.
        With wait_for_next_click (the default in Godot) the original says something
        first; that is a say() before this."""
        t = dialog_text(title, message, "Retry", "Give up")
        self.emit(("b", OP_DIE), ("w", GAME.text(t)))
        if retry:
            self.emit(("room", retry[0]), ("marker", retry))
        else:
            self.emit(("b", 0xFF), ("b", 0xFF))

    def halt(self, text):
        """Show text (one line, at most 40 characters) in the window and stop the
        game: the end of what is ported so far. Only RUN/STOP works. In an ENTER event
        before anything else is shown, the screen is black but for the text and the bar."""
        assert len(text) <= 40, text
        self.emit(("b", OP_HALT), ("w", GAME.text(text)))

    def music(self):
        """Start the title theme (#72) from the beginning; it plays while the game goes on,
        under the effects (voice 3 is theirs while one plays). The main menu starts it again,
        a new game stops it."""
        self.emit(("b", OP_MUSIC))

    def main_menu(self):
        """The end of what is ported so far: the player disappears, a sound effect that plays is heard
        to its end, then the main menu (as "Give up" after a death). Ends the script."""
        self.emit(("b", OP_MENU))

    def minigame(self, game, marker):
        """Run a mini-game (declared with minigame(), #28) once this script has ended;
        afterwards the room is entered again with the player at marker. The mini-game
        leaves its result in a flag or variable for the room script to test."""
        if not isinstance(game, Minigame):
            raise TypeError(f"{game!r} is not a mini-game (declare it with minigame())")
        self.emit(("b", OP_MINIGAME), ("b", game.id), ("marker", (self.room.name, marker)))

    def chapter_code(self, point, marker):
        """Show the page with the code of a save point (#10), once: then the script ends,
        the room is entered again with the player at marker, and the next time this
        command does nothing. The state must be the save point's by now, because the page
        reads the options from it. In ENTER, before anything is shown, the room stays dark
        until the page is over."""
        if not isinstance(point, SavePoint):
            raise TypeError(f"{point!r} is not a save point (declare it with save_point())")
        shown = GAME.vars["SAVE_POINT"]
        with self.if_(shown != point.num):
            self.let(shown, point.num)
            self.emit(("b", OP_MINIGAME), ("mg", "ChapterCode"), ("marker", (self.room.name, marker)))
            self.end()

    def active(self, obj):
        """Make obj the object the player is standing at (like setting active_room_object)."""
        self.emit(("b", OP_ACTIVE), ("obj", obj))

    def default(self):
        self.emit(("b", OP_DEFAULT))

    def act(self):
        """Only in on_arrive of a door: treat it as an object like any other, so the click
        looks at it, interacts with it or uses the item with it, and does not change the
        room (Godot's is_navigation_door() == false)."""
        self.emit(("b", OP_ACT))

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
        if self.positive:
            self.s.jump_false(self.flag, self.l_else)
        else:
            self.s.jump_true(self.flag, self.l_else)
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
        self.force = {}         # object -> True/False: in the room, whatever the scene says
        self.scenery = set()    # objects that are only part of the picture
        self.barriers = set()   # objects whose condition also changes the walk area
        self.npc = None         # Character
        self.asm = None         # (source, data, names to hide): room code
        self.empty_bar = False  # no_items()
        self.implied = {}       # condition -> conditions that always hold with it
        self.above = {}         # object -> the one below it whose outline it also gets
        self.anims = []         # (object, ticks, "when"/"unless"/None, flag)
        self.far = set()        # objects that can only be reached once a barrier has gone

    def visible(self, obj, when=None, unless=None, barrier=False):
        """obj is in the room when / unless the condition holds. barrier=True: its collider
        also blocks the way then (the build bakes the walk area for both cases, as the
        original's update_navigation_polygon does), and only then."""
        c = when if when is not None else unless
        if not isinstance(c, (Flag, Taken)):
            raise TypeError(f"{self.name}.visible({obj}): condition must be a flag or "
                            f"taken(item), not {c!r}")
        self.vis[obj] = ("when", when) if when is not None else ("unless", unless)
        if barrier:
            self.barriers.add(obj)

    def character(self, name, sheet, size, frames, ticks, own, shared=8, blink=None,
                  when=None, unless=None, mode=None, goto=None):
        """The room's moving or animated character (#13, docs/ENGINE.md), at most one per room.
          name      its node in the scene: gives the start position (its feet)
          sheet     the original's PNG; size (w, h) of a frame, frames: [(x, y), ...] in it
          ticks     screen frames (1/50 s) per animation frame
          own, shared, blink  C64 colours of the body (tools/npcspr.py); shared is 8 or 10
          when / unless  a flag or taken(item): in the room only then (tested on entering)
          mode      a variable whose values 0, 1, 2 mean: wander about, go to the marker
                    `goto` and wait there until the player moves (then 2), hunt the player.
                    The engine sets it to 0 on entering. None: stands still.
        When a character with a mode touches the player, it stops and on_touch runs."""
        assert self.npc is None, f"{self.name}: one character per room"
        assert shared in (8, 10), shared
        cond = when if when is not None else unless
        if cond is not None and not isinstance(cond, (Flag, Taken)):
            raise TypeError(f"{self.name}.character({name}): condition must be a flag or taken(item)")
        self.npc = Character(name, sheet, size, list(frames), ticks, own, shared, blink,
                             0 if cond is None else 1 if when is not None else 2, cond, mode, goto)
        if mode is not None:
            _var(mode)
            assert len(mode.values) == 3 and goto, "mode: a variable with three values, and goto="
        return self.npc

    def implies(self, cond, *others):
        """Wherever cond is set, the others are set too (for good). Needed when the patches of the
        others overlap in the picture: the patch of cond shows the room with all of them and
        puts the shared cells right, so set cond as soon as the others are. For a third one on top
        of that, name all below it: implies(C, A, B) next to implies(B, A)."""
        self.implied[cond] = others

    def covers(self, obj, below):
        """obj lies on top of the object `below`, which stays in the room (implies()): it is also there
        where only the other one's outline is, so no click goes to the one below."""
        self.above[obj] = below

    def behind(self, *objs):
        """These objects lie behind a barrier (visible(..., barrier=True)): the player can only
        get to them once it has gone, and a click before that does nothing. Without this the
        build would look for a place next to them that can be reached at any time."""
        self.far.update(objs)

    def animate(self, obj, ticks, when=None, unless=None):
        """obj has an AnimatedSprite2D in the scene: show its frames 0 and 1 in turns, each
        for `ticks` screen frames (50 per second), while the flag is set (when) or not set
        (unless). Changes cells of the bitmap, so nothing is lost behind or in front of it; the
        code is src/rooms/cellanim.inc. Not in a room with a character; in one with code() that
        code has to call ca_<room>::ca_frame once per frame."""
        c = when if when is not None else unless
        if c is not None:
            _flag(c)
        self.anims.append((obj, ticks, None if c is None else "when" if when is not None else "unless", c))

    def code(self, source, data=None, hide=()):
        """Assembler code of the room's own, src/rooms/<source>, assembled into its resident part
        (#47, docs/ENGINE.md "Room code"). It has to define room_code_<room>_frame, called
        once per screen frame from the main loop, also while a text is shown, and
        room_code_<room>_irq, called by the raster IRQ at line 251 after the sprites are set.
          data  a Python script (tools/...) that writes build/gen/<source name>_data.inc
          hide  nodes of the scene that are left out of the picture, e.g. what it draws itself
        It owns sprites 6/7 above line 222 and may run on_touch by setting npc_hit to 1. Not in a
        room with a character."""
        self.asm = (source, data, tuple(hide))

    def no_items(self):
        """The bar is always empty here (ENTER clears it, no way back): the build does not check
        the action lines "Use <item> with <object>" of this room, which nobody can see."""
        self.empty_bar = True

    def shown(self, *objs):
        """These objects are in the room although the scene hides them (no condition, no
        patch): e.g. the open variant of a door until its puzzle is ported."""
        for o in objs:
            self.force[o] = True

    def hidden(self, *objs):
        """The opposite of shown()."""
        for o in objs:
            self.force[o] = False

    def decoration(self, *objs):
        """Scene objects that only belong to the picture: drawn, but they cannot be looked
        at, have no mask (the player is never behind them) and do not count among the
        32 objects of a room. Also takes markers that are no place to walk to."""
        self.scenery.update(objs)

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

    def on_touch(self, fn):
        """The room's character (or its room code) has touched the player. It also comes while a text is shown (the
        text is closed) and drops a pending room change. Should end with s.die(...)."""
        return self._handler(EV_TOUCH)(fn)

    def on_use(self, item=ANY, obj=ANY):
        """obj=None: item used while standing at no object."""
        return self._handler(EV_USE, item, obj)


class Character:
    """See Room.character()."""
    def __init__(self, name, sheet, size, frames, ticks, own, shared, blink, vmode, cond, mode, goto):
        self.name, self.sheet, self.size, self.frames, self.ticks = name, sheet, size, frames, ticks
        self.own, self.shared, self.blink = own, shared, blink
        self.vmode, self.cond, self.mode, self.goto = vmode, cond, mode, goto


class Item:
    def __init__(self, name, icon, room, obj=None, texts=None):
        self.name, self.icon, self.room, self.obj = name, icon, room, obj or name
        self.texts = texts
        self.id = len(GAME.items)
        GAME.items.append(self)


class Minigame:
    """A mini-game: its own program in a cartridge block (src/minigames/<source>),
    not a room (#28, docs/ENGINE.md)."""
    def __init__(self, name, source, data=None):
        self.name, self.source, self.data = name, source, data
        self.id = len(GAME.minigames)
        GAME.minigames.append(self)


def minigame(name, source, data=None):
    """Declare a mini-game: name, its assembler source under src/minigames/, and
    optionally a Python script (tools/...) that writes build/gen/<name>.inc for it."""
    return Minigame(name, source, data)


class StateChange:
    """What a save point (or one of its options) sets, starting from a new game's state."""
    def __init__(self, flags=(), vars=None, items=(), gone=()):
        self.flags = list(flags)            # set to 1
        self.vars = dict(vars or {})        # Var -> value (a name or a number)
        self.items = list(items)            # Items the player has, in the order of the bar
        self.gone = list(gone)              # Items used up: not in their room any more
        for f in self.flags:
            _flag(f)
        for v, x in self.vars.items():
            _var(v)
            v.val(x)
        for i in self.items + self.gone:
            if not isinstance(i, Item):
                raise TypeError(f"{i!r} is not an item")


class Option:
    """One bit of a chapter code, see option()."""
    def __init__(self, cond, then, otherwise):
        if not isinstance(cond, (Flag, VarCond, Has, Taken)):
            raise TypeError("an option tests one flag, one variable, has(item) or taken(item)")
        self.cond, self.then, self.otherwise = cond, then, otherwise


def option(cond, otherwise=None, **then):
    """Something a save point must remember: the bit is 1 if cond holds when the code is
    shown. Entering the code then applies `then` (flags=, vars=, items=, gone=, as in
    save_point), or `otherwise` (a dict of the same) if the bit is 0, e.g.
        option(has(FULL_GLASS), items=[FULL_GLASS], otherwise=dict(items=[EMPTY_GLASS]))"""
    return Option(cond, StateChange(**then), StateChange(**(otherwise or {})))


class SavePoint:
    def __init__(self, num, title, room, marker, change, options):
        self.num, self.title, self.room, self.marker = num, title, room, marker
        self.change, self.options = change, options


def save_point(num, title, room, marker, flags=(), vars=None, items=(), gone=(), options=()):
    """Declare a save point (#10): a place in the game a chapter code leads to.
      num     1-31, fixed for good and never used again for another one (tools/chaptercode.py)
      title   first line of the page with the code, e.g. "Chapter 2"
      room, marker  where the game goes on; the room's ENTER event runs, so a chapter that is
              a mini-game starts there (scripts/garage.py)
      flags, vars, items, gone  the state, starting from that of a new game: flags to set,
              {variable: value}, items in the bar, items used up
      options list of option(): what differs from player to player. Only append to it.
    Not here: first-visit flags (SEEN_...) and hiscores (ROOMS.md, answers 10 and 11).
    The code is shown by the script command chapter_code()."""
    import chaptercode
    chaptercode.payload(num)                # checks the number
    if num in GAME.save_points:
        raise ValueError(f"save point {num} declared twice")
    options = list(options)
    assert len(options) <= chaptercode.OPTION_BITS, f"save point {num}: too many options"
    assert len(to_screen(title)) <= 40, title
    p = SavePoint(num, title, room, marker, StateChange(flags, vars, items, gone), options)
    GAME.save_points[num] = p
    return p


def room(name, scene, shift="auto"):
    return Room(name, scene, shift)


def item(name, icon, room=None, obj=None, texts=None):
    """An item: its object is `obj` (or `name`) in the scene of `room`. For one whose room is not
    ported yet, leave out room and give texts=(name, description): scripts can use it already."""
    return Item(name, icon, room, obj, texts)
