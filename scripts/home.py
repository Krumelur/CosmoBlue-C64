"""Level "HomeOnPlanetEarth" - living room and kitchen (C64 prototype).
Translated from Godot/scenes/rooms/HomeOnPlanetEarth/living_room/livingroom.gd and kitchen/kitchen.gd.
"""
from cbscript import room, item, taken
from state import HAS_COMPLETED_TUTORIAL as TUT, HAS_CHECKED_PHONE as PHONE
from state import HAS_USED_TOILET, HAS_WASHED_HANDS_AFTER_TOILET, GARAGE_ELECTRICITY_BACK

LIVING = room("LivingRoom", "res://scenes/rooms/HomeOnPlanetEarth/living_room/living_room.tscn")
KITCHEN = room("Kitchen", "res://scenes/rooms/HomeOnPlanetEarth/kitchen/kitchen.tscn")

WIRE = item("ElectricWire", "icon_wire", LIVING)
MUG = item("CoffeeMug", "icon_coffee_mug", KITCHEN)

# ---------------------------------------------------------------- living room ----------
LIVING.visible("PhoneBlinking", unless=PHONE)
LIVING.visible("Phone", when=PHONE)


def must_check_phone(s):
    s.say("Before going anywhere else I really want to check the phone. A message is waiting for me!")


@LIVING.on_enter
def _(s):
    with s.if_not(TUT):
        with s.if_not(PHONE):
            s.say("I remember stumbling through my living room last night...",
                  "...feeling like a zombie after drinking something that could rival a pan-galactic gargle...",
                  "Then...darkness.",
                  "The phone is blinking. A message? I should check.")


# player_arrived() + auto_navigate_door() ------------------------------------------------
@LIVING.on_arrive("PhoneBlinking")
def _(s):
    s.default()


@LIVING.on_arrive("DoorToKitchen")
def _(s):
    with s.if_not(PHONE):
        must_check_phone(s)
        s.end()
    s.default()


@LIVING.on_arrive("DoorToGarage")
def _(s):
    # livingroom.gd:32-68: the tutorial guard of player_arrived() first
    with s.if_not(TUT):
        with s.if_not(PHONE):
            s.say("I should go and check the phone first. It's blinking. A message? Something tells me this could be important.")
            s.end()
        s.say("Let me go to the kitchen now to grab my Cosmo-Blue sandwich and some coffee! Can't wait! Yummy!")
        s.end()
    with s.if_(HAS_USED_TOILET):
        with s.if_not(HAS_WASHED_HANDS_AFTER_TOILET):
            s.say("Why are my hands itching and what are these red dots?")
            s.die("Oh, oh...you are dead.",
                  "Your last thought as a nasty rash spreads like wildfire across your hands: 'Should’ve listened to Mom...' Her voice echoes one last time: 'DID YOU WASH YOUR HANDS AFTER YOUR TRIP TO THE TOILET?' Retry or give up?")
    with s.if_not(PHONE):
        must_check_phone(s)
        s.end()
    # go_to_room() without a marker: the first marker of the room, MarkerDoorToLivingRoom
    s.sfx("DOOR")                                   # livingroom.gd:62,66
    with s.if_(GARAGE_ELECTRICITY_BACK):
        s.goroom("Garage", "MarkerDoorToLivingRoom")
        s.end()
    s.goroom("GarageDark", "MarkerDoorToLivingRoom")


@LIVING.on_arrive()
def _(s):                      # any other object
    with s.if_not(TUT):
        with s.if_not(PHONE):
            s.say("I should go and check the phone first. It's blinking. A message? Something tells me this could be important.")
            s.end()
        s.say("Let me go to the kitchen now to grab my Cosmo-Blue sandwich and some coffee! Can't wait! Yummy!")
        s.end()
    s.default()


# inspect --------------------------------------------------------------------------------
@LIVING.on_inspect("Phone")
def _(s):
    with s.if_not(TUT):
        s.say("I checked the message and now I better go to the kitchen!")
        s.end()
    s.default()


@LIVING.on_inspect("PhoneBlinking")
def _(s):
    s.default()


@LIVING.on_inspect()
def _(s):
    with s.if_not(TUT):
        s.say("Let's get back to this later. The phone could help refresh my memory.")
        s.end()
    s.default()


# interact -------------------------------------------------------------------------------
@LIVING.on_interact("PhoneBlinking")
def _(s):
    s.sfx("CLICK")                                  # livingroom.gd:128
    s.say("(PHONE) Allo...it is Jean-Claude. I 'ope you are okay - ze party was a blast, non?",
          "(PHONE) I only call because you insisted on taking zat... err... item 'ome with you.",
          "(PHONE) You said you would... 'take care of it'.",
          "(PHONE) I am sure it is fine. Probably.",
          "(PHONE) Au revoir.",
          "...",
          "Jean-'Fromage'-Claude... our cheese dealer. He definitely sounded nervous.",
          "My memories are beginning to clear up a bit.",
          "So, we were at that afterwork party in the moon caves...",
          "Jean-Claude smuggled in some of the intergalactically banned Cosmo-Blue cheese, and we absolutely consumed it.",
          "It was delicious. And smelly. Very, very smelly. Cosmo-Blue was banned after the 2276 incident - the so-called 'Cosmo-Blue Meltdown'.",
          "Back then, someone dropped a piece of it into a ventilation shaft on Orbital Station E-17 and they had to evacuate the whole place and decontaminate it.",
          "Yesterday, we figured we'd be safe on the Moon. Open area, no vents, no problem.",
          "I remember wanting to save part of my Cosmo-Blue sandwich for breakfast...",
          "...and bringing it home with me. I wanted to store it in the fridge. Yes. That was the plan!",
          "I think...",
          "I hope...",
          "I should check the kitchen!")
    s.set(PHONE)
    s.active("Phone")


@LIVING.on_interact()
def _(s):
    # generic guards from interact_room_object() before the per-object match
    with s.if_not(TUT):
        with s.if_(PHONE):
            s.say("I can take care of this later. I need a coffee now and a bite of this deliciously-illegal Cosmo-Blue.")
        with s.if_not(PHONE):
            s.say("All of this can wait. Right now I only want to check the phone's answering machine.")
        s.end()
    s.default()


def living_interact(obj, *lines):
    @LIVING.on_interact(obj)
    def _(s):
        with s.if_not(TUT):
            with s.if_(PHONE):
                s.say("I can take care of this later. I need a coffee now and a bite of this deliciously-illegal Cosmo-Blue.")
            with s.if_not(PHONE):
                s.say("All of this can wait. Right now I only want to check the phone's answering machine.")
            s.end()
        s.say(*lines)


@LIVING.on_interact("Phone")
def _(s):
    with s.if_not(TUT):
        s.say("I have already checked the message and now I better be headed to the kitchen.")
        s.end()
    s.default()


living_interact("Lamp", "There's enough light in here, I don't need to turn on this lamp.")
living_interact("TelevisionRotated", "I can watch TV later once I successfully prevented an intergalactic incident.")
living_interact("CouchRotated", "No time to rest. Cosmo-Blue, meltdown, problem - remember?")
living_interact("Bookshelf", "I don't need a book now. I've got to get going!")


@LIVING.on_interact("CardboardBox")
def _(s):
    with s.if_not(TUT):
        with s.if_(PHONE):
            s.say("I can take care of this later. I need a coffee now and a bite of this deliciously-illegal Cosmo-Blue.")
        with s.if_not(PHONE):
            s.say("All of this can wait. Right now I only want to check the phone's answering machine.")
        s.end()
    with s.if_not(taken(WIRE)):
        s.say("There's a piece of electrical wire in here.")
        s.pickup("ElectricWire")
        s.end()
    s.say("I'll take care of this box later.")


# use inventory item ----------------------------------------------------------------------
@LIVING.on_use("ElectricWire", "TelevisionRotated")
def _(s):
    s.say("The TV does not need new wiring.")


@LIVING.on_use("ElectricWire", "Lamp")
def _(s):
    s.say("The lamp does not need to be fixed.")


@LIVING.on_use()
def _(s):
    with s.if_not(TUT):
        with s.if_not(PHONE):
            s.say("I can do this later. Phone first.")
            s.end()
        s.say("Later maybe. I want to grab some breakfast now.")
        s.end()
    s.default()


# ---------------------------------------------------------------- kitchen --------------
KITCHEN.visible("KitchenTableWithCoffeeMug", unless=taken(MUG))
KITCHEN.visible("KitchenTable", when=taken(MUG))


@KITCHEN.on_arrive("DoorToLivingRoom")
def _(s):
    with s.if_not(TUT):
        s.say("I'd like to have breakfast now. Grab a coffee and some Cosmo-Blue. How does that sound?")
        s.end()
    s.default()


# kitchen.gd:21-22 arrives silently at every other object during the tutorial; there the
# player then picks inspect or interact and gets the tutorial lines below. On the C64 the
# click already carries the action, so arriving runs it (otherwise nothing would happen).


@KITCHEN.on_inspect("Fridge")
def _(s):
    s.default()


@KITCHEN.on_inspect()
def _(s):
    with s.if_not(TUT):
        s.say("I think I should first get the sandwich from the fridge, then have a seat at the coffee table.")
        s.end()
    s.default()


@KITCHEN.on_interact("Fridge")
def _(s):
    s.sfx("OPEN")                                   # kitchen.gd:44
    with s.if_not(TUT):
        s.say("The door opens...",
              "And the sandwich...",
              "...IS MISSING!",
              "Where on Earth did I put it?",
              "Or where in space?",
              "I must have forgotten it on the Moon after the party.",
              "Okay. Don't panic. I can still have a perfectly fine breakfast WITH my sandwich.",
              "It's the weekend. Orbital Station is practically empty.",
              "I'll just head up there, take the teleporter to the Moon, grab my sandwich, and head back home.",
              "In and out. Just a minor delay for my breakfast plans.")
        s.set(TUT)
        s.end()
    s.say("The sandwich is not there - I have to get my stuff and be on my way to the station ASAP.")


def kitchen_interact(obj, *lines, extra=None):
    @KITCHEN.on_interact(obj)
    def _(s):
        with s.if_not(TUT):
            s.say("Can we agree to check this AFTER looking into the fridge?")
            s.end()
        s.say(*lines)
        if extra:
            extra(s)


kitchen_interact("KitchenTableWithCoffeeMug",
                 "Yes, that coffee is still important. Don't ask how I would carry a mug of hot coffee in my pockets, but I'll do just that and take it with me.",
                 extra=lambda s: (s.pickup("CoffeeMug"), s.active("KitchenTable")))
kitchen_interact("KitchenCabinet", "It's empty.")
kitchen_interact("Oven", "Should I lock myself in there and hide or what's the plan?")
kitchen_interact("Sink", "I don't need water now. I need to find my Cosmo-Blue sandwich, even if that sounds cheesy.")


@KITCHEN.on_interact()
def _(s):
    with s.if_not(TUT):
        s.say("Can we agree to check this AFTER looking into the fridge?")
        s.end()
    s.default()


for obj, line in [("Sink", "I may be showing early signs of mental decline if I forgot my sandwich on the Moon...but not bad enough to spill my lovingly strong coffee into the sink."),
                  ("Oven", "The coffee is plenty hot."),
                  ("Fridge", "I prefer hot coffee over iced coffee."),
                  ("KitchenCabinet", "Yes, the EMPTY mug will go in there."),
                  ("KitchenTable", "That was the plan. Sit here, have a coffee and a Cosmo-Blue sandwich. But plans change. Coffee-To-Go for now.")]:
    def make(line):
        def _(s):
            s.say(line)
        return _
    KITCHEN.on_use("CoffeeMug", obj)(make(line))
