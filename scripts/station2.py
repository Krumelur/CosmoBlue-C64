"""Level "SpaceStationFloor2" - the crew floor of Orbital Station E-17 (#106).
First round: walkable and connected, without puzzles, items and mini-games; see station1.py.
The closet has no door in the original (ROOMS.md) and is left out.
"""
from cbscript import room

SCENES = "res://scenes/rooms/SpaceStationFloor2/"


# ---------------------------------------------------------------- main aisle, lift -----
AISLE_F2 = room("MainAisleFloor2", SCENES + "MainAisle/main_aisle_floor2.tscn")
# LOGIC: main_aisle_floor2.gd:3, ICICLE_MELT_COUNT counts down on every visit (room.gd:68-84)
# LOGIC: main_aisle_floor2.gd:7-32, the commander's cabin is locked until the paperclip
#        pressed RESET (CABIN_UNLOCKED); it has its own texts while locked. Open for now.


@AISLE_F2.on_interact("Elevator")
def _(s):
    s.say("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")


@AISLE_F2.on_interact("ElevatorButtonUp")
def _(s):
    s.sfx("CLICK")
    s.goroom("Reception", "MarkerElevator")


@AISLE_F2.on_interact("ElevatorButtonDown")
def _(s):
    # LOGIC: main_aisle_floor2.gd:47-52, a melting icicle first: press the button again
    s.sfx("CLICK")
    s.goroom("MainAisleFloor1", "MarkerElevator")


# ---------------------------------------------------------------- mess hall ------------
MESS = room("MessHall", SCENES + "MessHall/mess_hall.tscn")
# LOGIC: mess_hall.gd:26-31, Fridge: the icicle (ICICLE_MELT_COUNT)
# LOGIC: mess_hall.gd:33-49, VendingMachine: seven snacks, the last are the Zero-Gummies
# LOGIC: mess_hall.gd:60-70, magazine on the fridge, empty glass into the dispenser


@MESS.on_interact("SpaceColaDispenser")
def _(s):
    s.say("I\u2019m not touching this with my bare hands. It may be zero-most-of-anything, but it\u2019s highly acidic.")


# ---------------------------------------------------------------- medical bay ----------
MEDICAL = room("MedicalBay", SCENES + "MedicalBay/medical_bay.tscn")
# LOGIC: medical_bay.gd:23-28, MedicalEquipment: take an empty glass
# LOGIC: medical_bay.gd:30-39,52-56, Lever: stuck until DRANK_COFFEE, then it snaps (LeverArm)
# The glass is parked outside the room in the scene (an item for the inventory).
MEDICAL.hidden("EmptyGlass")


@MEDICAL.on_interact("FirstAidSupplies")
def _(s):
    s.say("I'm in good healthy condition. Just hungry. I don't need any medication.")


# ---------------------------------------------------------------- recreation room ------
RECREATION = room("RecreationRoom", SCENES + "RecreationRoom/recreation_room.tscn")
# LOGIC: recreation_room.gd:15-19, an uninteresting magazine is put back on leaving
# LOGIC: recreation_room.gd:30-32, Arcade: the mini-game LunarLander
# LOGIC: recreation_room.gd:37-65, Bookshelf: BOOKS_CHECKED, the Retro Gamer magazine
# LOGIC: recreation_room.gd:70-83, magazines on the chairs


@RECREATION.on_enter
def _(s):
    s.intro("This is where the crew often hangs out if they're waiting for departure to the next party.")


for _obj in ("Chair1", "Chair2"):
    RECREATION.on_interact(_obj)(lambda s: s.say(
        "A comfortable chair. Still: If I had something interesting to read I would prefer doing so in my own private cabin."))


@RECREATION.on_interact("GalacticGlide")
def _(s):
    s.say("I would need an opponent.")


# ---------------------------------------------------------------- dormitory ------------
DORMITORY = room("Dormitory", SCENES + "Dormitory/dormitory.tscn")
# LOGIC: dormitory.gd:8-9,62-69, Jerrick's animations and sounds; rubber ball (JERRICK_SLEEPING)
# LOGIC: dormitory.gd:18-25, Cabinet3WithNote: take the note "ASTRAL BODY"
# LOGIC: dormitory.gd:41-78, items on Jerrick; lever arm and ball halves make the Pümpel 3000


@DORMITORY.on_enter
def _(s):
    s.intro("It's quiet in here on weekends except for one very special crew member. Hi Jerrick!")


for _obj in ("BunkBed1", "BunkBed2", "BunkBed3", "BunkBed4"):
    DORMITORY.on_interact(_obj)(lambda s: s.say("Prio 1: Find sandwich. Prio 2: Sleep."))


@DORMITORY.on_interact("JerrickCabinet")
def _(s):
    s.say("Alright, alright, Jerrick! No need to turn into a mini tiger. I\u2019ll back off...for now.")


# ---------------------------------------------------------------- crew bathroom --------
BATHROOM_E17 = room("CrewBathroom", SCENES + "CrewBathroom/crew_bathroom.tscn")
# LOGIC: crew_bathroom.gd:21-37,139-154, two water jets cross the room and kill; they are only
#        part of the picture here
# LOGIC: crew_bathroom.gd:20, HAS_SEEN_CREW_BATHROOM_MESS and the dripping sound
# LOGIC: crew_bathroom.gd:40-70, drain grate and paperclip
# LOGIC: crew_bathroom.gd:88-136, the Pümpel 3000 on the toilets; the fixed variants of sinks,
#        showers and toilets, the flooded tiles
BATHROOM_E17.decoration("FloodedTile1", "FloodedTile2", "FloodedTile3",
                        "FloodedTile4", "FloodedTile5",
                        "WaterJetStarterPos1", "WaterJetStarterPos2", "WaterJetStarterPos3")


@BATHROOM_E17.on_enter
def _(s):
    s.intro("What in the galaxy...? The sinks are hissing, the showers are steaming, and the toilet\u2019s doing its best impression of a geyser. Some pipes must be blocked.")


for _obj in ("Sink1", "Sink2"):
    BATHROOM_E17.on_interact(_obj)(lambda s: s.say("I cannot touch this, it's too hot."))
for _obj in ("ToiletFlooded1", "ToiletFlooded2"):
    BATHROOM_E17.on_interact(_obj)(lambda s: s.say("Ugh. I don't want to put my hands into this...stuff."))


@BATHROOM_E17.on_interact("Shower1")
def _(s):
    s.say("This shower would boil me like a lobster.")


@BATHROOM_E17.on_interact("Shower2")
def _(s):
    s.say("This shower doesn't work.")


# ---------------------------------------------------------------- commander's cabin ----
CABIN = room("MasterCabin", SCENES + "MasterCabin/master_cabin.tscn")
# LOGIC: master_cabin.gd:12-17, PortraitOfCommander: taken once KNOWS_ABOUT_TRIPLESEC
# LOGIC: master_cabin.gd:22-24, Uniform: take it
# LOGIC: master_cabin.gd:34-43, Zero-Gummies on the computer: the fingerprint


@CABIN.on_enter
def _(s):
    s.intro("This is the commander's quarters. Quite space-y (drum roll). I better not touch anything - if possible.")


@CABIN.on_interact("Bed")
def _(s):
    s.say("Would you not consider it slightly awkward to take a nap in your boss's bed?")


@CABIN.on_interact("LockedDoorToBathroom")
def _(s):
    s.say("No, really not. I'm not opening the door to the Commander's bathroom.")


@CABIN.on_interact("Computer")
def _(s):
    s.say("I'm not going near the Commander's computer. I respect the guy too much. Also: There's an old, dried, chewing gum stuck to the ENTER key. Gross.")


@CABIN.on_inspect("PortraitOfCommander")
def _(s):
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("A hyper realistic portrait of our fearless leader, the Orbital Station's Commander, wearing his parade uniform and his unique platinum medal",
          "from the 'Nebula Academy of Stellar Ambitions' (N.A.S.A.), where dreams go to space and egos inflate exponentially.")
