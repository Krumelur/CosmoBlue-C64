"""Level "SpaceStationFloor1" - lowermost floor of Orbital Station E-17: hangar (#32).
Translated from Godot/scenes/rooms/SpaceStationFloor1/hangar/hangar.gd.

The other rooms of this floor follow the hangar. First round of the station (#106): all rooms
can be walked through, without puzzles, items and mini-games. Every place where the original
needs more than a picture and a text is marked "# LOGIC: <file.gd:line>, <what>"; the floors 2
and 3 are in station2.py and station3.py. How they are written:
- A door DoorTo<Room> needs no script: the engine goes to the room's MarkerDoorTo<this room>.
  Doors that need a puzzle in the original are open for now.
- First visit: s.intro(...) in on_enter. It declares the flag SEEN_<room>.
- Things from chapter 1 are the same items as there (import them), so has(MUG) works everywhere.

C64 simplifications:
- The original gives the player four new objects of the hangar (hangar.gd:44-47). Here the
  items of chapter 1 come back: the flight made them "gone", pickup() gives them to the player
  again. So they keep the names and descriptions of chapter 1.
"""
from cbscript import room, save_point
from state import HAS_BELONGINGS
from home import MUG
from bedroom import CHUCK, BADGE
from bathroom import TOWEL

HANGAR = room("Hangar", "res://scenes/rooms/SpaceStationFloor1/hangar/hangar.tscn")

# Chapter 3 (#10): the arrival. The four things are in the shuttle (HAS_BELONGINGS is not set).
# scripts/garage.py shows the page with the code after the flight.
CHAPTER3 = save_point(2, "Chapter 3", HANGAR, "DefaultMarker", gone=[MUG, CHUCK, BADGE, TOWEL])


# ---------------------------------------------------------------- hangar ---------------
@HANGAR.on_enter
def _(s):
    s.intro("Touchdown! This is the hangar on the lowermost level of Orbital Station E-17.",
            "The teleporter to the Moon is up on level three. So the plan is:",
            "1. Get to the teleporter.",
            "2. Beam to the Moon.",
            "3. Grab my sandwich and get back home for brunch.",
            "As expected, it's pretty quiet. Weekend shifts are practically non-existent.",
            "The only thing I can hear is a faint swirling sound somewhere down the aisle.")


def hangar_interact(obj, line):
    @HANGAR.on_interact(obj)
    def _(s):
        s.say(line)


hangar_interact("CabinetCenter", "A cargo cabinet full of docking gear and spare parts. Nothing I want now. All I need is that sandwich.")
hangar_interact("CabinetLeft", "A maintenance cabinet with the usual tools. Normally I\u2019d be tempted, but not today. Sandwich first, everything else later.")
hangar_interact("CabinetRight", "Emergency supplies and random station hardware. I\u2019m sure it matters to someone. To me? Not until I\u2019ve secured my Cosmo-Blue breakfast.")


@HANGAR.on_interact("HangarDoorsSwitch")
def _(s):
    s.sfx("CLICK")                                  # hangar.gd:36, while the text shows
    s.say("Just a tap of a button and we'll get to see the beauty of space...")
    s.die("Vacuum-Induced Fatality: You are dead.",
          "Fascinating. As you're propelled into the infinite void, it becomes evident that a space suit would have been appropriate. A miscalculation, perhaps, for one embarking on a mission to explore unknown worlds. Retry or give up?")


@HANGAR.on_interact("TransBam")
def _(s):
    with s.if_not(HAS_BELONGINGS):
        s.set(HAS_BELONGINGS)
        # say_localized() does not wait: the things are in the bar while the text shows
        for thing in (MUG, CHUCK, BADGE, TOWEL):    # hangar.gd:44-47
            s.pickup(thing.name)
        s.say("Good idea. I should grab all my belongings.")
        s.end()
    s.say("I cannot leave now. There's work to be done.")


# ---------------------------------------------------------------- aisle ----------------
AISLE1 = room("Aisle1", "res://scenes/rooms/SpaceStationFloor1/aisle_l2_1/aisle_l2_1.tscn")


# ---------------------------------------------------------------- waste processing -----
WASTE = room("WasteProcessing", "res://scenes/rooms/SpaceStationFloor1/waste_processing/wasteprocessing.tscn")
# LOGIC: wasteprocessing.gd:12-26,77-89, the cleaning bot: it walks around, closes in after the
#        trash is touched, follows the player and kills him; VACUUMBOT_STATE IDLING shows
#        VacuumBotDisabled instead. Here it is only part of the picture (the build does not
#        export it as an object).
# LOGIC: wasteprocessing.gd:47-51, BotEmergencyOffSwitch: click and text, depends on the bot
# LOGIC: wasteprocessing.gd:53-66, TrashWithRubberBall: interact (bot reaction, RubberBall)
# Four piles that cannot be seen anyway (under another one or behind the bar) are only part of
# the picture: with them the room would have more than 32 objects.
WASTE.decoration("Trash2", "Trash23", "Trash24", "Trash25")


@WASTE.on_enter
def _(s):
    # LOGIC: wasteprocessing.gd:28-31, the introduction only while the bot is cleaning
    s.intro("What's with the cleaning bot? Looks like it\u2019s completely lost its marbles. Something\u2019s not right here. Either it\u2019s malfunctioning, or it\u2019s got a vendetta against trash.")


@WASTE.on_inspect("TrashWithRubberBall")
def _(s):
    # LOGIC: wasteprocessing.gd:37-40, another text once FOUND_RUBBER_BALL
    s.say("Hmm...there\u2019s something round and kinda elastic in here. No clue what it is, but hey, maybe it\u2019ll be useful?")


# ---------------------------------------------------------------- unfinished room ------
UNFINISHED = room("UnfinishedRoom", "res://scenes/rooms/SpaceStationFloor1/unfinished_room/unfinished_room.tscn")


@UNFINISHED.on_enter
def _(s):
    s.intro("The planning for the use of this room resembles a project in a large corporation: lots of visions, and in the end nothing comes out of it. Essentially, it\u2019s E-17\u2019s graveyard of promises. Estimated completion: \u201cSoon\u2122\u201d. Translation: never.")


# ---------------------------------------------------------------- personal pod ---------
POD = room("PersonalPod", "res://scenes/rooms/SpaceStationFloor1/personal_pod/personal_pod.tscn")
# LOGIC: personal_pod.gd:20-33, Chuck on the Xorox makes a clone (ChuckThePlant3)
# LOGIC: personal_pod.gd:35-55, magazines on the chair and table; READ_ABOUT_KINAMO_CHEAT_CODE


@POD.on_enter
def _(s):
    s.intro("My quarters. Compact, functional, and slightly claustrophobic. At least I don't have to stay in the crew's dormitory one level up.")


@POD.on_interact("Chair")
def _(s):
    s.say("If I had a book, I would sit down and read. This is my space and nobody is going to disturb me in here.")


@POD.on_interact("Xorox")
def _(s):
    s.say("I don't need a third hand.")


# ---------------------------------------------------------------- main aisle, lift -----
AISLE_F1 = room("MainAisleFloor1", "res://scenes/rooms/SpaceStationFloor1/MainAisle/main_aisle_floor1.tscn")
# LOGIC: main_aisle_floor1.gd:5-13, without POWER_CORE_FIXED the elevator is ElevatorStuck and
#        the button says "It doesn't work. I presume there's no power." (:38). Open for now.
AISLE_F1.shown("ElevatorFixed")
AISLE_F1.hidden("ElevatorStuck")


@AISLE_F1.on_interact("LevelNumber")
def _(s):
    s.say("I should use the elevator instead.")


@AISLE_F1.on_interact("ElevatorFixed")
def _(s):
    s.say("I should maybe try the 'UP' button.")


@AISLE_F1.on_interact("ElevatorButtonUp")
def _(s):
    s.sfx("CLICK")
    s.goroom("MainAisleFloor2", "MarkerElevator")


# ---------------------------------------------------------------- control room ---------
CONTROL = room("ControlRoom", "res://scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn")
# LOGIC: control_room.gd:9-24, result of the code mini-game on entering; the waste mainframe's
#        lights stop once the bot is disabled
# LOGIC: control_room.gd:59-69, ControlTerminal: starts the mini-game DisableVacuumBot
# LOGIC: control_room.gd:74-82, WasteProcessingMainframe: other text once the bot is disabled,
#        KINAMO_MAINFRAME_STATUS
# LOGIC: control_room.gd:88-112, the Retro Gamer magazine on terminal and mainframe


@CONTROL.on_enter
def _(s):
    s.intro("The control room is busy as always with its mainframes buzzing. All seems normal in here.")


for _obj in ("NavigationMainframe", "HabitatMaintenanceMainframe", "WasteProcessingMainframe",
             "PowerPlantMainframe"):
    CONTROL.on_interact(_obj)(lambda s: s.say(
        "The mainframes are the heart of the station. Just like SkyWet, these computers control everything (dudu dum-du-dum). I can't access them directly, but I can interact with the terminal."))


@CONTROL.on_inspect("WasteProcessingMainframe")
def _(s):
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("Kinamo-Tech Waste Processing Mainframe: 'Keeping Space Clean Since 1982!'. Of course it\u2019s a Kinamo mainframe - these guys are building anything these days.",
          "Their freaky AI must be controlling it. SOLID WASTE VOLUME: 35.7% CAPACITY. CLEANING-ROBOT: ON DUTY.")


# ---------------------------------------------------------------- power core -----------
CORE = room("PowerCore", "res://scenes/rooms/SpaceStationFloor1/power_core/power_core.tscn")
# LOGIC: power_core.gd:49-59,103-111, taking a plant out of an active reactor (the last one
#        leads to the dark power core)
# LOGIC: power_core.gd:61-78,152-171, plants into reactors, control panel, POWER_CORE_FIXED
# LOGIC: power_core.gd:136-144, control panel text with two reactors online


@CORE.on_enter
def _(s):
    s.intro("The station's power core is using bio reactors. Something about chloroplasts cranking out electrons, which are siphoned off through bio-engineered conduits. Basic bio-genetic processes.")


for _obj in ("BrokenPlant1", "BrokenPlant2"):
    CORE.on_interact(_obj)(lambda s: s.say("There's nothing I can do for these poor creatures."))
for _obj in ("BioReactorInactive1", "BioReactorInactive3"):
    CORE.on_interact(_obj)(lambda s: s.say("There's nothing in this reactor I could take or use."))


@CORE.on_interact("ControlPanelWarning")
def _(s):
    s.say("I should focus on the reactors.")
