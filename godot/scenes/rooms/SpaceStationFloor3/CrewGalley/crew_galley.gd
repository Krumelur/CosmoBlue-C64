extends Room

class_name CrewGalleyRoom

func on_after_memory_updated() -> void:
	say_room_introduction("The Crew Galley. The final frontier. This is where it all comes to an end.")

## Keep the sealed exit available as an inventory target when checking room_object.
func is_navigation_door(room_object : RoomObject) -> bool:
	return room_object.name != "DoorToMainAisleFloor3" and super(room_object)


## Describe the sealed exit when inspecting obj.
func inspect_room_object(obj : RoomObject) -> void:
	if obj.name == "DoorToMainAisleFloor3":
		say_localized("Fantastic - the door is locked. The glitch lasted just long enough to let me in and then reality snapped back. Retro-glitch research clearly has some gaps.", true, true)
	else:
		super(obj)


func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"DoorToMainAisleFloor3":
			say_localized("I cannot open the door with my hands!")
			
		"StorageShelfWithPhone":
			$PositioningNode/NavigationRegion2D/RoomElements/StorageShelfWithPhone.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/StorageShelf.set_is_in_scene(true)
			active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/StorageShelf
			pickup($PositioningNode/NavigationRegion2D/RoomElements/FlipPhone)
			
		"Cabinet":
			if $PositioningNode/NavigationRegion2D/RoomElements/Manual.is_in_scene:
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Manual)
				say_localized("I found a maintenance and configuration manual for the Olivitto Model 7000 CPU. Pages full of circuit diagrams, settings etc.")
			else:
				say_localized("Nothing else in here that helps me with my sandwich challenge.")
		
		"CoffeeMachine":
			if context_menu.has_inventory_item("Manual"):
				say_localized("Instead of making coffee I should go and check if the manual I found can help me get my sandwich.")
			else:
				say_localized("Coffee can wait. Once I have my sandwich safely back home, then we celebrate with a cup.")
			
		"CoffeeBeans1" :
			say_localized("This beans container slots into the top of the Olivitto, which then opens it automatically. The installed container is nearly full so no need to replace it.")
			
		"CoffeeBeans2" :
			say_localized("This beans container slots into the top of the Olivitto, which then opens it automatically. The installed container is nearly full so no need to replace it.")
			
		"RadioactiveWaste":
			say_localized("Great. My sandwich is in a HazMat barrel. Completely sealed, made to resist forces I don’t even want to think about. No chance of opening it myself. I'll still take it with me. It's my sandwich after all!")
			pickup($PositioningNode/NavigationRegion2D/RoomElements/IconRadioactiveWaste)
			$PositioningNode/NavigationRegion2D/RoomElements/RadioactiveWaste.set_is_in_scene(false)
			set_room_memory("HAS_CHECKED_RADIOACTIVE_WASTE", "YES")
		
		"CoffeeMachineLidOpenGrinderDisabled":
			say_localized("I don't need to clear out the bean intake buffer. At least not yet.")
			
		"CoffeeMachineLidOpenGrinderDisabledHazMat":
			var eject_counter = int(get_room_memory("INTAKE_EJECT_COUNTER", "0"))

			if eject_counter == 0:
				play_fx("Click")
				say_localized("I press the button to eject the intake buffer contents. The Olivitto grunts, sputters...and then does absolutely nothing.")
			elif eject_counter == 1:
				play_fx("Click")
				say_localized("I press it again. The machine makes a strange...noise. Hard to tell if that’s good or bad.")
			elif eject_counter == 2:
				play_fx("Click")
				play_fx("Eject")
				say_localized("Okay...last try. Push the button...the machine coughs, wheezes - then something shoots out of the buffer exhaust. My sandwich! VICTORY!")
				var sandwich_node = $PositioningNode/NavigationRegion2D/RoomElements/Sandwich
				sandwich_node.set_is_in_scene(true)

				var original_pos = sandwich_node.position
				# Start 30 pixels above the real position
				sandwich_node.position = Vector2(original_pos.x, original_pos.y - 40)
				# Tween it down to the original position
				var sandwich_tween = create_tween()
				sandwich_tween.tween_property(sandwich_node, "position:y", original_pos.y, 0.8)
				await sandwich_tween.finished
				update_navigation_polygon()
			else:
				say_localized("I have my sandwich back already!")
				return

			eject_counter += 1
			set_room_memory("INTAKE_EJECT_COUNTER", str(eject_counter))
			
		"Sandwich":
			pickup($PositioningNode/NavigationRegion2D/RoomElements/Sandwich)
			say_localized("Reunited at last. After all this, I deserve a peaceful shuttle ride home.")
			
		"PowerSupply":
			say_localized("It has no buttons to push.")
			
		"PowerSupplyDisabled":
			say_localized("It was easy to break but now I cannot fix it.")
			
		"CoffeeMachineLidOpenDark":
			say_localized("The machine went dark. There's nothing I can do now.")
			
		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
		if action_id.ends_with("_CoffeeMachineLidOpenDark"):
			say_localized("This machine won't do anything until the power supply gets fixed.")
			return
			
		match action_id:
			"FlipPhone_DoorToMainAisleFloor3":
				if $PositioningNode/NavigationRegion2D/RoomElements/PowerSupplyDisabled.is_in_scene:
					say_multiple_localized([
						"Alright...with the Olivitto down, I have a valid reason to call reception and use my Commander impression again.",
						"(ROBOT) ORBITAL STATION E-17 RECEPTION. COMMANDER, HOW MAY I ASSIST?",
						"Emergency protocol verification. The galley reports a critical equipment failure. Unlock the door immediately as per emergency procedure.",
						"(ROBOT) MALFUNCTION CONFIRMED. EMERGENCY PROTOCOL AUTHORIZED.",
						"(ROBOT) GALLEY DOOR UNLOCKED. THANK YOU FOR CONDUCTING THIS SYSTEMS CHECK, COMMANDER.",
						"Excellent. Everything is...'working as expected'. Time to leave."
					])
					await hud.status_text.output_completed
					play_fx("AutomaticDoorOpen")
					go_to_room_in_other_level("TheEnd", "Kitchen")
				else:
					say_multiple_localized([
						"I have an idea… I'll call the receptionist and try my Commander impression. It worked before - no reason it shouldn't work now.",
						"(ROBOT) ORBITAL STATION E-17 RECEPTION. COMMANDER, HOW MAY I ASSIST?",
						"I'm testing the station's systems. The crew galley is sealed as per weekend-lock protocol. Unlock the door in accordance with emergency procedure.",
						"(ROBOT) NEGATIVE. ALL GALLEY SYSTEMS REPORT NOMINAL FUNCTION. EMERGENCY PROTOCOL NOT APPLICABLE.",
						"(ROBOT) FOR YOUR SAFETY, THE DOOR REMAINS SEALED.",
						"Er...yes. Affirmative. Good work!",
						"...",
						"So much for that idea."
					])
					
			"Crank_PowerSupply":
				if not context_menu.has_inventory_item("Sandwich"):
					say_localized("If I jam the metal crank into the power supply it will almost certainly break. I really shouldn’t do that. Not right now, at least.")
				else:
					play_fx("Breakmetal")
					remove_inventory_item("Crank")
					say_localized("Alright...here goes nothing. I jam the crank into the power supply - and the fan seizes with a horrible screech. Great. It’s definitely broken now.")
					$PositioningNode/NavigationRegion2D/RoomElements/PowerSupply.set_is_in_scene(false)
					$PositioningNode/NavigationRegion2D/RoomElements/PowerSupplyDisabled.set_is_in_scene(true)
					
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabledHazMat.set_is_in_scene(false)
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenDark.set_is_in_scene(true)
					active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/PowerSupplyDisabled
				
			"Badge_CoffeeMachineLidOpenGrinderDisabledHazMat":
				say_localized("I show the machine my badge and ask it to return my sandwich but it won't comply.")
				
			"Clip_CoffeeMachineLidOpenGrinderDisabledHazMat":
				say_localized("Clippy, can you make the machine return my sandwich?")
				
			"Crank_CoffeeMachineLidOpenGrinderDisabledHazMat":
				say_localized("The machine does not see my heavy metal crank as a threat to itself. And it's right.")
			
			"Manual_CoffeeMachineLidOpenGrinderDisabledHazMat":
				say_localized("Unfortunately, the manual doesn't contain a section about retrieving smelly sandwiches from the machine.")
				
			"FlipPhone_CoffeeMachineLidOpenGrinderDisabledHazMat":
				say_localized("I'm taking a selfie of myself looking depressed because my sandwich is locked into an old coffee machine.")
				
			"FlipPhone_CoffeeMachine":
				say_localized("I could try and call the Olivitto support hotline but they've been out of business for years.")
			
			"FlipPhone_CoffeeMachineLidOpen":
				say_localized("I could try and call the Olivitto support hotline but they've been out of business for years.")
				
			"IconRadioactiveWaste_CoffeeMachineLidOpenGrinderDisabled":
				$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabled.set_is_in_scene(false)
				$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabledHazMat.set_is_in_scene(true)
				active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabledHazMat
				remove_inventory_item("IconRadioactiveWaste")
				play_fx("Pop")
				play_fx("OpenCan")
				say_multiple_localized([
					"The barrel slides perfectly into the Olivitto’s bean-hopper slot.",
					"A sharp screech echoes through the galley - it actually managed to crack the seal open!",
					"And the grinder stays silent. Excellent.",
					"But...where’s my sandwich? Did I really think this all the way through?"
				])
				
			"IconRadioactiveWaste_CoffeeMachine":
				say_multiple_localized([
					"Hmm...the diameter of the HazMat container matches the dimensions of the bean hopper.",
					"Funny thought: what if someone installed a barrel of radioactive waste into a coffee machine? Hahaha...",
					"Wait - could the Olivitto actually open a HazMat container? It is a sturdy, solid Italian brand after all.",
					"But even if it could, it would grind my sandwich into Cosmo-Blue powder instantly.",
					"So...better not."
				])
				set_room_memory("HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE", "YES")
				
			"IconRadioactiveWaste_CoffeeMachineLidOpen":
				say_multiple_localized([
					"Hmm...the diameter of the HazMat container matches the dimensions of the bean hopper.",
					"Funny thought: what if someone installed a barrel of radioactive waste into a coffee machine? Hahaha...",
					"Wait - could the Olivitto actually open a HazMat container? It is a sturdy, solid Italian brand after all.",
					"But even if it could, it would grind my sandwich into Cosmo-Blue powder instantly.",
					"So...better not."
				])
				set_room_memory("HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE", "YES")
				
			"Badge_RadioactiveWaste":
				say_localized("It's MY sandwich. I don't need to identify myself.")
				
			"Crank_RadioactiveWaste":
				say_localized("It’s securely sealed to withstand far more than I can force open.")
				
			"Clip_RadioactiveWaste":
				say_localized("Only MacGyver would be able to open this sealed container with a paperclip.")
				
			"Manual_CoffeeMachine":
				say_localized("The manual describes the internals. I actually need to see the internals to use it. There's an inspection lid on the machine, secured with plastic screws.")
				
			"Manual_CoffeeMachineLidOpenGrinderDisabled":
				say_localized("I have already modified the machine's settings.")
			
			"Crank_CoffeeMachine":
				say_localized("Beat the Olivitto with a metal crank? Nope. This is a peaceful game!")
				
			"Crank_CoffeeMachineLidOpen":
				say_localized("That crank is way to big to manage the tiny DIP switches.")
				
			"Clip_CoffeeMachine":
				say_localized("There's nothing here that would need to be clipped.")
				
			"Badge_CoffeeMachine":
				if context_menu.has_inventory_item("Manual"):
					play_fx("Pop")
					say_localized("The manual states that there's an inspection lid on the right hand side of the machine. Ah, yes. The badge is just strong enough to turn those plastic screws. The lid opens...and hello, a set of DIP switches!", true, true)
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachine.set_is_in_scene(false)
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpen.set_is_in_scene(true)
					active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpen
				else:
					say_localized("There is no reader for the badge on this machine.")
				
			"Badge_CoffeeMachineLidOpen":
				say_localized("The inspection lid is already open.", true, true)
				
			"Badge_CoffeeMachineLidOpenGrinderDisabled":
				say_localized("The inspection lid is already open and the grinder is disabled.", true, true)
				
			"Clip_CoffeeMachineLidOpenGrinderDisabled":
				say_localized("I've successfully disabled the grinder and I don't want to mess up the DIP switches now.", true, true)
				
			"Crank_CoffeeMachineLidOpenGrinderDisabled":
				say_localized("I swing the crank in front of the Olivitto but it seems unimpressed.")
				
			"FlipPhone_CoffeeMachineLidOpenGrinderDisabled":
				say_localized("I don't know the coffee machine's phone number. We're not that intimate yet.")
				
			"Manual_CoffeeMachineLidOpen":
				if get_room_memory("HAS_CHECKED_RADIOACTIVE_WASTE", "NO") == "YES" and get_room_memory("HAS_TRIED_SANDWICH_WITH_COFFEE_MACHINE", "NO") == "YES":
					say_localized("Let's see...here...this paragraph sounds interesting. It mentions the DIP switches and the grinder: 'To disable the Olivitto 7000 grinder, unlock the inspection lid and set switches 1, 4, and 256 to ON.' That’s the combination. Now I just need something small to flip them into place.")
					set_room_memory("KNOWS_DIP_SWITCH_COMBO", "YES")
				else:
					say_localized("The manual describes lots of procedures and settings. I'm not sure what exactly I should look for.")

			"Clip_CoffeeMachineLidOpen":
				if get_room_memory("KNOWS_DIP_SWITCH_COMBO", "NO") == "YES":
					say_multiple_localized([
						"Who said Clippy would be an annoying sidekick? He's perfect for these tiny switches.",
						"Grinder disabled. The Olivitto has dropped into maintenance mode.",
						"It shows a grinder warning and offers a new option: 'Purge Bean Intake'.",
						"In maintenance mode that clears the beans it has already pulled in for the next brew."
					])
					play_fx("Click")
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpen.set_is_in_scene(false)
					$PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabled.set_is_in_scene(true)
					active_room_object = $PositioningNode/NavigationRegion2D/RoomElements/CoffeeMachineLidOpenGrinderDisabled
				else:
					say_localized("Randomly setting the DIP switches won’t get me anywhere.")
							
			_ :
				super(inventory_item, on_room_object, action_id)
