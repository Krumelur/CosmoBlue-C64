"""The ending (#68) in VICE, from entering the kitchen to the main menu.

    make theendtest                  (about a minute)

Uses build/cosmoblue_theend.crt (make theend; build/gen must be from that build). Checks the emptied
bar, the music, the door, the other objects, the table's three steps and the way to the main menu.
Screenshots build/te_NN_<tag>.png. Stops with an assert when something is wrong. VICE_PORT as usual.
"""
import json, os, re, time
from vicetest import Vice

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GEN = ROOT + "/build/gen/"
ROOM, IN_TEXT, WALKING, NINV, MUS_STATE = 0x50, 0x52, 0x40, 0x5a, "music"
NAME = "TheEndKitchen"
SH = json.load(open(GEN + "shifts.json"))
STATE = {f[3]: int(f[0][1:], 16) for f in map(str.split, open(GEN + "state.txt")) if len(f) >= 4 and f[0][0] == "$"}
OBJ = {o["name"]: o for o in json.load(open(f"{GEN}{NAME}/s{SH[NAME]}/base_room.json"))["objects"]}

v = Vice("build/cosmoblue_theend.crt")
shots = 0


def peek(addr, n=1):
    for _ in range(50):
        got = v.peek(addr, n)
        if len(got) == n:
            return got
    raise AssertionError("no answer from the monitor")


def until(ok, what, t=20):
    end = time.time() + t
    while not ok():
        assert time.time() < end, "waited in vain for " + what
        time.sleep(0.2)


def shot(tag):
    global shots
    shots += 1
    v.shot(f"build/te_{shots:02d}_{tag}.png")


def page():
    """One click on the text window, where a click does nothing else."""
    v.cursor(160, 4)
    time.sleep(0.2)
    v.fire()
    time.sleep(0.4)


def text(tag):
    """Screenshot of the first page, then close all pages -> their number."""
    until(lambda: peek(IN_TEXT)[0], "a text (" + tag + ")")
    time.sleep(0.3)
    shot(tag)
    n = 0
    while peek(IN_TEXT)[0] and n < 10:
        page()
        n += 1
    assert n, tag
    return n


HIT = {"Sink": (90, 92), "KitchenCabinet": (66, 108)}      # on the picture; the collision shape is below it


def at(obj):
    if obj in HIT:
        return HIT[obj]
    x, y = OBJ[obj].get("shape_center", OBJ[obj]["origin"])
    return int(x), int(y) + SH[NAME]


def click(obj, hand=False):
    if hand:
        v.click(12, 188)
        time.sleep(0.2)
    v.click(*at(obj))
    time.sleep(0.4)


def flags():
    return [peek(STATE["THE_END_" + n])[0] for n in ("SANDWICH_EATEN", "COFFEE_ON_TABLE", "COFFEE_DRUNK")]


def say(tag, want, pages=1):
    """One SAY of so many pages: check the table's flags while it shows, then click through it."""
    until(lambda: peek(IN_TEXT)[0], "a text (" + tag + ")")
    time.sleep(0.3)
    assert flags() == want, (tag, flags())
    shot(tag)
    for _ in range(pages):
        page()


def sid_playing():
    """The music service writes the SID once a frame; its player state changes while a tune plays."""
    a = peek(0x7200, 0x800)
    time.sleep(0.5)
    return a != peek(0x7200, 0x800)


time.sleep(2)
until(lambda: peek(IN_TEXT) == [1], "the first text", 30)
assert peek(NINV)[0] == 0, "the bar is not empty"
assert sid_playing(), "no music"
assert text("enter") >= 3
shot("kitchen")
click("DoorToLivingRoom")
text("door")
click("DoorToLivingRoom", hand=True)
text("door_hand")
for obj in ("Fridge", "Oven", "Sink", "KitchenCabinet"):
    click(obj, hand=True)
    text(obj.lower())
assert flags() == [0, 0, 0]
click("KitchenTableWithCoffeeAndSandwich")
text("table_look")
click("KitchenTableWithCoffeeAndSandwich", hand=True)
say("eat_1", [0, 0, 0], 2)
say("eat_2", [1, 1, 0])                        # the sandwich is gone, the mug is left
assert not peek(IN_TEXT)[0]
shot("mug")
click("KitchenTableWithCoffee")
text("mug_look")
click("KitchenTableWithCoffee", hand=True)
say("drink_1", [1, 1, 0])
assert sid_playing(), "the music stopped"
say("drink_2", [1, 0, 1], 2)                      # the empty table, then the main menu
time.sleep(5)                                       # the main menu loads
shot("menu")
assert sid_playing(), "no music in the menu"
print("the ending: passed,", shots, "screenshots build/te_*.png")
v.quit()
