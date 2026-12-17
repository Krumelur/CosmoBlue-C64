extends Room

class_name MoonPartyArea

func on_after_memory_updated() -> void:
	say_room_introduction("This is where we partied. I remember Claude saying he would have a 'special treat' for us.")
	if $PositioningNode/NavigationRegion2D/RoomElements/DjBotFixed.is_in_scene:
		$DjBeats.play()

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		"Crank_Crystals":
			say_localized("I hit the crystals but they are super solid. Not a single crack.")
			
		# Player can either have an empty glass of space cola from the space station
		# or they filled it already there in the mess hall.
		"GlassOfSpaceCola_SpaceColaDispenser":
			say_localized("It's already filled with Space Cola.")
			
		"EmptyGlass_SpaceColaDispenser":
			play_fx("FillGlass")
			say_localized("I'm pouring some Space Cola into the glass. Bubbly.")
			remove_inventory_item("EmptyGlass")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/GlassOfSpaceCola, true)
			
		"Crank_DjBot":
			say_localized("The bot kindly rejects my attempt to insert the crank into any of its connectors.")
		
		"Crank_DjBotFixed":
			say_localized("I rather not stick any conductive things into an active robot.")
			
		"Uniform_DjBot":
			if get_global_memory("MOON_DJ_STATUS", "DISABLED") == "HAS_TRIED_TO_PLAY_MUSIC":
				context_menu.remove_inventory_item("Uniform")
				$PositioningNode/NavigationRegion2D/RoomElements/DjBot.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/DjBotFixed.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/DjBotFixed
				await say_localized("The standard procedure for fixing bad TV reception has always been either a solid smack or some creative antenna adjustment. I’ll dismiss the uniform and attach the coat hanger to the bot’s AstraLink port instead. Signal strength jumps to 'stable-ish'.")
				play_fx("Pop")
				$DjBeats.play()
				say_localized("The D.J. is pumping out disco beats and the moon crystals' reflections are giving the dance floor a true disco vibe. The walls start shaking, but moon's not quite quaking.")
				set_global_memory("MOON_DJ_STATUS", "ENABLED_LOW_VOLUME")
			else:
				say_localized("Why would I do that?", true, true)
				
			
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
		"Speaker1":
			if $PositioningNode/NavigationRegion2D/RoomElements/DjBotFixed.is_in_scene:
				say_localized("The speaker is blasting. I can feel it vibrate.")
			else:
				say_localized("The speaker is silent. I cannot see any buttons to press.")
				
		"Speaker2":
			if $PositioningNode/NavigationRegion2D/RoomElements/DjBotFixed.is_in_scene:
				if get_global_memory("MOON_DJ_STATUS", "DISABLED") == "ENABLED_MAX_VOLUME":
					say_localized("The volume knob is already at '11'. That's the physically loudest setting in the known universe.", true, true)
				else:
					if get_global_memory("MOON_FOUND_CRATER_CRACK", "NO") == "YES":
						await say_localized("Let me give this volume knob a spin. It is currently set to '10' but I can move it a nudge further to '11'!", true, true)
						$DjBeats.volume_linear *= 2.5 
						var main_node = $PositioningNode
						var shake_tween = create_tween()
						var original_pos = main_node.position
						shake_tween.tween_property(main_node, "position:x", main_node.position.x - 10, 0.03)
						shake_tween.tween_property(main_node, "position:x", main_node.position.x + 10, 0.03)
						shake_tween.set_loops(10)
						shake_tween.chain().tween_property(main_node, "position", original_pos, 0.03)
						await shake_tween.finished
						$DjBeats.volume_linear /= 2.5
						say_localized("Wow! This is loud! At this volume, even AC/DC would file a noise complaint. I could feel the ground move!")
						set_global_memory("MOON_DJ_STATUS", "ENABLED_MAX_VOLUME")
					else:
						say_localized("It’s loud enough. The knob’s on '10'. It does go to '11', but last time someone tried, Moon needed realignment.", true, true)
			else:
				say_localized("The speaker is silent. It seems to be connected to the other speaker. There are some control knobs but turning them has no effect.")
				
		"DjBot":
			if get_global_memory("MOON_FOUND_CRATER_CRACK", "NO") == "YES":
				play_fx("Whitenoise")
				say_multiple_localized([
					"Maybe the D.J.'s beats will crack open that crater in the secret cave?",
					"Hmm...all I can hear from the speakers is white noise.",
					"Unless that’s a new intergalectro track, the bot's AstraLink antenna must be out of whack and failing to receive the music stream."
				])
				set_global_memory("MOON_DJ_STATUS", "HAS_TRIED_TO_PLAY_MUSIC")
			else:
				say_localized("The party yesterday was enough. I'm not in the mood for music right now.")
			
		"DjBotFixed":
			say_localized("The D.J. is on fire - not literally, thankfully, given this game’s track record. I’m not stopping it now.")
			
		"SpaceColaDispenser":
			say_localized("I'm not thirsty. And even if I were I'd only drink this stuff if I was about to die due to dehydration.")
		
		"Crystals":
			say_localized("A spiky lunar crystal. Careful - you should really keep an eye on it. Someone once did, quite literally.")
			
		_:
			super(obj)
