extends Room

class_name SpaceStationTeleporter

var teleporter_minigame_status : String

func on_after_memory_updated() -> void:
	say_room_introduction("The teleporter! This will take me to moon.")
	teleporter_minigame_status = get_global_memory("SPACE_STATION_TELEPORTER_STATUS", "NONE")
	
	if teleporter_minigame_status == "SUCCESS" and get_room_memory("HAS_SAID_CALIBRATION_SUCCESS_MESSAGE", "NO") == "NO":
		say_localized("With the calibration done I should now be able to use the teleporter.")
		set_room_memory("HAS_SAID_CALIBRATION_SUCCESS_MESSAGE", "YES")
		
	# Check if returning from moon.
	if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES" and get_room_memory("HAS_SAID_BACK_FROM_MOON_MESSAGE", "NO") == "NO":
		say_localized("Back! So the Cosmo-Blue sandwich has been here all the time. Who came up with that plot-twist?")
		set_room_memory("HAS_SAID_BACK_FROM_MOON_MESSAGE", "YES")
	
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
		say_localized("I should go and check what's going on in the crew galley.")
	else:
		say_localized("I should focus on configuring the teleporter.")
	
	#match action_id:
		#_ :
			#super(inventory_item, on_room_object, action_id)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Monitor":
			say_localized("The teleporter is operated directly at the device. The display only shows status messages.")
			
		"TeleporterOff":
			say_localized("I cannot use it. It's turned off.")
			
		"TeleporterOn":
			if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
				say_localized("Not now. My next stop is the crew galley to recover my sandwich.")
			else:
				await  say_localized("Moon, here I come!", true, true)
				play_fx("Teleport")
				go_to_room_in_other_level("Moon", "MoonTeleporter")
			
		"MainSwitchOff" :
			if teleporter_minigame_status == "SUCCESS":
				play_fx("Click")
				play_fx("TeleporterPowerOn")
				say_localized("Let's fire this thing up!")
				$PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOff.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOn.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOn
				
				$PositioningNode/NavigationRegion2D/RoomElements/TeleporterOff.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/TeleporterOn.set_is_in_scene(true)
				$Hum.play()
			else:
				say_localized("I should first check the teleporter's status on the display before firing it up.")
				
				
		"MainSwitchOn":
			await say_localized("I went through the pain of calibrating the teleporter and now you want me to turn it off again? Well, ok then...", true, true)
			$Hum.stop()
			$PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOff.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOn.set_is_in_scene(false)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/MainSwitchOff
			
			$PositioningNode/NavigationRegion2D/RoomElements/TeleporterOff.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/TeleporterOn.set_is_in_scene(false)
			set_global_memory("SPACE_STATION_TELEPORTER_STATUS", "NONE")
			teleporter_minigame_status = "NONE"
			set_room_memory("HAS_SAID_CALIBRATION_SUCCESS_MESSAGE", "NO")
			
		"Console":
			if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
				say_localized("The console is already calibrated and I don't need to go back to Moon anyways.")
			else:
				if teleporter_minigame_status in ["NONE", "FAILED"] :
					await say_localized("Manual calibration...can't be too difficult, or can it?", true, true)
					go_to_room("TeleporterMiniGameRoom")
				else:
					say_localized("The teleporter is already calibrated.")
			
		_:
			super(obj)
