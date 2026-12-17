extends Room

class_name Garage

@onready var memory_card : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/MemoryCard

func _ready() -> void:
	super()
	
func on_after_memory_updated() -> void:
	if get_room_memory("HAS_ANNOUNCED_ELECTRICITY_BACK") != "YES":
		set_room_memory("HAS_ANNOUNCED_ELECTRICITY_BACK", "YES")
		say_localized("It worked. The electricty is back and the light is on.")

func can_leave() -> String:
	var memory_card_status : String = get_global_memory("NAVIGATION_MEMORY_CARD_STATUS", "IN_CAR")
	var has_chuck := context_menu.has_inventory_item("ChuckThePlant1")
	var is_navigation_updated := get_global_memory("MEMORY_CARD_IS_UPDATED", "NO") == "YES"
	var has_used_toilet := get_global_memory("HAS_USED_TOILET", "NO") == "YES"
	var has_badge := context_menu.has_inventory_item("Badge")
	var has_coffee_mug := context_menu.has_inventory_item("CoffeeMug")
	var has_towel := context_menu.has_inventory_item("Towel")
	var has_opened_garage_door := get_global_memory("HAS_OPENED_GARAGE_DOOR", "NO") == "YES"
	
	if memory_card_status != "IN_CAR" or not is_navigation_updated:
		return Global.localize("I cannot leave as long as the navigation system is not updated and the disk is back in the floppy drive.")
		
	if not has_chuck:
		return Global.localize("Without Chuck I'm not going anywhere! He's my only friend on long trips.")
		
	if not has_used_toilet:
		return Global.localize("It's going to be a long trip and I should take care of important business before leaving. There's no option for bio-breaks while on the way.")
		
	if not has_badge:
		return Global.localize("Where did I put my access badge? I should search it.")
		
	if not has_coffee_mug:
		return Global.localize("It's a long trip and I should make sure I have something with me to keep me awake.")
		
	if not has_towel:
		return Global.localize("I'm going to space and according to the hitchiker's guide to the galaxy there's something I should bring along...what was it again?")
		
	if not has_opened_garage_door:
		return Global.localize("The garage door is still closed.")
		
	return ""

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"FuseboxActive":
			say_localized("Mental grounding: good. Electrical grounding: better. It's fixed, no need to touch it.")
			
		"Teslol":
			var can_leave_message := can_leave()
			if can_leave_message == "":
				play_fx("Expand")
				await say_localized("I think I have everything I need and should get on my way to Orbital Station E-17!")
				go_to_room_in_other_level("FlightToSpaceStation", "SpaceFlight")
			else:
				var memory_card_status : String = get_global_memory("NAVIGATION_MEMORY_CARD_STATUS", "IN_CAR")
				var update_status : String = get_global_memory("MEMORY_CARD_IS_UPDATED", "NO")
				
				if memory_card_status == "IN_CAR" and update_status == "NO":
					say_localized("I'm not ready to leave yet. The navigation system needs an update. Let me grab the floppy disk from the shuttle.")
					memory_card.set_is_in_scene(true)
					pickup(memory_card)
					set_global_memory("NAVIGATION_MEMORY_CARD_STATUS", "TAKEN")
				else:
					say(can_leave_message)
				
		"LightSwitch":
			say_localized("The light is now finally on. Let's keep it this way.")
			
		"PinPad":
			say_localized("Gosh. I forgot the pin! But I remember writing it down somewhere.")
			set_global_memory("CAN_DISCOVER_GARAGE_PIN_ON_WHITEBOARD", "YES")
			
		"Workbench":
			say_localized("I don't need any of these things. Particularly not this sharp screw. Ouch.")
			
		"Cabinet":
			say_localized("Nothing I need is in there.")
			
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"MemoryCard_Teslol":
			set_global_memory("NAVIGATION_MEMORY_CARD_STATUS", "IN_CAR")
			say_localized("I put the navigation floppy disk back into the car's disk drive.")
			context_menu.remove_inventory_item(inventory_item.name)
			play_fx("Click")
			
		"GarageDoorPin_PinPad":
			if get_global_memory("HAS_OPENED_GARAGE_DOOR", "NO") == "NO":
				say_multiple_localized([
					"Let me enter that PIN code. Don't look!",
					"The garage door opens!"
				])
				play_fx("Pin")
				context_menu.remove_inventory_item(inventory_item.name)
				set_global_memory("HAS_OPENED_GARAGE_DOOR", "YES")
			else:
				say_localized("The garage door is already open.")
		_:
			super(inventory_item, on_room_object, action_id)
