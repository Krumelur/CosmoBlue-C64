extends Room

class_name MasterCabin

func on_after_memory_updated() -> void:
	say_room_introduction("This is the commander's quarters. Quite space-y (drum roll). I better not touch anything - if possible.")
	
func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Bed":
			say_localized("Would you not consider it slightly awkward to take a nap in your boss's bed?")
			
		"PortraitOfCommander":
			if get_global_memory("KNOWS_ABOUT_TRIPLESEC", "NO") == "YES":
				say_localized("Something you are...? Well, this could really come in handy to get past the security console's check. I just hope the Commander doesn’t mind if I borrow it for a bit.")
				pickup(obj)
			else:
				say_localized("Carrying a life-sized painting around would slow me down a lot. If it turns out I need it, I can always come back.")
			
		"LockedDoorToBathroom" :
			say_localized("No, really not. I'm not opening the door to the Commander's bathroom.")
		
		"Uniform" :
			say_localized("I'm borrowing the Commander's uniform. I can hide it in my pockets, nobdoy will notice.")
			pickup(obj)
			
		"Computer":
			say_localized("I'm not going near the Commander's computer. I respect the guy too much. Also: There's an old, dried, chewing gum stuck to the ENTER key. Gross.")
			
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"Zero-Gummies_Computer":
			if get_global_memory("KNOWS_ABOUT_TRIPLESEC", "NO") == "YES":
				say_localized("An old chewing gum with the Commander's fingerprint plus Zero-Gummies equals a perfect casting. And voilà - I'm now carrying the Commander's finger...well, sort of, in my inventory.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Fingerprint)
				remove_inventory_item("Zero-Gummies")
				pickup($"PositioningNode/NavigationRegion2D/RoomElements/Zero-GummiesBag")
			else:
				say_localized("I don’t need to make a casting of an old chewing gum...at least, not now.")
			
		_:
			super(inventory_item, on_room_object, action_id)
