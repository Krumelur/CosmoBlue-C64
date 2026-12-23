"""Level "HomeOnPlanetEarth" - dark garage (#25) and garage (#26), end of chapter 1.
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/garage_dark/garage_dark.gd and
garage/garage.gd.

The living room door leads to GarageDark until GARAGE_ELECTRICITY_BACK is set (scripts/home.py,
livingroom.gd:56-68). In the dark garage the wire bridges the fuse (FUSEBOX_FIXED); then the
light switch sets GARAGE_ELECTRICITY_BACK and the player is in the lit garage.

C64 simplifications:
- Leaving in the shuttle: the original says its last line and goes to the room SpaceFlight.
  Here the flight is a mini-game (#30, src/minigames/spaceflight.s), and a mini-game belongs
  to a room: the garage's ENTER event starts it again after "Retry", shows the death dialog
  and, after the page with the code of chapter 3, goes on to the Hangar (scripts/station1.py).
  The garage itself is not shown then (docs/ENGINE.md, "Mini-games").
"""
from cbscript import room, item, minigame, has, any_, all_, save_point
from state import (FUSEBOX_FIXED, GARAGE_ELECTRICITY_BACK, HAS_ANNOUNCED_ELECTRICITY_BACK,
                   NAVIGATION_MEMORY_CARD_STATUS as CARD, MEMORY_CARD_IS_UPDATED as UPDATED,
                   CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD as CAN_PIN, HAS_USED_TOILET,
                   HAS_OPENED_GARAGE_DOOR, FLIGHT_STATUS)
from home import MUG
from bedroom import CHUCK, BADGE
from bathroom import TOWEL
from station1 import CHAPTER3

# The dark garage is almost all black, so the automatic shift has nothing to measure: it gets
# the shift of the lit garage (same positions in both scenes).
GARAGE_DARK = room("GarageDark", "res://scenes/rooms/HomeOnPlanetEarth/garage_dark/garage_dark.tscn", shift=11)
GARAGE = room("Garage", "res://scenes/rooms/HomeOnPlanetEarth/garage/garage.tscn")

FLIGHT = minigame("SpaceFlight", "spaceflight.s", data="tools/spaceflight_gfx.py")

# The navigation disk: not in the scene (is_in_scene = false); interacting with the shuttle
# puts it into the inventory (garage.gd:62-66).
CARD_ITEM = item("MemoryCard", "icon_floppy_old", GARAGE)

# Chapter 2 (#10): the garage's ENTER event starts the flight. Chapter 1 leaves nothing but
# the four things can_leave() asks for.
CHAPTER2 = save_point(1, "Chapter 2", GARAGE, "MarkerDoorToLivingRoom",
                      vars={FLIGHT_STATUS: "START"}, items=[MUG, CHUCK, BADGE, TOWEL])


# ---------------------------------------------------------------- dark garage ----------
@GARAGE_DARK.on_enter
def _(s):
    s.say("It's dark in here! What's with the light?")      # _ready(): on every visit


@GARAGE_DARK.on_arrive("DoorToLivingRoom")
def _(s):
    s.sfx("DOOR")                                   # garage_dark.gd:12
    s.goroom("LivingRoom", "MarkerDoorToGarage")


@GARAGE_DARK.on_inspect("FuseboxInactive")
def _(s):
    s.say("I'm pretty sure this is the fusebox. A fuse must be damaged. That's why there's no electricity here.")


@GARAGE_DARK.on_interact("FuseboxInactive")
def _(s):
    with s.if_(FUSEBOX_FIXED):
        s.say("I have already installed the wire to bridge the broken fuse. I don\u2019t want to risk getting electrocuted.")
        s.end()
    s.say("I'm unsure whether sticking my bare hands into a high voltage system is a good idea. But, let me try to remove this broken fuse...")
    s.sfx("BUZZ")                                   # garage_dark.gd:35
    s.die("ZAP! You are dead.",
          "Your last thought before the current fries your brain: Apparently, being a grounded person does not insulate you from electric current. Retry or give up?")


@GARAGE_DARK.on_interact("LightSwitchInactive")
def _(s):
    s.sfx("CLICK")                                  # garage_dark.gd:39
    with s.if_(FUSEBOX_FIXED):
        s.set(GARAGE_ELECTRICITY_BACK)
        s.goroom("Garage", "MarkerLightSwitch")
        s.end()
    s.say("Yay, the light switch. Let's flip it. Hmm...nothing. No light. Something must be broken.")


def dark_interact(obj, line):
    @GARAGE_DARK.on_interact(obj)
    def _(s):
        s.say(line)


dark_interact("PinPadInactive", "I can feel some buttons but nothing happens if I press them.")
dark_interact("Workbench", "Ouch! I touched something sharp.")
dark_interact("Cabinet", "I cannot see what I'm doing.")
dark_interact("Teslol", "This must be my ride. I cannot find the door handle, it's too dark in here.")


@GARAGE_DARK.on_use("Towel", "FuseboxInactive")
def _(s):
    s.say("Basic physics: The towel is non-conductive and therefore will not help fixing a broken fuse.")


@GARAGE_DARK.on_use("ElectricWire", "FuseboxInactive")
def _(s):
    s.sfx("ZAP")                                    # garage_dark.gd:68 ("Electricity")
    s.say("I'll short circuit the fuse with this wire. Careful...yes!")
    s.take("ElectricWire")
    s.set(FUSEBOX_FIXED)


# ---------------------------------------------------------------- garage ---------------
@GARAGE.on_enter
def _(s):
    with s.if_(FLIGHT_STATUS == "START"):           # after the code page, a chapter code,
        # "Retry", or the test build (make flight)
        s.minigame(FLIGHT, "MarkerDoorToLivingRoom")
        s.end()
    with s.if_(FLIGHT_STATUS == "DEAD"):            # spaceflight.gd:151-157
        s.let(FLIGHT_STATUS, "START")
        s.die("Astro Beltway Blues: You are dead",
              "Asteroid collisions are the leading cause of shuttle fatalities on the Astro Beltway. Turns out dodging asteroids is harder than it looks! Give up or retry?",
              retry=("Garage", "MarkerDoorToLivingRoom"))
    with s.if_(FLIGHT_STATUS == "ARRIVED"):         # spaceflight.gd:104-110
        s.clear_inventory()     # the Hangar gives the four things in the car back
        # The page with the code belongs here and not into the Hangar's ENTER event: that one
        # also runs on every later visit. After the page ENTER runs again, up to the goroom.
        s.chapter_code(CHAPTER3, "MarkerDoorToLivingRoom")
        s.let(FLIGHT_STATUS, "NONE")
        s.goroom("Hangar", "DefaultMarker")
        s.end()
    with s.if_not(HAS_ANNOUNCED_ELECTRICITY_BACK):
        s.set(HAS_ANNOUNCED_ELECTRICITY_BACK)
        s.say("It worked. The electricity is back and the light is on.")


@GARAGE.on_interact("FuseboxActive")
def _(s):
    s.say("Mental grounding: good. Electrical grounding: better. It's fixed, no need to touch it.")


@GARAGE.on_interact("Teslol")
def _(s):
    # can_leave() (garage.gd:15-46): the first thing missing decides the message
    with s.if_(any_(CARD != "IN_CAR", ~UPDATED)):
        with s.if_(all_(CARD == "IN_CAR", ~UPDATED)):
            s.say("I'm not ready to leave yet. The navigation system needs an update. Let me grab the floppy disk from the shuttle.")
            s.pickup("MemoryCard")
            s.let(CARD, "TAKEN")
            s.end()
        s.say("I cannot leave as long as the navigation system is not updated and the disk is back in the floppy drive.")
        s.end()
    for cond, line in [
            (has(CHUCK), "Without Chuck I'm not going anywhere! He's my only friend on long trips."),
            (HAS_USED_TOILET, "It's going to be a long trip and I should take care of important business before leaving. There's no option for bio-breaks while on the way."),
            (has(BADGE), "Where did I put my access badge? I should search it."),
            (has(MUG), "It's a long trip and I should make sure I have something with me to keep me awake."),
            (has(TOWEL), "I'm going to space and according to the hitchhiker's guide to the galaxy there's something I should bring along...what was it again?"),
            (HAS_OPENED_GARAGE_DOOR, "The garage door is still closed.")]:
        with s.if_not(cond):
            s.say(line)
            s.end()
    s.sfx("EXPAND")                                 # garage.gd:56
    s.say("I think I have everything I need and should get on my way to Orbital Station E-17!")
    # go_to_room_in_other_level("FlightToSpaceStation", "SpaceFlight"): chapter 2 (#30),
    # after the page with its code (#10): then ENTER starts the flight
    s.let(FLIGHT_STATUS, "START")
    s.chapter_code(CHAPTER2, "MarkerDoorToLivingRoom")


@GARAGE.on_interact("LightSwitch")
def _(s):
    s.say("The light is now finally on. Let's keep it this way.")


@GARAGE.on_interact("PinPad")
def _(s):
    s.say("Gosh. I forgot the pin! But I remember writing it down somewhere.")
    s.set(CAN_PIN)


@GARAGE.on_interact("Workbench")
def _(s):
    s.say("I don't need any of these things. Particularly not this sharp screw. Ouch.")


@GARAGE.on_interact("Cabinet")
def _(s):
    s.say("Nothing I need is in there.")


@GARAGE.on_use("MemoryCard", "Teslol")
def _(s):
    s.let(CARD, "IN_CAR")
    s.sfx("CLICK")                                  # garage.gd:93
    s.say("I put the navigation floppy disk back into the car's disk drive.")
    s.take("MemoryCard")


@GARAGE.on_use("GarageDoorPin", "PinPad")
def _(s):
    with s.if_(HAS_OPENED_GARAGE_DOOR):
        s.say("The garage door is already open.")
        s.end()
    s.sfx("PIN")                                    # garage.gd:101
    s.say("Let me enter that PIN code. Don't look!",
          "The garage door opens!")
    s.take("GarageDoorPin")
    s.set(HAS_OPENED_GARAGE_DOOR)
