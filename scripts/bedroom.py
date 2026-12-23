"""Level "HomeOnPlanetEarth" - bedroom (#21).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/bedroom/bedroom.gd.
"""
from cbscript import room, item, taken
from state import HAS_COMPLETED_TUTORIAL as TUT, BADGE_STATUS

BEDROOM = room("Bedroom", "res://scenes/rooms/HomeOnPlanetEarth/bedroom/bedroom.tscn")

# Both objects are items (scenes/items/badge.tscn, chuck_the_plant.tscn). The badge is not in the
# scene (is_in_scene = false) until it is found in the bed.
CHUCK = item("ChuckThePlant1", "icon_plant_in_pot", BEDROOM)
BADGE = item("Badge", "icon_badge", BEDROOM)

# Picking Chuck up removes him from the picture.
BEDROOM.visible("ChuckThePlant1", unless=taken(CHUCK))


# on_after_memory_updated(): runs on every visit until the tutorial is done
@BEDROOM.on_enter
def _(s):
    with s.if_not(TUT):
        s.say("Ugh...what a night. I remember only crickets of what happened yesterday.",
              "My shift on Orbital Station E-17 ended with that wild afterwork party in the moon caves.",
              "Jean-Claude brought one of his 'special treats' again...I think?",
              "Somehow I made it back home to Earth in one piece.",
              "A strong coffee and some breakfast should help reboot my brain.",
              "Let\u2019s head to the kitchen.")


# player_arrived() -------------------------------------------------------------------------
@BEDROOM.on_arrive("DoorToLivingRoom")
def _(s):
    s.default()


@BEDROOM.on_arrive("DoorToBathroom")
def _(s):
    with s.if_not(TUT):
        s.say("I really need some coffee. The bathroom can wait. Next stop: living room, then kitchen.")
        s.end()
    s.default()


@BEDROOM.on_arrive()
def _(s):                      # any other object
    with s.if_not(TUT):
        s.say("Let's not waste time on this now. The only thought on my mind right now is coffee.")
        s.end()
    s.default()


# inspect ----------------------------------------------------------------------------------
@BEDROOM.on_inspect("Nightstand")
def _(s):
    with s.if_not(TUT):
        s.say("I can check this out later...now my prio is COFFEE!")
        s.end()
    with s.if_(BADGE_STATUS == "COLLECTED"):
        s.say("A nightstand. It's empty.")
        s.end()
    s.say("My access badge to the Orbital Station should be here on the nightstand. I always place it there. But right now I cannot see it. I probably dropped into bed directly after I returned from the party.")
    s.let(BADGE_STATUS, "CAN_BE_FOUND_IN_BED")


@BEDROOM.on_inspect()
def _(s):
    with s.if_not(TUT):
        s.say("I can check this out later...now my prio is COFFEE!")
        s.end()
    s.default()


# interact ---------------------------------------------------------------------------------
@BEDROOM.on_interact("Bed")
def _(s):
    with s.if_not(TUT):
        s.say("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
        s.end()
    with s.if_(BADGE_STATUS == "CAN_BE_FOUND_IN_BED"):
        s.let(BADGE_STATUS, "COLLECTED")
        s.say("Let's search the bed for that missing badge. Maybe it's somewhere between the pillows. Yes! I found my badge!")
        s.pickup("Badge")
        s.end()
    s.say("I'm not tired now.")


@BEDROOM.on_interact("ChuckThePlant1")
def _(s):
    with s.if_not(TUT):
        s.say("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
        s.end()
    s.pickup("ChuckThePlant1")


def bedroom_interact(obj, *lines):
    @BEDROOM.on_interact(obj)
    def _(s):
        with s.if_not(TUT):
            s.say("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
            s.end()
        s.say(*lines)


# The hand unlocks the bed search too, as in the original since 1.2.0 (#91).
@BEDROOM.on_interact("Nightstand")
def _(s):
    with s.if_not(TUT):
        s.say("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
        s.end()
    with s.if_(BADGE_STATUS == "COLLECTED"):
        s.say("A nightstand. It's empty.")
        s.end()
    s.say("I moved the nightstand a bit but my access badge isn't there either.")
    s.let(BADGE_STATUS, "CAN_BE_FOUND_IN_BED")


bedroom_interact("Painting", "I think it should stay here on the wall.")


@BEDROOM.on_interact()
def _(s):
    with s.if_not(TUT):
        s.say("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
        s.end()
    s.default()


# use inventory item -----------------------------------------------------------------------
@BEDROOM.on_use()
def _(s):
    with s.if_not(TUT):
        s.say("I can do this later. Coffee first.")
        s.end()
    s.default()
