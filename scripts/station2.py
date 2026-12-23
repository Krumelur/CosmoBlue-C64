"""Level "SpaceStationFloor2" - the crew floor of Orbital Station E-17 (#106).
Complete: the magazines from the bookshelf in the recreation room (#43, see station1.py) and the
third puzzle chain: the empty glass and the lever in the medical bay (#48), icicle, snacks and
Space Cola in the mess hall (#49), Jerrick and the "P\u00fcmpel 3000" in the dormitory (#45), the
hot water, the toilets and the drain in the crew bathroom (#46, #47, #96); the commander's
cabin with its lock (#42, #50, #97) and the arcade game Space-Wrex (#44).
The closet has no door in the original (ROOMS.md) and is left out.
give() / pickup() come first in a script: with a full bar they end it ("My pockets are full."),
and nothing may have changed by then.
"""
from cbscript import room, item, minigame, has, taken, all_
from state import (BOOKS_CHECKED, ICICLE_MELT_COUNT, SNACK_INDEX, DRANK_COFFEE, JERRICK_SLEEPING,
                   BALL_HALVES_ON_FLOOR, HAS_SEEN_CREW_BATHROOM_MESS, TOILET1_FIXED, TOILET2_FIXED,
                   DRAIN_VISIBLE, DRAIN_CLEANED, CABIN_UNLOCKED, KNOWS_ABOUT_TRIPLESEC, WON_NASA_MEDAL)
from home import MUG
from bathroom import TOWEL
from station1 import RUBBER_BALL

SCENES = "res://scenes/rooms/SpaceStationFloor2/"


# ---------------------------------------------------------------- main aisle, lift -----
AISLE_F2 = room("MainAisleFloor2", SCENES + "MainAisle/main_aisle_floor2.tscn")


# The commander's cabin is locked until the paperclip presses RESET (1.2.0, #97). While it is
# locked the door is an object like any other (is_navigation_door), afterwards a door for good.
@AISLE_F2.on_arrive("DoorToMasterCabin")
def _(s):                                           # main_aisle_floor2.gd:9-13
    with s.if_not(CABIN_UNLOCKED):
        s.act()
        s.end()
    s.default()


@AISLE_F2.on_inspect("DoorToMasterCabin")
def _(s):                                           # main_aisle_floor2.gd:16-20
    s.say("Of course the Commander\u2019s quarters are locked. But what\u2019s that tiny hole next to the lock? RESET?")


@AISLE_F2.on_interact("DoorToMasterCabin")
def _(s):
    s.say("I can\u2019t even fit my pinky in there.")


@AISLE_F2.on_interact("Elevator")
def _(s):
    s.say("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")


@AISLE_F2.on_interact("ElevatorButtonUp")
def _(s):
    s.sfx("CLICK")
    s.goroom("Reception", "MarkerElevator")


# ---------------------------------------------------------------- mess hall ------------
MESS = room("MessHall", SCENES + "MessHall/mess_hall.tscn")

# All parked outside the room in the scene
ICICLE = item("Icicle", "icon_icicle", MESS)
ZERO_GUMMIES = item("ZeroGummies", "icon_gummibear", MESS, obj="Zero-Gummies")
FULL_GLASS = item("GlassOfSpaceCola", "icon_glass_full", MESS)


@MESS.on_interact("Fridge")
def _(s):                                           # mess_hall.gd:26-33
    with s.if_(has(ICICLE)):
        s.say("I'm already carrying an icicle with me and I don't have a freezer in my inventory.")
        s.end()
    s.give(ICICLE.name)
    s.sfx("ICE")
    s.let(ICICLE_MELT_COUNT, 3)
    s.say("Crack - that's a lovely icicle we have here.")


def check_icicle(s):
    """The original's check_icicle_melting() (room.gd:105-122). Not every room change counts:
    the original calls it on entering this aisle and the reception, and at the DOWN button here.
    When the icicle melts, the script ends: the reception says its introduction the next time,
    and the button has to be pressed again. Must not follow a mini-game or a chapter page in the
    same room: ENTER runs again after those and would count twice."""
    with s.if_(has(ICICLE)):
        s.dec(ICICLE_MELT_COUNT)
        with s.if_(ICICLE_MELT_COUNT == 0):
            s.take(ICICLE.name)
            s.sfx("DRIP")
            s.say("Why am I leaking? And where did the icicle go?")
            s.end()


@AISLE_F2.on_enter
def _(s):                                           # main_aisle_floor2.gd:5-6
    check_icicle(s)


@AISLE_F2.on_interact("ElevatorButtonDown")
def _(s):
    check_icicle(s)                                 # main_aisle_floor2.gd:60-64
    s.sfx("CLICK")
    s.goroom("MainAisleFloor1", "MarkerElevator")


SNACKS = (
    "Moon Bites\u2122: Lunar-inspired crunch with a tangy cheese dusting.",
    "Kinamo Bars: The only snack with patented anti-gravity caramel and a vacuum-sealed chocolate layer.",
    "Nebula Noodles (Instant Edition): Just add water - or tears of frustration - and enjoy a steaming bowl of space-grade ramen.",
    "Stellar Sticks: Salty pretzel rods fortified with \u2018essential cosmic minerals\u2019 (whatever that means).",
    "Quasar Crunchies: Sweet, spicy, and slightly radioactive. Handle with care!",
    "Plasma Puffs: Crispy, spicy, and guaranteed to ignite your taste buds (literally).")


@MESS.on_interact("VendingMachine")
def _(s):                                           # mess_hall.gd:35-52
    with s.if_(taken(ZERO_GUMMIES)):
        s.say("I have already taken the Zero-Gummies.")
        s.end()
    for n, snack in enumerate(SNACKS):
        with s.if_(SNACK_INDEX == n):
            s.sfx("CLICK")
            s.inc(SNACK_INDEX)
            s.say(snack + " - Delicious, but I'm not hungry right now.")
            s.end()
    s.give(ZERO_GUMMIES.name)
    s.sfx("VENDING")
    s.say("Zero-Gummies\u2122: Your soft and stretchy zero-gravity snack. Warning: For consumption in the vacuum of space only! Hardens on contact with air! - That sounds like a good dessert. Let me get one of these.")


@MESS.on_interact("SpaceColaDispenser")
def _(s):
    s.say("I\u2019m not touching this with my bare hands. It may be zero-most-of-anything, but it\u2019s highly acidic.")


# ---------------------------------------------------------------- medical bay ----------
MEDICAL = room("MedicalBay", SCENES + "MedicalBay/medical_bay.tscn")
# The glass is parked outside the room in the scene (an item for the inventory).
MEDICAL.hidden("EmptyGlass")
EMPTY_GLASS = item("EmptyGlass", "icon_glass", MEDICAL)
LEVER_ARM = item("LeverArm", "icon_lever_arm", MEDICAL)
# The lever arm leaves the room exactly when the lever snaps.
MEDICAL.visible("Lever", unless=taken(LEVER_ARM))
MEDICAL.visible("LeverBroken", when=taken(LEVER_ARM))


@MESS.on_use("RetroMagazine", "Fridge")
def _(s):
    s.say("Retro games are already super cool. I don't need to chill it.")


# As often as the player likes: the drain gives the empty glass back.
@MESS.on_use(EMPTY_GLASS.name, "SpaceColaDispenser")
def _(s):                                           # mess_hall.gd:65-69
    s.take(EMPTY_GLASS.name)
    s.give(FULL_GLASS.name)
    s.sfx("FILL")
    s.say("Bubbly.")


@MEDICAL.on_interact("MedicalEquipment")
def _(s):                                           # medical_bay.gd:23-28
    with s.if_(taken(EMPTY_GLASS)):
        s.say("I don't need anything else.")
        s.end()
    s.pickup(EMPTY_GLASS.name)
    s.say("I'm taking one of the glasses.")


@MEDICAL.on_interact("Lever")
def _(s):                                           # medical_bay.gd:30-39
    with s.if_not(DRANK_COFFEE):
        s.say("Hmmmmpf! And of course, it\u2019s stuck - or I'm not strong enough. That's what happens when I don't get my coffee!")
        s.end()
    s.give(LEVER_ARM.name)
    s.active("LeverBroken")
    s.sfx("SNAP")
    s.say("Now let's see if that lever will move...It moved. Actually, it snapped.")


@MEDICAL.on_interact("LeverBroken")
def _(s):
    s.say("I cannot operate it. It's snapped.")


@MEDICAL.on_use(LEVER_ARM.name, "LeverBroken")
def _(s):
    s.say("I cannot put it back. It snapped.")


@MEDICAL.on_use(MUG.name, "Lever")
def _(s):                                           # medical_bay.gd:52-56
    s.sfx("DRINK")
    s.take(MUG.name)
    s.set(DRANK_COFFEE)
    s.say("Aah! Feeling much better! Stronger! Unstoppable!")


@MEDICAL.on_interact("FirstAidSupplies")
def _(s):
    s.say("I'm in good healthy condition. Just hungry. I don't need any medication.")


# ---------------------------------------------------------------- recreation room ------
RECREATION = room("RecreationRoom", SCENES + "RecreationRoom/recreation_room.tscn")

# Space-Wrex (#44). The medal is an object of the mini-game in the original; here it lies outside
# the picture of this room (godot/C64_CHANGES.md).
WREX = minigame("SpaceWrex", "spacewrex.s", data="tools/spacewrex_gfx.py")
MEDAL = item("NasaMedal", "icon_medal", RECREATION)
# Neither is in the scene (is_in_scene = false): the player finds them in the bookshelf.
RETRO_MAGAZINE = item("RetroMagazine", "icon_magazine", RECREATION)
MAGAZINE = item("UninterestingMagazine", "icon_book", RECREATION)


@RECREATION.on_enter
def _(s):
    s.intro("This is where the crew often hangs out if they're waiting for departure to the next party.")
    # won: the medal comes with the return from the arcade (lunarlander.gd:133). With a full bar
    # it comes the next time the player enters.
    with s.if_(all_(WON_NASA_MEDAL, ~taken(MEDAL))):
        s.pickup(MEDAL.name)


@RECREATION.on_interact("Arcade")
def _(s):                                           # recreation_room.gd:30-32
    s.say("It's the 'Space WreX Mars Lander' simulator! Let's play!")
    s.minigame(WREX, "MarkerArcade")


for _obj in ("Chair1", "Chair2"):
    RECREATION.on_interact(_obj)(lambda s: s.say(
        "A comfortable chair. Still: If I had something interesting to read I would prefer doing so in my own private cabin."))


@RECREATION.on_interact("GalacticGlide")
def _(s):
    s.say("I would need an opponent.")


# recreation_room.gd:37-65: four magazines, one after the other, then the one that matters.
# pickup() comes first: with a full bar it ends the script, and the magazine comes next time.
@RECREATION.on_interact("Bookshelf")
def _(s):
    for n, text in enumerate((
            "Hey, a classic issue of Byte Buzz! I remember when this magazine was the authority on everything from new hardware to coding tips. They had such a cult following back then.",
            "An old copy of Electronic Realms. These covers were legendary! Half the thrill was flipping through to see what new game or tech was coming next.",
            "A Digital Heroes magazine! This one covered all the big names in gaming back in the day. They\u2019d feature developers and even share little hacks for getting through impossible levels.",
            "A vintage Compute Monthly! They were the first to dive into tech reviews and DIY projects. Every issue came with code snippets you could type out yourself.")):
        with s.if_(BOOKS_CHECKED == n):
            s.pickup(MAGAZINE.name)
            s.inc(BOOKS_CHECKED)
            s.say(text)
            s.end()
    with s.if_(BOOKS_CHECKED == 4):
        s.take(MAGAZINE.name)
        s.pickup(RETRO_MAGAZINE.name)
        s.inc(BOOKS_CHECKED)
        s.say("Whoa, this is a rare Retro Gamer issue with a feature on 'Kinamo'! Talks about the company\u2019s humble beginnings when all they made were games. This is a treasure!")
        s.end()
    s.say("I've already gone through the magazines. That Retro Gamer issue on Kinamo was the best find here.")


@RECREATION.on_arrive("DoorToMainAisleFloor2")
def _(s):                                           # recreation_room.gd:15-20
    with s.if_(has(MAGAZINE)):
        s.say("Let me return this magazine before I leave. Others may want to read it.")
        s.take(MAGAZINE.name)
    s.default()


for _obj in ("Chair1", "Chair2"):                   # recreation_room.gd:71-77
    RECREATION.on_use(MAGAZINE.name, _obj)(lambda s: s.say(
        "I'm always up for reading some good stories but this one isn't interesting enough to delay my quest for the Cosmo-Blue sandwich."))
    RECREATION.on_use(RETRO_MAGAZINE.name, _obj)(lambda s: s.say(
        "Agreed, I have to read this as soon as possible. But maybe I should find a place where I can be undisturbed?"))


# ---------------------------------------------------------------- dormitory ------------
DORMITORY = room("Dormitory", SCENES + "Dormitory/dormitory.tscn")
# Jerrick has the animations default, hissing, playing and sleeping in the original, but the open
# source version draws him with one single pose (godot/THIRD_PARTY_NOTICES.md). Here he has a
# second one, asleep: two objects with the same texts, one of them in the room.
JERRICK = ("JerrickCabinet", "JerrickCabinetSleeping")
ASTRAL_NOTE = item("AstralBodyNote", "icon_note_astral_body", DORMITORY)
PLUNGER = item("Plunger", "icon_plunger", DORMITORY)
DORMITORY.visible("Cabinet3WithNote", unless=taken(ASTRAL_NOTE))
DORMITORY.visible("Cabinet3", when=taken(ASTRAL_NOTE))
DORMITORY.visible("RubberBallHalves", when=BALL_HALVES_ON_FLOOR)
DORMITORY.visible("JerrickCabinet", unless=JERRICK_SLEEPING)
DORMITORY.visible("JerrickCabinetSleeping", when=JERRICK_SLEEPING)


@DORMITORY.on_enter
def _(s):
    s.intro("It's quiet in here on weekends except for one very special crew member. Hi Jerrick!")


for _obj in ("BunkBed1", "BunkBed2", "BunkBed3", "BunkBed4"):
    DORMITORY.on_interact(_obj)(lambda s: s.say("Prio 1: Find sandwich. Prio 2: Sleep."))


@DORMITORY.on_interact("Cabinet3WithNote")
def _(s):                                           # dormitory.gd:18-25
    s.pickup(ASTRAL_NOTE.name)
    s.active("Cabinet3")
    s.say("There's a note pinned to the cabinet. 'ASTRAL BODY'...sounds vaguely familiar. Where did I hear this before? Must have been a long time ago.")


def hiss(s):
    s.sfx("HISS")
    s.say("Alright, alright, Jerrick! No need to turn into a mini tiger. I\u2019ll back off...for now.")


for _obj in JERRICK:
    DORMITORY.on_interact(_obj)(hiss)


for _item, _text in ((MUG, "He's already energized enough."),
                     (TOWEL, "Better not. He'd slice it into pieces with his sharp claws."),
                     (LEVER_ARM, "Cat on a stick? No, thanks.")):
    for _obj in JERRICK:
        DORMITORY.on_use(_item.name, _obj)(lambda s: s.say(_text))


@DORMITORY.on_use(RUBBER_BALL.name, "JerrickCabinet")
def _(s):                                           # dormitory.gd:58-67
    s.sfx("MEOW")
    s.say("Here Jerrick, a toy for you!")
    s.take(RUBBER_BALL.name)
    s.set(JERRICK_SLEEPING)
    s.active("JerrickCabinetSleeping")
    s.set(BALL_HALVES_ON_FLOOR)
    s.say("He\u2019s exhausted from playing with the rubber ball and is now sleeping peacefully. Those sharp claws of his sliced the ball cleanly into two halves.")


@DORMITORY.on_interact("RubberBallHalves")
def _(s):
    s.say("My inner Monk wants me to clean this up, but I\u2019ve got bigger priorities right now - unless I can find a use for these rubber ball halves?")


@DORMITORY.on_use(LEVER_ARM.name, "RubberBallHalves")
def _(s):                                           # dormitory.gd:69-76
    # The original wants the crew bathroom to be seen first ("Why would I want to do this?"). Not here:
    # René found it unnecessary, the plunger can be built at once (godot/C64_CHANGES.md).
    s.take(LEVER_ARM.name)                          # makes room in the bar
    s.give(PLUNGER.name)
    s.clr(BALL_HALVES_ON_FLOOR)
    s.say("Lever arm plus rubber ball half equals one plunger extraordinaire! I dub thee the \u2018P\u00fcmpel 3000\u2019!")


# ---------------------------------------------------------------- crew bathroom --------
BATHROOM_E17 = room("CrewBathroom", SCENES + "CrewBathroom/crew_bathroom.tscn")
BATHROOM_E17.decoration("WaterJetStarterPos1", "WaterJetStarterPos2", "WaterJetStarterPos3")
CLIP = item("Clip", "icon_clip", BATHROOM_E17)      # parked outside the room in the scene

for _obj in ("ToiletFlooded1", "FloodedTile1", "FloodedTile2", "FloodedTile3", "Sink1", "Sink2"):
    BATHROOM_E17.visible(_obj, unless=TOILET1_FIXED)
for _obj in ("Toilet1", "SinkFixed1", "SinkFixed2"):
    BATHROOM_E17.visible(_obj, when=TOILET1_FIXED)
for _obj in ("ToiletFlooded2", "FloodedTile4", "FloodedTile5", "Shower1"):
    BATHROOM_E17.visible(_obj, unless=TOILET2_FIXED)
for _obj in ("Toilet2", "ShowerFixed1"):
    BATHROOM_E17.visible(_obj, when=TOILET2_FIXED)
BATHROOM_E17.visible("DrainGrate", when=DRAIN_VISIBLE)
BATHROOM_E17.implies(DRAIN_VISIBLE, TOILET1_FIXED, TOILET2_FIXED)

# The two water jets (#47): room code, see the file. Not objects of the room in the original
# either; the build only leaves them out of the picture.
BATHROOM_E17.code("waterjets.inc", data="tools/waterjets.py", hide=("WaterJet1", "WaterJet2"))


@BATHROOM_E17.on_enter
def _(s):
    s.set(HAS_SEEN_CREW_BATHROOM_MESS)
    s.sfx("DRIP")
    s.intro("What in the galaxy...? The sinks are hissing, the showers are steaming, and the toilet\u2019s doing its best impression of a geyser. Some pipes must be blocked.")


@BATHROOM_E17.on_touch
def _(s):                                           # crew_bathroom.gd:143-156
    s.die("Boiled Over: You Are Dead.",
          "The scorching water jet hits you square on, sending you sprawling. As the burning sensation overtakes you, a single thought bubbles up: \u2018At least I\u2019m cleaner than ever.\u2019 Retry or give up?")


# The repaired sinks say the same in the original.
for _obj in ("Sink1", "Sink2", "SinkFixed1", "SinkFixed2"):
    BATHROOM_E17.on_interact(_obj)(lambda s: s.say("I cannot touch this, it's too hot."))
for _obj in ("ToiletFlooded1", "ToiletFlooded2"):
    BATHROOM_E17.on_interact(_obj)(lambda s: s.say("Ugh. I don't want to put my hands into this...stuff."))


@BATHROOM_E17.on_interact("Shower1")
def _(s):
    s.say("This shower would boil me like a lobster.")


@BATHROOM_E17.on_interact("Shower2")
def _(s):
    s.say("This shower doesn't work.")


def unclog(toilet, flag, other, text):
    """The plunger on a flooded toilet; the second one breaks it (check_puempel)."""
    @BATHROOM_E17.on_use(PLUNGER.name, "ToiletFlooded" + toilet)
    def _(s):                                       # crew_bathroom.gd:98-141
        s.set(flag)
        s.active("Toilet" + toilet)
        with s.if_(other):
            s.set(DRAIN_VISIBLE)                    # at once, see implies() above
        s.say(text)
        with s.if_(other):
            s.take(PLUNGER.name)
            s.say("My selfmade P\u00fcmpel 3000 broke and the parts got sucked down the toilet. What a sad day. But at least the blockage is cleared.")


unclog("1", TOILET1_FIXED, TOILET2_FIXED, "Success! This one's unblocked! The water pressure is falling.")
unclog("2", TOILET2_FIXED, TOILET1_FIXED, "Achievement unlocked: Toilet fixed. The water pressure is much lower now.")


# The drain (1.2.0, #96): clogged until the cola cleaned it.
def if_clogged(s):                                  # crew_bathroom.gd:40-41
    return s.if_(all_(~DRAIN_CLEANED, ~taken(CLIP)))


@BATHROOM_E17.on_inspect("DrainGrate")
def _(s):
    with if_clogged(s):
        s.say("The drain is clogged with a thick layer of orbital poopcrete. Something\u2019s glinting in there.")
        s.end()
    s.default()


@BATHROOM_E17.on_interact("DrainGrate")
def _(s):                                           # crew_bathroom.gd:54-63
    with if_clogged(s):
        s.say("I\u2019m not sticking my hand in there! I need drain cleaner. Or something just as corrosive.")
        s.end()
    with s.if_(taken(CLIP)):
        s.say("There's nothing else in it.")
        s.end()
    s.pickup(CLIP.name)
    s.say("There's something in there. Let me try and get it...CLIPPY!? No, just a regular paperclip.")


@BATHROOM_E17.on_use(FULL_GLASS.name, "DrainGrate")
def _(s):                                           # crew_bathroom.gd:87-96
    with if_clogged(s):
        s.take(FULL_GLASS.name)
        s.give(EMPTY_GLASS.name)
        s.set(DRAIN_CLEANED)
        s.say("It hisses. It bubbles. The poopcrete dissolves.")
        s.end()
    s.default()


# ---------------------------------------------------------------- commander's cabin ----
CABIN = room("MasterCabin", SCENES + "MasterCabin/master_cabin.tscn")
UNIFORM = item("Uniform", "icon_uniform", CABIN)
PORTRAIT = item("PortraitOfCommander", "icon_portrait", CABIN)
# Both parked outside the room in the scene
FINGERPRINT = item("Fingerprint", "icon_finger", CABIN)
GUMMIES_BAG = item("ZeroGummiesBag", "icon_gummibear_torn_open", CABIN, obj="Zero-GummiesBag")
CABIN.visible("Uniform", unless=taken(UNIFORM))
CABIN.visible("PortraitOfCommander", unless=taken(PORTRAIT))


# The paperclip opens the cabin and stays in the bar. Here because the clip is declared above.
@AISLE_F2.on_use(CLIP.name, "DoorToMasterCabin")
def _(s):                                           # main_aisle_floor2.gd:24-32
    s.set(CABIN_UNLOCKED)
    s.say("It looks like you\u2019re trying to break into your superior\u2019s quarters. Would you like some help?",
          "Thanks, Clippy!")
    s.sfx("CORRECT")                                # after the last text is gone


for _obj in JERRICK:                                # dormitory.gd:49-50
    DORMITORY.on_use(UNIFORM.name, _obj)(lambda s: s.say("I'm not sure the Commander would enjoy the sliced style."))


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


@CABIN.on_use(ZERO_GUMMIES.name, "Computer")
def _(s):                                           # master_cabin.gd:34-43
    with s.if_not(KNOWS_ABOUT_TRIPLESEC):
        s.say("I don\u2019t need to make a casting of an old chewing gum...at least, not now.")
        s.end()
    s.pickup(GUMMIES_BAG.name)                      # first: it needs a free slot, the fingerprint
    s.take(ZERO_GUMMIES.name)                       # takes that of the gummies
    s.give(FINGERPRINT.name)
    s.say("An old chewing gum with the Commander's fingerprint plus Zero-Gummies equals a perfect casting. And voil\u00e0 - I'm now carrying the Commander's finger...well, sort of, in my inventory.")


@CABIN.on_interact("Uniform")
def _(s):                                           # master_cabin.gd:22-24
    s.pickup(UNIFORM.name)
    s.say("I'm borrowing the Commander's uniform. I can hide it in my pockets, nobody will notice.")


@CABIN.on_interact("PortraitOfCommander")
def _(s):                                           # master_cabin.gd:12-17
    with s.if_not(KNOWS_ABOUT_TRIPLESEC):
        s.say("Carrying a life-sized painting around would slow me down a lot. If it turns out I need it, I can always come back.")
        s.end()
    s.pickup(PORTRAIT.name)
    s.say("Something you are...? Well, this could really come in handy to get past the security console's check. I just hope the Commander doesn\u2019t mind if I borrow it for a bit.")
