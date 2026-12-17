extends Room

class_name Dormitory

func on_after_memory_updated() -> void:
	say_room_introduction("It's quiet in here on weekends except for one very special crew member. Hi Jerrick!")
	
	if get_room_memory("JERRICK_STATUS", "DEFAULT") == "SLEEPING":
		$PositioningNode/NavigationRegion2D/RoomElements/JerrickCabinet/Jerrick.animation = "sleeping"

func interact_room_object(obj : RoomObject) -> void:
	if obj.name.begins_with("BunkBed"):
		say_localized("Prio 1: Find sandwich. Prio 2: Sleep.")
		return
		
	match obj.name:
		"Cabinet3WithNote":
			if $PositioningNode/NavigationRegion2D/RoomElements/AstralBodyNote.is_in_scene:
				say_localized("There's a note pinned to the cabinet. 'ASTRAL BODY'...sounds vaguely familiar. Where did I hear this before?")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/AstralBodyNote)
				$PositioningNode/NavigationRegion2D/RoomElements/Cabinet3WithNote.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/Cabinet3.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/Cabinet3
			else:
				super(obj)
			
		"JerrickCabinet" :
			play_fx("CatHissing")
			$PositioningNode/NavigationRegion2D/RoomElements/JerrickCabinet/Jerrick.animation = "hissing"
			await say_localized("Alright, alright, Jerrick! No need to turn into a mini tiger. I’ll back off...for now.")
			$PositioningNode/NavigationRegion2D/RoomElements/JerrickCabinet/Jerrick.animation = "default"
			
		"RubberBallHalves":
			say_localized("My inner Monk wants me to clean this up, but I’ve got bigger priorities right now - unless I can find a use for these rubber ball halves?")
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"CoffeeMug_JerrickCabinet":
			say_localized("He's already energized enough.")
			
		"Uniform_JerrickCabinet":
			say_localized("I'm not sure the Commander would enjoy the sliced style.")
			
		"Towel_JerrickCabinet":
			say_localized("Better not. He'd slice it into pieces with his sharp claws.")
			
		"LeverArm_JerrickCabinet":
			say_localized("Cat on a stick? No, thanks.")
			
		"RubberBallHalves_JerrickCabinet":
			say_localized("He doesn't want to play with it.")
			
		"RubberBall_JerrickCabinet":
			play_fx("CatMeow")
			$PositioningNode/NavigationRegion2D/RoomElements/JerrickCabinet/Jerrick.animation = "playing"
			await say_localized("Here Jerrick, a toy for you!", true, true)
			$PositioningNode/NavigationRegion2D/RoomElements/JerrickCabinet/Jerrick.animation = "sleeping"
			say_localized("He’s exhausted from playing with the rubber ball and is now sleeping peacefully. Those sharp claws of his sliced the ball cleanly into two halves.", true, true)
			remove_inventory_item("RubberBall")
			$PositioningNode/NavigationRegion2D/RoomElements/RubberBallHalves.set_is_in_scene(true)
			set_room_memory("JERRICK_STATUS", "SLEEPING")
			
		"LeverArm_RubberBallHalves":
			if get_global_memory("HAS_SEEN_CREW_BATHROOM_MESS", "NO") == "YES":
				say_localized("Lever arm plus rubber ball half equals one plunger extraordinaire! I dub thee the ‘Pümpel 3000’!")
				$PositioningNode/NavigationRegion2D/RoomElements/RubberBallHalves.set_is_in_scene(false)
				remove_inventory_item("LeverArm")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Plunger, true)
			else:
				say_localized("Why would I want to do this?")
			
		_:
			super(inventory_item, on_room_object, action_id)
