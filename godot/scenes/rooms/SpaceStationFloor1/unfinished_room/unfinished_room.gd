
extends Room

class_name UnfinishedRoom

func on_after_memory_updated() -> void:
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		set_room_memory("SKIP_INTRO", "YES")
		say_localized("This room has been repurposed four times on paper and zero times in reality. It’s basically E-17's promise graveyard. Estimated Completion: 'Soon™'. Translation: never.")
