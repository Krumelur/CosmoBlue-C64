extends Room

class_name MoonStorageTunnel

func on_after_memory_updated() -> void:
	say_room_introduction("The crew keeps party supplies in here. And sandwiches.")

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Clip_Skeleton":
			say_localized("The clip is not strong enough to carve a bone out from the wall.", true, true)
			
		"EmptyGlass_Barrel":
			say_localized("I don't want to put any waste into this drinking glass.")
			
		"EmptyGlass_Barrel2":
			say_localized("I don't want to put any waste into this drinking glass. Even it's 'organic'.")
			
		"Crank_Skeleton":
			await say_localized("Can I use this piece of metal to remove a bone of the Lunolotl skeleton? Will I be famous? Will I discover the secret of Big Whoop? Stay tuned!", true, true)
			play_fx("CrumbleWall")
			$PositioningNode/NavigationRegion2D/RoomElements/DoorToMoonSecretCave1.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/Skeleton.set_is_in_scene(false)
			say_localized("Ooopsy. The bones crumbled and revealed a passage.")

		_:
			super(inventory_item, on_room_object, action_id)

## Records the discovery and shows the full note, including on repeat inspections.
func _read_note() -> void:
	set_global_memory("MOON_HAS_FOUND_NOTE", "YES")
	say_multiple_localized([
		"This is where I left my sandwich...but it’s gone.",
		"There’s a note on the table:",
		"'All forgotten personal belongings have been returned to Orbital Station E-17’s crew galley - including one suspiciously smelling sandwich.'",
		"Signed: The Event Crew.",
		"Oh no.",
		"That means the Cosmo-Blue is already back on the station and I literally walked past the galley!",
		"On the Moon it was just a smelly leftover.",
		"Orbital Station E-17 it's a sealed tin can full of vents and air recyclers.",
		"That’s exactly how the 2276 Cosmo-Blue Meltdown started!",
		"If I don’t get there before the systems spread that stench through the decks - or before the crew comes back - we’re in big trouble. And be 'we' I mean ME!",
		"I need to get back to the station. Now."
	])


func inspect_room_object(obj : RoomObject) -> void:
	if obj and obj.name == "Table":
		_read_note()
		return
		
	super(obj)

func interact_room_object(obj : RoomObject) -> void:
	if obj.name.begins_with("Fungus"):
		say_localized("No drugs for me, I guess.")
		return
		
	if obj.name.to_lower().begins_with("rock"):
		# Check if there is already a rock in inventory.
		if not context_menu.has_inventory_item("rock", true):
			pickup(obj)
		else:
			say_localized("I cannot carry more than one rock, they're heavy.")
		return
		
	match obj.name:
		"Barrel":
			say_localized("I don't want to deal with waste.")
			
		"Barrel2":
			say_localized("Even though it says 'Snacks' I don't fall for it. It's still waste.")
			
		"Trash1":
			say_localized("Nothing interesting in there.")
			
		"Table":
			if get_global_memory("MOON_HAS_FOUND_NOTE", "NO") == "YES":
				say_localized("I don't need the note. The Cosmo Blue is at the station. I better hurry to get back there.")
			else:
				_read_note()
			
		"Skeleton":
			say_localized("The bones of this Lunolotl are firmly embedded into the wall.")
		
		_:
			super(obj)
