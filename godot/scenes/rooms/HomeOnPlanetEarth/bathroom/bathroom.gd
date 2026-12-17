extends Room

class_name Bathroom

var is_pooping : bool = false

func _ready() -> void:
	super()

	
func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"Sink":
			if get_global_memory("HAS_USED_TOILET") == "YES":
				play_fx("WashHands")
				say_localized("Scrub a dub dub, keepin’ away the grub...twenty seconds for me and all of the germs flee!")
				set_global_memory("HAS_WASHED_HANDS_AFTER_TOILET", "YES")
			else:
				say_localized("I don't need to wash my hands now.")
		
		"Towel":
			# Picking up towel makes table visible (where the towel is on).
			pickup(obj)
			$PositioningNode/NavigationRegion2D/RoomElements/BathroomTable.set_is_in_scene(true)
			say_localized("My travels are not quite interstellar, but I'm still going to space. A towel might come handy.")
			
		"Toilet":
			set_global_memory("HAS_USED_TOILET", "YES")
			say_localized("Excuse me for a moment while I'm going about my business.")
			context_menu.visible = false
			is_pooping = true
			play_fx("Peeing")
			$PositioningNode/NavigationRegion2D/RoomElements/PleaseBePatient.visible = true
			await get_tree().create_timer(5).timeout
			$PositioningNode/NavigationRegion2D/RoomElements/PleaseBePatient.visible = false
			context_menu.visible = true
			say_localized("Done. What a relief.")
			is_pooping = false
			
		"Shower":
			say_localized("I can shower later when I have taken care of the Cosmo-Blue sandwich.")
			
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Towel_Sink":
			say_localized("This doesn't need drying.")
			
		"Towel_Toilet":
			say_localized("Are you REALLY using your hand towels to clean the bowl?")
			
		"Towel_Shower":
			say_localized("I don't want to take a shower now.")
			
		_:
			super(inventory_item, on_room_object, action_id)

			
func _unhandled_input(event: InputEvent) -> void:
	if is_pooping:
		return
		
	super(event)
