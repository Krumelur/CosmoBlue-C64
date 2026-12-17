extends Room

class_name Kitchen

var has_completed_tutorial : bool = false

func _ready() -> void:
	super()
	
func on_after_memory_updated() -> void:
	has_completed_tutorial = get_global_memory("HAS_COMPLETED_TUTORIAL", "NO") == "YES"
	
func player_arrived(at_object : RoomObject) -> void:
	if not has_completed_tutorial:
		$PositioningNode/NavigationRegion2D/RoomElements/Fridge.flash(Color.WHITE, Color.BEIGE)
		if at_object:
			if at_object.name == "DoorToLivingRoom":
				say_localized("I'd like to have breakfast now. Grab a coffee and some Cosmo-Blue. How does that sound?")
				return
			
			if at_object.name != "Fridge":
				return
			
	super(at_object)

func inspect_room_object(obj : RoomObject) -> void:
	if not has_completed_tutorial:
		if obj.name != "Fridge":
			say_localized("I think I should first get the sandwich from the fridge, then have a seat at the coffee table.")
			return
		
	match obj.name:
		_:
			super(obj)


func interact_room_object(obj : RoomObject) -> void:
	if not has_completed_tutorial and obj.name != "Fridge":
		say_localized("Can we agree to check this AFTER looking into the fridge?")
		return
		
	match obj.name:
		"Fridge":
			play_fx("Open")
			if not has_completed_tutorial:
				say_multiple_localized(
				[
					"The door opens...",
					"And the sandwich...",
					"...IS MISSING!",
					"Where on Earth did I put it?",
					"Or where in space?",
					"I must have forgotten it on Moon after the party.",
					"Okay. Don't panic.",
					"It's the weekend. Orbital Station is practically empty.",
					"I’ll just head up there, take the teleporter to Moon, grab my sandwich, and head back home.",
					"In and out. Just a minor delay for my breakfast plans."
				]
			)
				has_completed_tutorial = true
				set_global_memory("HAS_COMPLETED_TUTORIAL", "YES")
			else:
				say_localized("The sandwich is not there - I have to get my stuff and be on my way to the station ASAP.")
			
		"KitchenTableWithCoffeeMug":
			say_localized("Yes, that coffee is still important. Don't ask how I would carry a mug of hot coffee in my pockets, but I'll do just that and take it with me.")
			# Remove kitchen table with mug from scene.
			obj.set_is_in_scene(false)
			# And make kitchen table without mug visible in scene.
			$PositioningNode/NavigationRegion2D/RoomElements/KitchenTable.set_is_in_scene(true)
			pickup($PositioningNode/NavigationRegion2D/RoomElements/CoffeeMug)
			
		"KitchenCabinet":
			say_localized("It's empty.")
			
		"Oven":
			say_localized("Should I lock myself in there and hide or what's the plan?")
			
		"Sink":
			say_localized("I don't need water now. I need to find my Cosmo-Blue sandwich, even if that sounds cheesy.")
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"CoffeeMug_Sink":
			say_localized("I may be showing early signs of mental decline if I forgot my sandwich on the Moon...but not bad enough to spill my lovingly strong coffee into the sink.")
			
		"CoffeeMug_Oven":
			say_localized("The coffee is plenty hot.")
			
		"CoffeeMug_Fridge":
			say_localized("I prefer hot coffee over iced coffee.")
			
		"CoffeeMug_KitchenCabinet":
			say_localized("Yes, the EMPTY mug will go in there.")
			
		"CoffeeMug_KitchenTable":
			say_localized("That was the plan. Sit here, have a coffee and a Cosmo-Blue sandwich. But plans change. Coffee-To-Go for now.")
			
		_:
			super(inventory_item, on_room_object, action_id)
		
