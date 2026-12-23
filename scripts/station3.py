"""Level "SpaceStationFloor3" - the science floor of Orbital Station E-17 (#106).
First round: walkable and connected, without puzzles, items and mini-games; see station1.py.
The VR rooms behind the PixelBridge and the teleporter's calibration are not part of it.
"""
from cbscript import room
from station2 import check_icicle

SCENES = "res://scenes/rooms/SpaceStationFloor3/"


# ---------------------------------------------------------------- reception ------------
RECEPTION = room("Reception", SCENES + "Reception/reception.tscn")
# LOGIC: reception.gd:15-19, the security door opens with the card reader (A38_STATUS
#        DOOR_UNLOCKED) and says "The door won't open." before. Open for now.
# LOGIC: reception.gd:23-36, the receptionist and the laser barrier in front of the door until
#        SECRETARY_DISTRACTED. Distracted and no barrier for now.
# LOGIC: reception.gd:75-89, the laser kills; PunchcardShelf: take a template
# LOGIC: reception.gd:91-236, items: A38 form, badge, punch card machine, portrait, medal
# The elevator has no UP button in the scene (reception.gd:63 leads to a floor there is not).
RECEPTION.shown("SecretaryRobotDistracted")
RECEPTION.hidden("SecretaryRobot", "LaserBarrier")


@RECEPTION.on_enter
def _(s):
    check_icicle(s)                                 # if it melts, the introduction comes next time
    s.intro("This is the reception of E-17. From here I can access the scientific areas and the teleporter.")


@RECEPTION.on_interact("CardReader")
def _(s):
    s.say("I need to insert something. Preferably a card. After all, this is a card reader.")


@RECEPTION.on_interact("PunchCardMachine")
def _(s):
    s.say("I'm not putting my hands in there. This is a machine punching holes into objects - just saying!")


@RECEPTION.on_interact("Elevator")
def _(s):
    s.say("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")


@RECEPTION.on_interact("SecretaryRobotDistracted")
def _(s):
    s.say("I better not interrupt him.")


@RECEPTION.on_interact("ElevatorButtonDown")
def _(s):
    s.sfx("CLICK")
    s.goroom("MainAisleFloor2", "MarkerElevator")


@RECEPTION.on_inspect("PunchCardMachine")
def _(s):
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("It's a Kinamo\u2122 TysonPunch 76\u2122 punch card machine, the heavyweight champion of data encoding.",
          "It is the only punch card machine certified to work with Kinamo systems, ensuring seamless integration (and monopolizing all punch card needs on the station).")


# ---------------------------------------------------------------- security lock --------
SECURITY = room("SecurityLock", SCENES + "SecurityLock/security_lock.tscn")
# LOGIC: security_lock.gd:9-13,98-99, the door to the science section is locked until the
#        console checked note, fingerprint, key card and uniform. Open for now.
# LOGIC: security_lock.gd:16-50,101-190, the console: its states, items and texts
SECURITY.shown("DoorToMainAisleFloor3")
SECURITY.hidden("DoorToMainAisleFloor3Locked")


@SECURITY.on_interact("SecurityConsoleLocked")
def _(s):
    # LOGIC: security_lock.gd:17, sets KNOWS_ABOUT_TRIPLESEC
    s.say("What do we have here...`TripleSec, the first line of defense against intruders, demands a trifecta of trust: Something you know, something you are, and something you own.`")


# ---------------------------------------------------------------- main aisle -----------
AISLE_F3 = room("MainAisleFloor3", SCENES + "MainAisle/main_aisle_floor3.tscn")
# LOGIC: main_aisle_floor3.gd:12-34, before the Moon the doors to galley and VR deck do not
#        open (texts :26-34); the galley also needs the scanner unlocked. Open for now.
# LOGIC: main_aisle_floor3.gd:39-44, after the Moon no way back to the security lock
# LOGIC: main_aisle_floor3.gd:47-99, the glitched pixel unlocks the biometric scanner, items
AISLE_F3.shown("BiometricScannerUnlocked")
AISLE_F3.hidden("BiometricScannerLocked")


@AISLE_F3.on_enter
def _(s):
    s.intro("The inner sanctum, the station's scientific research section! I'm getting closer. The teleporter is straight down the corridor.")


@AISLE_F3.on_interact("BiometricScannerUnlocked")
def _(s):
    s.say("I'd better not stare at the biometric scanner for too long or it will lock the door again.")


# ---------------------------------------------------------------- teleporter -----------
TELEPORTER = room("SpaceStationTeleporterRoom",
                  SCENES + "SpaceStationTeleporter/space_station_teleporter.tscn")
# LOGIC: space_station_teleporter.gd:12-19, messages after the calibration and after the Moon
# LOGIC: space_station_teleporter.gd:21-27, any item used here
# LOGIC: space_station_teleporter.gd:39-87, TeleporterOn beams to the Moon; main switch
# LOGIC: space_station_teleporter.gd:89-99, Console: the calibration mini-game


@TELEPORTER.on_enter
def _(s):
    s.intro("The teleporter! This will take me to the Moon.")


@TELEPORTER.on_interact("Monitor")
def _(s):
    s.say("The teleporter is operated directly at the device. The display only shows status messages.")


@TELEPORTER.on_interact("TeleporterOff")
def _(s):
    s.say("I cannot use it. It's turned off.")


# ---------------------------------------------------------------- VR deck --------------
VRDECK = room("VRDeck", SCENES + "VRDeck/vrdeck.tscn")
# LOGIC: vrdeck.gd:13-27,29-36, back from VR with the pixel, the tin foil hat
# LOGIC: vrdeck.gd:39-47, VRDevice: enter the VR rooms
# LOGIC: vrdeck.gd:50-58, the empty gummy bag on the device


@VRDECK.on_enter
def _(s):
    s.intro("This is the station's VR ('Very Retro') deck, where groundbreaking research is done.")


# ---------------------------------------------------------------- crew galley ----------
GALLEY = room("CrewGalleyRoom", SCENES + "CrewGalley/crew_galley.tscn")
# LOGIC: crew_galley.gd:8-22, the door back is sealed (own texts) until reception unlocks it.
#        Open for now.
# LOGIC: crew_galley.gd:30-36,53-106, cupboard and phone, manual, radioactive waste, the
#        machine's states, the sandwich
# LOGIC: crew_galley.gd:40-45, CoffeeMachine: text depends on the manual
# LOGIC: crew_galley.gd:112-285, items on machine, power supply, barrel and door


@GALLEY.on_enter
def _(s):
    s.intro("The Crew Galley. The final frontier. This is where it all comes to an end.")


for _obj in ("CoffeeBeans1", "CoffeeBeans2"):
    GALLEY.on_interact(_obj)(lambda s: s.say(
        "This beans container slots into the top of the Olivitto, which then opens it automatically. The installed container is nearly full so no need to replace it."))


@GALLEY.on_interact("PowerSupply")
def _(s):
    s.say("It has no buttons to push.")


@GALLEY.on_inspect("CoffeeMachine")
def _(s):
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("A legendary Olivitto 7000 CPU (Coffee Production Unit). A traditional Italian brand renowned for absurdly over-engineered machines that brew flawless coffee under any gravity.",
          "It draws an unreasonable amount of power and inspires an almost religious devotion among the station's crew.")


@GALLEY.on_inspect("RadioactiveWaste")
def _(s):
    # longer than a text of the engine (249 bytes): the original text in two parts
    s.say("A sealed transport barrel for hazardous materials. The event crew must've dropped my sandwich in here after the smell set them off.",
          "Jean-Claude would scream 'sacre Cosmo-Bleu!' if he saw his precious cheese treated like this. But even through the seals, the aroma refuses to be ignored.")
