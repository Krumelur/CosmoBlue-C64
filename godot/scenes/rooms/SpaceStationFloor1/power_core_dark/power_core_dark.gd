extends Room

class_name PowerCoreDark

var try_counter : int = 0

func on_after_memory_updated() -> void:
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		set_room_memory("SKIP_INTRO", "YES")
		say_localized("What now? Why are the lights off? And this time I don't even carry a piece of wire with me!")


func desperately_try_something() -> void:
	try_counter += 1
	match try_counter:
		1:
			say_localized("It’s so dark… I can barely see anything. I need to figure this out!")
		2:
			say_localized("Why are the controls not responding? This is getting bad...")
		3:
			say_localized("The lights are fading, and it’s getting colder. I don’t feel so good…")
			die("Powerless Decision - You are dead.", "In hindsight, removing the station’s only power source wasn’t the brightest idea - especially in a dark, freezing environment aka 'space'. As the lights fade and oxygen levels are dropping, one thought lingers: 'Did You turn off the stove?' Retry or give up?")

func interact_room_object(obj: RoomObject) -> void:
	desperately_try_something()

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	desperately_try_something()
