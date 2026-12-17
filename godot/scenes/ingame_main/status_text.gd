extends Node2D

class_name StatusText

@onready var status_label = $StatusTextLabel

var should_animate_status_text : bool = false
var text_anim_delay_counter : float = 0

signal output_completed

# Queue of messages to display in sequence
var message_queue : Array[String] = []

# Whether we're in the middle of showing multiple messages
var showing_multiple : bool = false
var should_swallow_next_click : bool = false
var is_input_enabled : bool = false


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

	var stripped_text = status_label.text.replace(" ", "")
	if stripped_text.strip_edges() == "":
		return  # Nothing to animate

	if status_label.visible_characters < stripped_text.length():
		text_anim_delay_counter += delta

		var next_char = stripped_text[status_label.visible_characters]
		var anim_delay = 0.020
		if next_char == '.' or next_char == '!' or next_char == '?':
			anim_delay = 0.002

		if text_anim_delay_counter >= anim_delay:
			text_anim_delay_counter = 0
			status_label.visible_characters += 1

		if status_label.visible_characters >= stripped_text.length():
			status_label.visible_characters = -1
			should_animate_status_text = false
	

func enable_input(is_enabled : bool) -> void:
	is_input_enabled = is_enabled

func _input(event):
	# Only handle clicks if the label is visible
	if event.is_action_pressed("mouse_click") and visible:
		if not is_input_enabled:
			GodotLogger.info("Status text: Input not enabled. Ignoring input.")
			return
		
		# If text is still animating, skip to the end
		if should_animate_status_text:
			status_label.visible_characters = -1
			should_animate_status_text = false
			# If clicking while text is animating we always swallow the click event.
			Global.handle_event()
		else:
			# If the text is finished
			if showing_multiple:
				# Move on to the next queued message
				_show_next_in_queue(true)
				Global.handle_event()
			else:
				# Just a single message (or we've reached the end of multiple),
				# so the next click dismisses
				GodotLogger.info("Dismissing text")
				dismiss()
				if should_swallow_next_click:
					Global.handle_event()
				emit_signal(output_completed.get_name())
