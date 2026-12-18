"""Level "HomeOnPlanetEarth" - office (#27).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/office/office.gd.

Left out for now: the computer starts the CRAPTCHA mini-game (#28). Until it is ported, a
DEV SHORTCUT counts the CRAPTCHA as solved when the computer is used (marked below), so
chapter 1 can be played to the end. Remove it with #28.
"""
from cbscript import room, item, has
from state import CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD as CAN_PIN, CRAPTCHA_SOLVED
from state import MEMORY_CARD_IS_UPDATED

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
    # go_to_room("Craptcha"): CRAPTCHA is #28.
    # DEV SHORTCUT until #28: count the CRAPTCHA as solved. Not in the original; remove with #28.
    s.say("(C64 test version: the CRAPTCHA is not ported yet and counts as solved.)")
    s.set(CRAPTCHA_SOLVED)


@OFFICE.on_use("MemoryCard", "Computer")
def _(s):
    with s.if_not(CRAPTCHA_SOLVED):
        s.say("I should login to the computer first.")
        s.end()
    s.say("Let's update this thing: OPEN 1,8,15, 'NAV_UPDATE'...SAVE 'NAV_DISK',8...CLOSE 1 - Done!")
    s.set(MEMORY_CARD_IS_UPDATED)
