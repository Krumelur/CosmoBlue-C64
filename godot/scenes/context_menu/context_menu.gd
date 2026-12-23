extends Node2D

class_name ContextMenu

@onready var button_inspect : TextureButton = $ButtonInspect
@onready var button_interact : TextureButton = $ButtonInteract
@onready var button_quit : TextureButton = $ButtonQuit
#@onready var button_push : TextureButton = $ButtonPush
@onready var inventory_root : Node2D = $InventoryRoot
@onready var inventory_template_button : TextureButton = $InventoryRoot/InventoryTemplateButton

@onready var action_line : Label = $ActionLine
@onready var inventory_hover : ColorRect = $InventoryHover
@onready var selection : ColorRect = $Selection

@export var x_spacing : int = 24 

var inventory : Array[InventoryItem] = []

signal context_menu_selected(action : Global.ACTION_VERBS)
signal inventory_item_selected(item : InventoryItem)

func _ready() -> void:
	update_layout()

## Resets the shared HUD when entering a room with classic or touch controls.
func configure_controls(classic : bool) -> void:
	# Minigames hide the shared menu. Restore it before the next room accepts commands.
	if classic:
		show()
	button_inspect.visible = not classic
	action_line.visible = classic
	selection.hide()
	update_layout()


## Finds the hand or a visible inventory tile at viewport position mouse_pos.
func _action_button_at(mouse_pos : Vector2) -> TextureButton:
	if mouse_pos.y < inventory_root.global_position.y:
		return null
	if button_interact.is_visible_in_tree() and button_interact.get_global_rect().has_point(mouse_pos):
		return button_interact
	for button : TextureButton in inventory_root.get_children():
		if button.is_visible_in_tree() and button.get_global_rect().has_point(mouse_pos):
			return button
	return null


## Places frame one game pixel around button, or hides it when no tile applies.
func _frame_button(frame : ColorRect, button : TextureButton) -> void:
	frame.visible = button != null
	if button:
		# The hand and inventory buttons have different parents.
		var bounds := button.get_global_rect().grow(1)
		frame.global_position = bounds.position
		frame.size = bounds.size


## Shows the hand or selected item with the optional target, or room_name when idle.
## mouse_pos previews inventory names without changing the selection or a walking target.
func show_action(use_hand : bool, item : InventoryItem, target : RoomObject, room_name : String, mouse_pos : Vector2 = Vector2.ZERO) -> void:
	var button : TextureButton
	var previous_text := action_line.text
	var object_name := target.get_display_name() if target else ""
	if item:
		button = get_inventory_button_by_name(item.name)
	elif use_hand:
		button = button_interact

	# Keep the selected action visible on its own tile and while walking.
	var hovered := _action_button_at(mouse_pos) if not target else null
	_frame_button(selection, button)
	_frame_button(inventory_hover, hovered if hovered != button else null)
	if inventory_hover.visible:
		if hovered == button_interact:
			action_line.text = Global.localize("Use")
		else:
			action_line.text = Global.localize(get_inventory_item_by_name(hovered.name).display_name)
	elif item:
		if target:
			action_line.text = Global.localize("Use %s with %s") % [item.display_name, object_name]
		else:
			action_line.text = Global.localize("Use %s with …") % item.display_name
	elif use_hand:
		action_line.text = Global.localize("Use %s") % object_name if target else Global.localize("Use")
	else:
		action_line.text = Global.localize("Walk to %s") % object_name if target else room_name

	if previous_text == action_line.text:
		return

	# Keep the lower edge above the inventory as the number of lines changes.
	action_line.size.y = maxf(13.0, action_line.get_minimum_size().y)
	action_line.position.y = -2.0 - action_line.size.y


func show_menu() -> void:
	visible = true
	
	#button_inspect.visible = true
	#button_interact.visible = can_interact
	#button_push.visible = can_push
	
	update_layout()

	
func hide_menu() -> void:
	visible = false
	
func clear_inventory() -> void:
	for item in inventory:
		item.free()
		
	inventory.clear()
	
	update_layout()
	
func add_inventory_item(item : InventoryItem) -> void:
	inventory.append(item)
	update_layout()
	
	
func remove_inventory_item(item_name : String, just_hide : bool = false) -> void:
	var item := get_inventory_item_by_name(item_name)
	if item:
		if just_hide:
			item.is_visible = false
		else:
			inventory.erase(item)
			item.free()
	update_layout()
	
func has_inventory_item(item_name : String, fuzzy_match : bool = false) -> bool:
	var item := get_inventory_item_by_name(item_name, fuzzy_match)
	return item != null
	
func update_layout() -> void:
	inventory_hover.hide()
	# Leave room for the hand and twelve 20-pixel icons before Quit at x=294.
	var spacing := x_spacing if button_inspect.visible else 22
	var x_pos : int = 0

	# Action buttons
	for btn : TextureButton in [
			button_inspect,
			button_interact,
			#button_push
		]:
		if not btn.visible:
			continue
		btn.position.x = x_pos
		x_pos += spacing
	
	# Remove current inventory buttons
	for inventory_button : TextureButton in inventory_root.get_children():
		if inventory_button == inventory_template_button:
			continue
		inventory_root.remove_child(inventory_button)
		inventory_button.queue_free()
		
	# Rebuild inventory buttons.
	for item : InventoryItem in inventory:
		if not item.is_visible:
			continue
		var button_inventory : TextureButton = inventory_template_button.duplicate()
		button_inventory.name = item.name
		var icon : Sprite2D = button_inventory.get_child(0)
		icon.texture = item.texture
		inventory_root.add_child(button_inventory)
		button_inventory.connect("button_down", _on_inventory_button_down.bind(item.name))
		button_inventory.connect("button_up", _on_inventory_button_up.bind(item.name))
		button_inventory.connect("pressed", _on_inventory_button_pressed.bind(item.name))
	
	inventory_root.position.x = x_pos	
	x_pos = 0
	for inventory_button : TextureButton in inventory_root.get_children():
		if inventory_button == inventory_template_button:
			inventory_button.visible = false
			continue
			
		inventory_button.position = Vector2(x_pos, 0)
		inventory_button.visible = true
		x_pos += spacing
	
	
###################################################
# Inventory buttons
###################################################
func get_inventory_button_by_name(obj_name : String) -> TextureButton:
	for inventory_button : TextureButton in inventory_root.get_children():
		if inventory_button.name == obj_name:
			return inventory_button
	return null
	
func get_inventory_item_by_name(item_name : String, fuzzy_match : bool = false) -> InventoryItem:
	for item : InventoryItem in inventory:
		if item.name == item_name or (fuzzy_match and item.name.to_lower().begins_with(item_name.to_lower())):
			return item
	return null
	
	
func _on_inventory_button_pressed(item_name : String) -> void:
	var btn = get_inventory_button_by_name(item_name)
	btn.position = btn.position + Vector2(-1, -1)
	
	var item : InventoryItem = get_inventory_item_by_name(item_name)
	emit_signal(inventory_item_selected.get_name(), item)

func _on_inventory_button_down(item_name : String) -> void:
	var btn = get_inventory_button_by_name(item_name)
	btn.position = btn.position + Vector2(1, 1)
	
func _on_inventory_button_up(_item_name : String) -> void:
	#var btn = get_inventory_button_by_name(item_name)
	#btn.position = btn.position + Vector2(-1, -1)
	pass
	

###################################################
# Action "PUSH"
###################################################
#func _on_button_push_pressed() -> void:
	#button_push.position = button_push.position + Vector2(-1, -1)
	#emit_signal(context_menu_selected.get_name(), Global.ACTION_VERBS.PUSH)
#
#func _on_button_push_down() -> void:
	#button_push.position = button_push.position + Vector2(1, 1)
	#
#func _on_button_push_up() -> void:
	##button_push.position = button_push.position + Vector2(-1, -1)
	#pass


###################################################
# Action "QUIT"
###################################################
func _on_button_quit_pressed() -> void:
	button_quit.position = button_quit.position + Vector2(-1, -1)
	emit_signal(context_menu_selected.get_name(), Global.ACTION_VERBS.QUIT)

func _on_button_quit_down() -> void:
	button_quit.position = button_quit.position + Vector2(1, 1)
	
func _on_button_quit_up() -> void:
	#button_inspect.position = button_inspect.position + Vector2(-1, -1)
	pass


###################################################
# Action "INSPECT"
###################################################
func _on_button_inspect_pressed() -> void:
	button_inspect.position = button_inspect.position + Vector2(-1, -1)
	emit_signal(context_menu_selected.get_name(), Global.ACTION_VERBS.INSPECT)

func _on_button_inspect_down() -> void:
	button_inspect.position = button_inspect.position + Vector2(1, 1)
	
func _on_button_inspect_up() -> void:
	#button_inspect.position = button_inspect.position + Vector2(-1, -1)
	pass


###################################################
# Action "INTERACT"
###################################################
func _on_button_interact_pressed() -> void:
	button_interact.position = button_interact.position + Vector2(-1, -1)
	emit_signal(context_menu_selected.get_name(), Global.ACTION_VERBS.INTERACT)

func _on_button_interact_down() -> void:
	button_interact.position = button_interact.position + Vector2(1, 1)

func _on_button_interact_up() -> void:
	pass
	#button_interact.position = button_interact.position + Vector2(-1, -1)
