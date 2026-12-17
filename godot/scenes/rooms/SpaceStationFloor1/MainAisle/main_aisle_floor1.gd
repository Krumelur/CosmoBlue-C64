extends Room

class_name MainAisleFloor1

func on_after_memory_updated() -> void:
	var elevator_status := get_global_memory("POWER_CORE_FIXED", "NO")
	if elevator_status == "YES":
		$PositioningNode/NavigationRegion2D/RoomElements/ElevatorFixed.set_is_in_scene(true)
		$PositioningNode/NavigationRegion2D/RoomElements/ElevatorStuck.set_is_in_scene(false)		
	else:
		$PositioningNode/NavigationRegion2D/RoomElements/ElevatorFixed.set_is_in_scene(false)
		$PositioningNode/NavigationRegion2D/RoomElements/ElevatorStuck.set_is_in_scene(true)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"LevelNumber":
			say_localized("I should use the elevator instead.")
			
		"ElevatorStuck":
			say_localized("I should maybe try the 'UP' button.")
		
		"ElevatorFixed":
			say_localized("I should maybe try the 'UP' button.")
			
		"ElevatorButtonUp":
			if $PositioningNode/NavigationRegion2D/RoomElements/ElevatorFixed.is_in_scene:
				play_fx("Click")
				go_to_room_in_other_level("SpaceStationFloor2", "MainAisleFloor2", "MarkerElevator")
			else:
				say_localized("It doesn't work. I presume there's no power.")
	
		_:
			super(obj)
