extends Room

class_name Bedroom

var has_completed_tutorial : bool = false

func _ready() -> void:
	super()

func on_after_memory_updated() -> void:
	has_completed_tutorial = get_global_memory("HAS_COMPLETED_TUTORIAL", "NO") == "YES"
	if not has_completed_tutorial:
		#$PositioningNode/NavigationRegion2D/RoomElements/DoorToLivingRoom.flash()
		say_multiple_localized(
		[
			"Ugh...what a night. I remember only crickets of what happened yesterday.",
			"My shift on Orbital Station E-17 ended with that wild afterwork party in the moon caves.",
			"Jean-Claude brought one of his 'special treats' again...I think?",
			"Somehow I made it back home to Earth in one piece.",
			"A strong coffee and some breakfast should help reboot my brain.",
			"Let’s head to the kitchen."
		])

func player_arrived(at_object : RoomObject) -> void:
	if not has_completed_tutorial:
		if at_object:
			if at_object.name == "DoorToBathroom":
				say_localized("I really need some coffee. The bathroom can wait. Next stop: living room, then kitchen.")
				return
			elif at_object.name != "DoorToLivingRoom":
				say_localized("Let's not waste time on this now. The only thought on my mind right now is coffee.")
				return
			
	super(at_object)


## Unlocks the bed search until the badge is collected. use_hand selects the search dialogue.
func _check_nightstand(use_hand : bool) -> void:
	if get_room_memory("BADGE_STATUS") == "COLLECTED":
		say_localized("A nightstand. It's empty.")
		return

	set_room_memory("BADGE_STATUS", "CAN_BE_FOUND_IN_BED")
	if use_hand:
		say_localized("I moved the nightstand a bit but my access badge isn't there either.")
	else:
		say_localized("My access badge to the Orbital Station should be here on the nightstand. I always place it there. But right now I cannot see it. I probably dropped into bed directly after I returned from the party.")


func inspect_room_object(obj : RoomObject) -> void:
	if not has_completed_tutorial:
		say_localized("I can check this out later...now my prio is COFFEE!")
		return
	
	match obj.name:
		"Nightstand":
			_check_nightstand(false)

		_:
			super(obj)

func interact_room_object(obj : RoomObject) -> void:
	if not has_completed_tutorial:
		say_localized("The only thing I want to get now is a cup of coffee. To the kitchen, pronto.")
		return
	
	var badge : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/Badge
	
	match obj.name:
		"Nightstand":
			_check_nightstand(true)
			
		"Bookshelf":
			say_localized("No time to read right now.")
		
		"Bed":
			if get_room_memory("BADGE_STATUS") == "CAN_BE_FOUND_IN_BED":
				set_room_memory("BADGE_STATUS", "COLLECTED")
				hud.say_localized("Let's search the bed for that missing badge. Maybe it's somewhere between the pillows. Yes! I found my badge!")
				pickup(badge, true)
			else:
				hud.say_localized("I'm not tired now.")
		
		"ChuckThePlant1":
			pickup(obj)
			
		"Painting":
			say_localized("I think it should stay here on the wall.")
			
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if not has_completed_tutorial:
		say_localized("I can do this later. Coffee first.")
		return
	
	match action_id:
		"Item1_Item2":
			hud.say_localized("...")
		_:
			super(inventory_item, on_room_object, action_id)
