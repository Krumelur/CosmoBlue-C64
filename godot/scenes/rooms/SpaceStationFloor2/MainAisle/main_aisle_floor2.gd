extends Room

class_name MainAisleFloor2

func on_after_memory_updated() -> void:
	check_icicle_melting()

## Keeps the cabin door available as a puzzle target until the reset button is pressed.
func is_navigation_door(room_object : RoomObject) -> bool:
	if room_object.name == "DoorToMasterCabin" and get_room_memory("CABIN_UNLOCKED") != "YES":
		return false
	return super(room_object)


## Points out the reset hole on the locked door.
func inspect_room_object(obj : RoomObject) -> void:
	if obj.name == "DoorToMasterCabin":
		say_localized("Of course the Commander’s quarters are locked. But what’s that tiny hole next to the lock? RESET?")
	else:
		super(obj)


## Presses RESET with the paperclip without consuming it.
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if action_id == "Clip_DoorToMasterCabin":
		set_room_memory("CABIN_UNLOCKED", "YES")
		say_multiple_localized([
			"It looks like you’re trying to break into your superior’s quarters. Would you like some help?",
			"Thanks, Clippy!"
		])
		# Wait for the player to dismiss the last line before playing the unlock sound.
		await hud.status_text.output_completed
		play_fx("CodeCorrect")
	else:
		super(inventory_item, on_room_object, action_id)


func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"DoorToMasterCabin":
			say_localized("I can’t even fit my pinky in there.")

		"Elevator":
			say_localized("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")
		
		"ElevatorButtonUp":
			play_fx("Click")
			go_to_room_in_other_level("SpaceStationFloor3", "Reception", "MarkerElevator")
			
		"ElevatorButtonDown":
			if not check_icicle_melting():
				# If icicle has just been melting, let it output its message and player has to 
				# tap button again.
				play_fx("Click")
				go_to_room_in_other_level("SpaceStationFloor1", "MainAisleFloor1", "MarkerElevator")
		
		_:
			super(obj)
