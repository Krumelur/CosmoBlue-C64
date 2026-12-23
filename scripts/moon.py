"""Level "Moon" - chapter 4: the teleporter cave (#58), the party cave (#59), the storage tunnel (#60, #102)
and the two secret caves behind it (#61, #62).
The way: the note in the storage tunnel, the teleporter overheats on the way back, the crank from its
toolbox opens the wall in the tunnel, the crater in the secret cave, the D.J. and the uniform's coat hanger,
volume 11, four rocks, the fungus and a glass of Space Cola make the sauna, its steam makes the Lunolotl
float away from the slush, and the cold towel repairs the teleporter.
The arrival (ENTER of the teleporter cave) is in scripts/station3.py, with the save points before and
after the Moon. Doors make no sound here, as in the original (room.gd:167-170).
give() / pickup() come first in a script: with a full bar they end it, and nothing may have changed by then.
"""
from cbscript import room, item, has, taken, any_, all_
from state import (MOON_HAS_FOUND_NOTE, MOON_HAS_FIXED_TELEPORTER, MOON_DJ_STATUS, MOON_FOUND_CRATER_CRACK,
                   MOON_SAUNA_BLUR_ENABLED, SAUNA_ROCKS, FUNGUS_IS_ON_CRATER, HAS_EXPLAINED_HIGH_LUNOLOTL,
                   MOON_TELEPORTER_BROKEN, MOON_DJ_FIXED, MOON_PASSAGE_OPEN, MOON_CRATER_ACTIVE,
                   MOON_CRATER_FILLED, LUNOLOTL_FED)
from bedroom import BADGE
from bathroom import TOWEL
from station2 import CLIP, UNIFORM, GUMMIES_BAG, EMPTY_GLASS, FULL_GLASS, ICICLE

SCENES = "res://scenes/rooms/Moon/"
TELEPORTER = room("MoonTeleporter", SCENES + "MoonTeleporter/moon_teleporter.tscn")
PARTY = room("MoonPartyArea", SCENES + "MoonPartyArea/moon_party_area.tscn")
TUNNEL = room("MoonStorageTunnel", SCENES + "MoonStorageTunnel/moon_storage_tunnel.tscn")
CAVE = room("MoonSecretCave1", SCENES + "MoonSecretCave/moon_secret_cave.tscn")
CAVE2 = room("MoonSecretCave2", SCENES + "MoonSecretCave2/moon_secret_cave2.tscn")

# From the toolbox; the scene has it parked outside the room
CRANK = item("Crank", "icon_crank", TELEPORTER)


# ---------------------------------------------------------------- doors and rocks ------
def door(rm, to):
    """The way to another cave: like the engine's default for a door, but silent."""
    @rm.on_arrive("DoorTo" + to.name)
    def _(s):
        s.goroom(to.name, "MarkerDoorTo" + rm.name)


for _a, _b in (TELEPORTER, PARTY), (PARTY, TUNNEL), (TUNNEL, CAVE), (CAVE, CAVE2):
    door(_a, _b)
    if _b is not CAVE2:                             # that one is below: not after feeding the Lunolotl
        door(_b, _a)

# Eight rocks lie around, four are needed, one can be carried at a time. (The one in the second
# secret cave cannot be taken: moon_secret_cave2.gd has no line for it.)
ROCKS = [item(name, "icon_rock", rm, obj=obj) for name, rm, obj in (
    ("RockTeleporter", TELEPORTER, "Rock"), ("RockTeleporter2", TELEPORTER, "Rock2"),
    ("RockParty", PARTY, "RockSmall"), ("RockParty2", PARTY, "RockSmall2"),
    ("RockTunnel", TUNNEL, "Rock"), ("RockTunnel2", TUNNEL, "Rock2"),
    ("RockCave", CAVE, "Rock"), ("RockCave2", CAVE, "Rock2"))]


def rock(it):
    it.room.visible(it.obj, unless=taken(it))

    @it.room.on_interact(it.obj)
    def _(s):                                       # the same lines in all four rooms
        with s.if_(any_(*(has(r) for r in ROCKS))):
            s.say("I cannot carry more than one rock, they're heavy.")
            s.end()
        s.pickup(it.name)


for _r in ROCKS:
    rock(_r)


# ---------------------------------------------------------------- teleporter cave ------
TELEPORTER.visible("TeleporterFunctional", unless=MOON_TELEPORTER_BROKEN)
TELEPORTER.visible("TeleporterBroken", when=MOON_TELEPORTER_BROKEN)
TELEPORTER.animate("TeleporterFunctional", ticks=10, unless=MOON_TELEPORTER_BROKEN)    # 5 pictures a second


@TELEPORTER.on_interact("MainSwitch")
def _(s):                                           # moon_teleporter.gd:52-59
    with s.if_(MOON_TELEPORTER_BROKEN):
        s.say("I'm not going to turn it off and on again. From experience I can tell this never works in real life. It's not even worth trying. Just trust me.")
        s.end()
    s.say("I don't want to turn the teleporter off. I'm happy it's working.")


@TELEPORTER.on_interact("Toolbox")
def _(s):                                           # :61-69: the crank is in it once the teleporter broke
    with s.if_(all_(MOON_TELEPORTER_BROKEN, ~taken(CRANK))):
        s.say("Let's see if we have something in here to fix the teleporter...what's that - a crank!?")
        s.pickup(CRANK.name)
        s.end()
    with s.if_(MOON_TELEPORTER_BROKEN):
        s.say("I already have an all-purpose crank from that box. There's nothing else in there that would be useful.")
        s.end()
    s.say("I rather not carry spare parts with me, the teleporter is working just fine.")


@TELEPORTER.on_interact("TeleporterFunctional")
def _(s):                                           # :71-91
    with s.if_(all_(MOON_HAS_FIXED_TELEPORTER, MOON_HAS_FOUND_NOTE)):
        s.say("I'm done here. Time to head back to the space station and check what happened to my sandwich. The teleporter still has the source coordinates set so it should be a quick trip. Let's go!")
        s.sfx("TELEPORT")
        s.goroom("SpaceStationTeleporterRoom", "MarkerConsole")     # its first marker (room.gd:211)
        s.end()
    with s.if_(MOON_HAS_FIXED_TELEPORTER):
        s.say("I better don't touch it until I have found that Cosmo-Blue sandwich.")
        s.end()
    with s.if_not(MOON_HAS_FOUND_NOTE):
        s.say("Let me first get my sandwich and then I can beam myself back.")
        s.end()
    s.say("The sandwich is in the crew's galley on E-17. Let's go back there! Activation!")
    s.sfx("TURNOFF")
    s.set(MOON_TELEPORTER_BROKEN)
    s.active("TeleporterBroken")
    s.say("Oops. It just made a strange sound and went dark. I'm trapped on the Moon. Awesome.")


@TELEPORTER.on_interact("TeleporterBroken")
def _(s):
    s.say("It's broken. This ain't taking me nowhere. Will I ever make it back to my home?")


# ---------------------------------------------------------------- party cave -----------
PARTY.visible("DjBot", unless=MOON_DJ_FIXED)
PARTY.visible("DjBotFixed", when=MOON_DJ_FIXED)
PARTY.animate("DjBot", ticks=50, unless=MOON_DJ_FIXED)
PARTY.animate("DjBotFixed", ticks=15, when=MOON_DJ_FIXED)   # robot 2, music player 5 per second there
# Parked outside the room in the scene; on the C64 the glass is the one from the station.
PARTY.hidden("GlassOfSpaceCola")
PARTY.decoration("GlassOfSpaceCola")


@PARTY.on_enter
def _(s):                                           # moon_party_area.gd:5-8
    with s.if_(MOON_DJ_FIXED):
        s.sfx("BEATS")
    s.intro("This is where we partied. I remember Claude saying he would have a 'special treat' for us.")


@PARTY.on_interact("Speaker1")
def _(s):
    with s.if_(MOON_DJ_FIXED):
        s.say("The speaker is blasting. I can feel it vibrate.")
        s.end()
    s.say("The speaker is silent. I cannot see any buttons to press.")


@PARTY.on_interact("Speaker2")
def _(s):                                           # :66-88
    with s.if_not(MOON_DJ_FIXED):
        s.say("The speaker is silent. It seems to be connected to the other speaker. There are some control knobs but turning them has currently no effect.")
        s.end()
    with s.if_(MOON_DJ_STATUS == "ENABLED_MAX_VOLUME"):
        s.say("The volume knob is already at '11'. That's the physically loudest setting in the known universe.")
        s.end()
    with s.if_not(MOON_FOUND_CRATER_CRACK):
        s.say("It\u2019s loud enough. The knob\u2019s on '10'. It does go to '11', but last time someone tried, the Moon needed realignment.")
        s.end()
    s.say("Let me give this volume knob a spin. It is currently set to '10' but I can move it a nudge further to '11'!")
    s.sfx("QUAKE")
    s.shake(30)                                     # :74-81, 0.6 s
    s.let(MOON_DJ_STATUS, "ENABLED_MAX_VOLUME")
    s.set(MOON_CRATER_ACTIVE)                       # moon_secret_cave.gd:19-25 does it on entering the cave
    s.say("Wow! This is loud! At this volume, even AC/DC would file a noise complaint. I could feel the ground move!")


@PARTY.on_interact("DjBot")
def _(s):                                           # :90-100
    with s.if_not(MOON_FOUND_CRATER_CRACK):
        s.say("The party yesterday was enough. I'm not in the mood for music right now.")
        s.end()
    s.let(MOON_DJ_STATUS, "HAS_TRIED_TO_PLAY_MUSIC")
    s.sfx("WHITENOISE")
    s.say("Maybe the D.J.'s beats will crack open that crater in the secret cave?",
          "Hmm...all I can hear from the speakers is white noise.",
          "Unless it's experimental electronic music we're listening to, the bot's AstraLink antenna must be out of whack and failing to receive the music stream.")


@PARTY.on_interact("DjBotFixed")
def _(s):
    s.say("The D.J. is on fire - not literally, thankfully, given this game\u2019s track record. I\u2019m not stopping it now.")


@PARTY.on_interact("SpaceColaDispenser")
def _(s):
    s.say("I'm not thirsty. And even if I were I'd only drink this stuff if I was about to die due to dehydration.")


@PARTY.on_interact("Crystals")
def _(s):
    s.say("A spiky lunar crystal. Careful - you should really keep an eye on it. Someone once did, quite literally.")


@PARTY.on_use(UNIFORM.name, "DjBot")
def _(s):                                           # :32-44
    with s.if_(MOON_DJ_STATUS != "HAS_TRIED_TO_PLAY_MUSIC"):
        s.say("Why would I do that?")
        s.end()
    s.take(UNIFORM.name)
    s.set(MOON_DJ_FIXED)
    s.let(MOON_DJ_STATUS, "ENABLED_LOW_VOLUME")
    s.active("DjBotFixed")
    s.say("The standard procedure for fixing bad TV reception has always been either a solid smack or some creative antenna adjustment. I\u2019ll dismiss the uniform and attach the coat hanger to the bot\u2019s AstraLink port instead. Signal strength jumps to 'stable-ish'.")
    s.sfx("BEATS")
    s.say("The D.J. is pumping out disco beats and the moon crystals' reflections are giving the dance floor a true disco vibe. The walls start shaking, but moon's not quite quaking.")


@PARTY.on_use(EMPTY_GLASS.name, "SpaceColaDispenser")
def _(s):                                           # :20-24
    s.take(EMPTY_GLASS.name)
    s.give(FULL_GLASS.name)
    s.sfx("FILL")
    s.say("I'm pouring some Space Cola into the glass. Bubbly.")


# ---------------------------------------------------------------- storage tunnel -------
TUNNEL.visible("Skeleton", unless=MOON_PASSAGE_OPEN)
TUNNEL.visible("DoorToMoonSecretCave1", when=MOON_PASSAGE_OPEN)


@TUNNEL.on_enter
def _(s):
    s.intro("The crew keeps party supplies in here. And sandwiches.")


def read_note(s):                                   # moon_storage_tunnel.gd:29-44
    s.set(MOON_HAS_FOUND_NOTE)
    s.say("This is where I left my sandwich...but it\u2019s gone.",
          "There\u2019s a note on the table:",
          "'All forgotten personal belongings have been returned to Orbital Station E-17\u2019s crew galley - including one suspiciously smelling sandwich.'",
          "Signed: The Event Crew.",
          "Oh no.",
          "That means the Cosmo-Blue is already back on the station and I literally walked past the galley!",
          "On the Moon it was just a smelly leftover.",
          "On Orbital Station E-17 it's a catastrophe waiting to happen. If the smell creeps through the ventilation pipes...",
          "That\u2019s exactly how the 2276 Cosmo-Blue Meltdown started!",
          "If I don\u2019t get there before the systems spread that stench through the decks - or before the crew comes back - we\u2019re in big trouble. And by 'we' I mean ME!",
          "I need to get back to the station. Now.")


@TUNNEL.on_inspect("Table")
def _(s):
    read_note(s)


@TUNNEL.on_interact("Table")
def _(s):                                           # :77-81 (#102): the hand reads it too, the first time
    with s.if_(MOON_HAS_FOUND_NOTE):
        s.say("I don't need the note. The Cosmo Blue is at the station. I better hurry to get back there.")
        s.end()
    read_note(s)


for _rm, _names in (TUNNEL, ("Fungus", "Fungus2", "Fungus3")), (CAVE2, ("Fungus2",)):
    for _n in _names:
        _rm.on_interact(_n)(lambda s: s.say("No drugs for me, I guess."))


@TUNNEL.on_interact("Barrel")
def _(s):
    s.say("I don't want to deal with waste.")


@TUNNEL.on_interact("Barrel2")
def _(s):
    s.say("Even though it says 'Snacks' I don't fall for it. It's still waste.")


@TUNNEL.on_interact("Trash1")
def _(s):
    s.say("Nothing interesting in there.")


@TUNNEL.on_interact("Skeleton")
def _(s):
    s.say("The bones of this Lunolotl are firmly embedded into the wall.")


@TUNNEL.on_use(CRANK.name, "Skeleton")
def _(s):                                           # :19-24
    s.say("Can I use this piece of metal to remove a bone of the Lunolotl skeleton? Will I be famous? Will I discover the secret of Big Whoop? Stay tuned!")
    s.sfx("CRUMBLE")
    s.set(MOON_PASSAGE_OPEN)
    s.active("DoorToMoonSecretCave1")
    s.say("Ooopsy. The bones crumbled and revealed a passage.")


# ---------------------------------------------------------------- secret cave ----------
FUNGUS = item("Fungus", "icon_fungus", CAVE)
CAVE.visible("Fungus", unless=taken(FUNGUS))
# CraterFilled lies on top of CraterActive (which stays, two conditions cannot choose one object); the
# engine takes the last one of the objects on the same place, and that is the filled one.
CAVE.visible("CraterInactive", unless=MOON_CRATER_ACTIVE)
CAVE.visible("CraterActive", when=MOON_CRATER_ACTIVE)
CAVE.visible("CraterFilled", when=MOON_CRATER_FILLED)
CAVE.implies(MOON_CRATER_FILLED, MOON_CRATER_ACTIVE)
CAVE.covers("CraterFilled", "CraterActive")
CAVE.hidden("EmptyGlass")                           # parked outside the room; it is the station's glass here
CAVE.decoration("EmptyGlass")
# The steam over the crater and, after the infusion, in both caves
CAVE.code("mooncave1.inc", data="tools/mooncave.py", hide=("Blur", "SteamActive", "SteamFilled"))
CRATERS = ("CraterInactive", "CraterActive", "CraterFilled")
LOW = MOON_DJ_STATUS == "ENABLED_LOW_VOLUME"


@CAVE.on_enter
def _(s):
    s.intro("A crater - luckily inactive and not spitting lava at me.")


@CAVE.on_inspect("CraterInactive")
def _(s):                                           # moon_secret_cave.gd:27-31
    with s.if_(LOW):
        s.say("The crater is shaking ever so slightly caused by the bass of the disco beats. Is it smoking more than it did before? I'm not sure.")
        s.end()
    s.default()


@CAVE.on_interact("CraterInactive")
def _(s):                                           # :142-147
    with s.if_(LOW):
        s.say("Even now that the bass is pumping and the floor is shaking I cannot do anything with my bare hands to break open that crack any further.")
        s.end()
    s.set(MOON_FOUND_CRATER_CRACK)
    s.say("Warm gas seeps through a tiny crack. I can stick my finger in there, but the rock is too solid to break open.")


@CAVE.on_interact("CraterActive")
def _(s):
    s.say("It's exhausting hot fumes. I don't want to put my hands in there now.")


@CAVE.on_interact("CraterFilled")
def _(s):
    s.say("The hot rocks in my selfmade sauna oven crater almost make it suitable as a BBQ.")


@CAVE.on_interact("Fungus")
def _(s):
    s.pickup(FUNGUS.name)
    s.say("I'll take this one. Because...it is...so...beautiful. Yes. That's why.")


def rock_and_crater(it):
    @CAVE.on_use(it.name, "CraterInactive")
    def _(s):
        s.say("I could drop this rock into the crater. But why would I?")

    @CAVE.on_use(it.name, "CraterActive")
    def _(s):                                       # :40-64
        s.take(it.name)
        s.inc(SAUNA_ROCKS)
        s.sfx("POP")
        with s.if_(SAUNA_ROCKS == 1):
            s.say("There's now one rock in the crater. It's reducing the hot fumes while heating up.")
            s.end()
        with s.if_(SAUNA_ROCKS == 2):
            s.say("I put the rock into the crater and now there are two rocks in there. They're heating up pretty quickly.")
            s.end()
        with s.if_(SAUNA_ROCKS == 3):
            s.say("Three rocks. The crater is beginning to fill up. And it's getting hotter.")
            s.end()
        s.set(MOON_CRATER_FILLED)
        s.active("CraterFilled")
        s.say("Look what I built! A sauna-oven-crater filled with super hot moon rocks. This rocks (drum roll)!")


for _r in ROCKS:
    rock_and_crater(_r)


@CAVE.on_use(CRANK.name, "CraterInactive")
def _(s):                                           # :67-72
    with s.if_(LOW):
        s.say("Even with the assistance of the music-induced shaking of the ground I still cannot apply enough force to widen the crack at the bottom of the crater.")
        s.end()
    s.set(MOON_FOUND_CRATER_CRACK)
    s.say("There's some warm gas coming out of a tiny crack at the bottom. Let's try and widen it a bit. HMMPF! No way. I will need something way stronger. An earthquake could help - or, rather a moonquake.")


@CAVE.on_use(CLIP.name, "CraterInactive")
def _(s):
    s.say("CLIPPY, I sacrifice you to the crater. Not destruction, just a ritual procedure. Let this unlock the path to my sandwich!",
          "It does not work.")


@CAVE.on_use(FUNGUS.name, "CraterFilled")
def _(s):                                           # :89-93
    s.take(FUNGUS.name)
    s.set(FUNGUS_IS_ON_CRATER)
    s.sfx("POP")
    s.say("I placed the fungus onto the hot stones and I can start to smell its typical aroma. I'm feeling a bit light headed! Yuck!")


@CAVE.on_use(FULL_GLASS.name, "CraterInactive")
def _(s):                                           # :104-108
    s.take(FULL_GLASS.name)
    s.give(EMPTY_GLASS.name)
    s.sfx("DRIP")
    s.say("I pour the Space Cola into the crater. Nothing happens.")


@CAVE.on_use(FULL_GLASS.name, "CraterActive")
def _(s):                                           # :110-115
    s.take(FULL_GLASS.name)
    s.give(EMPTY_GLASS.name)
    s.set(MOON_FOUND_CRATER_CRACK)
    s.sfx("SIZZLE")
    s.say("I pour the Space Cola into the crater. A small cloud of sweet, sticky fumes evaporates. There seems to be a tiny crack at the bottom of the crater where hot gas is escaping.")


@CAVE.on_use(FULL_GLASS.name, "CraterFilled")
def _(s):                                           # :117-124
    with s.if_not(FUNGUS_IS_ON_CRATER):
        s.say("Use Space Cola to create a steam infusion? Great idea! But it would be better with some aroma.")
        s.end()
    s.take(FULL_GLASS.name)
    s.set(MOON_SAUNA_BLUR_ENABLED)
    s.sfx("SIZZLE")
    s.say("I'm pouring the acidic Space Cola over the glowing rocks. It's dissolving the fungus. A sweet, sticky cloud erupts, the legendary High Moon scent is spreading across the cave.")


# ---------------------------------------------------------------- secret cave 2 --------
FROZEN_TOWEL = item("FrozenTowel", "icon_towel_frozen", CAVE2)
CAVE2.hidden("FrozenTowel")                         # parked outside the room
# The Lunolotl lies in the way to the slush until the steam makes it float (moon_secret_cave2.gd:9-20).
# Floating it is sprites, drawn by the room's own code.
CAVE2.visible("Lunolotl", unless=MOON_SAUNA_BLUR_ENABLED, barrier=True)
CAVE2.visible("LunolotlHigh", when=MOON_SAUNA_BLUR_ENABLED, barrier=True)
CAVE2.behind("Puddle", "Rock")
CAVE2.animate("Lunolotl", ticks=10, unless=MOON_SAUNA_BLUR_ENABLED)
CAVE2.animate("Puddle", ticks=25)
CAVE2.code("mooncave2.inc", data="tools/mooncave.py", hide=("Blur", "LunolotlHigh"))


@CAVE2.on_enter
def _(s):                                           # moon_secret_cave2.gd:7-13
    s.intro("What the heck is this creature? It sure looks like a Lunolotl.")
    with s.if_(all_(MOON_SAUNA_BLUR_ENABLED, ~HAS_EXPLAINED_HIGH_LUNOLOTL)):
        s.set(HAS_EXPLAINED_HIGH_LUNOLOTL)
        s.say("The steam has even extended into this room and the Lunolotl is high like a kite. After years of extinction, isolation, and darkness, it finally gets to experience something resembling joy.")


@CAVE2.on_arrive("DoorToMoonSecretCave1")
def _(s):                                           # :32-37
    with s.if_(LUNOLOTL_FED):
        s.say("Strange. Why do I suddenly feel like I'm the main protagonist in a SIERRA adventure game?")
        s.die("Guru Meditation: You are stuck.",
              "As you try to leave the cave, the game engine throws an error and halts. Apparently you\u2019ve fed a key item from your inventory to a Lunolotl. Without this item you will not be able to complete the game. Retry or give up?")
    s.goroom("MoonSecretCave1", "MarkerDoorToMoonSecretCave2")


@CAVE2.on_interact("Lunolotl")
def _(s):
    s.say("I'm not touching this creature and will not go any closer. It looks prehistorically aggressive.")


@CAVE2.on_interact("LunolotlHigh")
def _(s):
    s.say("The Lunolotl seems lightly affected by the fungus' psychoactive substances but that doesn't make him less dangerous. I'd better not touch it and will not go any closer.")


# Whatever it gets is gone, and leaving the cave is the end (:42-49): Retry gives it all back, because it
# goes back to the state on entering the cave.
FOOD = [BADGE, TOWEL, CLIP, UNIFORM, GUMMIES_BAG, EMPTY_GLASS, FULL_GLASS, ICICLE, CRANK, FUNGUS] + ROCKS


def feed(it):
    @CAVE2.on_use(it.name, "Lunolotl")
    def _(s):
        s.take(it.name)
        s.set(LUNOLOTL_FED)
        s.say("The Lunolotl snaps at the object, swallows it whole, and looks very pleased with itself.")


for _i in FOOD:
    feed(_i)


def frozen_to_death(s):
    s.die("Cryogenic Misconception: You are dead.",
          "As you reach for the hyper-frozen moon slush, physics objects loudly, but you decide to ignore it. Moments later your body temperature drops to a level generally reserved for superconductors. You stop and stare - not in awe, but in ice. Retry or give up?")


@CAVE2.on_interact("Puddle")
def _(s):
    s.say("Mum always warned me about bad things happening when touching hyper-frozen moon slush with your bare hands. I'm sure she exaggerated.")
    frozen_to_death(s)


@CAVE2.on_use(CRANK.name, "Puddle")
def _(s):
    s.say("The solid steel crank is freezing and my hands are firmly attached to it. I can feel the cold creeping up my arms. This is n...")
    frozen_to_death(s)


@CAVE2.on_use(TOWEL.name, "Puddle")
def _(s):                                           # :56-59
    s.take(TOWEL.name)
    s.pickup(FROZEN_TOWEL.name)
    s.say("I always wanted to own a cool towel. Let me dip it into the hyper-frozen slush. The towel is now scientifically cold.")


@TELEPORTER.on_use(FROZEN_TOWEL.name, "TeleporterBroken")
def _(s):                                           # moon_teleporter.gd:12-20
    s.take(FROZEN_TOWEL.name)
    s.sfx("COOLED")
    s.clr(MOON_TELEPORTER_BROKEN)
    s.set(MOON_HAS_FIXED_TELEPORTER)
    s.active("TeleporterFunctional")
    s.say("You're overheated? Let me give you some TLC. Here's a cold wrap to cool you down. It worked!")


# ---------------------------------------------------------------- items that only get a line ------
for _rm, _obj, _lines in (
    (TELEPORTER, "TeleporterBroken", (
        (CRANK, "I'm cranking it up and...nothing happens. Of course."),
        (TOWEL, "It is already overheated. Wrapping it into a warm towel won't help."),
        (CLIP, "CLIPPY, can you fix a teleporter? No? You're not being helpful. No wonder you were discontinued."),
        (GUMMIES_BAG, "Stuffing a conductive metal wrapping into the teleporter may damage it even more than it already is."),
        (FULL_GLASS, "I'm not a technician but from my experience I can tell that spilling liquids over electronic devices has rarely fixed them. Rather the opposite."))),
    (TELEPORTER, "MainSwitch", ((CRANK, "The switch already has a perfect lever."),)),
    (PARTY, "Crystals", ((CRANK, "I hit the crystals but they are super solid. Not a single crack."),)),
    (PARTY, "SpaceColaDispenser", ((FULL_GLASS, "It's already filled with Space Cola."),)),
    (PARTY, "DjBot", ((CRANK, "The bot kindly rejects my attempt to insert the crank into any of its connectors."),)),
    (PARTY, "DjBotFixed", ((CRANK, "I rather not stick any conductive things into an active robot."),)),
    (TUNNEL, "Skeleton", ((CLIP, "The clip is not strong enough to carve a bone out from the wall."),)),
    (TUNNEL, "Barrel", ((EMPTY_GLASS, "I don't want to put any waste into this drinking glass."),)),
    (TUNNEL, "Barrel2", ((EMPTY_GLASS, "I don't want to put any waste into this drinking glass. Even if it's 'organic'."),)),
    (CAVE, "CraterInactive", (
        (FUNGUS, "Cooking a psycho-active fungus soup? Delicious. Just pointless without heat."),
        (EMPTY_GLASS, "An empty glass and a crater. Intriguing but what exactly is the point here?"))),
    (CAVE, "CraterActive", (
        (CRANK, "The crater is already exhausting hot gases thanks to the bass of the music. No need to poke it any further."),
        (FUNGUS, "Heat the fungus? This could be a good idea but I need to think about this a bit more."),
        (EMPTY_GLASS, "An empty glass and a crater. Intriguing but what exactly is the point here?"))),
    (CAVE, "CraterFilled", (
        (EMPTY_GLASS, "Dear audience, look at me pouring this invisible liquid from my empty glass. You won't believe what will happen next! ABSOLUTELY NOTHING!"),
        (FROZEN_TOWEL, "I don't want to extinguish the crater. The Lunolotl is enjoying it quite a bit."))),
    (CAVE2, "Puddle", ((FROZEN_TOWEL, "I already have a cool towel."),)),
):
    for _it, _text in _lines:
        _rm.on_use(_it.name, _obj)(lambda s: s.say(_text))      # (runs at once)
