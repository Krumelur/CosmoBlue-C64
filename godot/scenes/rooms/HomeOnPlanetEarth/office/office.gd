extends Room

class_name Office

func _ready() -> void:
	super()
	
func on_after_memory_updated() -> void:
	say_room_introduction("My office and gaming room.")

func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Whiteboard":
			if get_global_memory("CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD") == "YES":
				say_localized("This is where I write down all the important and not so important things, like...THE GARAGE DOOR PIN!")
			else:
				say_localized(obj.inspect_message)
		_:
			super(obj)


func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Whiteboard":
			var garage_door_pin : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/GarageDoorPin
			if get_global_memory("CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD") == "YES":
				if context_menu.has_inventory_item(garage_door_pin.name):
					say_localized("I have the garage door pin code already written down.")
				else:
					await say_localized("This is where I write down all the important and not so important things, like...THE GARAGE DOOR PIN!", true, true)
					say_localized("Let me write down the pin for the garage door.")
					garage_door_pin.set_is_in_scene(true)
					pickup(garage_door_pin)
			else:
				say_localized("I better don't whipe the board. There are important information on it I might still need.")
			
		"Computer":
			if get_global_memory("CRAPTCHA_SOLVED", "NO") == "YES":
				say_localized("I have already signed in successfully but right now I don't know what to do.")
			else:
				await say_localized("Access to the computer is protected by a highly sophisticated algorithm...")
				go_to_room("Craptcha")
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"MemoryCard_Computer":
			if get_global_memory("CRAPTCHA_SOLVED", "NO") == "NO":
				say_localized("I should login to the computer first.")
			else:
				play_fx("1541")
				say_localized("Let's update this thing: OPEN 1,8,15, 'NAV_UPDATE'...SAVE 'NAV_DISK',8...CLOSE 1 - Done!")
				set_global_memory("MEMORY_CARD_IS_UPDATED", "YES")
		_:
			super(inventory_item, on_room_object, action_id)
		
