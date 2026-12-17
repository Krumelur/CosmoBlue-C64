extends Control

## Routes desktop players to the loading screen and waits for input on the web.
func _ready() -> void:
	var os_name = OS.get_name().to_lower()
	GodotLogger.info("OS", os_name)
	# Web export requires user input to play music or sound so we need this dummy screen.
	if os_name != "web":
		get_tree().change_scene_to_file.call_deferred("res://scenes/LoadScreen/load_screen.tscn")
	

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mouse_click"):
		Transition.transition()
		await Transition.on_transition_finished
		get_tree().change_scene_to_file("res://scenes/LoadScreen/load_screen.tscn")
