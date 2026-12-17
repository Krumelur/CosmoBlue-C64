extends Room

class_name MedicalBay

var snacks = [
	"Moon Bites™: Lunar-inspired crunch with a tangy cheese dusting.",
	"Galactic Gummies: Fruit-flavored chewy stars tasting like the Milky Way (does not contain milk)",
	"Kinamo Bars: The only snack with patented anti-gravity caramel and a vacuum-sealed chocolate layer.",
	"Nebula Noodles (Instant Edition): Just add water - or tears of frustration - and enjoy a steaming bowl of space-grade ramen.",
	"Stellar Sticks: Salty pretzel rods fortified with ‘essential cosmic minerals’ (whatever that means).",
	"Quasar Crunchies: Sweet, spicy, and slightly radioactive. Handle with care!",
	"Plasma Puffs: Crispy, spicy, and guaranteed to ignite your taste buds (literally)."
]

func on_after_memory_updated() -> void:
	pass

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"FirstAidSupplies":
			say_localized("I'm in good healthy condition. Just hungry. I don't need and medication.")
			
		"MedicalEquipment":
			if $PositioningNode/NavigationRegion2D/RoomElements/EmptyGlass.is_in_scene:
				say_localized("I'm taking one of the glasses.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/EmptyGlass)
			else:
				say_localized("I don't need anything else.")
			
		"Lever":
			if get_room_memory("DRANK_COFFEE", "NO") == "YES":
				play_fx("Breakmetal")
				say_localized("Now let's see if that lever will move...It moved. Actually, it snapped.")
				$PositioningNode/NavigationRegion2D/RoomElements/Lever.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/LeverBroken.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/LeverBroken
				pickup($PositioningNode/NavigationRegion2D/RoomElements/LeverArm, true)
			else:
				say_localized("Hmmmmpf! And of course, it’s stuck - or I'm not strong enough. That's what happens when I don't get my coffee!")
		
		"LeverBroken":
			say_localized("I cannot operate it. It's snapped.")
			
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"LeverArm_LeverBroken":
			say_localized("I cannot put it back. It snapped.")
			
		"CoffeeMug_Lever":
			play_fx("Drinking")
			context_menu.remove_inventory_item("CoffeeMug")
			say_localized("Aah! Feeling much better! Stronger! Unstoppable!")
			set_room_memory("DRANK_COFFEE", "YES")
		
		_:
			super(inventory_item, on_room_object, action_id)
