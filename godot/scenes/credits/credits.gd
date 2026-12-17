extends CanvasLayer
class_name CreditsMarquee

@export_multiline var credits_text: String = """
Code: René
Art: René
Jerrick sprites: bluecarrot16 and AntumDeluge (CC BY 3.0)
Cozette: Ines and contributors (MIT)
Cyber Time: VEXED (CC BY 4.0)
1541 recording: Oliver Dorn (CC BY 4.0)
Special Thanks: You, the Player
"""

@export var scroll_speed: float = 60.0    # pixels per second
@export var loop: bool = false            # true = loop forever, false = auto-remove when done
@export var separator: String = "   •   " # used between former lines

@onready var bg: ColorRect = $RootControl/Bg
@onready var credits_label: Label = $RootControl/Bg/CreditsLabel

var _screen_width: float
var _text_width: float

func _ready() -> void:
	# Let mouse events fall through to the game
	$RootControl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$RootControl/Bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$RootControl/Bg/CreditsLabel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var single_line := credits_text.strip_edges().replace("\n", separator)
	credits_label.text = single_line
	await get_tree().process_frame

	var rect := get_viewport().get_visible_rect()
	_screen_width = rect.size.x

	# Make background span full width
	bg.size = Vector2(_screen_width, bg.size.y)

	# Measure text width
	_text_width = credits_label.get_minimum_size().x

	# Start just outside the right edge
	credits_label.position = Vector2(_screen_width, 0.0)

	set_process(true)


func _process(delta: float) -> void:
	credits_label.position.x -= scroll_speed * delta

	# When the text is fully off the left side
	if credits_label.position.x + _text_width < 0.0:
		if loop:
			# Restart from right edge
			credits_label.position.x = _screen_width
		else:
			queue_free()
