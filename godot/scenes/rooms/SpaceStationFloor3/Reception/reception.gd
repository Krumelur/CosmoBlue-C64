extends Room

class_name Reception

@onready var secretary : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/SecretaryRobot
@onready var secretary_distracted : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/SecretaryRobotDistracted
@onready var laser_barrier : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/LaserBarrier

func auto_navigate_door(room_object : RoomObject) -> bool:
	if room_object == $PositioningNode/NavigationRegion2D/RoomElements/DoorToSecurityLock:
		if get_room_memory("A38_STATUS", "") == "DOOR_UNLOCKED":
			return super(room_object)
		else:
			return false
	else:
		return super(room_object)

func on_after_memory_updated():
	if not check_icicle_melting():
		# If icicle is melting, it will outpute a message. We don't want this to collide
		# with the room introduction, so let's do the introduction later.
		say_room_introduction("This is the reception of E-17. From here I can access the scientific areas and the teleporter.")
	
	if get_room_memory("SECRETARY_DISTRACTED", "NO") == "YES":
		secretary.set_is_in_scene(false)
		secretary_distracted.set_is_in_scene(true)
		laser_barrier.set_is_in_scene(false)
	else:
		secretary.set_is_in_scene(true)
		secretary_distracted.set_is_in_scene(false)
		laser_barrier.set_is_in_scene(true)
		
	update_navigation_polygon()
	
	
func player_arrived(at_object : RoomObject) -> void:
	if at_object == $PositioningNode/NavigationRegion2D/RoomElements/DoorToSecurityLock:
		if get_room_memory("A38_STATUS", "") != "DOOR_UNLOCKED":
			say_localized("The door won't open.")
		else:
			super(at_object)
	else:
		super(at_object)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"CardReader":
			say_localized("I need to insert something. Preferably a card. After all, this is a card reader.")
			
		"DoorToSecurityLock":
			say_localized("The door will open by using the card reader next to it.")
			
		"PunchCardMachine":
			say_localized("I'm not putting my hands in there. This is a machine punching holes into objects - just saying!")
			
		"Elevator":
			say_localized("I should use the 'UP' and 'DOWN' buttons to move to a different floor.")
		
		"ElevatorButtonUp":
			play_fx("Click")
			go_to_room_in_other_level("SpaceStationFloor4", "MainAisleFloor5", "MarkerElevator")
			
		"ElevatorButtonDown":
			play_fx("Click")
			go_to_room_in_other_level("SpaceStationFloor2", "MainAisleFloor2", "MarkerElevator")
			
		"SecretaryRobot":
			say_localized("It’s tempting to touch this relic from a different era, but the way it stares at me with that super serious expression makes me think twice.")
			
		"SecretaryRobotDistracted":
			say_localized("I better not interrupt him.")
			
		"LaserBarrier":
			play_fx("Buzz")
			die("BBQ: You are dead.", "As you step into the two pulsating beams of the barrier, you feel a brief, soothing warmth which is quickly replaced by the sharp realization that you’ve been flawlessly sliced in half. Next time, maybe pay attention to its polite signal to visit the receptionist first. Retry or give up?", false)
			
		"PunchcardShelf":
			if get_room_memory("TOOK_PUNCHCARD_TEMPLATE", "NO") == "YES":
				say_localized("I don't need another blank punch card.")
			else:
				say_localized("I'm taking one of these punch card templates.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/PunchCardTemplate, true)
				set_room_memory("TOOK_PUNCHCARD_TEMPLATE", "YES")
			
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	if on_room_object and on_room_object.name == "LaserBarrier" and action_id != "RetroMagazine_LaserBarrier":
		say_localized("If I use the laser to set this on fire it will most certainly distract the robot...")
		die("Thermodynamic Tango: You are dead.", "As you mess around with the laser, you start to feel the searing heat and, shortly aferwards, the flames erupting. While still marveling at the fascinating laws of physics, your arm starts burning, and the rest of you soon follows. A lesson in thermodynamics you won’t forget. Retry or give up?")
		return
	
	if action_id in ["PortraitOfCommander_SecretaryRobot", "PortraitOfCommander_SecretaryRobotDistracted"]:
		say_multiple_localized([
				"I'm using my best Commander impression while holding up the Commander's portrait and hiding behind it:",
				"Robot, I’ve misplaced my keycard to activate the security lock. As your Commander, I order you to hand over my backup keycard - PRONTO!",
				"(ROBOT) PROCESSING...",
				"(ROBOT) VISUAL IDENTIFICATION POSITIVE.",
				"(ROBOT) ADDITIONAL CONFIRMATION REQUIRED: PRESENT A UNIQUE ASSET EXCLUSIVELY OWNED BY YOU, COMMANDER."
			])
		remove_inventory_item("PortraitOfCommander")
		set_room_memory("HAS_PRESENTED_PORTRAIT", "YES")
		return
		
	if action_id in ["Uniform_SecretaryRobotDistracted", "Uniform_Secretary"]:
		say_localized("To make the robot believe that I'm the Commander I would have to wear the uniform. But the Commander is as tall as his ego is big. In other words: That uniform would not fit me at all.")
		return
		
	if action_id in ["NasaMedal_SecretaryRobot", "NasaMedal_SecretaryRobotDistracted"]:
		if get_room_memory("HAS_PRESENTED_PORTRAIT", "NO") == "YES":
			say_multiple_localized([
					"Let me use my best Commander impression while holding up the medal:",
					"Robot, here’s my N.A.S.A. platinum medal. Let’s face it - no one else on this station has the ego to earn such an extraordinary award. Now, PRONTISSIMO!",
					"(ROBOT) PROCESSING...",
					"(ROBOT) IDENTIFICATION CONFIRMED. HERE IS YOUR BACKUP KEYCARD, COMMANDER."
				])
			remove_inventory_item("NasaMedal")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/KeyCard)
		else:
			say_multiple_localized([
					"Let me try and use my best Commander impression while holding up the medal:",
					"Robot, I need my backup keycard. I am the station's Commander! Here’s my N.A.S.A. platinum medal. Give it to me, SUBITO!",
					"(ROBOT) PROCESSING...",
					"(ROBOT) VISUAL CONFIRMATION NEGATIVE. PERSON PRESENTING MEDAL IS JUST A JANITOR."
				])
		return
	
	match action_id:
		"Clip_PunchCardMachine":
			say_localized("Clippy is too fragile to act as a punch spike.")
			
		"PunchCardTemplate_SecretaryRobotDistracted":
			say_localized("The receptionist efficently ignores the blank punch card template.")
			
		"RetroMagazine_LaserBarrier":
			if get_global_memory("VACCUMBOT_STATE", "") != "IDLING":
				await say_localized("What a sinister plan of mine. Threatening to burn a retro magazine right in front of this vintage robot’s eyes will certainly distract him. But I have this feeling I may still need it myself.")
				return
			else:
				await say_localized("OK, let's see how this guy reacts if I threaten him to burn this retro magazine. MUHAHAHA!", true, true)
			say_localized("The robot shouts 'HALT! THIS SACRED AERTIFCAT MUST NOT BE HARMED' - I knew it!", true, true)
			set_room_memory("SECRETARY_DISTRACTED", "YES")
			context_menu.remove_inventory_item("RetroMagazine")
			on_after_memory_updated()
			
		"RetroMagazine_SecretaryRobot":
			say_localized("Hmm, giving this retro treasure to the robot could be a good idea. But I think we still need to finesse the execution.")
	
		"Badge_CardReader":
			if get_room_memory("A38_STATUS", "") in ["HANDED_OVER", "DOOR_UNLOCKED"]:
				play_fx("CodeConfirmed")
				say_localized("BEEP BOP - ACCESS GRANTED", true, true)
				update_a38_status("DOOR_UNLOCKED")
			else:
				play_fx("Wrong")
				say_localized("ACCESS DENIED! Why does my badge not work?")
				set_room_memory("FOUND_OUT_ABOUT_BADGE_NOT_WORKING", "YES")
			
		"KeyCard_CardReader":
			say_localized("This card won't fit into the reader.")
			
		"Badge_SecretaryRobot":
			ask_robot_about_badge()
			
		"Badge_SecretaryRobotDistracted":
			ask_robot_about_badge()
			
		"Icicle_PunchCardMachine":
			play_fx("Click")
			say_localized("And that’s how you punch a card with ice. Pretty cool, eh? Bet the manual didn’t cover this one.", true, true)
			set_room_memory("PUNCHCARD_MACHINE_FIXED", "YES")
			context_menu.remove_inventory_item("Icicle")
						
		"PunchCardTemplate_PunchCardMachine":
			match get_room_memory("A38_STATUS", ""):
				"":
					say_localized("There are millions of possible codes. Which one should I create?")
				
				"INFORMED":
					await say_localized("Code for form A38...", true, true)
					if get_room_memory("PUNCHCARD_MACHINE_FIXED", "NO") == "YES":
						play_fx("PunchMachine")
						say_localized("...tap tap tappy di tap. Et voilà! A38! And the icicle is molten. I finished just in time.", true, true)
						context_menu.remove_inventory_item("PunchCardTemplate")
						pickup($PositioningNode/NavigationRegion2D/RoomElements/PunchCardA38, true)
						update_a38_status("CREATED")
					else:
						say_localized("...what? This machine isn't working! The punch spike is missing!")
			
		"PunchCardA38_SecretaryRobotDistracted":
			say_multiple_localized(
				[
					"(ROBOT) FORM A38 VERIFIED.",
					"(ROBOT) BADGE PERMISSIONS RESTORED.",
				]
				)
				
			context_menu.remove_inventory_item("PunchCardA38")
			update_a38_status("HANDED_OVER")
			
		_:
			super(inventory_item, on_room_object, action_id)

func ask_robot_about_badge() -> void:
	if get_room_memory("FOUND_OUT_ABOUT_BADGE_NOT_WORKING", "NO") == "YES":
		say_localized("The robot explains that all badges were reset to the lowest clearance level. To request access permissions to be restored, form `A38` must be submitted. Please comply with station regulations.")
		say_multiple_localized([
			"(ROBOT) ALL BADGES WERE RESET TO LOWEST CLEARANCE LEVELS.",
			"(ROBOT) FILL IN FORM A38 TO REQUEST RESTORATION OF ACCESS PERMISSIONS.",
			"(ROBOT) FORMS WILL BE HANDED OUT ON WEEKDAYS ONLY.",
			"(ROBOT) PLEASE RETURN LATER AND THANKS FOR COMPLYING WITH REGULATIONS.",
			"...",
			"What? Thanks for nothing!"
		])
		update_a38_status("INFORMED")
	else:
		say_localized("The robot does not want my badge and points towards the door's card reader.")
		
func update_a38_status(status : String) -> void:
	var current_status = get_room_memory("A38_STATUS", "")
	
	match status:
		"INFORMED":
			if current_status == "":
				set_room_memory("A38_STATUS", "INFORMED")
		"CREATED":
			if current_status == "INFORMED":
				set_room_memory("A38_STATUS", "CREATED")
		"HANDED_OVER":
			if current_status == "CREATED":
				set_room_memory("A38_STATUS", "HANDED_OVER")
				
		"DOOR_UNLOCKED":
			if current_status == "HANDED_OVER":
				set_room_memory("A38_STATUS", "DOOR_UNLOCKED")
