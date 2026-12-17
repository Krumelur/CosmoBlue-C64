extends Room

class_name ChompChampVR

var player_wears_tin_foil_hat : bool

func on_after_memory_updated() -> void:
	player_wears_tin_foil_hat = get_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO")  == "YES"
	player.wear_tin_foil_hat(player_wears_tin_foil_hat)
	
	if player_wears_tin_foil_hat:
		say_room_introduction("This is the infamous Chomp Champ Arcade VR experience - a true classic in retro gaming!")
	else:
		var visit_counter := get_global_memory("VR_VISIT_COUNTER", "0") as int
		
		if visit_counter == 1:
			await say_localized("Déjà-vu, I've been here before. I'm beginning to have a real bad feeling about this.")
			# Take away the pixel because we're about to die.
			remove_inventory_item("Pixel")
			$PositioningNode/NavigationRegion2D/RoomElements/Pixel.set_is_in_scene(true)
			die("Lost in VR", "As you travel between the VR experiences, you begin to realize the truth: there is no way to exit. You're entirely immersed in this second reality with no connection to the outside. Perhaps you should have done better research before entering the PixelBridge. Next time, be more careful. For now, stay a while...stay forever. Retry or give up?", false)
		else:
			say_localized("This is the infamous Chomp Champ Arcade VR experience - a true classic in retro gaming!")
		
		visit_counter += 1
		set_global_memory("VR_VISIT_COUNTER", str(visit_counter))		
	
func _on_you_died_button_clicked(action : Global.ACTION_VERBS) -> void:
	if action == Global.ACTION_VERBS.RETRY:
		hud.hide_you_died_dialog()
		go_to_room("VRDeck")
	else:
		super(action)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"ExitButton":
			play_fx("Click")
			go_to_room("OrbitalInvadersVR")
			
		"Pixel":
			say_localized("Having years of experience with Deluxe Paint IIe, removing this pixel should be a breeze. Done!")
			pickup(obj)
			
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
		match action_id:
			_ :
				super(inventory_item, on_room_object, action_id)
