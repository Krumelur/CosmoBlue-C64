extends Room

class_name MainAisleFloor3

var has_visited_moon : bool = false

func on_after_memory_updated() -> void:
	say_room_introduction("The inner sanctum, the station's scientific research section! I'm getting closer. The teleporter is striaght down the corridor.")
	has_visited_moon = get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES"
	
## Decide whether room_object is a usable exit or still a puzzle target.
func is_navigation_door(room_object : RoomObject) -> bool:
	match room_object.name:
		"DoorToCrewGalleyRoom":
			# An item aimed at the door stays a combination even after the scanner unlocks.
			return (not pending_item and has_visited_moon
				and not $PositioningNode/NavigationRegion2D/RoomElements/BiometricScannerLocked.is_in_scene)
		"DoorToVRDeck":
			return has_visited_moon
	return super(room_object)


## Show the appropriate travel or lock hint for the inspected object obj.
func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		"DoorToCrewGalleyRoom":
			if not has_visited_moon:
				say_localized("I can visit the galley later. I'm SO close to the teleporter and I want to find my sandwich.")
			else:
				say_localized("The door won't open. It's protected by a biometric lock next to it.")
		"DoorToVRDeck":
			say_localized("I can play on the VR deck later when I'm back from moon and have succesfully recovered the Cosmo-Blue sandwich.")
		_:
			super(obj)


## Prevent backtracking via the security lock when at_object is the return door.
func player_arrived(at_object : RoomObject) -> void:
	if at_object and at_object.name == "DoorToSecurityLock":
		if has_visited_moon:
			say_localized("I stay here. Remember, the sandwich is in the GALLEY! I rather go and grab it!")
			return
			
	super(at_object)
	
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Badge_BiometricScannerLocked":
			say_localized("It's a biometric scanner and my badge won't help here.")
			
		"Badge_BiometricScannerUnlocked":
			say_localized("It's a biometric scanner and not compatible with my badge. And, after all: It's already unlocked anyways.")
			
		"Pixel_DoorToCrewGalleyRoom":
			say_localized("Even a glitched pixel cannot glitch through this air-tight sealed door.")
			
		"Clip_DoorToCrewGalleyRoom":
			say_localized("These doors are high-grade space tech. A paper clip won't help.")
			
		"Clip_BiometricScannerLocked":
			say_localized("If this was a standard device bought on GalaxyExpress I would open the settings lid and use the clip to push the reset button. But here, this won't work.")
			
		"Clip_BiometricScannerUnlocked":
			say_localized("I'm showing the paper clip to the scanner but it doesn't seem to be interested in it.")
			
		"Pixel_BiometricScannerLocked" :
			await say_localized("What did they research in the VR deck: The effect of retro games glitches on the real world? This glitched pixel is a great test candidate. Let me try and override the biometric scanner.", true, true)
			play_fx("Glitch")
			remove_inventory_item("Pixel")
			$PositioningNode/NavigationRegion2D/RoomElements/BiometricScannerLocked.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/BiometricScannerUnlocked.set_is_in_scene(true)
			say_localized("It worked. The scanner now indicates an unlocked door!")
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/BiometricScannerUnlocked
			
		_:
			super(inventory_item, on_room_object, action_id)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"BiometricScannerLocked":
			say_localized("I'm smiling politely at the biometric scanner but nothing happens. On weekends the galley is locked to prevent coffee addicts from abusing their drugs.")
			
		"BiometricScannerUnlocked":
			say_localized("I  better not stare at the biometric scanner for too long or it will lock the door again.")
			
		"DoorToCrewGalleyRoom":
			if not has_visited_moon:
				say_localized("As much as I love the station's low gravity coffee blend, I really should try and get to the moon now to find my sandwich!")
			else:
				inspect_room_object(obj)
			
		"DoorToVRDeck":
			if not has_visited_moon:
				say_localized("The VR deck is lots of fun, for sure. I can go there when I have the sandwich.")
			else:
				super(obj)
		
		_:
			super(obj)
