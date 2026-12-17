extends Room

class_name OribtalInvadersVR
var player_wears_tin_foil_hat : bool

func on_after_memory_updated() -> void:
	say_localized("Wow, look at these pixels of the Orbital Invaders™ VR experience. Truly impressive craftmanship! I can't believe I'm IN the game! Technology can be like magic. But how to get OUT of this VR world?")
	player_wears_tin_foil_hat = get_global_memory("PLAYER_WEARS_TIN_FOIL_HAT", "NO")  == "YES"
	player.wear_tin_foil_hat(player_wears_tin_foil_hat)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"ExitButton":
			if player_wears_tin_foil_hat:
				play_fx("Click")
				go_to_room("VRDeck")
			else:
				play_fx("Click")
				go_to_room("ChompChampVR")
		
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
		match action_id:
			_ :
				super(inventory_item, on_room_object, action_id)
