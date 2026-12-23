"""Level "SpaceStationFloor1" - lowermost floor of Orbital Station E-17: hangar (#32).
Translated from Godot/scenes/rooms/SpaceStationFloor1/hangar/hangar.gd.

The other rooms of this floor follow the hangar. The first puzzle is complete: the clone in the
personal pod (#37), the power core (#35) and the elevator (#33). So is the second one: the
magazine from the recreation room (station2.py, #43) is read in the pod, and its code disables
the cleaning bot at the terminal of the control room (#38, #39). The waste processing with the
moving bot and the rubber ball is complete too (#34, #13). In the other rooms (#106) every
place where the original needs more than a picture and a text is still marked
"# LOGIC: <file.gd:line>, <what>"; the floors 2 and 3 are in station2.py and station3.py. How
they are written:
- A door DoorTo<Room> needs no script: the engine goes to the room's MarkerDoorTo<this room>.
  Doors that need a puzzle in the original are open for now.
- First visit: s.intro(...) in on_enter. It declares the flag SEEN_<room>.
- Things from chapter 1 are the same items as there (import them), so has(MUG) works everywhere.

C64 simplifications:
- The original gives the player four new objects of the hangar (hangar.gd:44-47). Here the
  items of chapter 1 come back: the flight made them "gone", pickup() gives them to the player
  again. So they keep the names and descriptions of chapter 1.
- The power core (René's decision, #35): Chuck only goes into reactor 1, the clone only into
  reactor 3, the plant in reactor 2 stays, and plants come out again only while there is no
  clone. The dark power core (#36) is dropped.
"""
from cbscript import room, item, save_point, option, minigame, all_, any_
from state import (HAS_BELONGINGS, HAS_CLONED_CHUCK, REACTOR1_ACTIVE, REACTOR3_ACTIVE,
                   POWER_CORE_FIXED, POWER_CODE_SHOWN, READ_ABOUT_KINAMO_CHEAT_CODE,
                   VACUUMBOT_CODE_STATUS, VACUUMBOT_DISABLED, VACUUMBOT_MODE, KINAMO_MAINFRAME_STATUS,
                   FOUND_RUBBER_BALL)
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
# Four piles that cannot be seen anyway (under another one or behind the bar) are only part of
# the picture: with them the room would have more than 32 objects.
WASTE.decoration("Trash2", "Trash23", "Trash24", "Trash25")
WASTE.decoration("BotIdlingMarker")                 # no place to walk to

# Not in the scene (is_in_scene = false): it is in the trash.
RUBBER_BALL = item("RubberBall", "icon_rubber_ball", WASTE)

# The cleaning bot (#13, vacuumbot.gd): it wanders about; once the trash is touched it comes to
# the marker, and as soon as the player moves it hunts him. Eight frames, 8 per second. The white
# light of its eye is light red here. Once disabled it is an ordinary object standing in the way.
WASTE.character("Vacuumbot", "res://assets/vacuumbot/vacuumbot.png", (18, 27), [(1 + 19 * i, 1) for i in range(8)],
                ticks=6, own=2, shared=10, blink=10, unless=VACUUMBOT_DISABLED,
                mode=VACUUMBOT_MODE, goto="BotClosingInOnPlayerMarker")
WASTE.visible("VacuumBotDisabled", when=VACUUMBOT_DISABLED, barrier=True)


@WASTE.on_enter
def _(s):                                           # wasteprocessing.gd:28-31
    with s.if_not(VACUUMBOT_DISABLED):
        s.intro("What's with the cleaning bot? Looks like it\u2019s completely lost its marbles. Something\u2019s not right here. Either it\u2019s malfunctioning, or it\u2019s got a vendetta against trash.")


@WASTE.on_touch
def _(s):                                           # wasteprocessing.gd:77-80
    s.die("Game Over: Dust to Dust.",
          "As the Kinamo VacuBot 3000 vigorously sucks your brain through your nose, you can\u2019t help but admire that it not only kills 99.9% of dust but also any organic material. Maybe next time you better stay out of its way? Retry or give up?")


@WASTE.on_interact("BotEmergencyOffSwitch")
def _(s):                                           # wasteprocessing.gd:47-51
    with s.if_(VACUUMBOT_DISABLED):
        s.say("The bot is already disabled.")
        s.end()
    s.sfx("CLICK")
    s.say("Click...nothing. Maybe I can find a different way to disable this crazy bot.")


@WASTE.on_inspect("TrashWithRubberBall")
def _(s):                                           # wasteprocessing.gd:35-40
    with s.if_(FOUND_RUBBER_BALL):
        s.say("Nothing else I need.")
        s.end()
    s.say("Hmm...there\u2019s something round and kinda elastic in here. No clue what it is, but hey, maybe it\u2019ll be useful?")


@WASTE.on_interact("TrashWithRubberBall")
def _(s):                                           # wasteprocessing.gd:53-66
    with s.if_(VACUUMBOT_DISABLED):
        with s.if_(FOUND_RUBBER_BALL):
            s.say("I don't want to dig in there more than needed.")
            s.end()
        s.say("There's an old ball in this trash bag. It's made of thick rubber.")
        s.pickup(RUBBER_BALL.name)                  # a full bar ends the script here
        s.set(FOUND_RUBBER_BALL)
        s.end()
    with s.if_(VACUUMBOT_MODE == "CLEANING"):
        s.let(VACUUMBOT_MODE, "CLOSING_IN_ON_PLAYER")
        s.say("Uh-oh...is it just me, or does this bot look a little too interested in me suddenly? Guess it doesn\u2019t like me taking its precious junk.")
        s.end()
    with s.if_(VACUUMBOT_MODE == "CLOSING_IN_ON_PLAYER"):
        s.say("Maybe I\u2019ll leave it alone. That robot\u2019s giving off some serious \u2018stay back\u2019 vibes.")


# ---------------------------------------------------------------- unfinished room ------
UNFINISHED = room("UnfinishedRoom", "res://scenes/rooms/SpaceStationFloor1/unfinished_room/unfinished_room.tscn")


@UNFINISHED.on_enter
def _(s):
    s.intro("The planning for the use of this room resembles a project in a large corporation: lots of visions, and in the end nothing comes out of it. Essentially, it\u2019s E-17\u2019s graveyard of promises. Estimated completion: \u201cSoon\u2122\u201d. Translation: never.")


# ---------------------------------------------------------------- personal pod ---------
POD = room("PersonalPod", "res://scenes/rooms/SpaceStationFloor1/personal_pod/personal_pod.tscn")

# Not in the scene (is_in_scene = false): the Xorox makes it.
CLONE = item("ChuckThePlant3", "icon_plant_in_pot", POD)


@POD.on_enter
def _(s):
    s.intro("My quarters. Compact, functional, and slightly claustrophobic. At least I don't have to stay in the crew's dormitory one level up.")


@POD.on_interact("Chair")
def _(s):
    s.say("If I had a book, I would sit down and read. This is my space and nobody is going to disturb me in here.")


@POD.on_interact("Xorox")
def _(s):
    s.say("I don't need a third hand.")


@POD.on_use(CHUCK.name, "Xorox")
def _(s):                                           # personal_pod.gd:20-33
    with s.if_(HAS_CLONED_CHUCK):
        s.say("Another Chuck? Two are enough!")
        s.end()
    s.set(HAS_CLONED_CHUCK)
    s.give(CLONE.name)                              # not pickup(): its sound would cut off the clone's
    s.sfx("CLONE")
    s.say("Alright, Chuck. This feels... wrong, but desperate times call for desperate measures. You’re tough. You can handle this, right? And hello, Chuck 2!")


@POD.on_use(CLONE.name, "Xorox")
def _(s):
    s.say("Another Chuck? Two are enough!")


@POD.on_use(obj="Xorox")
def _(s):
    s.say("Rather not. One is enough.")


# The magazines come from the bookshelf on floor 2. station2.py is read after this file, so
# they are named here, not imported.
@POD.on_use("RetroMagazine", "Chair")
def _(s):                                           # personal_pod.gd:41-51
    s.set(READ_ABOUT_KINAMO_CHEAT_CODE)
    s.say("Let's have a break. There's always time to read some retro magazines.",
          "So what do we have here...aha...oh, interesting. I see. What? Okay. KINAMO made household devices?",
          "I thought they only made games. What's that? They discuss the infamous KINAMO cheat code...",
          "I always wanted to know this cheat code everybody's going on about!",
          "They say: '...the infamous code UP UP DOWN has since been used across many products...'",
          "THIS is how my friends kept beating me in Orbital Invaders! I knew it!")


@POD.on_use("RetroMagazine", "Table")
def _(s):
    s.say("I rather keep it and read it later.")


@POD.on_use("UninterestingMagazine", "Chair")
def _(s):                                           # (it never leaves the recreation room)
    s.say("Relax here and read a retro magazine? Sounds intriguing but reading this magazine can wait.")


# ---------------------------------------------------------------- main aisle, lift -----
AISLE_F1 = room("MainAisleFloor1", "res://scenes/rooms/SpaceStationFloor1/MainAisle/main_aisle_floor1.tscn")
AISLE_F1.visible("ElevatorFixed", when=POWER_CORE_FIXED)
AISLE_F1.visible("ElevatorStuck", unless=POWER_CORE_FIXED)

# The power is back (#10). Every player has the same things here: mug, badge and towel in the
# bar, both Chucks in the reactors. Options: the control room does not need the elevator, so
# who knows the code can disable the cleaning bot before (1) and take the rubber ball out of the
# trash (2, docs/GAME_STATE.md).
POWER_RESTORED = save_point(3, "Power restored", AISLE_F1, "MarkerDoorToPowerCore",
                            flags=[HAS_BELONGINGS, HAS_CLONED_CHUCK, REACTOR1_ACTIVE,
                                   REACTOR3_ACTIVE, POWER_CORE_FIXED, POWER_CODE_SHOWN],
                            items=[MUG, BADGE, TOWEL], gone=[CHUCK, CLONE],
                            options=[option(VACUUMBOT_DISABLED, flags=[VACUUMBOT_DISABLED]),
                                     option(FOUND_RUBBER_BALL, flags=[FOUND_RUBBER_BALL], items=[RUBBER_BALL])])


@AISLE_F1.on_enter
def _(s):
    # A flag of its own: chapter_code() alone would show the page again after a later one.
    with s.if_(all_(POWER_CORE_FIXED, ~POWER_CODE_SHOWN)):
        s.set(POWER_CODE_SHOWN)
        s.chapter_code(POWER_RESTORED, "MarkerDoorToPowerCore")


@AISLE_F1.on_interact("LevelNumber")
def _(s):
    s.say("I should use the elevator instead.")


for _obj in ("ElevatorFixed", "ElevatorStuck"):
    AISLE_F1.on_interact(_obj)(lambda s: s.say("I should maybe try the 'UP' button."))


@AISLE_F1.on_interact("ElevatorButtonUp")
def _(s):
    with s.if_not(POWER_CORE_FIXED):
        s.say("It doesn't work. I presume there's no power.")
        s.end()
    s.sfx("CLICK")
    s.goroom("MainAisleFloor2", "MarkerElevator")


# ---------------------------------------------------------------- control room ---------
CONTROL = room("ControlRoom", "res://scenes/rooms/SpaceStationFloor1/control_room/control_room.tscn")
# The mainframe of the waste processing: its lights are on while the cleaning bot works
# (control_room.gd:22). The C64 shows one frame of the animation, with a lamp on; ...Off, added
# to the scene for the C64, shows the frame without.
CONTROL.visible("WasteProcessingMainframe", unless=VACUUMBOT_DISABLED)
CONTROL.visible("WasteProcessingMainframeOff", when=VACUUMBOT_DISABLED)

# The terminal (#39): sets VACUUMBOT_CODE_STATUS, or leaves it alone after ESC.
BOT_TERMINAL = minigame("BotTerminal", "botterminal.s")


@CONTROL.on_enter
def _(s):
    s.intro("The control room is busy as always with its mainframes buzzing. All seems normal in here.")
    with s.if_(VACUUMBOT_CODE_STATUS == "CODE_INCORRECT"):  # control_room.gd:9-19
        s.let(VACUUMBOT_CODE_STATUS, "FINISHED")            # said once; the bot goes on
        s.say("This code didn't have any obvious effect.")
        s.end()
    with s.if_(VACUUMBOT_CODE_STATUS == "CODE_CORRECT"):
        s.let(VACUUMBOT_CODE_STATUS, "FINISHED")
        s.set(VACUUMBOT_DISABLED)
        s.say("It actually worked? I mean, of course it did! Who doubted me? Not me, definitely not me.")


for _obj in ("NavigationMainframe", "HabitatMaintenanceMainframe", "WasteProcessingMainframe",
             "WasteProcessingMainframeOff", "PowerPlantMainframe"):
    CONTROL.on_interact(_obj)(lambda s: s.say(
        "The mainframes are the heart of the station. Just like SkyWet, these computers control everything (dudu dum-du-dum). I can't access them directly, but I can interact with the terminal."))


@CONTROL.on_inspect("WasteProcessingMainframe")
def _(s):                                           # control_room.gd:54-60
    s.let(KINAMO_MAINFRAME_STATUS, "DISCOVERED")
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("Kinamo-Tech Waste Processing Mainframe: 'Keeping Space Clean Since 1982!'. Of course it\u2019s a Kinamo mainframe - these guys are building anything these days.",
          "Their freaky AI must be controlling it. SOLID WASTE VOLUME: 35.7% CAPACITY. CLEANING-ROBOT: ON DUTY.")


@CONTROL.on_inspect("WasteProcessingMainframeOff")
def _(s):
    s.let(KINAMO_MAINFRAME_STATUS, "DISCOVERED")
    s.say("Kinamo-Tech Waste Processing Mainframe - CLEANING ROBOT: DISABLED.")


def use_terminal(s):
    """control_room.gd:37-47. The code also works for a player who has not read about it."""
    with s.if_(VACUUMBOT_DISABLED):
        s.say("The code was already accepted. I should go and check what effect it had.")
        s.end()
    with s.if_(READ_ABOUT_KINAMO_CHEAT_CODE) as c:
        s.say("Ok, KINAMO is building these mainframes and I have read about the KINAMO cheat code. Could this actually work?")
    with c.else_():
        s.say("How many codes with eight characters can there be?")
    s.minigame(BOT_TERMINAL, "MarkerControlTerminal")


CONTROL.on_interact("ControlTerminal")(use_terminal)


@CONTROL.on_use("RetroMagazine", "ControlTerminal")
def _(s):                                           # control_room.gd:68-72
    with s.if_not(any_(VACUUMBOT_DISABLED, READ_ABOUT_KINAMO_CHEAT_CODE)):
        s.say("The console is pretty retro but I don't know how the Retro Gamer magazine would help me here. I haven't even read it.")
        s.end()
    use_terminal(s)


for _obj in ("WasteProcessingMainframe", "WasteProcessingMainframeOff"):
    @CONTROL.on_use("RetroMagazine", _obj)
    def _(s):                                       # control_room.gd:75-82
        with s.if_(KINAMO_MAINFRAME_STATUS == "UNKNOWN"):
            s.say("The logo on this mainframe looks familiar. But the mainframe doesn't want to read the Retro Gamer magazine. It's not a fan of retro stuff. It's making itself feel old. Mainframes are so sensitive!")
            s.end()
        with s.if_(READ_ABOUT_KINAMO_CHEAT_CODE):
            s.say("Wait a second...The magazine mentioned something about the KINAMO cheat code! Could it actually work on this mainframe? But how to enter it?")
            s.end()
        s.say("What did I read about Kinamo? I don't remember the details. I should maybe take a break and read that article again.")


# ---------------------------------------------------------------- power core -----------
CORE = room("PowerCore", "res://scenes/rooms/SpaceStationFloor1/power_core/power_core.tscn")
# The puzzle is changed for the C64 (#35, see godot/C64_CHANGES.md). Nobody can get stuck: while
# there is no clone, Chuck is in the bar or comes back out of reactor 1, so the clone can always
# be made; once there is one, each plant is in the bar or already in its own reactor.
# BioReactorInactive2 is never shown.
for _n, _on in ((1, REACTOR1_ACTIVE), (3, REACTOR3_ACTIVE)):
    CORE.visible(f"BioReactorActive{_n}", when=_on)
    CORE.visible(f"BioReactorInactive{_n}", unless=_on)
CORE.visible("ControlPanelOk", when=POWER_CORE_FIXED)
CORE.visible("ControlPanelWarning", unless=POWER_CORE_FIXED)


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


@CORE.on_interact("ControlPanelOk")
def _(s):
    s.say("Never change a running system.")


@CORE.on_inspect("ControlPanelWarning")
def _(s):                                           # power_core.gd:136-144
    with s.if_(any_(REACTOR1_ACTIVE, REACTOR3_ACTIVE)):
        s.say("The panel is showing two reactors being online and power levels are semi-stable.")
        s.end()
    s.say("The control panel’s flashing a big warning: ‘Insufficient power.’ Two reactors offline.")


def take_chuck_back(s):
    """Chuck out of reactor 1, only while there is no clone (power_core.gd:49-59)."""
    s.clr(REACTOR1_ACTIVE)
    s.active("BioReactorInactive1")
    s.pickup(CHUCK.name)


@CORE.on_interact("BioReactorActive1")
def _(s):
    with s.if_(HAS_CLONED_CHUCK):
        s.say("Better leave it there.")
        s.end()
    take_chuck_back(s)


@CORE.on_interact("BioReactorActive2")
def _(s):
    with s.if_(all_(REACTOR1_ACTIVE, ~HAS_CLONED_CHUCK)):
        s.say("I'll just take Chuck again, he's practically his twin.")
        take_chuck_back(s)
        s.end()
    with s.if_(any_(REACTOR1_ACTIVE, REACTOR3_ACTIVE)):     # not the last running one any more
        s.say("Better leave it there.")
        s.end()
    s.say("Better leave it there. I don't want to shut down the station's last running reactor.")


@CORE.on_interact("BioReactorActive3")
def _(s):
    s.say("Better leave it there.")


def reactor(plant, num, on, other_num, other_on):
    """The plant goes into reactor num only (power_core.gd:61-78,152-171)."""
    @CORE.on_use(plant.name, f"BioReactorInactive{num}")
    def _(s):
        s.take(plant.name)
        s.set(on)
        s.active(f"BioReactorActive{num}")
        with s.if_(other_on):                       # with reactor 2 all three are running
            s.set(POWER_CORE_FIXED)
        s.sfx("STARTUP")
        s.say("I've put the plant into the reactor and it started running.")

    @CORE.on_use(plant.name, f"BioReactorInactive{other_num}")
    def _(s):
        s.say("This plant belongs in the other empty reactor.")

    for n in (1, 2, 3):
        @CORE.on_use(plant.name, f"BioReactorActive{n}")
        def _(s):
            s.say("This reactor is already active.")


reactor(CHUCK, 1, REACTOR1_ACTIVE, 3, REACTOR3_ACTIVE)
reactor(CLONE, 3, REACTOR3_ACTIVE, 1, REACTOR1_ACTIVE)
