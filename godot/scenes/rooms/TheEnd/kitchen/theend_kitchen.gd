extends Room

class_name TheEndKitchen

var has_completed_tutorial : bool = false

func _ready() -> void:
	super()
	
func on_after_memory_updated() -> void:
	say_multiple_localized([
		"Is this it? Am I really back home?",
		"What a trip! I need to take a break now.",
		"I’ve already placed the sandwich on the table and brewed a fresh cup of hot coffee."
	])
	context_menu.clear_inventory()
	
func player_arrived(at_object : RoomObject) -> void:
	if at_object and at_object.name == "DoorToLivingRoom":
		say_localized("I'll stay here, enjoy the credits and finally eat my sandwich.")
		return
			
	super(at_object)

func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		_:
			super(obj)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Fridge":
			say_localized("Ha, remember? This is where it all started! No sandwich!")
			
		"KitchenTableWithCoffeeAndSandwich":
			await say_localized("Home again. Just me, a kitchen table, and the sandwich I refused to give up on.", true, true)
			$PositioningNode/NavigationRegion2D/RoomElements/KitchenTableWithCoffeeAndSandwich.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/KitchenTableWithCoffee.set_is_in_scene(true)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/KitchenTableWithCoffee
			await say_localized("I take a slow bite...D-E-L-I-C-I-O-U-S.", true, true)
			
		"KitchenTableWithCoffee":
			await say_localized("And now...my coffee.", true, true)
			$PositioningNode/NavigationRegion2D/RoomElements/KitchenTableWithCoffee.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/KitchenTable.set_is_in_scene(true)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/KitchenTable
			await say_localized("The perfect ending to a ridiculous adventure. Good bye and thank you for joining me!", true, true)
			go_to_main_menu()
			
		"KitchenCabinet":
			say_localized("It's still empty.")
			
		"Oven":
			say_localized("No cooking now. Just some quality time.")
			
		"Sink":
			say_localized("I'll wash the dishes later.")
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		_:
			super(inventory_item, on_room_object, action_id)
		
func go_to_main_menu() -> void:
	Transition.transition()
	await Transition.on_transition_finished
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
