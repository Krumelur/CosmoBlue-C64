extends Room

class_name GarageDark

func _ready() -> void:
	super()
	say_localized("It's dark in here! What's with the light?")
	
func player_arrived(at_object : RoomObject) -> void:
	if at_object != null:
		if at_object.name == "DoorToLivingRoom":
			play_fx("Door")
			go_to_room("LivingRoom", "MarkerDoorToGarage")
			return
				
	super(at_object)

	

func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		"FuseboxInactive":
			hud.say_localized("I'm pretty sure this is the fusebox. A fuse must be damaged. That's why there's no electricity here.")
			
		_:
			super(obj)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"FuseboxInactive":
			if get_room_memory("FUSEBOX_FIXED") == "YES":
				say_localized("I have already installed the wire to bridge the broken fuse. I don’t want to risk getting electrocuted.")
			else:
				await say_localized("I'm unsure whether sticking my bare hands into a high voltage system is a good idea. But, let me try to remove this broken fuse...", true, true)
				play_fx("Buzz")
				die("ZAP! You are dead.", "Your last thought before the current fries your brain: Apparently, being a grounded person does not insulate you from electric current. Retry or give up?", false)
			
		"LightSwitchInactive":
			play_fx("Click")
			if get_room_memory("FUSEBOX_FIXED") == "YES":
				set_global_memory("GARAGE_ELECTRICITY_BACK", "YES")
				go_to_room("Garage", "MarkerLightSwitch")
			else:
				say_localized("Yay, the light switch. Let's flip it. Hmm...nothing. No light. Something must be broken.")
			
		"PinPadInactive":
			say_localized("I can feel some buttons but nothing happens if I press them.")
			
		"Workbench":
			say_localized("Ouch! I touched something sharp.")
			
		"Cabinet":
			say_localized("I cannot see what I'm doing.")
			
		"Teslol":
			say_localized("This must be my ride. I cannot find the door handle, it's too dark in here.")
			
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Towel_FuseboxInactive":
			say_localized("Basic physics: The towel is non-conductive and therefore will not help fixing a broken fuse.")
			
		"ElectricWire_FuseboxInactive":
			play_fx("Electricity")
			say_localized("I'll short circuit the fuse with this wire. Careful...yes!")
			context_menu.remove_inventory_item(inventory_item.name)
			set_room_memory("FUSEBOX_FIXED", "YES")
			
		_:
			super(inventory_item, on_room_object, action_id)
