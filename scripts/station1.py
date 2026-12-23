"""Level "SpaceStationFloor1" - lowermost floor of Orbital Station E-17: hangar (#32).
Translated from Godot/scenes/rooms/SpaceStationFloor1/hangar/hangar.gd.

The other rooms of this floor (aisle, waste processing, power core, personal pod, control
room, ...) belong into this file too. How they are written:
- A door DoorTo<Room> needs no script once <Room> is declared with room(): the engine goes to
  its MarkerDoorTo<this room>. Until then an on_arrive() handler stops the game there.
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


@HANGAR.on_arrive("DoorToAisle1")
def _(s):
    # The aisle is not ported yet. Remove this whole handler when room("Aisle1", ...) exists:
    # then the default behaviour of doors goes there.
    s.halt("End of this version")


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
