extends Room

class_name MainAisleFloor2

func on_after_memory_updated() -> void:
	check_icicle_melting()

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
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
