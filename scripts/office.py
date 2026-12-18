"""Level "HomeOnPlanetEarth" - office (#27).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/office/office.gd.

Left out for now: the computer starts the CRAPTCHA mini-game (#28), so CRAPTCHA_SOLVED is
never set yet; and "MemoryCard_Computer" (write the nav update to the disk), because the
MemoryCard item belongs to the garage (#25/#26), which is not ported yet.
"""
from cbscript import room, item, has
from state import CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD as CAN_PIN, CRAPTCHA_SOLVED

OFFICE = room("Office", "res://scenes/rooms/HomeOnPlanetEarth/office/office.tscn")
PIN = item("GarageDoorPin", "icon_pin", OFFICE)       # not in the scene (is_in_scene = false) until taken


@OFFICE.on_enter
def _(s):
    s.intro("My office and gaming room.")


@OFFICE.on_inspect("Whiteboard")
def _(s):
    with s.if_(CAN_PIN):
        s.say("This is where I write down all the important and not so important things, like...THE GARAGE DOOR PIN!")
        s.end()
    s.default()


@OFFICE.on_interact("Whiteboard")
def _(s):
    with s.if_(CAN_PIN):
        with s.if_(has(PIN)):
            s.say("I have the garage door pin code already written down.")
            s.end()
        s.say("This is where I write down all the important and not so important things, like...THE GARAGE DOOR PIN!",
              "Let me write down the pin for the garage door.")
        s.pickup("GarageDoorPin")
        s.end()
    s.say("I better don't whipe the board. There are important information on it I might still need.")


@OFFICE.on_interact("Computer")
def _(s):
    with s.if_(CRAPTCHA_SOLVED):
        s.say("I have already signed in successfully but right now I don't know what to do.")
        s.end()
    s.say("Access to the computer is protected by a highly sophisticated algorithm...")
    # go_to_room("Craptcha"): CRAPTCHA is #28
