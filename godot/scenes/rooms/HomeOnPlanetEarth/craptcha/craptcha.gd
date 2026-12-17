extends Room

class_name Craptcha

var is_initializing : bool = false
var click_to_exit : bool = false
@onready var title : StatusText = $PositioningNode/NavigationRegion2D/RoomElements/TitleText

@onready var digit_node_1 : CraptchaDigit = $PositioningNode/NavigationRegion2D/RoomElements/CraptchaDigitsRoot/CraptchaDigit1
@onready var digit_node_2 : CraptchaDigit = $PositioningNode/NavigationRegion2D/RoomElements/CraptchaDigitsRoot/CraptchaDigit2
@onready var digit_node_3 : CraptchaDigit = $PositioningNode/NavigationRegion2D/RoomElements/CraptchaDigitsRoot/CraptchaDigit3

var try_count : int = 0

func on_digit_updated() -> void:
	if is_initializing:
		return
		
	try_count = try_count + 1
	
	if try_count == 1:
		say_localized("One click left!", true, false)
	
	if try_count >= 2:
		if digit_node_1.get_value() == 7 and digit_node_2.get_value() == 4 and digit_node_3.get_value() == 3:
			play_fx("Correct")
			set_global_memory("CRAPTCHA_SOLVED", "YES")
			say_localized("Login succesful. Domo arigato, Mr. Roboto! Click or tap to continue.", true, false)
			call_deferred("set", "click_to_exit", true)
		else:
			play_fx("Wrong")
			set_global_memory("CRAPTCHA_SOLVED", "NO")
			say_localized("This was not correct. Maybe I am robot? Click or tap to exit.", true, false)
			call_deferred("set", "click_to_exit", true)

func set_value(digit1 : int, digit2 : int, digit3 : int) -> void:
	play_fx("Click")
	digit_node_1.set_value(digit1)
	digit_node_2.set_value(digit2)
	digit_node_3.set_value(digit3)
	await get_tree().create_timer(0.3).timeout
			
	
func _ready() -> void:
	super()
	
	context_menu.visible = false
	
	title.say(Global.localize("Are you a robot? Solve the CRAPTCHA to login."), false, false)
	
	is_initializing = true
	await set_value(8, 8, 8)
	await set_value(7, 8, 8)
	await set_value(6, 8, 8)
	await set_value(5, 8, 8)
	await set_value(4, 7, 8)
	await set_value(3, 6, 8)
	await set_value(2, 5, 8)
	await set_value(1, 4, 9)
	is_initializing = false
	
	
	say_localized("Fix the equation by toggling EXACTLY TWO segments of the digits. You have two clicks left.", true, false)
	
	digit_node_1.connect(digit_node_1.segment_toggled.get_name(), on_digit_updated)
	digit_node_2.connect(digit_node_2.segment_toggled.get_name(), on_digit_updated)
	digit_node_3.connect(digit_node_3.segment_toggled.get_name(), on_digit_updated)
	
	digit_node_1.set_enabled(true)
	digit_node_2.set_enabled(true)
	digit_node_3.set_enabled(true)

func _unhandled_input(event: InputEvent) -> void:
	Global.handle_event()
	if is_initializing:
		return
		
	if not event.is_action_pressed("mouse_click"):
		return
		
	if click_to_exit:
		context_menu.visible = true
		go_to_room("Office", "MarkerComputer")
		
	#super(event)
