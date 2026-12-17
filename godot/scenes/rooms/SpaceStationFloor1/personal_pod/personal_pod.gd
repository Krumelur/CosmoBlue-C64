
extends Room

class_name PersonalPod

func on_after_memory_updated() -> void:
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		set_room_memory("SKIP_INTRO", "YES")
		say_localized("My quarters. Compact, functional, and slightly claustrophobic. At least I don't have to stay in the crew's dormitory one level up.")


	
func interact_room_object(obj: RoomObject) -> void:
	match obj.name:
		"Chair":
			say_localized("If I had a book, I would sit down and read. This is my space and nobody is going to disturb me in here.")
			
		"Xorox":
			say_localized("I don't need a third hand.")
			

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	if on_room_object == $PositioningNode/NavigationRegion2D/RoomElements/Xorox:
		if inventory_item.name.begins_with("ChuckThePlant"):
			if get_room_memory("HAS_CLONED_CHUCK", "NO") == "NO":
				set_room_memory("HAS_CLONED_CHUCK", "YES")
				say_localized("Alright, Chuck. This feels...wrong, but desperate times call for desperate measures. You’re tough. You can handle this, right? And hello, Chuck 2!")
				play_fx("Clone")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/ChuckThePlant3, true)
			else:
				say_localized("Another Chuck? Two are enough!")
			return
		else:
			say_localized("Rather not. One is enough.")
			return
	
	match action_id:
		"UninterestingMagazine_Chair":
			say_localized("Relax here and read a retro magazine? Sounds intriguing but reading this magazine can wait.")
		
		"RetroMagazine_Chair":
			say_multiple_localized(
				[
					"Let's have a break. There's always time to read some retro magazines.",
					"So what do we have here...aha...oh, interesting. I see. What? Okay. KINAMO made Household devices?",
					"I thought they only made games. What's that? They discuss the infamous KINAMO cheat code...",
					"I always wanted to know this cheat code everybody's going on about!",
					"KinamoChatCode",
					"FriendsCheated"
				])
			set_global_memory("READ_ABOUT_KINAMO_CHEAT_CODE", "YES")

		"RetroMagazine_Table":
			say_localized("I rather keep it and read it later.")
		
		_:
			super(inventory_item, on_room_object, action_id)			
