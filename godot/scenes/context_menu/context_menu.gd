extends Node2D

class_name ContextMenu

@onready var button_inspect : TextureButton = $ButtonInspect
@onready var button_interact : TextureButton = $ButtonInteract
@onready var button_quit : TextureButton = $ButtonQuit
#@onready var button_push : TextureButton = $ButtonPush
@onready var inventory_root : Node2D = $InventoryRoot
@onready var inventory_template_button : TextureButton = $InventoryRoot/InventoryTemplateButton

@export var x_spacing : int = 24 

var inventory : Array[InventoryItem] = []

signal context_menu_selected(action : Global.ACTION_VERBS)
signal inventory_item_selected(item : InventoryItem)

func _ready() -> void:
	update_layout()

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
	var x_pos : int = 0

	# Action buttons
	for btn : TextureButton in [
			button_inspect,
			button_interact,
			#button_push
		]:
		btn.position.x = x_pos
		x_pos += x_spacing
	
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
		x_pos += x_spacing
	
	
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
