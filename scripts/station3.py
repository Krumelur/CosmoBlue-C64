"""Level "SpaceStationFloor3" - the science floor of Orbital Station E-17 (#106).
Complete: the reception (#53, #100), the security lock (#54, #98) with save point 4, the main aisle
(#52, #101), the teleporter with its calibration (#55, #56, #103), and chapter 5, after the return from
the Moon: the VR deck (#64), the two VR rooms behind its PixelBridge (#65, #66) and the crew galley (#67).
The way to the Moon (scripts/moon.py) and back, with the save points 5 and 6, is here too. Open end: the_end().
`make moon` starts at the arrival on the Moon, `make aftermoon` at the return (AFTER_MOON).
give() / pickup() come before anything else changes: a full bar ends the script there.
"""
from cbscript import room, item, minigame, save_point, option, StateChange, has, taken, all_
from state import (VACUUMBOT_DISABLED, SECRETARY_DISTRACTED, HAS_PRESENTED_PORTRAIT, PUNCHCARD_MACHINE_FIXED,
                   FOUND_OUT_ABOUT_BADGE_NOT_WORKING, A38_STATUS, KNOWS_ABOUT_TRIPLESEC, CONSOLE_KNOWS,
                   CONSOLE_ARE, CONSOLE_OWN, SECURITY_DOOR_OPEN, SCIENCE_CODE_SHOWN, HAS_BELONGINGS,
                   HAS_CLONED_CHUCK, REACTOR1_ACTIVE, REACTOR3_ACTIVE, POWER_CORE_FIXED, POWER_CODE_SHOWN,
                   FOUND_RUBBER_BALL, BOOKS_CHECKED, DRANK_COFFEE, JERRICK_SLEEPING, HAS_SEEN_CREW_BATHROOM_MESS,
                   TOILET1_FIXED, TOILET2_FIXED, DRAIN_VISIBLE, DRAIN_CLEANED, CABIN_UNLOCKED, WON_NASA_MEDAL,
                   BIOMETRIC_SCANNER_UNLOCKED, SPACE_STATION_TELEPORTER_STATUS, TELEPORTER_ON,
                   HAS_SAID_CALIBRATION_SUCCESS_MESSAGE, HAS_SAID_BACK_FROM_MOON_MESSAGE, MOON_HAS_FOUND_NOTE,
                   PLAYER_WEARS_TIN_FOIL_HAT, VR_VISIT_COUNTER, GLITCH_FIXED, MACHINE_LID_OPEN, GRINDER_DISABLED,
                   BARREL_INSTALLED, SANDWICH_EJECTED, POWER_SUPPLY_BROKEN, HAS_CHECKED_RADIOACTIVE_WASTE,
                   INTAKE_EJECT_COUNTER, HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE, KNOWS_DIP_SWITCH_COMBO,
                   MOON_HAS_FIXED_TELEPORTER, MOON_DJ_STATUS, MOON_FOUND_CRATER_CRACK, MOON_SAUNA_BLUR_ENABLED,
                   SAUNA_ROCKS, FUNGUS_IS_ON_CRATER, HAS_EXPLAINED_HIGH_LUNOLOTL, MOON_DJ_FIXED,
                   MOON_PASSAGE_OPEN, MOON_CRATER_ACTIVE, MOON_CRATER_FILLED, MOON_CODE_SHOWN, RETURN_CODE_SHOWN)
from home import MUG
from bedroom import CHUCK, BADGE
from bathroom import TOWEL
from station1 import RUBBER_BALL, CLONE
from station2 import (check_icicle, ICICLE, ZERO_GUMMIES, FULL_GLASS, EMPTY_GLASS, LEVER_ARM, MEDAL, RETRO_MAGAZINE,
                      MAGAZINE, ASTRAL_NOTE, PLUNGER, CLIP, UNIFORM, PORTRAIT, FINGERPRINT, GUMMIES_BAG)
from moon import TELEPORTER as MOON_TELEPORTER, CRANK, FUNGUS, FROZEN_TOWEL

SCENES = "res://scenes/rooms/SpaceStationFloor3/"


# ---------------------------------------------------------------- reception ------------
RECEPTION = room("Reception", SCENES + "Reception/reception.tscn")
# All three parked outside the room in the scene
TEMPLATE = item("PunchCardTemplate", "icon_punchcard", RECEPTION)
A38 = item("PunchCardA38", "icon_punchcard_a38", RECEPTION)
KEY_CARD = item("KeyCard", "icon_keycard", RECEPTION)

RECEPTION.visible("SecretaryRobot", unless=SECRETARY_DISTRACTED)
RECEPTION.visible("SecretaryRobotDistracted", when=SECRETARY_DISTRACTED)
RECEPTION.visible("LaserBarrier", unless=SECRETARY_DISTRACTED, barrier=True)
RECEPTION.behind("PunchcardShelf", "PunchCardMachine")
# The original's two frames each: 2 and 5 per second. The distracted robot sits still there too.
RECEPTION.animate("SecretaryRobot", ticks=25, unless=SECRETARY_DISTRACTED)
RECEPTION.animate("LaserBarrier", ticks=10, unless=SECRETARY_DISTRACTED)

ROBOTS = ("SecretaryRobot", "SecretaryRobotDistracted")


@RECEPTION.on_enter
def _(s):                                           # reception.gd:18-21
    check_icicle(s)                                 # if it melts, the introduction comes next time
    s.intro("This is the reception of E-17. From here I can access the scientific areas and the teleporter.")


# The door is an object like any other until the card reader has opened it (#100). The scene has
# no UP button; the original's code for it (reception.gd:63) leads to a floor there is not.
@RECEPTION.on_arrive("DoorToSecurityLock")
def _(s):                                           # reception.gd:12-15
    with s.if_(A38_STATUS != "DOOR_UNLOCKED"):
        s.act()
        s.end()
    s.default()


@RECEPTION.on_inspect("DoorToSecurityLock")
def _(s):
    s.say("The door won't open.")


@RECEPTION.on_interact("DoorToSecurityLock")
def _(s):
    s.say("The door will open by using the card reader next to it.")


@RECEPTION.on_interact("CardReader")
def _(s):
    s.say("I need to insert something. Preferably a card. After all, this is a card reader.")


@RECEPTION.on_interact("PunchCardMachine")
def _(s):
    s.say("I'm not putting my hands in there. This is a machine punching holes into objects - just saying!")


@RECEPTION.on_interact("Elevator")
def _(s):
    s.say("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")


@RECEPTION.on_interact("ElevatorButtonDown")
def _(s):
    s.sfx("CLICK")
    s.goroom("MainAisleFloor2", "MarkerElevator")


@RECEPTION.on_interact("SecretaryRobot")
def _(s):
    s.say("It\u2019s tempting to touch this relic from a different era, but the way it stares at me with that super serious expression makes me think twice.")


@RECEPTION.on_interact("SecretaryRobotDistracted")
def _(s):
    s.say("I better not interrupt him.")


@RECEPTION.on_interact("PunchcardShelf")
def _(s):                                           # reception.gd:77-83
    with s.if_(taken(TEMPLATE)):
        s.say("I don't need another blank punch card.")
        s.end()
    s.pickup(TEMPLATE.name)
    s.say("I'm taking one of these punch card templates.")


# ---- the laser barrier
@RECEPTION.on_interact("LaserBarrier")
def _(s):                                           # reception.gd:73-75
    s.sfx("BUZZ")
    s.die("BBQ: You are dead.",
          "As you step into the two pulsating beams of the barrier, you feel a brief, soothing warmth which is quickly replaced by the sharp realization that you\u2019ve been flawlessly sliced in half. Next time, maybe pay attention to its polite signal to visit the receptionist first. Retry or give up?")


@RECEPTION.on_use(obj="LaserBarrier")               # everything but the magazine
def _(s):                                           # reception.gd:89-92
    s.say("If I use the laser to set this on fire it will most certainly distract the robot...")
    s.die("Thermodynamic Tango: You are dead.",
          "As you mess around with the laser, you start to feel the searing heat and, shortly afterwards, the flames erupting. While still marveling at the fascinating laws of physics, your arm starts burning, and the rest of you soon follows. A lesson in thermodynamics you won\u2019t forget. Retry or give up?")


@RECEPTION.on_use(RETRO_MAGAZINE.name, "LaserBarrier")
def _(s):                                           # reception.gd:138-148
    with s.if_not(VACUUMBOT_DISABLED):
        s.say("What a sinister plan of mine. Threatening to burn a retro magazine right in front of this vintage robot\u2019s eyes will certainly distract him. But I have this feeling I may still need it myself.")
        s.end()
    s.say("OK, let's see how this guy reacts if I threaten him to burn this retro magazine. MUHAHAHA!",
          "The robot shouts 'HALT! THIS SACRED ARTIFACT MUST NOT BE HARMED' - I knew it!")
    s.take(RETRO_MAGAZINE.name)
    s.set(SECRETARY_DISTRACTED)
    # The original runs its ENTER code again here, which also counts the icicle down a second
    # time (reception.gd:148). Not here: nobody has entered the room.


@RECEPTION.on_use(RETRO_MAGAZINE.name, "SecretaryRobot")
def _(s):
    s.say("Hmm, giving this retro treasure to the robot could be a good idea. But I think we still need to finesse the execution.")


# ---- form A38
@RECEPTION.on_use(BADGE.name, "CardReader")
def _(s):                                           # reception.gd:153-161
    with s.if_(A38_STATUS >= "HANDED_OVER"):
        s.let(A38_STATUS, "DOOR_UNLOCKED")
        s.sfx("CORRECT")
        s.say("BEEP BOP - ACCESS GRANTED")
        s.end()
    s.set(FOUND_OUT_ABOUT_BADGE_NOT_WORKING)
    s.sfx("WRONG")
    s.say("ACCESS DENIED! Why does my badge not work?")


@RECEPTION.on_use(KEY_CARD.name, "CardReader")
def _(s):
    s.say("This card won't fit into the reader.")


for _obj in ROBOTS:
    @RECEPTION.on_use(BADGE.name, _obj)
    def _(s):                                       # reception.gd:205-218
        with s.if_not(FOUND_OUT_ABOUT_BADGE_NOT_WORKING):
            s.say("The robot does not want my badge and points towards the door's card reader.")
            s.end()
        with s.if_(A38_STATUS == "NONE"):
            s.let(A38_STATUS, "INFORMED")
        s.say("The robot explains that all badges were reset to the lowest clearance level. To request access permissions to be restored, form `A38` must be submitted. Please comply with station regulations.",
              "(ROBOT) ALL BADGES WERE RESET TO LOWEST CLEARANCE LEVELS.",
              "(ROBOT) FILL IN FORM A38 TO REQUEST RESTORATION OF ACCESS PERMISSIONS.",
              "(ROBOT) FORMS WILL BE HANDED OUT ON WEEKDAYS ONLY.",
              "(ROBOT) PLEASE RETURN LATER AND THANKS FOR COMPLYING WITH REGULATIONS.",
              "...",
              "What? Thanks for nothing!")


@RECEPTION.on_use(TEMPLATE.name, "SecretaryRobotDistracted")
def _(s):
    s.say("The receptionist efficiently ignores the blank punch card template.")


@RECEPTION.on_use(CLIP.name, "PunchCardMachine")
def _(s):
    s.say("Clippy is too fragile to act as a punch spike.")


@RECEPTION.on_use(ICICLE.name, "PunchCardMachine")
def _(s):                                           # reception.gd:169-173
    s.sfx("CLICK")
    s.take(ICICLE.name)
    s.set(PUNCHCARD_MACHINE_FIXED)
    s.say("And that\u2019s how you punch a card with ice. Pretty cool, eh? Bet the manual didn\u2019t cover this one.")


@RECEPTION.on_use(TEMPLATE.name, "PunchCardMachine")
def _(s):                                           # reception.gd:175-190
    with s.if_(A38_STATUS == "NONE"):
        s.say("There are millions of possible codes. Which one should I create?")
        s.end()
    s.say("Code for form A38...")
    with s.if_not(PUNCHCARD_MACHINE_FIXED):
        s.say("...what? This machine isn't working! The punch spike is missing!")
        s.end()
    s.take(TEMPLATE.name)                           # makes room in the bar
    s.give(A38.name)                                # not pickup(): its sound would cut off the machine
    s.let(A38_STATUS, "CREATED")
    s.sfx("PUNCH")
    s.say("...tap tap tappy di tap. Et voil\u00e0! A38! And the icicle is molten. I finished just in time.")


@RECEPTION.on_use(A38.name, "SecretaryRobotDistracted")
def _(s):                                           # reception.gd:192-201
    s.take(A38.name)
    s.let(A38_STATUS, "HANDED_OVER")
    s.say("(ROBOT) FORM A38 VERIFIED.", "(ROBOT) BADGE PERMISSIONS RESTORED.")


# ---- the Commander's key card
for _obj in ROBOTS:
    @RECEPTION.on_use(PORTRAIT.name, _obj)
    def _(s):                                       # reception.gd:94-104
        s.take(PORTRAIT.name)
        s.set(HAS_PRESENTED_PORTRAIT)
        s.say("I'm using my best Commander impression while holding up the Commander's portrait and hiding behind it:",
              "Robot, I\u2019ve misplaced my keycard to activate the security lock. As your Commander, I order you to hand over my backup keycard - PRONTO!",
              "(ROBOT) PROCESSING...",
              "(ROBOT) VISUAL IDENTIFICATION POSITIVE.",
              "(ROBOT) ADDITIONAL CONFIRMATION REQUIRED: PRESENT A UNIQUE ASSET EXCLUSIVELY OWNED BY YOU, COMMANDER.")

    @RECEPTION.on_use(UNIFORM.name, _obj)
    def _(s):                                       # reception.gd:106-108 (#100)
        s.say("To make the robot believe that I'm the Commander I would have to wear the uniform. But the Commander is as tall as his ego is big. In other words: That uniform would not fit me at all.")

    @RECEPTION.on_use(MEDAL.name, _obj)
    def _(s):                                       # reception.gd:110-128
        with s.if_not(HAS_PRESENTED_PORTRAIT):
            s.say("Let me try and use my best Commander impression while holding up the medal:",
                  "Robot, I need my backup keycard. I am the station's Commander! Here\u2019s my N.A.S.A. platinum medal. Give it to me, SUBITO!",
                  "(ROBOT) PROCESSING...",
                  "(ROBOT) VISUAL CONFIRMATION NEGATIVE. PERSON PRESENTING MEDAL IS JUST A SIMPLE HUMAN LIFE FORM.")
            s.end()
        s.take(MEDAL.name)                          # makes room in the bar
        s.pickup(KEY_CARD.name)
        s.say("Let me use my best Commander impression while holding up the medal:",
              "Robot, here\u2019s my N.A.S.A. platinum medal. Let\u2019s face it - no one else on this station has the ego to earn such an extraordinary award. Now, PRONTISSIMO!",
              "(ROBOT) PROCESSING...",
              "(ROBOT) IDENTIFICATION CONFIRMED. HERE IS YOUR BACKUP KEYCARD, COMMANDER.")


# ---------------------------------------------------------------- security lock --------
SECURITY = room("SecurityLock", SCENES + "SecurityLock/security_lock.tscn")
# The four consoles of the original are one object here: the first is always there, the pictures
# of the others lie over it. The flags are set one after the other and never cleared.
SECURITY.decoration("SecurityConsoleOneOfThree", "SecurityConsoleTwoOfThree", "SecurityConsoleThreeOfThree")
SECURITY.visible("SecurityConsoleOneOfThree", when=CONSOLE_KNOWS)
SECURITY.visible("SecurityConsoleTwoOfThree", when=CONSOLE_ARE)
SECURITY.visible("SecurityConsoleThreeOfThree", when=CONSOLE_OWN)
SECURITY.visible("DoorToMainAisleFloor3Locked", unless=SECURITY_DOOR_OPEN)
SECURITY.visible("DoorToMainAisleFloor3", when=SECURITY_DOOR_OPEN)
SECURITY.implies(CONSOLE_ARE, CONSOLE_KNOWS)
SECURITY.implies(CONSOLE_OWN, CONSOLE_KNOWS, CONSOLE_ARE)
CONSOLE = "SecurityConsoleLocked"


@SECURITY.on_arrive("DoorToMainAisleFloor3Locked")
def _(s):                                           # security_lock.gd:9-13
    s.act()


@SECURITY.on_interact("DoorToMainAisleFloor3Locked")
def _(s):
    s.say("It's locked. I have to authenticate using the security console.")


@SECURITY.on_inspect(CONSOLE)
def _(s):                                           # security_lock.gd:34-38, else the scene's texts
    with s.if_(all_(CONSOLE_OWN, ~SECURITY_DOOR_OPEN)):
        s.say("This thing actually has a problem with the way I dress.")
        s.end()
    with s.if_(CONSOLE_OWN):
        s.say("I provided all three security ingredients. It's unlocked.")
        s.end()
    with s.if_(CONSOLE_ARE):
        s.say("I gave it something I know and something I am. Now, it asks for 'something I own'.")
        s.end()
    with s.if_(CONSOLE_KNOWS):
        s.say("I have already provided 'something I know'. Now it wants 'something I am'.")
        s.end()
    s.default()


DRESS_CHECK = ("Identity confirmed. Welcome back, Commander.", "A routine dress code inspection is due.",
               "ERROR: Uniform not detected!")


@SECURITY.on_interact(CONSOLE)
def _(s):                                           # security_lock.gd:41-49
    with s.if_(all_(CONSOLE_OWN, ~SECURITY_DOOR_OPEN)):
        s.say(*DRESS_CHECK)
        s.end()
    s.set(KNOWS_ABOUT_TRIPLESEC)
    s.say("What do we have here...`TripleSec, the first line of defense against intruders, demands a trifecta of trust: Something you know, something you are, and something you own.`")


def console(it):
    """An item on the console; before START was pressed all say the same (security_lock.gd:60-62)."""
    def deco(fn):
        @SECURITY.on_use(it, CONSOLE)
        def _(s):
            with s.if_(all_(~CONSOLE_KNOWS, ~KNOWS_ABOUT_TRIPLESEC)):
                s.say("There's a button on the console reading 'START'. Maybe I should tap that first?")
                s.end()
            fn(s)
        return fn
    return deco


@SECURITY.on_use(obj=CONSOLE)                       # every other item
def _(s):
    with s.if_(all_(~CONSOLE_KNOWS, ~KNOWS_ABOUT_TRIPLESEC)):
        s.say("There's a button on the console reading 'START'. Maybe I should tap that first?")
        s.end()
    s.say("The security console is not impressed.")


@console(BADGE.name)
def _(s):
    s.say("My badge won't help here. Lower ranks like myself can only enter this section together with the important guys, like the Commander.")


@console(PORTRAIT.name)
def _(s):
    s.say("That's not quite working: Although I want to pretend to be the Commander, the security console does not look at me directly. But maybe I can use the portrait somewhere else?")


@console(ASTRAL_NOTE.name)
def _(s):                                           # security_lock.gd:134-142
    s.say("Something I know...hmm...alternatively maybe something somebody else should know but could not remember and therefore wrote it onto a piece of paper...hmmm...yep, that'll do it.")
    s.take(ASTRAL_NOTE.name)
    s.set(CONSOLE_KNOWS)
    s.sfx("CORRECT")
    s.say("The console accepted the credential.")


@console(FINGERPRINT.name)
def _(s):                                           # security_lock.gd:131-132,147-154
    with s.if_not(CONSOLE_KNOWS):
        s.say("First, it wants 'something you know'...I know if the time is right, this fingerprint will come in handy.")
        s.end()
    s.say("Something I am...or maybe something somebody else is? Please, Commander, would you mind providing your fingerprint?")
    s.take(FINGERPRINT.name)
    s.set(CONSOLE_ARE)
    s.sfx("CORRECT")
    s.say("It accepted the fake fingerprint!")


@console(KEY_CARD.name)
def _(s):                                           # security_lock.gd:128-129,144-145,156-163
    with s.if_not(CONSOLE_KNOWS):
        s.say("First, it wants 'something you know'...I know this isn't my key card, but I better don't tell the machine!")
        s.end()
    with s.if_not(CONSOLE_ARE):
        s.say("Now it asks for 'something you are'...I am - for example - 100% sure that I'll get past this check, but it's not the key card's turn!")
        s.end()
    s.say("Something I own...or something the machine thinks I would own as the station's Commander to identify myself? Open sesame!")
    s.take(KEY_CARD.name)
    s.set(CONSOLE_OWN)
    s.sfx("CORRECT")
    s.say(*DRESS_CHECK, "I came. I saw. I failed the dress code.")


@console(MEDAL.name)
def _(s):                                           # security_lock.gd:122-126
    with s.if_not(CONSOLE_KNOWS):
        s.say("First, it wants 'something you know'...I know a lot! For example, in 1995 NASA sent C64s into space and had astronauts play Zork! But this doesn't seem to help here.")
        s.end()
    with s.if_not(CONSOLE_ARE):
        s.say("The N.A.S.A. medal does not make the console think I am important enough to pass.")
        s.end()
    s.default()


@console(UNIFORM.name)
def _(s):                                           # security_lock.gd:64-79 (#98), 91-92
    with s.if_not(CONSOLE_OWN):
        s.say("Yes, the console is asking for 'something you own' and 'something you are' but it's not this uniform.")
        s.end()
    with s.if_(SECURITY_DOOR_OPEN):
        s.say("I provided all three security ingredients. It's unlocked.")
        s.end()
    s.say("I hold the uniform up to the scanner.",
          "(CONSOLE) Regulation uniform detected. Access granted.",
          "Good thing nobody checks whether I'm actually wearing it.")
    s.set(SECURITY_DOOR_OPEN)                       # for good; the uniform stays (the Moon needs it)
    s.sfx("CORRECT")


# ---------------------------------------------------------------- main aisle -----------
CHOMP = room("ChompChampVR", SCENES + "ChompChampVR/ChompChampVR.tscn")     # its script is below
PIXEL = item("Pixel", "icon_pixel", CHOMP)
AISLE_F3 = room("MainAisleFloor3", SCENES + "MainAisle/main_aisle_floor3.tscn")
AISLE_F3.visible("BiometricScannerLocked", unless=BIOMETRIC_SCANNER_UNLOCKED)
AISLE_F3.visible("BiometricScannerUnlocked", when=BIOMETRIC_SCANNER_UNLOCKED)

# The science section is open (#10, #104). Everybody has been through all of floors 1 and 2 and the
# lock, so only the glass can differ (docs/GAME_STATE.md, checked with every order of actions).
SCIENCE_OPEN = save_point(4, "Science section open", AISLE_F3, "MarkerDoorToSecurityLock",
                          flags=[HAS_BELONGINGS, HAS_CLONED_CHUCK, REACTOR1_ACTIVE, REACTOR3_ACTIVE, POWER_CORE_FIXED,
                                 POWER_CODE_SHOWN, VACUUMBOT_DISABLED, FOUND_RUBBER_BALL, DRANK_COFFEE,
                                 JERRICK_SLEEPING, HAS_SEEN_CREW_BATHROOM_MESS, TOILET1_FIXED, TOILET2_FIXED,
                                 DRAIN_VISIBLE, DRAIN_CLEANED, CABIN_UNLOCKED, WON_NASA_MEDAL, KNOWS_ABOUT_TRIPLESEC,
                                 FOUND_OUT_ABOUT_BADGE_NOT_WORKING, SECRETARY_DISTRACTED, PUNCHCARD_MACHINE_FIXED,
                                 HAS_PRESENTED_PORTRAIT, CONSOLE_KNOWS, CONSOLE_ARE, CONSOLE_OWN,
                                 SECURITY_DOOR_OPEN, SCIENCE_CODE_SHOWN],
                          vars={A38_STATUS: "DOOR_UNLOCKED", BOOKS_CHECKED: 5},
                          items=[BADGE, TOWEL, CLIP, UNIFORM, GUMMIES_BAG],
                          gone=[CHUCK, CLONE, MUG, RUBBER_BALL, LEVER_ARM, PLUNGER, MAGAZINE, RETRO_MAGAZINE,
                                ZERO_GUMMIES, ASTRAL_NOTE, FINGERPRINT, PORTRAIT, MEDAL, TEMPLATE, A38, KEY_CARD],
                          options=[option(has(FULL_GLASS), items=[FULL_GLASS], gone=[EMPTY_GLASS],
                                          otherwise=dict(items=[EMPTY_GLASS], gone=[FULL_GLASS]))])


@AISLE_F3.on_enter
def _(s):
    with s.if_not(SCIENCE_CODE_SHOWN):              # the first time through the lock, as at POWER_CODE_SHOWN
        s.set(SCIENCE_CODE_SHOWN)
        s.chapter_code(SCIENCE_OPEN, "MarkerDoorToSecurityLock")
    with s.if_not(MOON_HAS_FOUND_NOTE):             # (seen by then, but a chapter code does not know that)
        s.intro("The inner sanctum, the station's scientific research section! I'm getting closer. The teleporter is straight down the corridor.")


# ---- the doors (#101)
@AISLE_F3.on_arrive("DoorToSecurityLock")
def _(s):                                           # main_aisle_floor3.gd:39-44
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.say("I stay here. Remember, the sandwich is in the GALLEY! I rather go and grab it!")
        s.end()
    s.default()


@AISLE_F3.on_arrive("DoorToVRDeck")
def _(s):                                           # :20-21, a door like any other after the Moon
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.default()
        s.end()
    s.act()


@AISLE_F3.on_inspect("DoorToVRDeck")
def _(s):
    s.say("I can play on the VR deck later when I'm back from the Moon and have successfully recovered the Cosmo-Blue sandwich.")


@AISLE_F3.on_interact("DoorToVRDeck")
def _(s):
    s.say("The VR deck is lots of fun, for sure. I can go there when I have the sandwich.")


# Always an object: an item used on it gets its answer, also when it is open (:15-19). Looking at the
# open door and the hand go through it.
@AISLE_F3.on_arrive("DoorToCrewGalleyRoom")
def _(s):
    s.act()


def galley_open(s):
    with s.if_(all_(MOON_HAS_FOUND_NOTE, BIOMETRIC_SCANNER_UNLOCKED)):
        s.sfx("DOOR")
        s.goroom("CrewGalleyRoom", "MarkerDoorToMainAisleFloor3")
        s.end()


@AISLE_F3.on_inspect("DoorToCrewGalleyRoom")
def _(s):                                           # :28-32
    galley_open(s)
    with s.if_not(MOON_HAS_FOUND_NOTE):
        s.say("I can visit the galley later. I'm SO close to the teleporter and I want to find my sandwich.")
        s.end()
    s.say("The door won't open. It's protected by a biometric lock next to it.")


@AISLE_F3.on_interact("DoorToCrewGalleyRoom")
def _(s):                                           # :87-91
    galley_open(s)
    with s.if_not(MOON_HAS_FOUND_NOTE):
        s.say("As much as I love the station's low gravity coffee blend, I really should try and get to the moon now to find my sandwich!")
        s.end()
    s.say("The door won't open. It's protected by a biometric lock next to it.")


@AISLE_F3.on_use(PIXEL.name, "DoorToCrewGalleyRoom")
def _(s):
    s.say("Even a glitched pixel cannot glitch through this air-tight sealed door.")


@AISLE_F3.on_use(CLIP.name, "DoorToCrewGalleyRoom")
def _(s):
    s.say("These doors are high-grade space tech. A paper clip won't help.")


# ---- the biometric scanner
@AISLE_F3.on_interact("BiometricScannerLocked")
def _(s):
    s.say("I'm smiling politely at the biometric scanner but nothing happens. On weekends the galley is locked to prevent coffee addicts from abusing their drugs.")


@AISLE_F3.on_interact("BiometricScannerUnlocked")
def _(s):
    s.say("I'd better not stare at the biometric scanner for too long or it will lock the door again.")


@AISLE_F3.on_use(BADGE.name, "BiometricScannerLocked")
def _(s):
    s.say("It's a biometric scanner and my badge won't help here.")


@AISLE_F3.on_use(BADGE.name, "BiometricScannerUnlocked")
def _(s):
    s.say("It's a biometric scanner and not compatible with my badge. And, after all: It's already unlocked anyways.")


@AISLE_F3.on_use(CLIP.name, "BiometricScannerLocked")
def _(s):
    s.say("If this was a standard device bought on GalaxyExpress I would open the settings lid and use the clip to push the reset button. But here, this won't work.")


@AISLE_F3.on_use(CLIP.name, "BiometricScannerUnlocked")
def _(s):
    s.say("I'm showing the paper clip to the scanner but it doesn't seem to be interested in it.")


@AISLE_F3.on_use(PIXEL.name, "BiometricScannerLocked")
def _(s):                                           # :66-73
    s.say("What did they research in the VR deck: The effect of retro games glitches on the real world? This glitched pixel is a great test candidate. Let me try and override the biometric scanner.")
    s.sfx("GLITCH")
    s.take(PIXEL.name)
    s.set(BIOMETRIC_SCANNER_UNLOCKED)
    s.say("It worked. The scanner now indicates an unlocked door!")


# ---------------------------------------------------------------- teleporter -----------
TELEPORTER = room("SpaceStationTeleporterRoom",
                  SCENES + "SpaceStationTeleporter/space_station_teleporter.tscn")
CALIBRATION = minigame("Calibration", "calibration.s", data="tools/calibration_gfx.py")
STATUS = SPACE_STATION_TELEPORTER_STATUS            # NONE, FAILED, SUCCESS: set by the mini-game
# The main switch and the teleporter always change together.
TELEPORTER.visible("MainSwitchOff", unless=TELEPORTER_ON)
TELEPORTER.visible("MainSwitchOn", when=TELEPORTER_ON)
TELEPORTER.visible("TeleporterOff", unless=TELEPORTER_ON)
TELEPORTER.visible("TeleporterOn", when=TELEPORTER_ON)
TELEPORTER.animate("TeleporterOn", ticks=10, when=TELEPORTER_ON)     # 5 pictures a second


# ---- to the Moon and back (#58), with a code on each side (#10)
_P4 = SCIENCE_OPEN.change
# On the Moon. Nothing but the glass can differ here either: the way from save point 4 to here has no choice.
ON_THE_MOON = save_point(5, "On the Moon", MOON_TELEPORTER, "MarkerInitialPosition",
                         flags=_P4.flags + [TELEPORTER_ON, HAS_SAID_CALIBRATION_SUCCESS_MESSAGE, MOON_CODE_SHOWN],
                         vars={**_P4.vars, STATUS: "SUCCESS"}, items=_P4.items, gone=_P4.gone,
                         options=[option(has(FULL_GLASS), items=[FULL_GLASS], gone=[EMPTY_GLASS],
                                         otherwise=dict(items=[EMPTY_GLASS], gone=[FULL_GLASS]))])
# What everybody has at the return (make aftermoon starts from it, make deadends compares it with every way
# through the Moon; docs/GAME_STATE.md). The Moon uses up the towel (it cools the teleporter), the uniform (the
# D.J.'s antenna), the fungus and the glass (the steam). A spare rock or an icicle in the bar has no use any more.
_P5 = ON_THE_MOON.change
AFTER_MOON = StateChange(
    flags=_P5.flags + [MOON_HAS_FOUND_NOTE, MOON_HAS_FIXED_TELEPORTER, MOON_DJ_FIXED, MOON_PASSAGE_OPEN,
                       MOON_FOUND_CRATER_CRACK, MOON_CRATER_ACTIVE, MOON_CRATER_FILLED, FUNGUS_IS_ON_CRATER,
                       MOON_SAUNA_BLUR_ENABLED, HAS_EXPLAINED_HIGH_LUNOLOTL, RETURN_CODE_SHOWN],
    vars={**_P5.vars, MOON_DJ_STATUS: "ENABLED_MAX_VOLUME", SAUNA_ROCKS: 4},
    items=[BADGE, CLIP, GUMMIES_BAG, CRANK],
    gone=_P5.gone + [TOWEL, FROZEN_TOWEL, UNIFORM, FUNGUS, EMPTY_GLASS, FULL_GLASS])
BACK_FROM_MOON = save_point(6, "Back on the station", TELEPORTER, "MarkerConsole", flags=AFTER_MOON.flags,
                            vars=AFTER_MOON.vars, items=AFTER_MOON.items, gone=AFTER_MOON.gone)


@MOON_TELEPORTER.on_enter
def _(s):                                           # moon_teleporter.gd:5-8
    with s.if_not(MOON_CODE_SHOWN):
        s.set(MOON_CODE_SHOWN)
        s.chapter_code(ON_THE_MOON, "MarkerInitialPosition")
    s.intro("I made it to the Moon in one piece. Let's go and find my Cosmo-Blue sandwich.")


@TELEPORTER.on_enter
def _(s):                                           # space_station_teleporter.gd:7-18
    with s.if_(all_(MOON_HAS_FOUND_NOTE, ~RETURN_CODE_SHOWN)):      # back from the Moon, the first time
        s.set(RETURN_CODE_SHOWN)
        s.chapter_code(BACK_FROM_MOON, "MarkerConsole")
    with s.if_not(MOON_HAS_FOUND_NOTE):             # (always seen by then, but a chapter code does not know that)
        s.intro("The teleporter! This will take me to the Moon.")
    with s.if_(all_(STATUS == "SUCCESS", ~HAS_SAID_CALIBRATION_SUCCESS_MESSAGE)):
        s.set(HAS_SAID_CALIBRATION_SUCCESS_MESSAGE)
        s.say("With the calibration done I should now be able to use the teleporter.")
    with s.if_(all_(MOON_HAS_FOUND_NOTE, ~HAS_SAID_BACK_FROM_MOON_MESSAGE)):
        s.set(HAS_SAID_BACK_FROM_MOON_MESSAGE)
        s.say("Back! So the Cosmo-Blue sandwich has been here all the time. Who came up with that plot-twist?")


@TELEPORTER.on_use()                                # any item on anything (:20-24)
def _(s):
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.say("I should go and check what's going on in the crew galley.")
        s.end()
    s.say("I should focus on configuring the teleporter.")


@TELEPORTER.on_use(obj=None)                        # an item without an object: look at it
def _(s):
    s.default()


@TELEPORTER.on_interact("Monitor")
def _(s):
    s.say("The teleporter is operated directly at the device. The display only shows status messages.")


@TELEPORTER.on_interact("TeleporterOff")
def _(s):
    s.say("I cannot use it. It's turned off.")


@TELEPORTER.on_interact("TeleporterOn")
def _(s):                                           # :40-46
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.say("Not now. My next stop is the crew galley to recover my sandwich.")
        s.end()
    s.say("Moon, here I come!")
    s.sfx("TELEPORT")                               # the first marker there (room.gd:211)
    s.goroom("MoonTeleporter", "MarkerInitialPosition")


@TELEPORTER.on_interact("MainSwitchOff")
def _(s):                                           # :48-63
    with s.if_(STATUS != "SUCCESS"):
        s.say("I should first check the teleporter's status on the display before firing it up.")
        s.end()
    s.sfx("POWERON")                                # Click, TeleporterPowerOn and the start of the hum
    s.set(TELEPORTER_ON)
    s.say("Let's fire this thing up!")


@TELEPORTER.on_interact("MainSwitchOn")
def _(s):                                           # :66-79: it has to be calibrated again
    s.say("I went through the pain of calibrating the teleporter and now you want me to turn it off again? Well, ok then...")
    s.clr(TELEPORTER_ON)
    s.let(STATUS, "NONE")
    s.clr(HAS_SAID_CALIBRATION_SUCCESS_MESSAGE)


@TELEPORTER.on_interact("Console")
def _(s):                                           # :81-89
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.say("The console is already calibrated and I don't need to go back to the Moon anyways.")
        s.end()
    with s.if_(STATUS == "SUCCESS"):
        s.say("The teleporter is already calibrated.")
        s.end()
    s.say("Manual calibration...can't be too difficult, or can it?")
    s.minigame(CALIBRATION, "MarkerConsole")


# ---------------------------------------------------------------- VR deck --------------
VRDECK = room("VRDeck", SCENES + "VRDeck/vrdeck.tscn")
HAT = PLAYER_WEARS_TIN_FOIL_HAT                     # the engine draws it (player_look in main.s)
VRDECK.visible("Terminal", unless=GLITCH_FIXED)
VRDECK.visible("TerminalFixed", when=GLITCH_FIXED)
# The scene's own bag is parked outside the room; here it is the item from the Commander's cabin.
VRDECK.decoration("Zero-GummiesBag")


@VRDECK.on_enter
def _(s):                                           # vrdeck.gd:7-22
    s.intro("This is the station's VR ('Very Retro') deck, where groundbreaking research is done.")
    with s.if_(all_(has(PIXEL), HAT)):              # the bag is used up: it left the bar when he put it on
        s.set(GLITCH_FIXED)
        s.clr(HAT)
        s.say("I'm bag! I mean, I'm back! The bag worked! Of course it did. Let's get rid of it.")


@VRDECK.on_arrive("DoorToMainAisleFloor3")
def _(s):                                           # vrdeck.gd:25-32: the hat stays on this floor
    with s.if_(HAT):
        s.give(GUMMIES_BAG.name)                    # without its sound, the door follows at once
        s.clr(HAT)
    s.default()


@VRDECK.on_interact("VRDevice")
def _(s):                                           # vrdeck.gd:36-41
    with s.if_(GLITCH_FIXED):
        s.say("There's currently no glitch to explore.")
        s.end()
    s.let(VR_VISIT_COUNTER, 0)
    s.goroom("ChompChampVR", "DefaultMarker")


@VRDECK.on_use(GUMMIES_BAG.name, "VRDevice")
def _(s):                                           # vrdeck.gd:48-53
    s.sfx("POP")
    s.take(GUMMIES_BAG.name)
    s.set(HAT)
    s.say("Excellent idea! The aluminum layer in this bag should act as a reflective barrier when in VR space. In theory, this should anchor part of my consciousness to reality and enable me to exit VR land...or make me look ridiculous. Let\u2019s hope it\u2019s the former.")


# ---------------------------------------------------------------- the VR rooms ---------
CHOMP.visible("Pixel", unless=taken(PIXEL))


@CHOMP.on_enter
def _(s):                                           # ChompChampVR.gd:7-26
    with s.if_(HAT):
        s.intro("This is the infamous Chomp Champ Arcade VR experience - a true classic in retro gaming!")
        s.end()
    with s.if_(VR_VISIT_COUNTER == 1):              # round the loop without the hat: no way out
        s.inc(VR_VISIT_COUNTER)
        s.say("D\u00e9j\u00e0-vu, I've been here before. I'm beginning to have a real bad feeling about this.")
        s.put_back(PIXEL.name)
        s.die("Lost in VR",
              "As you travel between the VR experiences, you begin to realize the truth: there is no way to exit. You're entirely immersed in this second reality with no connection to the outside. Perhaps you should have done better research before entering the PixelBridge. Next time, be more careful. For now, stay a while...stay forever. Retry or give up?",
              retry=("VRDeck", "PlayerDefaultMarker"))
    s.inc(VR_VISIT_COUNTER)
    s.say("This is the infamous Chomp Champ Arcade VR experience - a true classic in retro gaming!")


@CHOMP.on_interact("Pixel")
def _(s):
    s.pickup(PIXEL.name)
    s.say("Having years of experience with Deluxe Paint IIe, removing this pixel should be a breeze. Done!")


@CHOMP.on_interact("ExitButton")
def _(s):
    s.sfx("CLICK")
    s.goroom("OrbitalInvadersVR", "DefaultMarker")


INVADERS = room("OrbitalInvadersVR", SCENES + "OrbitalInvadersVR/OribtalInvadersVR.tscn")


@INVADERS.on_enter
def _(s):                                           # OribtalInvadersVR.gd:7
    s.say("Wow, look at these pixels of the Orbital Invaders\u2122 VR experience. Truly impressive craftsmanship! I can't believe I'm IN the game! Technology can be like magic. But how to get OUT of this VR world?")


@INVADERS.on_interact("ExitButton")
def _(s):                                           # OribtalInvadersVR.gd:13-19
    s.sfx("CLICK")
    with s.if_(HAT):
        s.goroom("VRDeck", "PlayerDefaultMarker")
        s.end()
    s.goroom("ChompChampVR", "DefaultMarker")


# ---------------------------------------------------------------- crew galley ----------
GALLEY = room("CrewGalleyRoom", SCENES + "CrewGalley/crew_galley.tscn")
MANUAL = item("Manual", "icon_book", GALLEY)        # these three are parked outside the room in the scene
PHONE = item("FlipPhone", "icon_phone", GALLEY)
BARREL = item("IconRadioactiveWaste", "icon_radioactive_waste", GALLEY)
SANDWICH = item("Sandwich", "icon_sandwich", GALLEY)

# The five coffee machines of the original are one object here, with the pictures of the later states over
# the first one; what it says depends on the flags.
MACHINE = "CoffeeMachine"
GALLEY.decoration("CoffeeMachineLidOpen", "CoffeeMachineLidOpenGrinderDisabled",
                  "CoffeeMachineLidOpenGrinderDisabledHazMat", "CoffeeMachineLidOpenDark")
GALLEY.visible("CoffeeMachineLidOpen", when=MACHINE_LID_OPEN)
GALLEY.visible("CoffeeMachineLidOpenGrinderDisabled", when=GRINDER_DISABLED)
GALLEY.visible("CoffeeMachineLidOpenGrinderDisabledHazMat", when=BARREL_INSTALLED)
GALLEY.visible("CoffeeMachineLidOpenDark", when=POWER_SUPPLY_BROKEN)
GALLEY.implies(GRINDER_DISABLED, MACHINE_LID_OPEN)
GALLEY.implies(BARREL_INSTALLED, MACHINE_LID_OPEN, GRINDER_DISABLED)
GALLEY.implies(POWER_SUPPLY_BROKEN, MACHINE_LID_OPEN, GRINDER_DISABLED, BARREL_INSTALLED)
GALLEY.visible("PowerSupply", unless=POWER_SUPPLY_BROKEN)
GALLEY.visible("PowerSupplyDisabled", when=POWER_SUPPLY_BROKEN)
GALLEY.visible("StorageShelfWithPhone", unless=taken(PHONE))
GALLEY.visible("StorageShelf", when=taken(PHONE))
GALLEY.visible("RadioactiveWaste", unless=HAS_CHECKED_RADIOACTIVE_WASTE)
GALLEY.visible("Sandwich", when=SANDWICH_EJECTED)
GALLEY.animate("PowerSupply", ticks=8, unless=POWER_SUPPLY_BROKEN)              # the fan
GALLEY.animate("RadioactiveWaste", ticks=50, unless=HAS_CHECKED_RADIOACTIVE_WASTE)  # the smell


@GALLEY.on_enter
def _(s):
    s.intro("The Crew Galley. The final frontier. This is where it all comes to an end.")


# ---- the door (#101): sealed, the only way out is the phone call
@GALLEY.on_arrive("DoorToMainAisleFloor3")
def _(s):                                           # crew_galley.gd:9-10
    s.act()


@GALLEY.on_inspect("DoorToMainAisleFloor3")
def _(s):
    s.say("Fantastic - the door is locked. The glitch lasted just long enough to let me in and then reality snapped back. Retro-glitch research clearly has some gaps.")


@GALLEY.on_interact("DoorToMainAisleFloor3")
def _(s):
    s.say("I cannot open the door with my hands!")


def the_end(s):
    """THE ENDING TAKES OVER HERE: go_to_room_in_other_level("TheEnd", "Kitchen"), crew_galley.gd:130. The
    kitchen of the ending and the credits are not ported yet, so the game goes back to the main menu.
    With them this becomes s.goroom(...); nothing else in this file depends on it."""
    s.main_menu()


@GALLEY.on_use(PHONE.name, "DoorToMainAisleFloor3")
def _(s):                                           # crew_galley.gd:117-142
    with s.if_(POWER_SUPPLY_BROKEN):
        s.say("Alright...with the Olivitto down, I have a valid reason to call reception and use my Commander impression again.",
              "(ROBOT) ORBITAL STATION E-17 RECEPTION. COMMANDER, HOW MAY I ASSIST?",
              "Emergency protocol verification. The galley reports a critical equipment failure. Unlock the door immediately as per emergency procedure.",
              "(ROBOT) MALFUNCTION CONFIRMED. EMERGENCY PROTOCOL AUTHORIZED.",
              "(ROBOT) GALLEY DOOR UNLOCKED. THANK YOU FOR CONDUCTING THIS SYSTEMS CHECK, COMMANDER.",
              "Excellent. Everything is...'working as expected'. Time to leave.")
        s.sfx("DOOR")
        the_end(s)
        s.end()
    s.say("I have an idea... I'll call the receptionist and try my Commander impression. It worked before - no reason it shouldn't work now.",
          "(ROBOT) ORBITAL STATION E-17 RECEPTION. COMMANDER, HOW MAY I ASSIST?",
          "I'm testing the station's systems. The crew galley is sealed as per weekend-lock protocol. Unlock the door in accordance with emergency procedure.",
          "(ROBOT) NEGATIVE. ALL GALLEY SYSTEMS REPORT NOMINAL FUNCTION. EMERGENCY PROTOCOL NOT APPLICABLE.",
          "(ROBOT) FOR YOUR SAFETY, THE DOOR REMAINS SEALED.",
          "Er...yes. Affirmative. Good work!",
          "...",
          "So much for that idea.")


# ---- the furniture
@GALLEY.on_interact("StorageShelfWithPhone")
def _(s):                                           # crew_galley.gd:27-31
    s.pickup(PHONE.name)
    s.active("StorageShelf")


@GALLEY.on_interact("Cabinet")
def _(s):                                           # crew_galley.gd:33-38
    with s.if_(taken(MANUAL)):
        s.say("Nothing else in here that helps me with my sandwich challenge.")
        s.end()
    s.pickup(MANUAL.name)
    s.say("I found a maintenance and configuration manual for the Olivitto Model 7000 CPU. Pages full of circuit diagrams, settings etc.")


for _obj in ("CoffeeBeans1", "CoffeeBeans2"):
    GALLEY.on_interact(_obj)(lambda s: s.say(
        "This beans container slots into the top of the Olivitto, which then opens it automatically. The installed container is nearly full so no need to replace it."))


# ---- the barrel with the sandwich
@GALLEY.on_interact("RadioactiveWaste")
def _(s):                                           # crew_galley.gd:52-56
    s.pickup(BARREL.name)
    s.set(HAS_CHECKED_RADIOACTIVE_WASTE)
    s.say("Great. My sandwich is in a HazMat barrel. Completely sealed, made to resist forces I don\u2019t even want to think about. No chance of opening it myself. I'll still take it with me. It's my sandwich after all!")


for _it, _text in ((BADGE, "It's MY sandwich. I don't need to identify myself."),
                   (CRANK, "It\u2019s securely sealed to withstand far more than I can force open."),
                   (CLIP, "Only MacGyver would be able to open this sealed container with a paperclip.")):
    GALLEY.on_use(_it.name, "RadioactiveWaste")(lambda s: s.say(_text))    # (runs at once)


@GALLEY.on_interact("Sandwich")
def _(s):                                           # crew_galley.gd:90-92
    s.pickup(SANDWICH.name)
    s.clr(SANDWICH_EJECTED)
    s.say("Reunited at last. After all this, I deserve a peaceful shuttle ride home.")


# ---- the power supply
@GALLEY.on_interact("PowerSupply")
def _(s):
    s.say("It has no buttons to push.")


@GALLEY.on_interact("PowerSupplyDisabled")
def _(s):
    s.say("It was easy to break but now I cannot fix it.")


@GALLEY.on_use(CRANK.name, "PowerSupply")
def _(s):                                           # crew_galley.gd:144-156
    with s.if_not(has(SANDWICH)):
        s.say("If I jam the metal crank into the power supply it will almost certainly break. I really shouldn\u2019t do that. Not right now, at least.")
        s.end()
    s.sfx("SNAP")
    s.take(CRANK.name)
    s.set(POWER_SUPPLY_BROKEN)
    s.active("PowerSupplyDisabled")
    s.say("Alright...here goes nothing. I jam the crank into the power supply - and the fan seizes with a horrible screech. Great. It\u2019s definitely broken now.")


# ---- the coffee machine
def machine(s, closed, lid_open, grinder_off, barrel, dark):
    """What the machine does in each of its five states: a text, a function(s), or None for the default."""
    def do(what):
        if what is None:
            s.default()
        elif callable(what):
            what(s)
        else:
            s.say(what)
        s.end()
    for flag, what in ((POWER_SUPPLY_BROKEN, dark), (BARREL_INSTALLED, barrel), (GRINDER_DISABLED, grinder_off),
                       (MACHINE_LID_OPEN, lid_open)):
        with s.if_(flag):
            do(what)
    do(closed)


@GALLEY.on_inspect(MACHINE)
def _(s):                                           # the texts of the five objects in the scene
    machine(s, None,
            "The Olivitto CPU with its inspection lid opened. A tiny bank of DIP switches is now exposed, along with more circuitry than any coffee machine should reasonably contain.",
            "The Olivitto is now in maintenance configuration with its grinder disabled. A warning icon is being displayed and a button 'Purge Bean Intake'.",
            "The Olivitto is in maintenance configuration with its grinder disabled and the sandwich container installed.",
            "The machine went dark the moment I jammed the crank into the power supply's fan. Wasn't me.")


def coffee(s):                                      # crew_galley.gd:40-44
    with s.if_(has(MANUAL)):
        s.say("Instead of making coffee I should go and check if the manual I found can help me get my sandwich.")
        s.end()
    s.say("Coffee can wait. Once I have my sandwich safely back home, then we celebrate with a cup.")


def purge(s):                                       # crew_galley.gd:61-88
    with s.if_(INTAKE_EJECT_COUNTER >= 3):
        s.say("I have my sandwich back already!")
        s.end()
    s.inc(INTAKE_EJECT_COUNTER)
    with s.if_(INTAKE_EJECT_COUNTER == 1):
        s.sfx("CLICK")
        s.say("I press the button to eject the intake buffer contents. The Olivitto grunts, sputters...and then does absolutely nothing.")
        s.end()
    with s.if_(INTAKE_EJECT_COUNTER == 2):
        s.sfx("CLICK")
        s.say("I press it again. The machine makes a strange...noise. Hard to tell if that\u2019s good or bad.")
        s.end()
    s.sfx("EJECT")
    s.set(SANDWICH_EJECTED)
    s.say("Okay...last try. Push the button...the machine coughs, wheezes - then something shoots out of the buffer exhaust. My sandwich! VICTORY!")


@GALLEY.on_interact(MACHINE)
def _(s):
    machine(s, coffee, None, "I don't need to clear out the bean intake buffer. At least not yet.", purge,
            "The machine went dark. There's nothing I can do now.")


DARK = "This machine won't do anything until the power supply gets fixed."     # any item, crew_galley.gd:109-111


@GALLEY.on_use(obj=MACHINE)                         # every item without a line of its own
def _(s):
    machine(s, None, None, None, None, DARK)


def open_lid(s):                                    # crew_galley.gd:219-229
    with s.if_not(has(MANUAL)):
        s.say("There is no reader for the badge on this machine.")
        s.end()
    s.sfx("POP")
    s.set(MACHINE_LID_OPEN)
    s.say("The manual states that there's an inspection lid on the right hand side of the machine. Ah, yes. The badge is just strong enough to turn those plastic screws. The lid opens...and hello, a set of DIP switches!")


@GALLEY.on_use(BADGE.name, MACHINE)
def _(s):
    machine(s, open_lid, "The inspection lid is already open.",
            "The inspection lid is already open and the grinder is disabled.",
            "I show the machine my badge and ask it to return my sandwich but it won't comply.", DARK)


def dip_switches(s):                                # crew_galley.gd:256-271
    with s.if_not(KNOWS_DIP_SWITCH_COMBO):
        s.say("Randomly setting the DIP switches won\u2019t get me anywhere.")
        s.end()
    s.sfx("CLICK")
    s.set(GRINDER_DISABLED)
    s.say("Who said Clippy would be an annoying sidekick? He's perfect for these tiny switches.",
          "Grinder disabled. The Olivitto has dropped into maintenance mode.",
          "It shows a message that the grinder is disabled and offers a new option: 'Purge Bean Intake'.",
          "In maintenance mode that clears the beans it has already pulled in for the next brew.")


@GALLEY.on_use(CLIP.name, MACHINE)
def _(s):
    machine(s, "There's nothing here that would need to be clipped.", dip_switches,
            "I've successfully disabled the grinder and I don't want to mess up the DIP switches now.",
            "Clippy, can you make the machine return my sandwich?", DARK)


@GALLEY.on_use(CRANK.name, MACHINE)
def _(s):
    machine(s, "Beat the Olivitto with a metal crank? Nope. This is a peaceful game!",
            "That crank is way too big to manage the tiny DIP switches.",
            "I swing the crank in front of the Olivitto but it seems unimpressed.",
            "The machine does not see my heavy metal crank as a threat to itself. And it's right.", DARK)


def read_manual(s):                                 # crew_galley.gd:249-254
    with s.if_(all_(HAS_CHECKED_RADIOACTIVE_WASTE, HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE)):
        s.set(KNOWS_DIP_SWITCH_COMBO)
        s.say("Let's see...here...this paragraph sounds interesting. It mentions the DIP switches and the grinder: 'To disable the Olivitto 7000 grinder, unlock the inspection lid and set switches 1, 4, and 256 to ON.' That\u2019s the combination. Now I just need something small to flip them into place.")
        s.end()
    s.say("The manual describes lots of procedures and settings. I'm not sure what exactly I should look for.")


@GALLEY.on_use(MANUAL.name, MACHINE)
def _(s):
    machine(s, "The manual describes the internals. I actually need to see the internals to use it. There's an inspection lid on the machine, secured with plastic screws.",
            read_manual, "I have already modified the machine's settings.",
            "Unfortunately, the manual doesn't contain a section about retrieving smelly sandwiches from the machine.", DARK)


HOTLINE = "I could try and call the Olivitto support hotline but they've been out of business for years."


@GALLEY.on_use(PHONE.name, MACHINE)
def _(s):
    machine(s, HOTLINE, HOTLINE, "I don't know the coffee machine's phone number. We're not that intimate yet.",
            "I'm taking a selfie of myself looking depressed because my sandwich is locked into an old coffee machine.", DARK)


def funny_thought(s):                               # crew_galley.gd:182-200
    s.set(HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE)
    s.say("Hmm...the diameter of the HazMat container matches the dimensions of the bean hopper.",
          "Funny thought: what if someone installed a barrel of radioactive waste into a coffee machine? Hahaha...",
          "Wait - could the Olivitto actually open a HazMat container? It is a sturdy, solid Italian brand after all.",
          "But even if it could, it would grind my sandwich into Cosmo-Blue powder instantly.",
          "So...better not.")


def install_barrel(s):                              # crew_galley.gd:166-180
    s.sfx("CANOPEN")                                # Pop and OpenCan at once there
    s.take(BARREL.name)
    s.set(BARREL_INSTALLED)
    s.say("The barrel slides perfectly into the Olivitto\u2019s bean-hopper slot.",
          "A sharp screech echoes through the galley - it actually managed to crack the seal open!",
          "And the grinder stays silent. Excellent.",
          "But...where\u2019s my sandwich? Did I really think this all the way through?")


@GALLEY.on_use(BARREL.name, MACHINE)
def _(s):
    machine(s, funny_thought, funny_thought, install_barrel, None, DARK)


