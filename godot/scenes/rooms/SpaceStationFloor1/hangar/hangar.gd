
extends Room

class_name Hangar

func _ready() -> void:
	super()
	
		
func on_after_memory_updated() -> void:
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		set_room_memory("SKIP_INTRO", "YES")
		say_multiple_localized([
			"Touchdown! This is the hangar on the lowermost level of Orbital Station E-17.",
			"The teleporter to the Moon is up on level three. So the plan is:",
			"1. Get to the teleporter.",
			"2. Beam to the Moon.",
			"3. Grab my sandwich and get back home for brunch.",
			"As expected, it's pretty quiet. Weekend shifts are practically non-existent.",
			"The only thing I can hear is a faint swirling sound somewhere down the aisle."
		])

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"CabinetCenter":
			say_localized("A cargo cabinet full of docking gear and spare parts. Nothing I want now. All I need is that sandwich.")

		"CabinetLeft":
			say_localized("A maintenance cabinet with the usual tools. Normally I’d be tempted, but not today. Sandwich first, everything else later.")

		"CabinetRight":
			say_localized("Emergency supplies and random station hardware. I’m sure it matters to someone. To me? Not until I’ve secured my Cosmo-Blue breakfast.")
			
		"HangarDoorsSwitch":
			say_localized("Just a tap of a button and we'll get to see the beauty of space...")
			play_fx("Click")
			die("Vacuum-Induced Fatality: You are dead.", "Fascinating. As you're propelled into the infinite void, it becomes evident that a space suit would have been appropriate. A miscalculation, perhaps, for one embarking on a mission to explore unknown worlds. Retry or give up?")

		"TransBam":
			#set_room_memory("HAS_BELONGINGS", "NO")
			if get_room_memory("HAS_BELONGINGS", "NO") == "NO":
				set_room_memory("HAS_BELONGINGS", "YES")
				say_localized("Good idea. I should grab all my belongings.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/CoffeeMug, true)
				pickup($PositioningNode/NavigationRegion2D/RoomElements/ChuckThePlant1, true)
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Badge, true)
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Towel, true)
			else:
				say_localized("I cannot leave now., There's work to be done.")
			
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		_:
			super(inventory_item, on_room_object, action_id)
