"""Level "HomeOnPlanetEarth" - office (#27).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/office/office.gd.
The computer starts the CRAPTCHA mini-game (#28, src/minigames/craptcha.s), which sets or
clears CRAPTCHA_SOLVED; afterwards the player stands at MarkerComputer, as in craptcha.gd:91.
"""
from cbscript import room, item, has, minigame
from state import CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD as CAN_PIN, CRAPTCHA_SOLVED
from state import MEMORY_CARD_IS_UPDATED

OFFICE = room("Office", "res://scenes/rooms/HomeOnPlanetEarth/office/office.tscn")
CRAPTCHA = minigame("Craptcha", "craptcha.s", data="tools/craptcha_gfx.py")
PIN = item("GarageDoorPin", "icon_pin", OFFICE)       # not in the scene (is_in_scene = false) until taken


@OFFICE.on_enter
def _(s):
    s.intro("My office and gaming room.")


@OFFICE.on_inspect("Whiteboard")
def _(s):
    with s.if_(CAN_PIN):
        s.say("This is where I put all the important and not so important things, like...THE GARAGE DOOR PIN! I should write it down so I have it handy when I need it again.")
        s.end()
    s.default()


@OFFICE.on_interact("Whiteboard")
def _(s):
    with s.if_(CAN_PIN):
        with s.if_(has(PIN)):
            s.say("I have the garage door pin code already written down.")
            s.end()
        s.say("This is where I put all the important and not so important things, like...THE GARAGE DOOR PIN! I should write it down so I have it handy when I need it again.",
              "Where's a piece of paper? Here. Let me write down the code.")
        s.pickup("GarageDoorPin")
        s.end()
    s.say("I better don't wipe the board. There is important information on it I might still need.")


@OFFICE.on_interact("Computer")
def _(s):
    with s.if_(CRAPTCHA_SOLVED):
        s.say("I have already signed in successfully but right now I don't know what to do.")
        s.end()
    s.say("Access to the computer is protected by a highly sophisticated algorithm...")
    s.minigame(CRAPTCHA, "MarkerComputer")      # go_to_room("Craptcha")


@OFFICE.on_use("MemoryCard", "Computer")
def _(s):
    with s.if_not(CRAPTCHA_SOLVED):
        s.say("I should login to the computer first.")
        s.end()
    s.sfx("DISK")                                   # office.gd:53 ("1541")
    s.say("Let's update this thing: OPEN 1,8,15, 'NAV_UPDATE'...SAVE 'NAV_DISK',8...CLOSE 1 - Done!")
    s.set(MEMORY_CARD_IS_UPDATED)
