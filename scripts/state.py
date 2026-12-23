"""Global game state of Cosmo Blue 64 (#9): every flag and variable of the whole game,
declared once. Room scripts import the names from here (`from state import ...`).

Like SCUMM, all state is global: the original's global memory (Global.set_global_memory)
and its per-room memory (Room.set_room_memory) both become global flags and variables
here. Where an object is in the original is not here but in the object's state byte
(owner: in its room / player / gone, see taken() and has() in tools/cbscript.py).

  flag(name)              one byte, 0 or 1, starts at 0 (Godot's "NO"/"YES" strings)
  var(name, v0, v1, ...)  one byte with named values; v0 (0) is the start value unless
                          start= says otherwise. Without names: a counter 0..255.

The order below fixes the numbers in the engine; build/gen/state.txt lists the addresses.
Chapter codes (#10) do not store these numbers (see docs/GAME_STATE.md), so the order
may change. Paths in the notes are relative to godot/scenes/rooms/; "room" = room memory
in the original, "global" = global memory. The survey is docs/GAME_STATE.md.

Flags that only control which version of an object is shown (Godot's set_is_in_scene,
e.g. Lever / LeverBroken) are declared next to the room's states when the room is ported.
Room intros (say_room_introduction, room memory SKIP_INTRO) declare their flag SEEN_<room>
themselves (Script.intro in cbscript.py).
"""
from cbscript import flag, var

# ---------------------------------------------------------------- chapter codes (#10) --
SAVE_POINT = var("SAVE_POINT", note="C64 only: number of the save point whose code was shown or entered last, 0 none (Script.chapter_code)")

# ---------------------------------------------------------------- chapter 1: Earth ----
HAS_CHECKED_PHONE = flag("HAS_CHECKED_PHONE", "room HomeOnPlanetEarth/living_room/livingroom.gd:12,152")
HAS_COMPLETED_TUTORIAL = flag("HAS_COMPLETED_TUTORIAL", "global HomeOnPlanetEarth/kitchen/kitchen.gd:61; read by living room, kitchen, bedroom")
# Flags the dev build (SKIP_TUTORIAL=1, make game / make deploy for now) sets at boot, so the
# game starts with the tutorial passed: the phone message heard, the fridge opened.
TUTORIAL_DONE = [HAS_CHECKED_PHONE, HAS_COMPLETED_TUTORIAL]
BADGE_STATUS = var("BADGE_STATUS", "NONE", "CAN_BE_FOUND_IN_BED", "COLLECTED",
                   note="room HomeOnPlanetEarth/bedroom/bedroom.gd:45-70")
HAS_USED_TOILET = flag("HAS_USED_TOILET", "global HomeOnPlanetEarth/bathroom/bathroom.gd:28; read livingroom.gd:51, garage.gd:19")
TOILET_BUSY = flag("TOILET_BUSY", "bathroom.gd:6 is_pooping: the box is shown")
HAS_WASHED_HANDS_AFTER_TOILET = flag("HAS_WASHED_HANDS_AFTER_TOILET", "global bathroom.gd:17; read livingroom.gd:51")
CRAPTCHA_SOLVED = flag("CRAPTCHA_SOLVED", "global HomeOnPlanetEarth/craptcha/craptcha.gd:27,32; read office.gd:38,50")
MEMORY_CARD_IS_UPDATED = flag("MEMORY_CARD_IS_UPDATED", "global HomeOnPlanetEarth/office/office.gd:55; read garage.gd:18,61")
CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD = flag("CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD", "global HomeOnPlanetEarth/garage/garage.gd:76; read office.gd:14,26")
NAVIGATION_MEMORY_CARD_STATUS = var("NAVIGATION_MEMORY_CARD_STATUS", "IN_CAR", "TAKEN",
                                    note="global garage.gd:16,60,67,90")
HAS_OPENED_GARAGE_DOOR = flag("HAS_OPENED_GARAGE_DOOR", "global garage.gd:23,96,103")
HAS_ANNOUNCED_ELECTRICITY_BACK = flag("HAS_ANNOUNCED_ELECTRICITY_BACK", "room garage.gd:11")
FUSEBOX_FIXED = flag("FUSEBOX_FIXED", "room HomeOnPlanetEarth/garage_dark/garage_dark.gd:31,40,71")
GARAGE_ELECTRICITY_BACK = flag("GARAGE_ELECTRICITY_BACK", "global garage_dark.gd:41; read livingroom.gd:61")

# ---------------------------------------------------------------- chapter 2: flight ---
# The flight is a mini-game (src/minigames/spaceflight.s, #30) started by the garage. It sets both.
SEEN_SPACEFLIGHT = flag("SEEN_SpaceFlight", "room SpaceFlight/spaceflight.gd:42,151 SKIP_INTRO: after a death without the introduction")
FLIGHT_STATUS = var("FLIGHT_STATUS", "NONE", "START", "DEAD", "ARRIVED",
                    note="flight_state of spaceflight.gd:15, as far as the garage needs it; save point 1 sets START")

# ---------------------------------------------------------------- chapters 3 and 5: E-17
# floor 1
HAS_BELONGINGS = flag("HAS_BELONGINGS", "room SpaceStationFloor1/hangar/hangar.gd:41")
VACUUMBOT_CODE_STATUS = var("VACUUMBOT_CODE_STATUS", "UNKNOWN", "CODE_CORRECT", "CODE_INCORRECT", "FINISHED",
                            note="global SpaceStationFloor1/disablevacuumbot/disablevacuumbot.gd:32,35; control_room.gd:9-19")
VACUUMBOT_DISABLED = flag("VACUUMBOT_DISABLED", "global VACCUMBOT_STATE (sic) CLEANING/IDLING, control_room.gd:12,17,27; read wasteprocessing.gd:13, reception.gd:134. A flag, because it selects object versions")
VACUUMBOT_MODE = var("VACUUMBOT_MODE", "CLEANING", "CLOSING_IN_ON_PLAYER", "TRACKING_PLAYER",
                     note="vacuumbot.gd:5 bot_state, while it is not disabled. Only while the player is in the room: the engine starts with CLEANING on entering (Room.character)")
KINAMO_MAINFRAME_STATUS = var("KINAMO_MAINFRAME_STATUS", "UNKNOWN", "DISCOVERED",
                              note="room SpaceStationFloor1/control_room/control_room.gd:59,76 (DISCCOVERED there)")
READ_ABOUT_KINAMO_CHEAT_CODE = flag("READ_ABOUT_KINAMO_CHEAT_CODE", "global personal_pod.gd:51; read control_room.gd:41,69,77")
HAS_CLONED_CHUCK = flag("HAS_CLONED_CHUCK", "room SpaceStationFloor1/personal_pod/personal_pod.gd:25")
FOUND_RUBBER_BALL = flag("FOUND_RUBBER_BALL", "room SpaceStationFloor1/waste_processing/wasteprocessing.gd:37,61")
# power core: the original remembers which plant runs in which reactor (room memory PLANT_OBJECTS,
# a JSON list, power_core.gd:24-29). On the C64 (#35) only Chuck goes into reactor 1 and only
# the clone into reactor 3, and reactor 2 always runs, so two flags are enough.
REACTOR1_ACTIVE = flag("REACTOR1_ACTIVE", "room power_core.gd:29 PLANT_OBJECTS[0]: Chuck is in reactor 1")
REACTOR3_ACTIVE = flag("REACTOR3_ACTIVE", "room power_core.gd:29 PLANT_OBJECTS[2]: the clone is in reactor 3")
POWER_CORE_FIXED = flag("POWER_CORE_FIXED", "global power_core.gd:70,74; read MainAisle/main_aisle_floor1.gd:6")
POWER_CODE_SHOWN = flag("POWER_CODE_SHOWN", "C64 only: the page with the code of save point 3 was shown (scripts/station1.py)")
# floor 2
HAS_SEEN_CREW_BATHROOM_MESS = flag("HAS_SEEN_CREW_BATHROOM_MESS", "global SpaceStationFloor2/CrewBathroom/crew_bathroom.gd:20; read dormitory.gd:66")
BOOKS_CHECKED = var("BOOKS_CHECKED", note="room SpaceStationFloor2/RecreationRoom/recreation_room.gd:39-62 (counter)")
TOILET1_FIXED = flag("TOILET1_FIXED", "room crew_bathroom.gd:102-116: Toilet1, SinkFixed1/2 in the scene, FloodedTile1-3 not; stops both water jets")
TOILET2_FIXED = flag("TOILET2_FIXED", "room crew_bathroom.gd:118-131: Toilet2, ShowerFixed1 in the scene, FloodedTile4-5 not")
DRAIN_VISIBLE = flag("DRAIN_VISIBLE", "room crew_bathroom.gd:136-139: DrainGrate in the scene (both toilets work)")
DRAIN_CLEANED = flag("DRAIN_CLEANED", "room crew_bathroom.gd:40,96")
JERRICK_SLEEPING = flag("JERRICK_SLEEPING", "room JERRICK_STATUS DEFAULT/SLEEPING, SpaceStationFloor2/Dormitory/dormitory.gd:8,63")
BALL_HALVES_ON_FLOOR = flag("BALL_HALVES_ON_FLOOR", "room dormitory.gd:62,69: RubberBallHalves in the scene")
ICICLE_MELT_COUNT = var("ICICLE_MELT_COUNT", note="global, set to 3 mess_hall.gd:31, counted down by check_icicle_melting() (scripts/station2.py check_icicle): on entering MainAisleFloor2 and Reception and at the DOWN button of MainAisleFloor2. Original start is -1 (no icicle); here 0 = no icicle")
SNACK_INDEX = var("SNACK_INDEX", note="room SpaceStationFloor2/MessHall/mess_hall.gd:37,49 (counter)")
DRANK_COFFEE = flag("DRANK_COFFEE", "room SpaceStationFloor2/MedicalBay/medical_bay.gd:31,56")
CABIN_UNLOCKED = flag("CABIN_UNLOCKED", "room SpaceStationFloor2/MainAisle/main_aisle_floor2.gd:12,29: the paperclip pressed RESET at the commander's door")
WON_NASA_MEDAL = flag("WON_NASA_MEDAL", "lunarlander.gd:133 (there: the medal is not in the scene any more): set by the mini-game (src/minigames/spacewrex.s); the recreation room hands the medal out")
KNOWS_ABOUT_TRIPLESEC = flag("KNOWS_ABOUT_TRIPLESEC", "global SpaceStationFloor3/SecurityLock/security_lock.gd:17,28; read master_cabin.gd:14,36")
# Space-Wrex: the hiscore (global LUNARLANDER_HISCORE, lunarlander.gd:34) as two bytes. Only the
# mini-game uses it; it is not in the chapter codes. IS_RETRYING stays inside the mini-game.
WREX_HISCORE_LO = var("WREX_HISCORE_LO", note="global LUNARLANDER_HISCORE, low byte")
WREX_HISCORE_HI = var("WREX_HISCORE_HI", note="... high byte")
# floor 3
A38_STATUS = var("A38_STATUS", "NONE", "INFORMED", "CREATED", "HANDED_OVER", "DOOR_UNLOCKED",
                 note="room SpaceStationFloor3/Reception/reception.gd:11,38,151,176,221-236 (in this order)")
SECRETARY_DISTRACTED = flag("SECRETARY_DISTRACTED", "room reception.gd:24,143")
HAS_PRESENTED_PORTRAIT = flag("HAS_PRESENTED_PORTRAIT", "room reception.gd:103,111")
FOUND_OUT_ABOUT_BADGE_NOT_WORKING = flag("FOUND_OUT_ABOUT_BADGE_NOT_WORKING", "room reception.gd:158,206")
PUNCHCARD_MACHINE_FIXED = flag("PUNCHCARD_MACHINE_FIXED", "room reception.gd:172,182")
# security lock: the original swaps four consoles and two doors (set_is_in_scene)
CONSOLE_KNOWS = flag("CONSOLE_KNOWS", "SpaceStationFloor3/SecurityLock/security_lock.gd:156: it has 'something you know' (the note), 1/3")
CONSOLE_ARE = flag("CONSOLE_ARE", "security_lock.gd:169: and 'something you are' (the fingerprint), 2/3")
CONSOLE_OWN = flag("CONSOLE_OWN", "security_lock.gd:179: and 'something you own' (the key card), 3/3; the dress code check waits")
SECURITY_DOOR_OPEN = flag("SECURITY_DOOR_OPEN", "security_lock.gd:98-99: the uniform was shown, the door to the science section is open for good")
SCIENCE_CODE_SHOWN = flag("SCIENCE_CODE_SHOWN", "C64 only: the page with the code of save point 4 was shown (scripts/station3.py)")
BIOMETRIC_SCANNER_UNLOCKED = flag("BIOMETRIC_SCANNER_UNLOCKED", "SpaceStationFloor3/MainAisle/main_aisle_floor3.gd:70-71: BiometricScannerUnlocked in the scene (the glitched pixel); the galley door asks for it, :19")
PLAYER_WEARS_TIN_FOIL_HAT = flag("PLAYER_WEARS_TIN_FOIL_HAT", "global SpaceStationFloor3/VRDeck/vrdeck.gd:10-49; OribtalInvadersVR.gd:8; ChompChampVR.gd:8")
VR_VISIT_COUNTER = var("VR_VISIT_COUNTER", note="global vrdeck.gd:40; ChompChampVR.gd:14,26 (counter)")
SPACE_STATION_TELEPORTER_STATUS = var("SPACE_STATION_TELEPORTER_STATUS", "NONE", "FAILED", "SUCCESS",
                                      note="global Moon/TeleporterMiniGame/teleporter_mini_game.gd:111,132; space_station_teleporter.gd:9,71")
TELEPORTER_ON = flag("TELEPORTER_ON", "SpaceStationFloor3/SpaceStationTeleporter/space_station_teleporter.gd:55-63,69-77: MainSwitchOn and TeleporterOn in the scene")
HAS_SAID_CALIBRATION_SUCCESS_MESSAGE = flag("HAS_SAID_CALIBRATION_SUCCESS_MESSAGE", "room SpaceStationFloor3/SpaceStationTeleporter/space_station_teleporter.gd:11,13,73")
HAS_SAID_BACK_FROM_MOON_MESSAGE = flag("HAS_SAID_BACK_FROM_MOON_MESSAGE", "room space_station_teleporter.gd:16,18")
GLITCH_FIXED = flag("GLITCH_FIXED", "SpaceStationFloor3/VRDeck/vrdeck.gd:15-16: TerminalFixed in the scene, back from VR with the pixel")
# crew galley: the original swaps five coffee machines, two power supplies (set_is_in_scene); the machine's states
# follow each other in this order and never go back
MACHINE_LID_OPEN = flag("MACHINE_LID_OPEN", "SpaceStationFloor3/CrewGalley/crew_galley.gd:224-225: CoffeeMachineLidOpen")
GRINDER_DISABLED = flag("GRINDER_DISABLED", "crew_galley.gd:267-268: CoffeeMachineLidOpenGrinderDisabled")
BARREL_INSTALLED = flag("BARREL_INSTALLED", "crew_galley.gd:167-168: CoffeeMachineLidOpenGrinderDisabledHazMat")
SANDWICH_EJECTED = flag("SANDWICH_EJECTED", "crew_galley.gd:70: Sandwich in the scene, until it is picked up")
POWER_SUPPLY_BROKEN = flag("POWER_SUPPLY_BROKEN", "crew_galley.gd:142-146: PowerSupplyDisabled and CoffeeMachineLidOpenDark; read :118")
HAS_CHECKED_RADIOACTIVE_WASTE = flag("HAS_CHECKED_RADIOACTIVE_WASTE", "room SpaceStationFloor3/CrewGalley/crew_galley.gd:49,251")
INTAKE_EJECT_COUNTER = var("INTAKE_EJECT_COUNTER", note="room crew_galley.gd:55,83 (counter)")
HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE = flag("HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE", "room crew_galley.gd:189,199,251")
KNOWS_DIP_SWITCH_COMBO = flag("KNOWS_DIP_SWITCH_COMBO", "room crew_galley.gd:253,258")

# ---------------------------------------------------------------- chapter 4: Moon -----
MOON_HAS_FOUND_NOTE = flag("MOON_HAS_FOUND_NOTE", "global Moon/MoonStorageTunnel/moon_storage_tunnel.gd:31; read moon_teleporter.gd:73,80, space_station_teleporter.gd, main_aisle_floor3.gd:9")
MOON_HAS_FIXED_TELEPORTER = flag("MOON_HAS_FIXED_TELEPORTER", "room Moon/MoonTeleporter/moon_teleporter.gd:20,72")
MOON_DJ_STATUS = var("MOON_DJ_STATUS", "DISABLED", "HAS_TRIED_TO_PLAY_MUSIC", "ENABLED_LOW_VOLUME", "ENABLED_MAX_VOLUME",
                     note="global Moon/MoonPartyArea/moon_party_area.gd:33-98; moon_secret_cave.gd:20,29,68,143")
MOON_FOUND_CRATER_CRACK = flag("MOON_FOUND_CRATER_CRACK", "global moon_secret_cave.gd:72,113,147; read moon_party_area.gd:71,91")
MOON_SAUNA_BLUR_ENABLED = flag("MOON_SAUNA_BLUR_ENABLED", "global moon_secret_cave.gd:15,122; moon_secret_cave2.gd:9")
SAUNA_ROCKS = var("SAUNA_ROCKS", note="room Moon/MoonSecretCave/moon_secret_cave.gd:44,47 (counter, 4 needed)")
FUNGUS_IS_ON_CRATER = flag("FUNGUS_IS_ON_CRATER", "room moon_secret_cave.gd:93,118")
HAS_EXPLAINED_HIGH_LUNOLOTL = flag("HAS_EXPLAINED_HIGH_LUNOLOTL", "room Moon/MoonSecretCave2/moon_secret_cave2.gd:11")
# the versions of the objects the original swaps with set_is_in_scene
MOON_TELEPORTER_BROKEN = flag("MOON_TELEPORTER_BROKEN", "Moon/MoonTeleporter/moon_teleporter.gd:86-89, 17-18: TeleporterBroken in the scene (and the crank in the toolbox) until the cold towel")
MOON_DJ_FIXED = flag("MOON_DJ_FIXED", "Moon/MoonPartyArea/moon_party_area.gd:35-37: DjBotFixed in the scene; the speakers ask for it too")
MOON_PASSAGE_OPEN = flag("MOON_PASSAGE_OPEN", "Moon/MoonStorageTunnel/moon_storage_tunnel.gd:19-24: the skeleton is gone, DoorToMoonSecretCave1 in the scene")
MOON_CRATER_ACTIVE = flag("MOON_CRATER_ACTIVE", "Moon/MoonSecretCave/moon_secret_cave.gd:19-22: CraterActive in the scene, with MOON_DJ_STATUS ENABLED_MAX_VOLUME")
MOON_CRATER_FILLED = flag("MOON_CRATER_FILLED", "moon_secret_cave.gd:58-63: CraterFilled in the scene, with the fourth rock")
LUNOLOTL_FED = flag("LUNOLOTL_FED", "Moon/MoonSecretCave2/moon_secret_cave2.gd:5,34,48 player_fed_lunolotl: it ate something, leaving the cave is the end")
MOON_CODE_SHOWN = flag("MOON_CODE_SHOWN", "C64 only: the page with the code of save point 5 was shown (scripts/station3.py)")
RETURN_CODE_SHOWN = flag("RETURN_CODE_SHOWN", "C64 only: the page with the code of save point 6 was shown (scripts/station3.py)")

# ---------------------------------------------------------------- the end: kitchen ----
# The original swaps the three tables with set_is_in_scene (theend_kitchen.gd:42-55).
THE_END_SANDWICH_EATEN = flag("THE_END_SANDWICH_EATEN", "TheEnd/kitchen/theend_kitchen.gd:44: KitchenTableWithCoffeeAndSandwich out of the scene")
THE_END_COFFEE_ON_TABLE = flag("THE_END_COFFEE_ON_TABLE", "theend_kitchen.gd:45,52: KitchenTableWithCoffee in the scene")
THE_END_COFFEE_DRUNK = flag("THE_END_COFFEE_DRUNK", "theend_kitchen.gd:53: KitchenTable in the scene")
