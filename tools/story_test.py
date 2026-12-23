"""Automated play-through of the rooms in the game (living room, kitchen, bedroom, bathroom,
office, garage, hangar, the whole station up to the trip to the Moon) with the controls of #86: hand or item first, then the object.
The part after the return from the Moon (VR deck, galley, ending) is tools/aftermoon_test.py; make gametest runs both."""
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
    """Click the text away on the text window: on the last page a click anywhere else would
    also be carried out (#86)."""
    pages = 0
    if v.peek(IN_TEXT)[0]:
        v.cursor(160, 4)
        v.wait(0.1)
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

MODE, SEL = 0xc5, 0xcb          # click mode (0 look, 1 hand, 2 item) and the selected item


def mode(v, want, what):
    m = v.peek(MODE)[0]
    print(f"mode {m} after {what}" + ("" if m == want else f"  <-- expected {want}"))


v = Vice("build/cosmoblue.crt")
v.wait(2)
shot(v, "load_screen")
v.fire()                       # skips the load screen (#17)
v.wait(3)
shot(v, "title")
v.fire()                       # skips the intro (#20)
v.wait(3)
shot(v, "menu")
v.fire()                       # main menu (#17): the cursor starts on "Start New Game"
v.wait(3)
shot(v, "intro")
finish_text(v)
# A new game starts in the bedroom (ingame_main.gd:150): its intro, then to the living room
# (the click point of the door is HIT[("Bedroom", "DoorToLivingRoom")] below).
v.click(87, 110)
wait_walk(v)
v.wait(2.5)
shot(v, "living_intro")
finish_text(v)
v.cursor(210, 76 + L)          # pointing at the phone: "Look at phone"
v.wait(0.4)
shot(v, "status_look")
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
bar(v, 0)                      # hand selected: tile framed, light red cursor
v.wait(0.3)
shot(v, "hand_selected")
mode(v, 1, "hand")
v.cursor(*FRIDGE)              # "Use fridge"
v.wait(0.4)
shot(v, "status_use")
v.click(*FRIDGE)               # walk there and interact
wait_walk(v)
v.wait(0.4)
mode(v, 0, "the action")
print("fridge pages", finish_text(v))
shot(v, "after_fridge")
v.click(163, 133 + K)          # table with the mug: single click = look at it
wait_walk(v)
v.wait(0.4)
shot(v, "table_inspect")
finish_text(v)
bar(v, 0)                      # hand, then the table: take the mug
v.click(163, 133 + K)
wait_walk(v)
v.wait(0.4)
finish_text(v)
shot(v, "mug_taken")
print("inv", v.peek(0x5a)[0], v.peek(0x6600, 2))
bar(v, 1)                      # mug selected
v.cursor(163, 133 + K)         # "Use Coffee mug with table"
v.wait(0.4)
shot(v, "status_use_with")
v.click(163, 133 + K)          # use the mug with the table
wait_walk(v)
v.wait(0.4)
shot(v, "use_mug")
finish_text(v)
mode(v, 0, "the item action")
bar(v, 1)                      # select the mug, then click it again: look at it, deselect
v.wait(0.3)
shot(v, "mug_selected")
bar(v, 1)
v.wait(0.4)
shot(v, "look_mug")
finish_text(v)
mode(v, 0, "clicking the selected item again")
bar(v, 0)                      # hand, then the hand again: deselected
bar(v, 0)
v.wait(0.3)
mode(v, 0, "clicking the hand twice")
v.click(228, 123 + K)          # door to living room
wait_walk(v)
v.wait(2.5)
finish_text(v)
shot(v, "back_living")
v.click(51, 125 + L)           # cardboard box: look at it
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
bar(v, 1)                      # the mug with the box: phrase with {item} and {obj}
v.click(51, 125 + L)
v.wait(0.6)
shot(v, "combine")
finish_text(v)
bar(v, 1)                      # mug, then the wire: no combination, only the selection switches
bar(v, 2)
v.wait(0.4)
shot(v, "switch_item")
print("in text", v.peek(IN_TEXT)[0], "selected", v.peek(SEL)[0], "(the wire)")
mode(v, 2, "an item on another item")
v.click(196, 94 + L)           # floor behind the couch: walk there, deselect
wait_walk(v)
shot(v, "behind_couch")
mode(v, 0, "a floor click")
bar(v, 0)                      # hand + box, then at once the floor: the old action is dropped
v.click(51, 125 + L)
v.wait(0.4)
v.click(140, 142 + L)          # floor behind/near chairs
wait_walk(v)
shot(v, "near_chairs")
print("in text", v.peek(IN_TEXT)[0], "(0: the box was not used)")

# ------------------------------------------------------------------ helpers for new rooms ----
def sym(name):
    """Address of a flag/variable from build/gen/state.txt."""
    for line in open(os.path.join(os.path.dirname(__file__), "..", "build", "gen", "state.txt")):
        f = line.split()
        if len(f) >= 4 and f[3] == name:
            return int(f[0][1:], 16)
    raise KeyError(name)


# Click points read off the rendered rooms (build/gen/<room>/s<shift>/base_c64_3x.png / 3),
# where the centre of an object's click shape is not on its picture (door frames, thin objects).
HIT = {("Bedroom", "DoorToBathroom"): (153, 140), ("Bedroom", "DoorToLivingRoom"): (87, 110),
       ("Bathroom", "DoorToLivingRoom"): (113, 70), ("Bathroom", "DoorToBedroom"): (243, 97),
       ("Bathroom", "Sink"): (190, 88), ("Bathroom", "Toilet"): (208, 100),
       ("Bathroom", "Shower"): (77, 88), ("Bathroom", "Towel"): (159, 74),
       ("Office", "DoorToLivingRoom"): (147, 140), ("Office", "Whiteboard"): (218, 72),
       ("Office", "Computer"): (117, 78),
       ("Hangar", "CabinetLeft"): (168, 58), ("Hangar", "CabinetCenter"): (194, 72),
       ("Hangar", "CabinetRight"): (222, 86), ("Hangar", "HangarDoorsSwitch"): (38, 90),
       ("Hangar", "TransBam"): (150, 125), ("Hangar", "DoorToAisle1"): (236, 130),
       ("Aisle1", "DoorToMainAisleFloor1"): (267, 45), ("Aisle1", "DoorToPersonalPod"): (231, 90),
       ("PersonalPod", "DoorToAisle1"): (129, 65), ("PersonalPod", "Xorox"): (86, 108),
       ("MainAisleFloor1", "DoorToAisle1"): (42, 65), ("MainAisleFloor1", "DoorToPowerCore"): (181, 85),
       ("MainAisleFloor1", "ElevatorButtonUp"): (238, 116), ("MainAisleFloor1", "Elevator"): (264, 137),
       ("PowerCore", "Reactor1"): (60, 75), ("PowerCore", "Reactor2"): (122, 50),
       ("PowerCore", "Reactor3"): (180, 75), ("PowerCore", "Panel"): (250, 107),
       ("PowerCore", "DoorToMainAisleFloor1"): (106, 137), ("WasteProcessing", "BotEmergencyOffSwitch"): (162, 38),
       ("MainAisleFloor2", "ElevatorButtonDown"): (307, 155), ("MainAisleFloor2", "ElevatorButtonUp"): (255, 129),
       ("MedicalBay", "Lever"): (93, 78), ("MedicalBay", "LeverBroken"): (93, 78),
       ("CrewBathroom", "ToiletFlooded1"): (231, 83), ("CrewBathroom", "ToiletFlooded2"): (267, 99)}


def at(room, obj):
    """Click position of an object: HIT, else the centre of its click shape in build/gen/<room>/s<shift>."""
    if (room, obj) in HIT:
        return HIT[(room, obj)]
    j = json.load(open(os.path.join(os.path.dirname(__file__), "..", "build", "gen", room,
                                    f"s{SH[room]}", "base_room.json")))
    o = next(o for o in j["objects"] if o["name"] == obj)
    x, y = o.get("shape_center", o["origin"])
    return int(x), int(y) + SH[room]          # the build shifts the room down by its shift


def click_obj(v, room, obj, double=False, use=None, hold=0.4, tag=None):
    """Click an object (double = interact; use = bar tile chosen first: 0 hand, 1-12 item),
    wait for the walk and the text; tag: screenshot of the first text page."""
    finish_text(v)               # a click while a text is shown only turns the page
    if use is not None:
        bar(v, use)
        v.wait(0.2)
    (v.double if double else v.click)(*at(room, obj))
    wait_walk(v)
    v.wait(hold)
    if tag:
        shot(v, tag)
    return finish_text(v)


def floor(v, x, y, tag):
    finish_text(v)
    v.click(x, y)
    wait_walk(v)
    shot(v, tag)


def room_change(v, room, obj):
    finish_text(v)
    v.click(*at(room, obj))
    wait_walk(v)
    v.wait(2.5)
    finish_text(v)
    print("room", v.peek(0x50)[0])


def inv(v):
    print("inv", v.peek(0x5a)[0], v.peek(0x6600, 4))


# ------------------------------------------------------------------------------- bedroom -----
room_change(v, "LivingRoom", "DoorToBedroom")
shot(v, "bedroom")
click_obj(v, "Bedroom", "Bed", double=True, tag="bed_before_nightstand")   # no badge before the nightstand
click_obj(v, "Bedroom", "Nightstand", tag="nightstand")     # inspect: the badge can be found in the bed
print("BADGE_STATUS", v.peek(sym("BADGE_STATUS"))[0], "(1 = can be found)")
click_obj(v, "Bedroom", "Nightstand", double=True, tag="nightstand_moved")
click_obj(v, "Bedroom", "Painting", double=True, tag="painting")
click_obj(v, "Bedroom", "Bed", double=True, tag="badge")      # the badge
print("BADGE_STATUS", v.peek(sym("BADGE_STATUS"))[0], "(2 = collected)")
inv(v)
click_obj(v, "Bedroom", "Nightstand", tag="nightstand_empty")   # now empty
click_obj(v, "Bedroom", "ChuckThePlant1", double=True)    # Chuck into the bar
shot(v, "chuck")
inv(v)
floor(v, 215, 78, "behind_bed")                           # floor behind the bed (occlusion)
floor(v, 125, 100, "near_chair")                          # floor near the chair

# ------------------------------------------------------------------------------ bathroom -----
room_change(v, "Bedroom", "DoorToBathroom")
shot(v, "bathroom")
click_obj(v, "Bathroom", "Sink", double=True, tag="sink_no")     # not yet: "I don't need to wash my hands"
click_obj(v, "Bathroom", "Toilet", double=True, tag="toilet")    # two lines
print("HAS_USED_TOILET", v.peek(sym("HAS_USED_TOILET"))[0])
click_obj(v, "Bathroom", "Sink", double=True, tag="sink_wash")   # now washing
print("HAS_WASHED_HANDS", v.peek(sym("HAS_WASHED_HANDS_AFTER_TOILET"))[0])
click_obj(v, "Bathroom", "Shower", use=0, tag="shower")          # hand + shower
click_obj(v, "Bathroom", "Towel", double=True, tag="towel")      # the small table appears
shot(v, "towel_taken")
inv(v)
for obj in ("Shower", "Sink", "Toilet"):                         # the towel (5th item) with each
    click_obj(v, "Bathroom", obj, use=5, tag="towel_" + obj.lower())
floor(v, 150, 120, "bath_floor")
room_change(v, "Bathroom", "DoorToLivingRoom")
shot(v, "back_living2")

# -------------------------------------------------------------------------------- office -----
room_change(v, "LivingRoom", "DoorToOffice")
shot(v, "office")
click_obj(v, "Office", "Whiteboard", tag="whiteboard")     # inspect: normal text
click_obj(v, "Office", "Whiteboard", double=True, tag="whiteboard_wipe")
v.poke(sym("CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD"), 1)   # the garage sets this (not ported yet)
click_obj(v, "Office", "Whiteboard", tag="whiteboard_pin")
click_obj(v, "Office", "Whiteboard", double=True, tag="pin")  # takes the PIN
inv(v)
click_obj(v, "Office", "Whiteboard", double=True, tag="pin_again")
click_obj(v, "Office", "Computer", double=True, tag="computer")   # CRAPTCHA text only (#28)
v.wait(4)                                                  # the CRAPTCHA counts down
v.click(55, 37)                                            # 7 - 4 = 3: light the top of the 1,
v.click(247, 56)                                           # turn off the top left of the 9
shot(v, "craptcha_solved")
v.fire()                                                   # back to the office
v.wait(3)
print("CRAPTCHA_SOLVED", v.peek(sym("CRAPTCHA_SOLVED"))[0])
finish_text(v)
floor(v, 190, 125, "office_floor")

# ---------------------------------------------- garage: the end of chapter 1, the flight -----
# The navigation update, the fuse and the PIN pad are not played: their flags are set.
for name in ("MEMORY_CARD_IS_UPDATED", "GARAGE_ELECTRICITY_BACK", "HAS_OPENED_GARAGE_DOOR",
             "HAS_ANNOUNCED_ELECTRICITY_BACK"):
    v.poke(sym(name), 1)
room_change(v, "Office", "DoorToLivingRoom")
room_change(v, "LivingRoom", "DoorToGarage")
shot(v, "garage")
click_obj(v, "Garage", "Teslol", double=True, tag="departure")
v.wait(4)
shot(v, "chapter2_code")                                   # the page with the code (#10): tools/code_test.py
print("SAVE_POINT", v.peek(sym("SAVE_POINT"))[0], "(1 = chapter 2)")
v.fire()
v.wait(4)
shot(v, "flight")                                          # chapter 2 (#30): tools/flight_test.py
print("flight state", v.peek(0x49)[0], "asteroids passed", v.peek(0x47)[0], "(0 0: the introduction)")

# ------------------------------------------------- chapter 3: the arrival in the hangar -----
for _ in range(6):                                         # the introduction of the flight
    if v.peek(0x53)[0] < 0x80:
        v.fire(); v.wait(0.3)
v.poke(0x47, 61)                                           # all asteroids passed, evading:
v.poke(0x49, 2)                                            # the flight arrives at once
v.wait(1.5)
shot(v, "arrived")
for _ in range(2):                                         # its last text has two pages
    v.fire(); v.wait(1)
v.wait(3)
shot(v, "chapter3_code")
v.fire()
v.wait(4)
shot(v, "hangar_intro")
print("SAVE_POINT", v.peek(sym("SAVE_POINT"))[0], "(2 = chapter 3)")
inv(v)                                                     # empty: the things are in the shuttle
print("intro pages", finish_text(v), "(7)")
for obj in ("CabinetLeft", "CabinetCenter", "CabinetRight", "HangarDoorsSwitch", "TransBam"):
    click_obj(v, "Hangar", obj, tag="look_" + obj.lower())
for obj in ("CabinetLeft", "CabinetCenter", "CabinetRight"):
    click_obj(v, "Hangar", obj, double=True, tag="use_" + obj.lower())
click_obj(v, "Hangar", "TransBam", double=True, tag="belongings")
inv(v)                                                     # mug, Chuck, badge, towel
click_obj(v, "Hangar", "TransBam", double=True, tag="shuttle_again")
floor(v, 252, 120, "right_of_door")                        # past the door, behind it (occlusion)
floor(v, 190, 112, "at_shuttle")
click_obj(v, "Hangar", "HangarDoorsSwitch", double=True, tag="hangar_switch")
v.wait(1.5)
shot(v, "hangar_death")
v.click(80, v.peek(0x36)[0])                               # Retry: as on arrival
v.wait(3)
shot(v, "hangar_retry")
inv(v)                                                     # empty again
finish_text(v)
click_obj(v, "Hangar", "TransBam", double=True)
inv(v)
room_change(v, "Hangar", "DoorToAisle1")                    # on to the rest of the station (#106)
shot(v, "aisle")

# ---------------------------- the first puzzle: the clone, the reactors, the elevator -----
# Bar: 1 mug, 2 Chuck, 3 badge, 4 towel; an item taken back goes to the end.
def reactors(want):
    got = [v.peek(sym(f))[0] for f in ("REACTOR1_ACTIVE", "REACTOR3_ACTIVE", "POWER_CORE_FIXED")]
    print("reactors 1, 3, power", got, "" if got == want else f"  <-- expected {want}")


room_change(v, "Aisle1", "DoorToMainAisleFloor1")
click_obj(v, "MainAisleFloor1", "Elevator", tag="elevator_stuck")
click_obj(v, "MainAisleFloor1", "ElevatorButtonUp", double=True, tag="button_no_power")
room_change(v, "MainAisleFloor1", "DoorToPowerCore")
click_obj(v, "PowerCore", "Panel", tag="panel_one")
click_obj(v, "PowerCore", "Reactor2", double=True, tag="last_reactor")
click_obj(v, "PowerCore", "Reactor3", use=2, tag="wrong_reactor")
reactors([0, 0, 0])
click_obj(v, "PowerCore", "Reactor1", use=2, tag="chuck_in_reactor")     # before he is cloned
reactors([1, 0, 0])
click_obj(v, "PowerCore", "Panel", tag="panel_two")
click_obj(v, "PowerCore", "Reactor2", double=True, tag="twin")           # Chuck back: tile 4
reactors([0, 0, 0])
inv(v)
room_change(v, "PowerCore", "DoorToMainAisleFloor1")
room_change(v, "MainAisleFloor1", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToPersonalPod")
click_obj(v, "PersonalPod", "Xorox", use=1, tag="mug_on_xorox")
click_obj(v, "PersonalPod", "Xorox", use=4, tag="clone")                 # the clone: tile 5
click_obj(v, "PersonalPod", "Xorox", use=5, tag="another_chuck")
inv(v)
room_change(v, "PersonalPod", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToMainAisleFloor1")
room_change(v, "MainAisleFloor1", "DoorToPowerCore")
click_obj(v, "PowerCore", "Reactor3", use=5, tag="clone_in_reactor")
reactors([0, 1, 0])
click_obj(v, "PowerCore", "Reactor1", use=4, tag="three_reactors")
reactors([1, 1, 1])
click_obj(v, "PowerCore", "Panel", tag="panel_three")
click_obj(v, "PowerCore", "Reactor1", double=True, tag="plants_stay")
reactors([1, 1, 1])
v.click(*at("PowerCore", "DoorToMainAisleFloor1"))
wait_walk(v)
v.wait(4)
shot(v, "power_code")
print("SAVE_POINT", v.peek(sym("SAVE_POINT"))[0], "(3 = power restored)")
v.fire()
v.wait(4)
click_obj(v, "MainAisleFloor1", "Elevator", tag="elevator_fixed")
v.double(*at("MainAisleFloor1", "ElevatorButtonUp"))
wait_walk(v)
v.wait(3)
shot(v, "floor2")
print("room", v.peek(0x50)[0], f"({list(SH).index('MainAisleFloor2')} = main aisle, floor 2)")

# ---------------------------- the second puzzle: the magazine, the code, the cleaning bot -----
# Bar: 1 mug, 2 badge, 3 towel, 4 magazine
def elevator(room, button):
    v.double(*at(room, button))
    wait_walk(v)
    v.wait(3)
    finish_text(v)


def terminal_key(key):
    """Click a button of the bot terminal (A-Z, ESC, ENTER); the places come from the program."""
    gen = os.path.join(os.path.dirname(__file__), "..", "build", "gen")
    num = next(ln.split()[0] for ln in open(f"{gen}/minigames.txt") if ln.split()[1] == "BotTerminal")
    lbl = {ln.split()[2]: int(ln.split()[1], 16) - 0x4000 for ln in open(f"{gen}/mg_{num}.lbl")}
    with open(f"{gen}/mg_{num}.bin", "rb") as f:
        prog = f.read()
    n = {"ESC": 26, "ENTER": 27}.get(key) or ord(key) - ord("A")
    col, row, width = (prog[lbl[t] + n] for t in (".btn_col", ".btn_row", ".btn_w"))
    v.click(col * 8 + width * 4, row * 8 + 12)
    v.wait(0.3)


room_change(v, "MainAisleFloor2", "DoorToRecreationRoom")
click_obj(v, "RecreationRoom", "Bookshelf", double=True, tag="byte_buzz")
click_obj(v, "RecreationRoom", "Chair1", use=4, tag="chair_magazine")
room_change(v, "RecreationRoom", "DoorToMainAisleFloor2")                 # puts it back
inv(v)
room_change(v, "MainAisleFloor2", "DoorToRecreationRoom")
for n in range(2, 7):                                                   # the fifth is Retro Gamer
    click_obj(v, "RecreationRoom", "Bookshelf", double=True, tag=f"bookshelf{n}")
click_obj(v, "RecreationRoom", "Chair1", use=4, tag="chair_retro")
print("BOOKS_CHECKED", v.peek(sym("BOOKS_CHECKED"))[0], "(5)")
room_change(v, "RecreationRoom", "DoorToMainAisleFloor2")
inv(v)
elevator("MainAisleFloor2", "ElevatorButtonDown")
room_change(v, "MainAisleFloor1", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToPersonalPod")
click_obj(v, "PersonalPod", "Chair", use=4, tag="read_magazine")
print("READ_ABOUT_KINAMO_CHEAT_CODE", v.peek(sym("READ_ABOUT_KINAMO_CHEAT_CODE"))[0], "(1)")
room_change(v, "PersonalPod", "DoorToAisle1")
# the bot at work: the trash wakes it up, it kills, Retry
room_change(v, "Aisle1", "DoorToWasteProcessing")
click_obj(v, "WasteProcessing", "BotEmergencyOffSwitch", double=True, tag="bot_switch")
click_obj(v, "WasteProcessing", "TrashWithRubberBall", double=True, tag="bot_interested")
print("VACUUMBOT_MODE", v.peek(sym("VACUUMBOT_MODE"))[0], "(1)")
v.wait(2.5)
click_obj(v, "WasteProcessing", "TrashWithRubberBall", double=True, tag="bot_waits")
v.poke(sym("VACUUMBOT_MODE"), 2)                                         # it hunts, he stands
v.wait(5)
shot(v, "bot_kills")
v.click(84, 139)                                                         # Retry
v.wait(3)
finish_text(v)
print("VACUUMBOT_MODE", v.peek(sym("VACUUMBOT_MODE"))[0], "(0)")
room_change(v, "WasteProcessing", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToMainAisleFloor1")
room_change(v, "MainAisleFloor1", "DoorToControlRoom")
click_obj(v, "ControlRoom", "WasteProcessingMainframe", tag="bot_running")
for code, bot in (("DOWNDOWN", 0), ("UPUPDOWN", 1)):
    click_obj(v, "ControlRoom", "ControlTerminal", double=True, tag="terminal_text")
    v.wait(2.5)
    for ch in code:
        terminal_key(ch)
    shot(v, "terminal_" + code.lower())
    terminal_key("ENTER")
    v.wait(4)
    shot(v, "result_" + code.lower())
    finish_text(v)
    print("VACUUMBOT_DISABLED", v.peek(sym("VACUUMBOT_DISABLED"))[0], f"({bot})")
click_obj(v, "ControlRoom", "WasteProcessingMainframeOff", tag="bot_disabled")
click_obj(v, "ControlRoom", "ControlTerminal", double=True, tag="terminal_done")
room_change(v, "ControlRoom", "DoorToMainAisleFloor1")
room_change(v, "MainAisleFloor1", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToWasteProcessing")
shot(v, "bot_off")
click_obj(v, "WasteProcessing", "BotEmergencyOffSwitch", double=True, tag="bot_switch_off")
click_obj(v, "WasteProcessing", "TrashWithRubberBall", double=True, tag="ball")
print("FOUND_RUBBER_BALL", v.peek(sym("FOUND_RUBBER_BALL"))[0], "(1)")
inv(v)
click_obj(v, "WasteProcessing", "TrashWithRubberBall", double=True, tag="no_more")

# ---------------- the third puzzle: glass, lever, Jerrick, Puempel 3000, hot water, drain -----
# Bar: 1 mug, 2 badge, 3 towel, 4 Retro Gamer, 5 rubber ball
def flags(*names):
    print("  ".join(f"{n} {v.peek(sym(n))[0]}" for n in names))


room_change(v, "WasteProcessing", "DoorToAisle1")
room_change(v, "Aisle1", "DoorToMainAisleFloor1")
elevator("MainAisleFloor1", "ElevatorButtonUp")
room_change(v, "MainAisleFloor2", "DoorToMedicalBay")
click_obj(v, "MedicalBay", "Lever", double=True, tag="lever_stuck")
click_obj(v, "MedicalBay", "Lever", use=1, tag="coffee")                 # the mug is gone: all move up
click_obj(v, "MedicalBay", "Lever", double=True, tag="lever_snaps")      # 5 lever arm
click_obj(v, "MedicalBay", "LeverBroken", use=5, tag="lever_broken")
click_obj(v, "MedicalBay", "MedicalEquipment", double=True, tag="glass") # 6 glass
click_obj(v, "MedicalBay", "MedicalEquipment", double=True, tag="no_second_glass")
room_change(v, "MedicalBay", "DoorToMainAisleFloor2")
room_change(v, "MainAisleFloor2", "DoorToMessHall")
click_obj(v, "MessHall", "Fridge", use=3, tag="magazine_fridge")
click_obj(v, "MessHall", "SpaceColaDispenser", use=6, tag="cola")
for n in range(1, 9):                                                    # 7 Zero-Gummies
    click_obj(v, "MessHall", "VendingMachine", double=True, tag=f"snack{n}")
click_obj(v, "MessHall", "Fridge", double=True, tag="icicle")            # 8 icicle
print("ICICLE_MELT_COUNT", v.peek(sym("ICICLE_MELT_COUNT"))[0], "(3)")
inv(v)
room_change(v, "MessHall", "DoorToMainAisleFloor2")
room_change(v, "MainAisleFloor2", "DoorToDormitory")
click_obj(v, "Dormitory", "Cabinet3WithNote", double=True, tag="note")   # 9 note
click_obj(v, "Dormitory", "JerrickCabinet", double=True, tag="jerrick_hisses")
click_obj(v, "Dormitory", "JerrickCabinet", use=4, tag="jerrick_plays")  # the ball is gone
flags("JERRICK_SLEEPING", "BALL_HALVES_ON_FLOOR")
room_change(v, "Dormitory", "DoorToCrewBathroom")
shot(v, "water_jets")
v.poke(0x37, 78, 0, 132)                                                 # into the way of a jet
v.wait(3)
shot(v, "boiled")
v.click(84, 139)                                                         # Retry
v.wait(3)
finish_text(v)
room_change(v, "CrewBathroom", "DoorToDormitory")
click_obj(v, "Dormitory", "RubberBallHalves", use=4, tag="puempel")      # 8 plunger
inv(v)
room_change(v, "Dormitory", "DoorToCrewBathroom")
v.poke(0x37, 100, 0, 120)                                                # past the jets
click_obj(v, "CrewBathroom", "ToiletFlooded2", use=8, tag="toilet2")
flags("TOILET1_FIXED", "TOILET2_FIXED", "DRAIN_VISIBLE")
click_obj(v, "CrewBathroom", "ToiletFlooded1", use=8, tag="toilet1")     # the plunger is gone
flags("TOILET1_FIXED", "TOILET2_FIXED", "DRAIN_VISIBLE")
click_obj(v, "CrewBathroom", "DrainGrate", double=True, tag="drain_clogged")
click_obj(v, "CrewBathroom", "DrainGrate", use=4, tag="drain_cola")      # 7 empty glass
click_obj(v, "CrewBathroom", "DrainGrate", double=True, tag="clippy")    # 8 paperclip
click_obj(v, "CrewBathroom", "DrainGrate", double=True, tag="drain_empty")
inv(v)
room_change(v, "CrewBathroom", "DoorToDormitory")
room_change(v, "Dormitory", "DoorToMainAisleFloor2")
print("ICICLE_MELT_COUNT", v.peek(sym("ICICLE_MELT_COUNT"))[0], "(1)")
click_obj(v, "MainAisleFloor2", "ElevatorButtonDown", double=True, tag="icicle_melted")
inv(v)
print("room", v.peek(0x50)[0], "(still the aisle of floor 2)")
elevator("MainAisleFloor2", "ElevatorButtonDown")
print("room", v.peek(0x50)[0], "(main aisle, floor 1)")

# ---------------------- the cabin and Space-Wrex (#42, #44, #50, #97) -----------------------
def slot(name):
    """Bar tile (1-12) of an item, whatever its place."""
    import re
    src = open(os.path.join(os.path.dirname(__file__), "..", "build", "gen", "game_data.s")).read()
    items = re.findall(r"tile_(\w+), \d+", src)                 # item_table, in the order of the item numbers
    return v.peek(0x6600, 12).index(items.index(name)) + 1


HIT.update({("MasterCabin", "PortraitOfCommander"): (163, 46), ("MasterCabin", "Uniform"): (91, 88)})
elevator("MainAisleFloor1", "ElevatorButtonUp")
click_obj(v, "MainAisleFloor2", "DoorToMasterCabin", tag="cabin_locked")
click_obj(v, "MainAisleFloor2", "DoorToMasterCabin", use=0, tag="cabin_hand")
click_obj(v, "MainAisleFloor2", "DoorToMasterCabin", use=slot("Clip"), tag="cabin_clip")
flags("CABIN_UNLOCKED")
room_change(v, "MainAisleFloor2", "DoorToMasterCabin")
shot(v, "cabin")
click_obj(v, "MasterCabin", "Uniform", use=0, tag="uniform")
click_obj(v, "MasterCabin", "PortraitOfCommander", use=0, tag="portrait_not_yet")
click_obj(v, "MasterCabin", "Computer", use=slot("ZeroGummies"), tag="gummies_not_yet")
v.poke(sym("KNOWS_ABOUT_TRIPLESEC"), 1)                                  # floor 3 sets it later
click_obj(v, "MasterCabin", "Computer", use=slot("ZeroGummies"), tag="fingerprint")
click_obj(v, "MasterCabin", "PortraitOfCommander", use=0, tag="portrait")
shot(v, "cabin_empty")
inv(v)
room_change(v, "MasterCabin", "DoorToMainAisleFloor2")
room_change(v, "MainAisleFloor2", "DoorToRecreationRoom")
click_obj(v, "RecreationRoom", "Arcade", use=0, tag="arcade")
v.wait(2)
shot(v, "wrex_page")
v.fire(); v.wait(1)
shot(v, "wrex_ready")
v.fire()
v.poke(0x50, 0, 0, 78, 0, 0, 130, 0, 0, 0, 0, 0x40, 0)                   # right above the arm, slow
v.wait(2)
shot(v, "wrex_won")
flags("WON_NASA_MEDAL")
v.fire()                                                                 # back to the room
v.wait(3)
finish_text(v)
shot(v, "medal")
inv(v)

# ------------- the reception, the security lock and save point 4 (#53, #54, #98, #100) -------------
HIT.update({("Reception", "LaserBarrier"): (144, 83), ("Reception", "CardReader"): (194, 74),
            ("Reception", "PunchCardMachine"): (128, 53)})
D3 = "SecretaryRobotDistracted"
SEC, CON = "SecurityLock", "SecurityConsoleLocked"


def use(room, item, obj, tag):
    click_obj(v, room, obj, use=slot(item), tag=tag)


room_change(v, "RecreationRoom", "DoorToMainAisleFloor2")
room_change(v, "MainAisleFloor2", "DoorToMessHall")
click_obj(v, "MessHall", "Fridge", double=True, tag="icicle_again")
room_change(v, "MessHall", "DoorToMainAisleFloor2")                      # 2
elevator("MainAisleFloor2", "ElevatorButtonUp")                          # 1
print("ICICLE_MELT_COUNT", v.peek(sym("ICICLE_MELT_COUNT"))[0], "(1)")
shot(v, "reception")
for what in (0, slot("Towel")):                                          # both deaths, Retry each time
    click_obj(v, "Reception", "LaserBarrier", use=what)
    v.wait(1.5)
    shot(v, "laser_death")
    v.click(84, v.peek(0x36)[0])
    v.wait(3)
    finish_text(v)
print("ICICLE_MELT_COUNT", v.peek(sym("ICICLE_MELT_COUNT"))[0], "(still 1)")
use("Reception", "Badge", "CardReader", "badge_denied")
use("Reception", "Badge", "SecretaryRobot", "a38_info")
use("Reception", "RetroMagazine", "LaserBarrier", "robot_distracted")
flags("SECRETARY_DISTRACTED")
click_obj(v, "Reception", "PunchcardShelf", use=0, tag="template")       # behind the desk
use("Reception", "PunchCardTemplate", "PunchCardMachine", "no_spike")
use("Reception", "Icicle", "PunchCardMachine", "icicle_spike")
use("Reception", "PunchCardTemplate", "PunchCardMachine", "a38")
use("Reception", "PunchCardA38", D3, "a38_verified")
use("Reception", "Badge", "CardReader", "badge_granted")
use("Reception", "Uniform", D3, "uniform_robot")
use("Reception", "NasaMedal", D3, "medal_too_early")
use("Reception", "PortraitOfCommander", D3, "portrait_robot")
use("Reception", "NasaMedal", D3, "key_card")
inv(v)
room_change(v, "Reception", "DoorToSecurityLock")
click_obj(v, SEC, "DoorToMainAisleFloor3Locked", tag="lock_door")
click_obj(v, SEC, CON, use=0, tag="triplesec")
use(SEC, "Fingerprint", CON, "finger_too_early")
use(SEC, "AstralBodyNote", CON, "console_1")
use(SEC, "Fingerprint", CON, "console_2")
use(SEC, "KeyCard", CON, "console_3")
flags("CONSOLE_KNOWS", "CONSOLE_ARE", "CONSOLE_OWN", "SECURITY_DOOR_OPEN")
room_change(v, SEC, "DoorToReception")                                   # the dress code check waits
room_change(v, "Reception", "DoorToSecurityLock")
use(SEC, "Uniform", CON, "dress_code")
flags("SECURITY_DOOR_OPEN")
shot(v, "lock_open")
v.click(*at(SEC, "DoorToMainAisleFloor3"))
wait_walk(v)
v.wait(2)
shot(v, "science_code")                                                  # CT5Q CLTD
v.fire()
v.wait(3)
finish_text(v)
shot(v, "science_aisle")
print("room", v.peek(0x50)[0], f"({list(SH).index('MainAisleFloor3')} = main aisle, floor 3)")
inv(v)

# ---------- the aisle, the teleporter and its calibration (#52, #55, #56, #95, #101, #103) ----------
HIT.update({("MainAisleFloor3", "DoorToCrewGalleyRoom"): (116, 95), ("MainAisleFloor3", "BiometricScannerLocked"): (135, 92),
            ("SpaceStationTeleporterRoom", "Monitor"): (198, 54), ("SpaceStationTeleporterRoom", "MainSwitchOff"): (160, 58),
            ("SpaceStationTeleporterRoom", "MainSwitchOn"): (160, 58)})
A3, TP = "MainAisleFloor3", "SpaceStationTeleporterRoom"
bar(v, slot("ZeroGummiesBag"))
v.cursor(*at(A3, "DoorToSecurityLock"))                                  # "Use empty Zero-Gummies bag with security lock"
v.wait(0.4)
shot(v, "status_two_rows")
v.cursor(300, 30)
v.wait(0.4)
shot(v, "status_one_row")
bar(v, slot("ZeroGummiesBag"))                                           # the item again: deselected
finish_text(v)
click_obj(v, A3, "DoorToCrewGalleyRoom", tag="galley_later")
click_obj(v, A3, "DoorToVRDeck", tag="vr_later")
use(A3, "Badge", "BiometricScannerLocked", "scanner_badge")
room_change(v, A3, "DoorToSpaceStationTeleporterRoom")
click_obj(v, TP, "MainSwitchOff", use=0, tag="switch_not_yet")
use(TP, "Badge", "Monitor", "teleporter_item")


def calibration():
    click_obj(v, TP, "Console", use=0)
    v.wait(1.5)
    while v.peek(0x40)[0] == 0:                                          # mode: the introduction
        v.fire(); v.wait(0.2)


calibration()
shot(v, "calibration")
v.fire(); v.wait(0.3)                                                    # fire does nothing here
assert v.peek(0x40)[0] == 1
code = bytes(v.peek(0x4000, 0x400))                                      # Quit: RUN/STOP, by patching its lda $dc01
key = 0x4000 + code.index(b"\xad\x01\xdc")
v.poke(key, 0xa9, 0x7f, 0xea)
v.wait(3)
flags("SPACE_STATION_TELEPORTER_STATUS")                                 # 0
calibration()
v.poke(0x5f, 25, 0)                                                      # half a second left
v.wait(1.5)
shot(v, "calibration_lost")
v.fire(); v.wait(3)
flags("SPACE_STATION_TELEPORTER_STATUS")                                 # 1
calibration()
for _ in range(80):                                                      # hold the crosshair on the Moon
    v.poke(0x4b, 0, 0, 0, 0, 0, 0x80, 0, 0, 0x80, 0)
    if v.peek(0x40)[0] != 1:
        break
shot(v, "calibration_won")
v.fire(); v.wait(3)
finish_text(v)
flags("SPACE_STATION_TELEPORTER_STATUS")                                 # 2
click_obj(v, TP, "MainSwitchOff", use=0, tag="switch_on")
shot(v, "teleporter_on")
click_obj(v, TP, "MainSwitchOn", use=0, tag="switch_off")                # has to be calibrated again
flags("TELEPORTER_ON", "SPACE_STATION_TELEPORTER_STATUS")
v.poke(sym("SPACE_STATION_TELEPORTER_STATUS"), 2)
click_obj(v, TP, "MainSwitchOff", use=0)
click_obj(v, TP, "TeleporterOn", use=0, tag="moon_here_i_come")
v.wait(5)
shot(v, "moon_code")                                                     # the page of save point 5
# The Moon: tools/moon_test.py (make moontest). From the return to the ending: tools/aftermoon_test.py.
v.quit()
