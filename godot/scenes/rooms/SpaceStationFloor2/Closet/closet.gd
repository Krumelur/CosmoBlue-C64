extends Room

class_name Closet

func on_after_memory_updated() -> void:
	say_room_introduction("This closet is the station's junk room. If something is useless, it'll be in here.")
	

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Cabinet":
			say_localized("Nada.")
			
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		_:
			super(inventory_item, on_room_object, action_id)
