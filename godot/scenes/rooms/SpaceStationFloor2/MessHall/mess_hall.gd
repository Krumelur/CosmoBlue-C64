extends Room

class_name MessHall

var snacks = [
	"Moon Bites™: Lunar-inspired crunch with a tangy cheese dusting.",
	"Kinamo Bars: The only snack with patented anti-gravity caramel and a vacuum-sealed chocolate layer.",
	"Nebula Noodles (Instant Edition): Just add water - or tears of frustration - and enjoy a steaming bowl of space-grade ramen.",
	"Stellar Sticks: Salty pretzel rods fortified with ‘essential cosmic minerals’ (whatever that means).",
	"Quasar Crunchies: Sweet, spicy, and slightly radioactive. Handle with care!",
	"Plasma Puffs: Crispy, spicy, and guaranteed to ignite your taste buds (literally).",
	"Zero-Gummies™: Your soft and stretchy zero-gravity snack. Warning: For consumption in the vacuum of space only! Hardens on contact with air!"
]

func on_after_memory_updated() -> void:
	pass

func interact_room_object(obj : RoomObject) -> void:
	if obj.name.begins_with("BunkBed"):
		say_localized("Prio 1: Save the station. Prio 2: Sleep.")
		return
		
	match obj.name:
		"Fridge":
			if context_menu.has_inventory_item("Icicle"):
				say_localized("I'm already carrying an icicle with me and I don't have a freezer in my inventory.")
			else:
				play_fx("BreakIcicle")
				say_localized("Crack - that's a lovely icicle we have here.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Icicle, true)
				set_global_memory("ICICLE_MELT_COUNT", "3")
				
		"VendingMachine" :
			if not $"PositioningNode/NavigationRegion2D/RoomElements/Zero-Gummies".is_in_scene:
				say_localized("I have already taken the Zero-Gummies.")
			else:
				var snack_index : int = get_room_memory("SNACK_INDEX", "0") as int
				
				if snack_index < len(snacks) - 1:
					play_fx("Click")
					say_localized(Global.localize(snacks[snack_index]) + " - " + Global.localize("Delicious, but I'm not hungry right now."))
					snack_index += 1
				else:
					snack_index = len(snacks) - 1
					play_fx("VendingMachine")
					say_localized(Global.localize(snacks[snack_index]) + " - " + Global.localize("That sounds like a good dessert. Let me get one of these."))
					pickup($"PositioningNode/NavigationRegion2D/RoomElements/Zero-Gummies")
			
				set_room_memory("SNACK_INDEX", str(snack_index))
			
		"SpaceColaDispenser":
			say_localized("I’m not touching this with my bare hands. It may be zero-most-of-anything, but it’s highly acidic.")
			
		_:
			super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"RetroMagazine_Fridge":
			say_localized("Retro games are already super cool. I don't need to chill it.")
			
		"EmptyGlass_SpaceColaDispenser":
			play_fx("FillGlass")
			say_localized("Bubbly.")
			remove_inventory_item("EmptyGlass")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/GlassOfSpaceCola, true)
			
		_:
			super(inventory_item, on_room_object, action_id)
