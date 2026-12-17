extends Room

class_name VRDeck

var player_wears_tin_foil_hat : bool

func on_after_memory_updated() -> void:
	say_room_introduction("This is the station's VR ('Very Retro') deck, where groundbreaking research is done.")
	#pickup($"PositioningNode/NavigationRegion2D/RoomElements/Zero-GummiesBag", true)
	player_wears_tin_foil_hat = get_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO")  == "YES"
	
	# If we have the pixel from the VR space when returning here it means, we also wore the tin foil hat,
	# because otherwise we wouldn't be able to exit VR space.
	if context_menu.has_inventory_item("Pixel") and player_wears_tin_foil_hat:
		$PositioningNode/NavigationRegion2D/RoomElements/Terminal.set_is_in_scene(false)
		$PositioningNode/NavigationRegion2D/RoomElements/TerminalFixed.set_is_in_scene(true)
		say_localized("I'm bag! I mean, I'm back! The bag worked! Of course it did. Let's get rid of it.", true, true)
		set_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO")
		player_wears_tin_foil_hat = false
		remove_inventory_item("Zero-GummiesBag")
	
	player.wear_tin_foil_hat(player_wears_tin_foil_hat)
	
	
func auto_navigate_door(room_object : RoomObject) -> bool:
	# If we wear the tin foil hat, let's take it off.
	if room_object.name.begins_with("DoorTo") and get_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO") == "YES":
		player.wear_tin_foil_hat(false)
		set_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO")
		pickup($"PositioningNode/NavigationRegion2D/RoomElements/Zero-GummiesBag", true)
		
	return super(room_object)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"VRDevice":
			if $PositioningNode/NavigationRegion2D/RoomElements/TerminalFixed.is_in_scene:
				say_localized("There's currently no glitch to explore.")
			else:
				set_global_memory("VR_VISIT_COUNTER", "0")
				go_to_room("ChompChampVR")
		
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Zero-GummiesBag_VRDevice":
			set_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "YES")
			say_localized("Excellent idea! The aluminum layer in this bag should act as a reflective barrier when in VR space. In theory, this should anchor part of my consciousness to reality and enable me to exit VR land...or make me look ridiculous. Let’s hope it’s the former.")
			play_fx("Pop")
			player.wear_tin_foil_hat(true)
			remove_inventory_item("Zero-GummiesBag")
			
		_ :
			super(inventory_item, on_room_object, action_id)
