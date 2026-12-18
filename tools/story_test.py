"""Automated play-through of the prototype story start (living room + kitchen)."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from vicetest import Vice

IN_TEXT, WALKING = 0x52, 0x40
n = 0


def shot(v, tag):
    global n
    n += 1
    v.shot(f"build/st_{n:02d}_{tag}.png")


def finish_text(v, maxpages=40):
    pages = 0
    while v.peek(IN_TEXT)[0] and pages < maxpages:
        v.fire(); v.wait(0.25); pages += 1
    return pages


def wait_walk(v, t=15):
    import time
    end = time.time() + t
    v.wait(0.5)
    while time.time() < end:
        if not v.peek(WALKING)[0]:
            break
        v.wait(0.4)
    v.wait(0.3)
    print("player at", list(v.peek(0x37, 3))[::2])


def bar(v, slot):
    """Bar tile: 0 = hand, 1..12 = items."""
    v.click(slot * 24 + 12, 188)


# The click positions below were taken with both rooms at shift 24; the build now places each
# room on its own (room(..., shift="auto"), #76), so move them by the difference.
import json
SH = json.load(open(os.path.join(os.path.dirname(__file__), "..", "build", "gen", "shifts.json")))
L, K = SH["LivingRoom"] - 24, SH["Kitchen"] - 24     # y offsets in the living room / kitchen
FRIDGE = (int(sys.argv[1]) if len(sys.argv) > 1 else 150, int(sys.argv[2]) if len(sys.argv) > 2 else 84 + K)

v = Vice("build/cosmoblue.crt")
v.wait(4)
shot(v, "intro")
finish_text(v)
v.double(210, 76 + L)          # phone: double click = walk there and interact
wait_walk(v)
v.wait(0.5)
shot(v, "phone_msg")
print("phone pages", finish_text(v))
shot(v, "after_phone")
v.click(108, 69 + L)           # kitchen door
wait_walk(v)
v.wait(2.5)
shot(v, "kitchen")
print("room", v.peek(0x50)[0])
finish_text(v)
bar(v, 0)                  # hand at no object: armed (light red cursor)
v.wait(0.3)
shot(v, "hand_armed")
v.click(*FRIDGE)           # then the fridge: walk there and interact
wait_walk(v)
v.wait(0.4)
print("fridge pages", finish_text(v))
shot(v, "after_fridge")
v.click(163, 133 + K)      # table with the mug: single click = inspect
wait_walk(v)
v.wait(0.4)
shot(v, "table_inspect")
finish_text(v)
bar(v, 0)                  # hand while standing at the table: interact at once (#85)
v.wait(0.4)
finish_text(v)
shot(v, "mug_taken")
print("inv", v.peek(0x5a)[0], v.peek(0x6600, 2))
bar(v, 1)                  # use mug with table
v.wait(0.4)
shot(v, "use_mug")
finish_text(v)
v.click(228, 123 + K)           # door to living room
wait_walk(v)
v.wait(2.5)
finish_text(v)
shot(v, "back_living")
v.click(51, 125 + L)           # cardboard box: inspect
wait_walk(v)
v.wait(0.4)
shot(v, "box_inspect")
finish_text(v)
v.double(51, 125 + L)          # double click: interact, the wire
wait_walk(v)
v.wait(0.4)
finish_text(v)
shot(v, "wire")
print("inv", v.peek(0x5a)[0], v.peek(0x6600, 2))
bar(v, 1)                  # use the mug with the box: phrase with {item} and {obj}
v.wait(0.4)
shot(v, "combine")
finish_text(v)
v.click(196, 94 + L)           # floor behind the couch
wait_walk(v)
shot(v, "behind_couch")
v.click(140, 142 + L)          # floor behind/near chairs
wait_walk(v)
shot(v, "near_chairs")
v.quit()
