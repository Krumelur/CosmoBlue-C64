extends Room

class_name RecreationRoom

func pickup_uninteresting_magazine() -> void:
	remove_inventory_item("UninterestingMagazine")
	pickup($PositioningNode/NavigationRegion2D/RoomElements/UninterestingMagazine, true, false)

func on_after_memory_updated() -> void:
	hud.show_menu_background(true)
	context_menu.show_menu()
	say_room_introduction("This is where the crew often hangs out if they're waiting for departure to the next party.")
	

func player_arrived(at_object : RoomObject) -> void:
	if at_object and at_object.name == "DoorToMainAisleFloor2" and context_menu.has_inventory_item("UninterestingMagazine"):
		await say_localized("Let me return this magazine before I leave. Others may want to read it.")
		remove_inventory_item("UninterestingMagazine")
		
	super(at_object)

func interact_room_object(obj: RoomObject) -> void:
	match obj.name:
		"Chair1":
			say_localized("A comfortable chair. Still: If I had something interesting to read I would prefer doing so in my own private cabin.")
			
		"Chair2":
			say_localized("A comfortable chair. Still: If I had something interesting to read I would prefer doing so in my own private cabin.")
			
		"Arcade":
			await say_localized("It's the 'Space WreX Mars Lander' simulator! Let's play!")
			go_to_room("LunarLander")
			
		"GalacticGlide":
			say_localized("I would need an opponent.")
			
		"Bookshelf":
			# Get the number of times the bookshelf has been checked
			var books_checked = int(get_room_memory("BOOKS_CHECKED", "0"))
			
			# Interact based on how many times it's been checked
			match books_checked:
				0:
					say_localized("Hey, a classic issue of Byte Buzz! I remember when this magazine was the authority on everything from new hardware to coding tips. They had such a cult following back then.")
					set_room_memory("BOOKS_CHECKED", str(books_checked + 1))
					pickup_uninteresting_magazine()
				1:
					say_localized("An old copy of Electronic Realms. These covers were legendary! Half the thrill was flipping through to see what new game or tech was coming next.")
					set_room_memory("BOOKS_CHECKED", str(books_checked + 1))
					pickup_uninteresting_magazine()
				2:
					say_localized("A Digital Heroes magazine! This one covered all the big names in gaming back in the day. They’d feature developers and even share little hacks for getting through impossible levels.")
					set_room_memory("BOOKS_CHECKED", str(books_checked + 1))
					pickup_uninteresting_magazine()
				3:
					say_localized("A vintage Compute Monthly! They were the first to dive into tech reviews and DIY projects. Every issue came with code snippets you could type out yourself.")
					set_room_memory("BOOKS_CHECKED", str(books_checked + 1))
					pickup_uninteresting_magazine()
				4:
					say_localized("Whoa, this is a rare Retro Gamer issue with a feature on 'Kinamo'! Talks about the company’s humble beginnings when all they made were games. This is a treasure!")
					pickup($PositioningNode/NavigationRegion2D/RoomElements/RetroMagazine, true)
					set_room_memory("BOOKS_CHECKED", str(books_checked + 1))
					remove_inventory_item("UninterestingMagazine")
				_:
					say_localized("I've already gone through the magazines. That Retro Gamer issue on Kinamo was the best find here.")
		_ : 
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	if action_id.begins_with("UninterestingMagazine_Chair"):
		say_localized("I'm always up for reading some good stories but this one isn't ineteresting enough to delay my quest for the Cosmo-Blue sandwich.")
		return
		
	if action_id.begins_with("RetroMagazine_Chair"):
		say_localized("Agreed, I have to read this as soon as possible. But maybe I should find a place where I can be undisturbed?")
		return
		
	match action_id:
		"" :
			say_localized("I'm really eager to read the story of Kinamo but I should find a place where I can be undisturbed.")	
		_:
			super(inventory_item, on_room_object, action_id)
