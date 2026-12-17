extends Room

class_name ControlRoom

func on_after_memory_updated():
	context_menu.visible = true
	say_room_introduction("The control room is busy as always with its mainframes buzzing. All seems normal in here.")
	
	var code_status := get_global_memory("VACUUMBOT_CODE_STATUS", "UNKNOWN")
	if code_status == "CODE_INCORRECT":
		say_localized("This code didn't have any obvious effect.")
		set_global_memory("VACCUMBOT_STATE", "CLEANING")
		# Set to a state not checked so that we don't enter this code block here again.
		set_global_memory("VACUUMBOT_CODE_STATUS", "FINISHED")
	elif code_status == "CODE_CORRECT":
		say_localized("It actually worked? I mean, of course it did! Who doubted me? Not me, definitely not me.")
		set_global_memory("VACCUMBOT_STATE", "IDLING")
		# Set to a state not checked so that we don't enter this code block here again.
		set_global_memory("VACUUMBOT_CODE_STATUS", "FINISHED")
		$PositioningNode/NavigationRegion2D/RoomElements/WasteProcessingMainframe/AnimatedSprite2D.visible = false
	elif code_status == "FINISHED":
		$PositioningNode/NavigationRegion2D/RoomElements/WasteProcessingMainframe/AnimatedSprite2D.visible = false

func interact_room_object(obj: RoomObject) -> void:
	if obj.name.contains("Mainframe"):
		say_localized("The mainframes are the heart of the station. Just like SkyWet, these computers control everything (dudu dum-du-dum). I can't access them directly, but I can interact with the terminal.")
		return
	
	
	match obj.name:
		"ControlTerminal":
			if get_global_memory("VACCUMBOT_STATE", "CLEANING") == "IDLING":
				say_localized("The code was already accepted. I should go and check what effect it had.")
			else:
				if get_room_memory("READ_ABOUT_KINAMO_CHEAT_CODE", "NO") == "YES":
					# UPUPDOWN
					await say_localized("Ok, KINAMO is building these mainframes and I have a hint for a KINAMO cheat code", true, true)
					go_to_room("DisableVacuumBot")
				else:
					await say_localized("How many codes with eight characters can there be?")
					go_to_room("DisableVacuumBot")
		
		_ :
			super(obj)

func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		"WasteProcessingMainframe":
			if get_global_memory("VACUUMBOT_CODE_STATUS", "UNKONWN") == "FINISHED":
				say_localized("Kinamo-Tech Waste Processing Mainframe - CLEANING ROBOT: DISABLED.")
			else:
				say_localized(obj.inspect_message)
			if get_room_memory("KINAMO_MAINFRAME_STATUS", "UNKNOWN") == "UNKNOWN":
				set_room_memory("KINAMO_MAINFRAME_STATUS", "DISCCOVERED")
		
		_ :
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"RetroMagazine_ControlTerminal":
			if get_global_memory("READ_ABOUT_KINAMO_CHEAT_CODE", "NO") == "YES":
				await say_localized("Ok, KINAMO is building these mainframes and I have a hint for a KINAMO cheat code", true, true)
				go_to_room("DisableVacuumBot")
			else:
				say_localized("The console is pretty retro but I don't know how the Retro Gamer magazine would help me here. I haven't even read it.")

			
		"RetroMagazine_WasteProcessingMainframe":
			if get_room_memory("KINAMO_MAINFRAME_STATUS", "UNKNOWN") == "DISCCOVERED":
				if get_global_memory("READ_ABOUT_KINAMO_CHEAT_CODE", "NO") == "YES":
					say_localized("Wait a second...The magazine mentioned something about the KINAMO cheat code! Could it actually work on this mainframe? But how to enter it?")
				else:
					say_localized("What did I read about Kinamo? I don't remember the details. I should maybe take a break and read that article again.")
			else:
				say_localized("The logo on this mainframe looks familiar. But the mainframe doesn't want to read the Retro Gamer magazine. It's not a fan of retro stuff. It's making itself feel old. Mainframes are so sensitive!")
		
		_:
			super(inventory_item, on_room_object, action_id)
