extends Room

class_name MoonTeleporter

func on_after_memory_updated() -> void:
	say_room_introduction("I made it to moon in one piece. Let's go and find my Cosmo-Blue sandwich.")
	if $PositioningNode/NavigationRegion2D/RoomElements/TeleporterBroken.is_in_scene:
		$Hum.stop()

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"FrozenTowel_TeleporterBroken":
			play_fx("Sizzle")
			play_fx("TeleporterPowerOn")
			say_localized("You're overheated? Let me give you some TLC. Here's a cold wrap to cool you down. It worked!", true, true)
			context_menu.remove_inventory_item("FrozenTowel")
			$PositioningNode/NavigationRegion2D/RoomElements/TeleporterFunctional.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/TeleporterBroken.set_is_in_scene(false)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterFunctional
			set_room_memory("MOON_HAS_FIXED_TELEPORTER", "YES")
			
		"Crank_TeleporterBroken":
			say_localized("I'm cranking it up and...nothing happens. Of course.", true, true)
		
		"Crank_MainSwitch":
			say_localized("The switch already has a perfect lever.", true, true)
			
		"Towel_TeleporterBroken":
			say_localized("It is already overheated. Wrapping it into a warm towel won't help.", true, true)	
			
		"Clip_TeleporterBroken":
			say_localized("CLIPPY, can you fix a teleporter? No? You're not being helpful. No wonder you were discontinued.", true, true)	
		
		"Zero-GummiesBag_TeleporterBroken":
			say_localized("Stuffing a conductive metal wrapping into the teleporter may damage it even more than it already is.", true, true)	
		
		"GlassOfSpaceCola_TeleporterBroken":
			say_localized("I'm not a technician but from my experience I can tell that spoiling liquids over electronic devices has rarely fixed them. Rather the opposite.", true, true)	
			
		_ :
			super(inventory_item, on_room_object, action_id)

func interact_room_object(obj : RoomObject) -> void:
	if obj.name.to_lower().begins_with("rock"):
		# Check if there is already a rock in inventory.
		if not context_menu.has_inventory_item("rock", true):
			pickup(obj)
		else:
			say_localized("I cannot carry more than one rock, they're heavy.")
		return
			
	match obj.name:
		"MainSwitch":
			if $PositioningNode/NavigationRegion2D/RoomElements/TeleporterFunctional.is_in_scene:
				say_localized("I don't want to turn the teleporter off. I'm happy it's working.")
			else:
				# Broken teleporter is in scene.
				# Why not just make this a red herring ? :-)
				say_localized("I'm not going to turn it off and on again. From experience I can tell this never works in real life. It's not even worth trying. Just trust me.")
		
		"Toolbox":
			if $PositioningNode/NavigationRegion2D/RoomElements/Crank.is_in_scene:
				await say_localized("Let's see if we have something in here to fix the teleporter...what's that - a crank!?")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Crank, true)
			else:
				if $PositioningNode/NavigationRegion2D/RoomElements/TeleporterFunctional.is_in_scene:
					say_localized("I rather not carry spare parts with me, the teleporter is working just fine.")
				else:
					say_localized("I already have an all-purpose crank from that box. There's nothing else in there that would be useful.")
				
		"TeleporterFunctional":
			if get_room_memory("MOON_HAS_FIXED_TELEPORTER", "NO") == "YES":
				if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
					await say_localized("I'm done here. Time to head back to the space station and check what happened to my sandwich. The teleporter still has the source coordinates set so it should be a quick trip. Let's go!", true, true)
					play_fx("Teleport")
					go_to_room_in_other_level("SpaceStationFloor3", "SpaceStationTeleporterRoom")
				else:
					say_localized("I better don't touch it until I have found that Cosmo-Blue sandwich.")
			else:
				if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
					await say_localized("The sandwich is in the crew's galley on E-17. Let's go back there! Activation!", true, true)
					$Hum.stop()
					play_fx("TurnOff")
					say_localized("Oops. It just made a strange sound and went dark. I'm trapped on moon. Awesome.", true, true)
					active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterBroken
					$PositioningNode/NavigationRegion2D/RoomElements/TeleporterFunctional.set_is_in_scene(false)
					$PositioningNode/NavigationRegion2D/RoomElements/TeleporterBroken.set_is_in_scene(true)
					# Allow player to find crank in toolbox
					$PositioningNode/NavigationRegion2D/RoomElements/Crank.set_is_in_scene(true)
				else:
					say_localized("Let me first get my sandwich and then I can beam myself back.")
			
		"TeleporterBroken" : 
			say_localized("It's broken. This ain't taking me nowhere. Will I ever make it back to my home?")
			
		_:
			super(obj)
