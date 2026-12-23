extends CanvasLayer

class_name Hud

@onready var status_text : StatusText = $StatusTextRoot
# The main menu uses the HUD dialogs without an in-game context menu.
@onready var context_menu : ContextMenu = get_node_or_null("ContextMenu")
@onready var dialog_dead : DialogDead = $DialogDead
@onready var dialog_yes_no : DialogYesNo = $DialogYesNo
@onready var dialog_info : DialogInfo = $DialogInfo

func _ready() -> void:
	dialog_dead.visible = false
	dialog_yes_no.visible = false
	dialog_info.visible = false
	
func is_saying_something() -> bool:
	return status_text.visible
	
func set_status_text_vertical_pos(y : int) -> void:
	if y < 0:
		y = $StatusTextDefaultPosition.position.y
	status_text.position.y = y
	
func show_menu_background(should_show : bool) -> void:
	$MenuBackgroundColor.visible = should_show
	
func show_spaceflight_stats(should_show : bool) -> void:
	$SpaceFlightHud.visible = should_show
	
func update_spaceflight_stats(distance : int, damage : int) -> void:
	$SpaceFlightHud/DistanceLabel.text = Global.localize("Distance: %d miles") % distance
	$SpaceFlightHud/DamageLabel.text = Global.localize("Damage: %d%%") % damage

func say_localized(msg : String, animate : bool = true, swallow_next_click : bool = false) -> Signal:
	return say(Global.localize(msg), animate, swallow_next_click)

func say(msg : String, animate : bool = true, swallow_next_click : bool = false) -> Signal:
	return status_text.say(msg, animate, swallow_next_click)
	
func say_nothing():
	status_text.dismiss()
	
func show_you_died_dialog(title : String, message : String) -> void:
	status_text.dismiss()
	context_menu.visible = false
	dialog_dead.visible = true
	dialog_dead.set_text(title, message)
	# Center dialog on screen. This works because the root margin container's anchor is set
	# to "PresetCenter".
	dialog_dead.position = (Global.game_resolution / 2)

func hide_you_died_dialog() -> void:
	context_menu.visible = true
	dialog_dead.visible = false
	
func show_yes_no_dialog(title : String, message : String) -> void:
	status_text.dismiss()
	if context_menu:
		context_menu.visible = false
	dialog_yes_no.visible = true
	dialog_yes_no.set_text(title, message)
	# Center dialog on screen. This works because the root margin container's anchor is set
	# to "PresetCenter".
	dialog_yes_no.position = (Global.game_resolution / 2)

func hide_yes_no_dialog() -> void:
	if context_menu:
		context_menu.visible = true
	dialog_yes_no.visible = false
	
func show_info_dialog(title : String, message : String) -> void:
	status_text.dismiss()
	if context_menu:
		context_menu.visible = false
	dialog_info.visible = true
	dialog_info.set_text(title, message)
	# Center dialog on screen. This works because the root margin container's anchor is set
	# to "PresetCenter".
	dialog_info.position = (Global.game_resolution / 2)

func hide_info_dialog() -> void:
	if context_menu:
		context_menu.visible = true
	dialog_info.visible = false
	
func enable_input(is_enabled : bool) -> void:
	status_text.enable_input(is_enabled)
	
