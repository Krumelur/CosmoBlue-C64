extends Room

class_name MoonSecretCave2

var player_fed_lunolotl : bool = false

func on_after_memory_updated() -> void:
	say_room_introduction("What the heck is this creature? It sure looks like a Lunolotl.")
	$Blur.visible = get_global_memory("MOON_SAUNA_BLUR_ENABLED", "NO") == "YES"
	if $Blur.visible:
		if get_room_memory("HAS_EXPLAINED_HIGH_LUNOLOTL", "NO") == "NO":
			set_room_memory("HAS_EXPLAINED_HIGH_LUNOLOTL", "YES")
			say_localized("The steam has even extended into this room and the Lunolotl is high like a kite. After years of extinction, isolation, and darkness, it finally gets to experience something resembling joy.")
		$PositioningNode/NavigationRegion2D/RoomElements/Lunolotl.set_is_in_scene(false)
		$PositioningNode/NavigationRegion2D/RoomElements/LunolotlHigh.set_is_in_scene(true)
	else:
		$PositioningNode/NavigationRegion2D/RoomElements/Lunolotl.set_is_in_scene(true)
		$PositioningNode/NavigationRegion2D/RoomElements/LunolotlHigh.set_is_in_scene(false)
	
	update_navigation_polygon()

func _ready() -> void:
	super()
	
	var lunolotl = $PositioningNode/NavigationRegion2D/RoomElements/LunolotlHigh
	var lunolotl_tween = create_tween()
	lunolotl_tween.tween_property(lunolotl, "position:y", lunolotl.position.y - 10, 1.0).set_trans(Tween.TRANS_SINE)
	lunolotl_tween.tween_property(lunolotl, "position:y", lunolotl.position.y, 1.0).set_trans(Tween.TRANS_SINE)
	lunolotl_tween.set_loops()
	

func player_arrived(at_object : RoomObject) -> void:
	if at_object != null:
		if at_object.name == "DoorToMoonSecretCave1" and player_fed_lunolotl:
			say_localized("Strange. Why do I suddenly feel like I'm the main protagonist in a SIERRA adventure game?")
			die("Guru Meditation: You are stuck.", "As you try to leave the cave, the game engine throws an error and halts. Apparently you’ve fed a key item from your inventory to a Lunolotl. Without this item you will not be able to complete the game. Retry or give up?")
			return

	super(at_object)
	
	
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if inventory_item and on_room_object == $PositioningNode/NavigationRegion2D/RoomElements/Lunolotl:
		# Remove item from inventory but just hide. We don't want the changed inventory to be saved or the player would really be unable to complete the game!
		remove_inventory_item(inventory_item.name, true)
		say_localized("The Lunolotl snaps at the object, swallows it whole, and looks very pleased with itself.")
		# Leaving the room will let player die.
		player_fed_lunolotl = true
		return
		
	match action_id:
		"Crank_Puddle" :
			say_localized("The solid steel crank is freezing and my hands are firmly attached to it. I can feel the cold creeping up my arms. This is n...")
			die("Cryogenic Misconception: You are dead.", "As you reach for the hyper-frozen moon slush, physics objects loudly, but you decide to ignore it. Moments later your body temperature drops to a level generally reserved for superconductors. You stop and stare - not in awe, but in ice. Retry or give up?")
			
		"Towel_Puddle":
			say_localized("I always wanted to own a cool towel. Let me dip it into the hyper-frozen slush. The towel is now scientifically cold.")
			context_menu.remove_inventory_item("Towel")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/FrozenTowel)
			
		"FrozenTowel_Puddle":
			say_localized("I have already a cool towel.")
			
		_:
			super(inventory_item, on_room_object, action_id)

func interact_room_object(obj : RoomObject) -> void:
	if obj.name.begins_with("Fungus"):
		say_localized("No drugs for me, I guess.")
		return
		
	match obj.name:
		"Lunolotl":
			say_localized("I'm not touching this creature and will not go any closer. It looks prehistorically aggressive.")
			
		"LunolotlHigh":
			say_localized("The Lunolotl seems lightly affected by the fungus' psychy-active substances but that doesn't make him less dangerous. I'm better not touching it and will not go any closer.")
			
		"Puddle":
			say_localized("Mum always warned me about bad things happening when touching hyper-frozen moon slush with your bare hands. I'm sure she exaggerated.")
			die("Cryogenic Misconception: You are dead.", "As you reach for the hyper-frozen moon slush, physics objects loudly, but you decide to ignore it. Moments later your body temperature drops to a level generally reserved for superconductors. You stop and stare - not in awe, but in ice. Retry or give up?")
			return

		_:
			super(obj)
