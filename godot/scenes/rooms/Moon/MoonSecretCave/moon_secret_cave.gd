extends Room

class_name MoonSecretCave

var rock_crater_inactive_regex := RegEx.new()
var rock_crater_active_regex := RegEx.new()

func _ready() -> void:
	super()
	rock_crater_inactive_regex.compile(r"(?i)^Rock.*_CraterInactive$")
	rock_crater_active_regex.compile(r"(?i)^Rock.*_CraterActive$")

func on_after_memory_updated() -> void:
	say_room_introduction("A crater - luckily inactive and not spitting lava at me.")
	$Blur.visible = get_global_memory("MOON_SAUNA_BLUR_ENABLED", "NO") == "YES"
	
	# If we have not yet built the sauna oven, the state of the DJ playing music decides whether the crater
	# is inactive or active.
	if not $PositioningNode/NavigationRegion2D/RoomElements/CraterFilled.is_in_scene:
		if get_global_memory("MOON_DJ_STATUS", "DISABLED") == "ENABLED_MAX_VOLUME":
			$PositioningNode/NavigationRegion2D/RoomElements/CraterInactive.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/CraterActive.set_is_in_scene(true)
		else:
			$PositioningNode/NavigationRegion2D/RoomElements/CraterInactive.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/CraterActive.set_is_in_scene(false)

func inspect_room_object(obj : RoomObject) -> void:
	# When inspecing inactive crater with DJ playing music at low volume, give a hint.
	if obj and obj.name == "CraterInactive" and get_global_memory("MOON_DJ_STATUS", "DISABLED") == "ENABLED_LOW_VOLUME":
		say_localized("The crater is shaking ever so slighty caused by the bass of the disco beats. Is it smoking more than it did before? I'm not sure.")
		return
		
	super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	if rock_crater_inactive_regex.search(action_id):
		say_localized("I could drop this rock into the crater. But why would I?")
		return
		
	# Let player add rocks into the crater.
	# If four rocks are in, remove crater and replace with filled crater object.
	if rock_crater_active_regex.search(action_id):
		context_menu.remove_inventory_item(inventory_item.name)
		var num_rocks := int(get_room_memory("SAUNA_ROCKS", "0"))
		
		num_rocks += 1
		set_room_memory("SAUNA_ROCKS", str(num_rocks))
		
		if num_rocks == 1:
			play_fx("Pop")
			say_localized("There's now one rock in the crater. It's reducing the hot fumes.")
		elif num_rocks == 2 :
			play_fx("Pop")
			say_localized("I put the rock into the crater and now there are two rocks in there. They're heating up pretty quickly.")
		elif num_rocks == 3 :
			play_fx("Pop")
			say_localized("Three rocks. The crater is beginning to fill up. And it's getting hotter.")
		elif num_rocks == 4 :
			play_fx("Pop")
			say_localized("Look what I built! A sauna-oven-crater filled with super hot moon rocks. This rocks (drum roll)!")
			$PositioningNode/NavigationRegion2D/RoomElements/CraterActive.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/CraterFilled.set_is_in_scene(true)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/CraterFilled
		return
		
	match action_id:
		"Crank_CraterInactive":
			if get_global_memory("MOON_DJ_STATUS", "DISABLED") == "ENABLED_LOW_VOLUME":
				say_localized("Even with the assistance of the music-induced shaking of the ground I still cannot apply enough force to widen the crack at the bottom of the crater.")
			else:
				say_localized("There's some warm gas coming out of a tiny crack at the bottom. Let's try an widen it a bit. HMMPF! No way. I will need something way stronger. An earthquake could help - or, rather a moonquake.")
				set_global_memory("MOON_FOUND_CRATER_CRACK", "YES")
				
		"Clip_CraterInactive":
			say_multiple_localized([
				"CLIPPY, I sacrifice you to the crater. Not destruction, just a ritual procedure. Let this unlock the path to my sandwich!",
				"It does not work."
			])
			
		"Crank_CraterActive":
			say_localized("The crater is already exhausting hot gases thanks to the bass of the music. No need to poke it any further.")
			
		"Fungus_CraterInactive":
			say_localized("Cooking a psycho-active fungus soup? Delicious. Just pointless without heat.")
			
		"Fungus_CraterActive":
			say_localized("Heat the fungus? This could be a good idea but I need to think about this a bit more.")
		
		"Fungus_CraterFilled":
			play_fx("Pop")
			say_localized("I placed the fungus onto the hot stones and I can start to smell it's typical aroma. I'm feeling a bit light headed and I want to party! Yuck!")
			context_menu.remove_inventory_item("Fungus")
			set_room_memory("FUNGUS_IS_ON_CRATER", "YES")
			
		"EmptyGlass_CraterInactive":
			say_localized("An empty glass and a crater. Intriguing but what exactly is the point here?")
			
		"EmptyGlass_CraterActive":
			say_localized("An empty glass and a crater. Intriguing but what exactly is the point here?")
		
		"EmptyGlass_CraterFilled":
			say_localized("Dear audience, look at me pouring this invisible liquid from my empty glass. You won't believe what will happen next! ABSOLUTELY NOTHING!")
			
		"GlassOfSpaceCola_CraterInactive":
			play_fx("Dripping")
			say_localized("I pour the Space Cola into the crater. Nothing happens.")
			remove_inventory_item("GlassOfSpaceCola")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/EmptyGlass, true)
			
		"GlassOfSpaceCola_CraterActive":
			play_fx("Sizzle")
			say_localized("I pour the Space Cola into the crater. A small cloud of sweet, sticky fumes evaporates. There seems to be a tiny crack at the bottom of the crater where hot gas is escaping.")
			set_global_memory("MOON_FOUND_CRATER_CRACK", "YES")
			remove_inventory_item("GlassOfSpaceCola")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/EmptyGlass, true)
			
		"GlassOfSpaceCola_CraterFilled":
			if get_room_memory("FUNGUS_IS_ON_CRATER", "NO") == "YES":
				say_localized("I'm pouring the acidic Space Cola over the glowing rocks. It's dissolving the fungus. A sweet, sticky cloud erupts, the legendary High Moon scent is spreading across the cave.")
				context_menu.remove_inventory_item("GlassOfSpaceCola")
				$Blur.visible = true
				set_global_memory("MOON_SAUNA_BLUR_ENABLED", "YES")
			else:
				say_localized("Use Space Cola to create a steam infusion? Great idea! But it would be better with some aroma.")
			
		"FrozenTowel_CraterFilled":
			say_localized("I don't want to extinguish the crater. The Lunolotl is enjoying it quite a bit.")
			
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
		"CraterInactive":
			if get_global_memory("MOON_DJ_STATUS", "DISABLED") == "ENABLED_LOW_VOLUME":
				say_localized("Even now that the bass is pumping and the floor is shaking I cannot do anything with my bare hands to break open that crack any further.")
			else:
				say_localized("Warm gas seeps through a tiny crack. I can stick my finger in there, but the rock is too solid to break open.")
				set_global_memory("MOON_FOUND_CRATER_CRACK", "YES")
			
		"CraterActive":
			say_localized("It's exhausting hot fumes. I don't want to put my hands in there now.")
			
		"CraterFilled":
			say_localized("The hot rocks in my selfmade sauna oven crater almost make it suitable as a BBQ.")
			
		"Fungus":
			say_localized("I'll take this one. Because...it is...so...beautiful. Yes. That's why.")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/Fungus)
			
		_:
			super(obj)
