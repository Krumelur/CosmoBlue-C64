extends Control

@onready var text_label: Label = $Border/ScreenMargin/Screen/TextMargin/TextStack/Text

var full_text: String

var cursor_char: String = "_"
var char_delay: float = 0.15
var cursor_blink_delay: float = 0.7

var visible_text: String = ""
var typing_done: bool = false

var quit : bool = false

func _ready() -> void:
	full_text = text_label.text
	visible_text = ""
	text_label.text = ""
	await _output_all_lines()
	typing_done = true

func _output_all_lines() -> void:
	var lines: Array = full_text.split("\n")

	for raw_line_obj in lines:
		if quit:
			go_to_main_menu()
			return
			
		var raw_line: String = str(raw_line_obj)
		var line: String = raw_line
		var mode: String = "IMM"      # default: immediate
		var delay: float = 0.0        # default: no extra delay

		# Parse optional control token: ###MODE[;delay]###
		if raw_line.begins_with("###"):
			var token_end: int = raw_line.find("###", 3)
			if token_end == -1:
				line = raw_line
			else:
				var token_str: String = raw_line.substr(3, token_end - 3)
				line = raw_line.substr(token_end + 3)

				var parts: Array = token_str.split(";", false)
				if parts.size() >= 1:
					var mode_id: String = str(parts[0])
					if mode_id == "IMM":
						mode = "IMM"
					elif mode_id == "ANI":
						mode = "ANI"
					else:
						mode = "IMM"

				if parts.size() >= 2:
					var delay_text: String = str(parts[1])
					if not delay_text.is_empty():
						delay = float(delay_text)
		else:
			mode = "IMM"
			line = raw_line

		# Output line according to mode
		if mode == "IMM":
			visible_text += line + "
"
			text_label.text = visible_text + cursor_char
		else:
			for c in line:
				if quit:
					go_to_main_menu()
					return
				visible_text += c
				text_label.text = visible_text + cursor_char
				await get_tree().create_timer(char_delay).timeout
			visible_text += "\n"
			text_label.text = visible_text + cursor_char

		# Optional per-line delay before next line
		if delay > 0.0:
			await get_tree().create_timer(delay).timeout
			
		# Notify that this line is done (line without token)
		output_finished(line)

func go_to_main_menu() -> void:
	Transition.transition()
	await Transition.on_transition_finished
	get_tree().change_scene_to_file("res://scenes/Intro/intro.tscn")
	
func output_finished(line_text: String) -> void:
	if line_text.contains("SEARCHING"):
		$FX_1541.play()
	elif line_text == "RUN":
		go_to_main_menu()
		
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mouse_click"):
		quit = true
