extends Room

class_name DisableVacuumBot

var is_initializing : bool = false
var click_to_exit : bool = false
@onready var status_text : Label = $PositioningNode/NavigationRegion2D/RoomElements/CodeText/CodeTextLabel
var code : String = ""
	
func _ready() -> void:
	super()
	say_nothing()
	
	context_menu.visible = false
	
	is_initializing = true
	is_initializing = false
	
	for child in $PositioningNode/NavigationRegion2D/RoomElements/KeyboardRoot.get_children():
		if child is Button:
			child.connect("pressed", on_keyboard_pressed.bind(child.text))
	
	status_text.text = Global.localize("Enter control command: ") + "________"
	
	
func on_keyboard_pressed(button_text: String) -> void:
	play_fx("Click")
	if button_text == "ENTER":
		print("Final Code Entered: %s" % code)
		if code == "UPUPDOWN":
			play_fx("CodeCorrect")
			set_global_memory("VACUUMBOT_CODE_STATUS", "CODE_CORRECT")
		else:
			play_fx("Wrong")
			set_global_memory("VACUUMBOT_CODE_STATUS", "CODE_INCORRECT")
		go_to_room("ControlRoom", "MarkerControlTerminal")
	elif button_text == "ESC":
		go_to_room("ControlRoom", "MarkerControlTerminal")
	else:
		if len(code) < 8:
			code += button_text
			status_text.text = Global.localize("Enter control command: ") + pad_with_underscores(8, code)
			print("Current Code: %s" % code)
		else:
			say_localized("The input cannot be longer. I should try and hit ENTER.")

func pad_with_underscores(max_len : int, text : String) -> String:
	var underscores = "_".repeat(max_len - len(text))
	var output = text + underscores
	return output
	
func _unhandled_input(event: InputEvent) -> void:
	Global.handle_event()
	if is_initializing:
		return
		
	if not is_input_enabled:
		GodotLogger.info("DisableVacuumBot Room input not enabled. Ignoring click.")
		return
		
	if not event.is_action_pressed("mouse_click"):
		return
		
	if click_to_exit:
		context_menu.visible = true
		go_to_room("ControlRoom", "MarkerComputer")
		
	#super(event)
