"""Level "HomeOnPlanetEarth" - bathroom (#22).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.gd.
"""
from cbscript import room, item, taken
from state import HAS_USED_TOILET, TOILET_BUSY, HAS_WASHED_HANDS_AFTER_TOILET

BATHROOM = room("Bathroom", "res://scenes/rooms/HomeOnPlanetEarth/bathroom/bathroom.tscn")
TOWEL = item("Towel", "icon_towel", BATHROOM)

# Taking the towel removes it from the picture and makes the small table (the towel lay on it)
# appear (set_is_in_scene(true)).
BATHROOM.visible("Towel", unless=taken(TOWEL))
BATHROOM.visible("BathroomTable", when=taken(TOWEL))
BATHROOM.visible("PleaseBePatient", when=TOILET_BUSY)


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
    s.say("My travels are not quite interstellar, but I'm still going to space. A towel might come in handy.")


@BATHROOM.on_interact("Toilet")
def _(s):
    # As in the original: no input for 5 s, the box hides the player (is_pooping).
    s.set(HAS_USED_TOILET)
    s.sfx("PEE")                                    # bathroom.gd:32 ("Peeing")
    s.set(TOILET_BUSY)
    s.busy("Excuse me for a moment while I'm going about my business.", 250, 192, 87)
    s.clr(TOILET_BUSY)
    s.say("Done. What a relief.")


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
