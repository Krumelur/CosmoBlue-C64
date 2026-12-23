extends Room

class_name SecurityLock

@onready var locked_door : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/DoorToMainAisleFloor3Locked
@onready var open_door : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/DoorToMainAisleFloor3
	
## Allows a double click on the locked door to request its hint at close range.
func is_navigation_door(room_object : RoomObject) -> bool:
	if room_object == locked_door:
		return false
			
	return super(room_object)

## The saved console and door states distinguish pending checks from completed ones.
func _dress_check_pending(obj : RoomObject) -> bool:
	return obj.name == "SecurityConsoleThreeOfThree" and locked_door.is_in_scene


## Repeats the console messages. Only the first failure gets a player comment.
func _announce_dress_check(first_time : bool) -> void:
	var messages : Array[String] = [
		"Identity confirmed. Welcome back, Commander.",
		"A routine dress code inspection is due.",
		"ERROR: Uniform not detected!"
	]
	if first_time:
		messages.append("I came. I saw. I failed the dress code.")
	say_multiple_localized(messages)


## Gives a hint about the missing uniform even when it is still in the cabin.
func inspect_room_object(obj : RoomObject) -> void:
	if _dress_check_pending(obj):
		say_localized("This thing actually has a problem with the way I dress.")
	else:
		super(obj)


func interact_room_object(obj : RoomObject) -> void:
	if _dress_check_pending(obj):
		_announce_dress_check(false)
		return

	if obj.name.begins_with("SecurityConsole"):
		say_localized("What do we have here...`TripleSec, the first line of defense against intruders, demands a trifecta of trust: Something you know, something you are, and something you own.`", true, true)
		set_global_memory("KNOWS_ABOUT_TRIPLESEC", "YES")
		return
		
	match obj.name:
		"DoorToMainAisleFloor3Locked":
			say_localized("It's locked. I have to authenticate using the security console.")
		
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
		if on_room_object == $PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleLocked and get_global_memory("KNOWS_ABOUT_TRIPLESEC", "NO") == "NO":
			say_localized("There's a button on the console reaing 'START'. Maybe I should tap that first?")
			return
		
		if action_id == "Uniform_SecurityConsoleThreeOfThree":
			if not locked_door.is_in_scene:
				inspect_room_object(on_room_object)
				return
			say_multiple_localized([
				"I hold the uniform up to the scanner.",
				"(CONSOLE) Regulation uniform detected. Access granted.",
				"Good thing nobody checks whether I'm actually wearing it."
			])
			await hud.status_text.output_completed
			play_fx("CodeConfirmed")
			locked_door.set_is_in_scene(false)
			open_door.set_is_in_scene(true)
			return

		if (action_id.contains("_SecurityConsole")
			and not action_id.begins_with("Fingerprint_")
			and not action_id.begins_with("AstralBodyNote_")
			and not action_id.begins_with("PortraitOfCommander_")
			and not action_id.begins_with("NasaMedal_")
			and not action_id.begins_with("KeyCard_")):
			
			if inventory_item.name == "Badge":
				say_localized("My badge won't help here. Lower ranks like myself can only enter this section together with the important guys.", true, true)
			elif inventory_item.name == "Uniform":
				say_localized("Yes, the console is asking for 'something you own' and 'something you are' but it's not this uniform.", true, true)
			else:
				say_localized("The security console is not impressed.", true, true)
			return
			
		if action_id.contains("_SecurityConsole") and action_id.begins_with("PortraitOfCommander_"):
			say_localized("That's not quite working: Although I want to pretend to be the Commander, the security console does not look at me directly. But maybe I can use the portrait somewhere else?")
			return
		
		# Know, are, own
		match action_id:
			"NasaMedal_SecurityConsoleLocked":
				say_localized("First, it wants 'something you know'...I know a lot! For example, in 1995 NASA sent C64s into space and has astronauts play Zork! But this doesn't seem to help here.", true, true)
				
			"NasaMedal_SecurityConsoleOneOfThree":
				say_localized("The N.A.S.A. medal does not make the console think I am important enough to pass.", true, true)
				
			"KeyCard_SecurityConsoleLocked":
				say_localized("First, it wants 'something you know'...I know this isn't my key card, but I better don't tell the machine!", true, true)
				
			"Fingerprint_SecurityConsoleLocked":
				say_localized("First, it wants 'something you know'...I know if the time is right, this fingerprint will come in handy.", true, true)
				
			"AstralBodyNote_SecurityConsoleLocked":
				await say_localized("Something I know...hmm...alternatively maybe something somebody else should know but could not remember and therefore wrote it onto a piece of paper...hmmm...yep, that'll do it.", true, true)
				say_localized("The console accepted the credential.", true, true)
				remove_inventory_item("AstralBodyNote")
				play_fx("CodeConfirmed")
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleLocked.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleOneOfThree.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleOneOfThree
				
			"KeyCard_SecurityConsoleOneOfThree":
				say_localized("Now it asks for 'something you are'...I am - for example - 100% sure that I'll get past this check, but it's not the key card's turn!", true, true)
				
			"Fingerprint_SecurityConsoleOneOfThree":
				await say_localized("Something I am...or maybe something somebody else is? Please, Commander, would you mind providing your fingerprint?", true, true)
				play_fx("CodeConfirmed")
				say_localized("It accepted the fake fingerprint!", true, true)
				remove_inventory_item("Fingerprint")
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleOneOfThree.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleTwoOfThree.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleTwoOfThree
				
			"KeyCard_SecurityConsoleTwoOfThree":
				await say_localized("Something I own...or something the machine thinks I would own as the station's Commander to identify myself? Open sesame!", true, true)
				play_fx("CodeConfirmed")
				remove_inventory_item("KeyCard")
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleTwoOfThree.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleThreeOfThree.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/SecurityConsoleThreeOfThree
				_announce_dress_check(true)
				
			_ :
				super(inventory_item, on_room_object, action_id)
