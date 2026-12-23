"""The end: the kitchen at home (#68). Translated from
godot/scenes/rooms/TheEnd/kitchen/theend_kitchen.gd and .tscn. The player comes here from the crew
galley (the_end() in station3.py); after the coffee the game returns to the main menu. No credits
screen (PLAN.md).
"""
from cbscript import room
from state import THE_END_SANDWICH_EATEN as EATEN, THE_END_COFFEE_ON_TABLE as MUG_LEFT
from state import THE_END_COFFEE_DRUNK as DRUNK

KITCHEN = room("TheEndKitchen", "res://scenes/rooms/TheEnd/kitchen/theend_kitchen.tscn")

SANDWICH = "KitchenTableWithCoffeeAndSandwich"
COFFEE = "KitchenTableWithCoffee"
TABLE = "KitchenTable"
# The three tables stand on the same spot, one of them at a time. MUG_LEFT and DRUNK are only set
# together with or after EATEN, so their pictures go over the one without the first table.
KITCHEN.visible(SANDWICH, unless=EATEN)
KITCHEN.visible(COFFEE, when=MUG_LEFT)
KITCHEN.visible(TABLE, when=DRUNK)
KITCHEN.implies(MUG_LEFT, EATEN)
KITCHEN.implies(DRUNK, EATEN)
# the steam rises from the first table only: the other two have none in the scene
KITCHEN.animate(SANDWICH, ticks=50, unless=EATEN)
KITCHEN.no_items()                                  # ENTER empties the bar for good


@KITCHEN.on_enter
def _(s):
    s.music()                                       # DjBeats (autoplay): the title theme stands in
    s.clear_inventory()                             # theend_kitchen.gd:19
    s.say("Is this it? Am I really back home?",
          "What a trip! I need to take a break now.",
          "I’ve already placed the sandwich on the table and brewed a fresh cup of hot coffee.")


@KITCHEN.on_arrive("DoorToLivingRoom")
def _(s):                                           # theend_kitchen.gd:22-25: the door only answers
    s.say("I'll stay here, enjoy the credits and finally eat my sandwich.")


@KITCHEN.on_interact(SANDWICH)
def _(s):                                           # theend_kitchen.gd:42-48
    s.say("Home again. Just me, a kitchen table, and the sandwich I refused to give up on.")
    s.set(EATEN)
    s.set(MUG_LEFT)
    s.active(COFFEE)
    s.say("I take a slow bite...D-E-L-I-C-I-O-U-S.")


@KITCHEN.on_interact(COFFEE)
def _(s):                                           # theend_kitchen.gd:50-57
    s.say("And now...my coffee.")
    s.clr(MUG_LEFT)                                 # first: it puts the start picture back
    s.set(DRUNK)
    s.active(TABLE)
    s.say("The perfect ending to a ridiculous adventure. Good bye and thank you for joining me!")
    s.main_menu()


for obj, line in [("Fridge", "Ha, remember? This is where it all started! No sandwich!"),
                  ("KitchenCabinet", "It's still empty."),
                  ("Oven", "No cooking now. Just some quality time."),
                  ("Sink", "I'll wash the dishes later.")]:
    def make(line):
        def _(s):
            s.say(line)
        return _
    KITCHEN.on_interact(obj)(make(line))
