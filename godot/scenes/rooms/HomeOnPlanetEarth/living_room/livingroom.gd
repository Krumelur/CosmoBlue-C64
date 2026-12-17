extends Room

class_name LivingRoom

var has_completed_tutorial : bool = false

func _ready() -> void:
	super()
	

func has_checked_phone() -> bool:
	return get_room_memory("HAS_CHECKED_PHONE", "NO") == "YES"
	
func handle_must_check_phone() -> void:
	say_localized("Before going anywhere else I really want to check the phone. A message is waiting for me!")

func on_after_memory_updated() -> void:
	has_completed_tutorial = get_global_memory("HAS_COMPLETED_TUTORIAL", "NO") == "YES"
	
	if not has_completed_tutorial and $PositioningNode/NavigationRegion2D/RoomElements/PhoneBlinking.is_in_scene:
		say_multiple_localized(
		[
			"I remember stumbling through my living room last night...",
			"...feeling like a space-zombie after drinking something that could rival a pan-galactic gargle...or whatever Jean-Claude handed me.",
			"Then...darkness.",
			"The phone is blinking. A message? I should check."
		])
		await hud.status_text.output_completed
		#play_fx("MessageWaiting")
		#$PhoneBeepTimer.start()
	
func player_arrived(at_object : RoomObject) -> void:
	if not has_completed_tutorial:
		if at_object:
			if at_object.name == "PhoneBlinking":
				super(at_object)
				return
			
			if at_object.name != "DoorToKitchen":
				if $PositioningNode/NavigationRegion2D/RoomElements/PhoneBlinking.is_in_scene:
					say_localized("I should go and check the phone first. It's blinking. A message? Something tells me this could be important.")
				else:
					say_localized("Let me go to the kitchen now to grab my Cosmo-Blue sandwich and some coffee! Can't wait! Yummy!")
				return
		
		super(at_object)
		return
			
	if at_object != null:
		if at_object.name == "DoorToGarage":
			if get_global_memory("HAS_USED_TOILET", "NO") == "YES" and get_global_memory("HAS_WASHED_HANDS_AFTER_TOILET", "NO") == "NO":
				say_localized("Why are my hands itching and what are these red dots?")
				die("Oh, oh...you are dead.", "Your last thought as a nasty rash spreads like wildfire across your hands: 'Should’ve listened to Mom...' Her voice echoes one last time: 'DID YOU WASH YOUR HANDS AFTER YOUR TRIP TO THE TOILET?' Retry or give up?")
				return
		
		if at_object.name == "DoorToGarage":
			if not has_checked_phone():
				handle_must_check_phone()
				return
				
			if get_global_memory("GARAGE_ELECTRICITY_BACK") == "YES":
				play_fx("Door")
				go_to_room("Garage")
				return
			else:
				play_fx("Door")
				go_to_room("GarageDark")
				return
				
	super(at_object)

func inspect_room_object(obj : RoomObject) -> void:
	if not has_completed_tutorial:
		if obj.name == "Phone":
			say_localized("I checked the message and now I better go to the kitchen!")
			return
			
		if obj.name == "PhoneBlinking":
			super(obj)
		else:
			say_localized("Let's get back to this later. The phone could help refresh my memory.")
			return
			
		return
	
	match obj.name:
		_:
			super(obj)

func auto_navigate_door(room_object : RoomObject) -> bool:
	if not has_checked_phone():
		handle_must_check_phone()
		return true
		
	if not has_completed_tutorial and room_object.name != "DoorToKitchen":
		say_localized("I want to check the fridge in the kitchen first. That sandwich...it HAS TO BE there.")
		return true
		
	return super(room_object)

func interact_room_object(obj : RoomObject) -> void:
	if obj.name == "Phone" and not has_completed_tutorial:
		say_localized("I have already checked the message and now I better be headed to the kitchen.")
		return
		
	if not has_completed_tutorial and obj.name != "PhoneBlinking":
		if has_checked_phone():
			say_localized("I can take care of this later. I need a coffee now and a bite of this deliciously-illegal Cosmo-Blue.")
		else:
			say_localized("All of this can wait. Right now I only want to check the phone's answering machine.")
		return
	
	if obj.name != "PhoneBlinking" and not has_checked_phone():
		say_localized("I should go and check the phone first. There could be an important message waiting for me!")
		return
		
	match obj.name:
		"Lamp":
			say_localized("There's enough light in here, I don't need to turn on this lamp.")
			
		"TelevisionRotated":
			say_localized("I can watch TV later once I successfully prevented an intergalactic icident.")
			
		"CouchRotated":
			say_localized("No time to rest. Cosmo-Blue, meltdown, problem - remember?")
			
		"PhoneBlinking":
			play_fx("Click")
			say_multiple_localized(
				[
					"(PHONE) Allô...it is Jean-Claude. I 'ope you are okay - ze party was a blast, non?",
					"(PHONE) I only call because you insisted on taking zat... err... item ’ome with you.",
					"(PHONE) You said you would... 'take care of it'.",
					"(PHONE) I am sure it is fine. Probably.",
					"(PHONE) Au revoir.",
					"...",
					"Jean-'Fromage'-Claude... our cheese dealer. He definitely sounded nervous.",
					"My memories are beginning to clear up a bit.",
					"So, we were at that afterwork party in the moon caves...",
					"Jean-Claude smuggled in some of the intergalactically banned Cosmo-Blue cheese, and we absolutely consumed it.",
					"It was delicious. And smelly. Very, very smelly. Cosmo-Blue was banned after the 2276 incident - the so-called 'Cosmo-Blue Meltdown'.",
					"Back then, someone dropped a piece of it into a ventilation shaft on Orbital Station E-17 and they had to evacuate the whole place and decontimate it.",
					"Yesterday, we figured we'd be safe on Moon. Open area, no vents, no problem.",
					"I remember wanting to save part of my Cosmo-Blue sandwich for breakfast...",
					"...and bringing it home with me. I wanted to store it in the fridge. Yes. That was the plan!",
					"I think...",
					"I hope...",
					"I should check the kitchen!"
				]
			)
			
			set_room_memory("HAS_CHECKED_PHONE", "YES")
			obj.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/Phone.set_is_in_scene(true)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/Phone
			
		"Bookshelf":
			say_localized("I don't need a book now. I've got to get going!")
			
		"CardboardBox":
			var wire := get_room_object("ElectricWire")
			if wire.is_in_scene:
				say_localized("There's a piece of electrical wire in here.")
				pickup(wire)
			else:
				say_localized("I'll take care of this box later.")
		_:
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if not has_completed_tutorial:
		if $PositioningNode/NavigationRegion2D/RoomElements/PhoneBlinking.is_in_scene:
			say_localized("I can do this later. Phone first.")
		else:
			say_localized("Later maybe. I want to grab some breakfast now.")
		return
		
	match action_id:
		"ElectricWire_TelevisionRotated":
			say_localized("The TV does not need new wiring.")
			
		"ElectricWire_Lamp":
			say_localized("The lamp does not need to be fixed.")
		_:
			super(inventory_item, on_room_object, action_id)


#func on_phone_beep_timer_timeout() -> void:
	#if $PositioningNode/NavigationRegion2D/RoomElements/PhoneBlinking.is_in_scene:
		#play_fx("MessageWaiting")
