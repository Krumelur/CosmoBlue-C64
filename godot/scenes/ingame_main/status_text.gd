extends Node2D

class_name StatusText

@onready var status_label = $StatusTextLabel
@onready var background : Panel = $StatusTextBackground

var should_animate_status_text : bool = false
var text_anim_delay_counter : float = 0

signal output_completed

# Queue of messages to display in sequence
var message_queue : Array[String] = []

# Whether we're in the middle of showing multiple messages
var showing_multiple : bool = false
var should_swallow_next_click : bool = false
var is_input_enabled : bool = false

# Typewriter timing (seconds).
const CHAR_DELAY : float = 0.020
const SENTENCE_PAUSE : float = 0.15


func _ready():
	visible = false
	is_input_enabled = true

func dismiss() -> void:
	status_label.text = ""
	visible = false
	should_animate_status_text = false
	status_label.visible_characters = -1
	text_anim_delay_counter = 0.0

func say(msg : String, animate : bool = true, swallow_next_click : bool = false) -> Signal:
	# Make sure we have a clean start. Particularly important if say() is called
	# again while a previous call is still animating.
	dismiss()
	should_swallow_next_click = swallow_next_click

	visible = true
	status_label.text = msg
	status_label.offset_top = status_label.offset_bottom - status_label.get_combined_minimum_size().y
	background.offset_top = status_label.offset_top
	background.offset_bottom = status_label.offset_bottom

	if animate:
		status_label.visible_characters = 0
		should_animate_status_text = true
	else:
		# Not animated -> show entire text immediately
		status_label.visible_characters = -1
		should_animate_status_text = false

	return output_completed

func say_multiple(messages: Array[String], animate: bool = true) -> void:
	# Store messages in queue
	message_queue = messages.duplicate(true)  # (optional) duplicate if you don't want to modify the original array
	showing_multiple = true

	# Start by showing the first message
	_show_next_in_queue(animate)

func _show_next_in_queue(animate: bool) -> void:
	if message_queue.size() > 0:
		var next_msg = message_queue.pop_front()
		if message_queue.size() > 0:
			next_msg += " [...]"
		say(next_msg, animate)
	else:
		# No more messages in the queue
		showing_multiple = false
		dismiss()
		emit_signal(output_completed.get_name())

func _process(delta):
	if not should_animate_status_text:
		return

	var total_chars : int = status_label.get_total_character_count()
	var text : String = status_label.text
	if status_label.visible_characters >= total_chars or text.strip_edges() == "":
		_finish_animation()
		return

	text_anim_delay_counter += delta
	var delay := _delay_before_next_char(text, status_label.visible_characters)
	while text_anim_delay_counter >= delay and status_label.visible_characters < total_chars:
		text_anim_delay_counter -= delay
		status_label.visible_characters += 1
		while status_label.visible_characters < total_chars \
				and text[status_label.visible_characters] in [" ", "\n"]:
			status_label.visible_characters += 1
		delay = _delay_before_next_char(text, status_label.visible_characters)

	if status_label.visible_characters >= total_chars:
		_finish_animation()

func _delay_before_next_char(text : String, next_index : int) -> float:
	var last_char_index := next_index - 1
	while last_char_index >= 0 and text[last_char_index] in [" ", "\n"]:
		last_char_index -= 1
	if last_char_index < 0 or last_char_index == next_index - 1:
		return CHAR_DELAY
	if text[last_char_index] in [".", "!", "?"]:
		return CHAR_DELAY + SENTENCE_PAUSE
	return CHAR_DELAY

func _finish_animation() -> void:
	status_label.visible_characters = -1
	should_animate_status_text = false
	text_anim_delay_counter = 0.0

func enable_input(is_enabled : bool) -> void:
	is_input_enabled = is_enabled

func advance() -> void:
	if should_animate_status_text:
		_finish_animation()
	elif showing_multiple:
		_show_next_in_queue(true)
	else:
		dismiss()
		output_completed.emit()

func _input(event):
	# Only handle clicks if the label is visible
	if event.is_action_pressed("mouse_click") and visible:
		if not is_input_enabled:
			GodotLogger.info("Status text: Input not enabled. Ignoring input.")
			return
		
		if should_animate_status_text or showing_multiple or should_swallow_next_click:
			Global.handle_event()
		advance()
