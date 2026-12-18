"""Level "HomeOnPlanetEarth" - bathroom (#22).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.gd.
"""
from cbscript import room, item, taken
from state import HAS_USED_TOILET, HAS_WASHED_HANDS_AFTER_TOILET

BATHROOM = room("Bathroom", "res://scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.tscn")
TOWEL = item("Towel", "icon_towel", BATHROOM)

# Taking the towel removes it from the picture and makes the small table (the towel lay on it)
# appear (set_is_in_scene(true)).
BATHROOM.visible("Towel", unless=taken(TOWEL))
BATHROOM.visible("BathroomTable", when=taken(TOWEL))


@BATHROOM.on_interact("Sink")
def _(s):
    with s.if_(HAS_USED_TOILET):
        s.sfx("WASH")                               # bathroom.gd:15 ("WashHands")
        s.say("Scrub a dub dub, keepin\u2019 away the grub...twenty seconds for me and all of the germs flee!")
        s.set(HAS_WASHED_HANDS_AFTER_TOILET)
        s.end()
    s.say("I don't need to wash my hands now.")


@BATHROOM.on_interact("Towel")
def _(s):
    s.pickup("Towel")
    s.say("My travels are not quite interstellar, but I'm still going to space. A towel might come handy.")


@BATHROOM.on_interact("Toilet")
def _(s):
    # The original blocks input for 5 s with a "Please be patient" box (is_pooping); the
    # C64 version just says both lines one after the other (ROOMS.md, #12).
    s.set(HAS_USED_TOILET)
    s.sfx("PEE")                                    # bathroom.gd:32 ("Peeing")
    s.say("Excuse me for a moment while I'm going about my business.",
          "Done. What a relief.")


@BATHROOM.on_interact("Shower")
def _(s):
    s.say("I can shower later when I have taken care of the Cosmo-Blue sandwich.")


# use inventory item -----------------------------------------------------------------------
@BATHROOM.on_use("Towel", "Sink")
def _(s):
    s.say("This doesn't need drying.")


@BATHROOM.on_use("Towel", "Toilet")
def _(s):
    s.say("Are you REALLY using your hand towels to clean the bowl?")


@BATHROOM.on_use("Towel", "Shower")
def _(s):
    s.say("I don't want to take a shower now.")
