# InventoryItem.gd
extends Object

class_name InventoryItem

var texture: Texture2D
var name: String
var display_name: String
var inspect_message : String
# Only used in certain conditions, eg in Lunolotl cave. State is not saved.
var is_visible : bool

func _init(_texture: Texture2D, _name: String, _display_name : String, _inspect_message : String = "") -> void:
	texture = _texture
	name = _name
	display_name = _display_name
	inspect_message = _inspect_message
	is_visible = true
	
## Returns the empty medical bay glass after pouring out its contents.
static func empty_glass() -> InventoryItem:
	return InventoryItem.new(preload("res://assets/objects/object_glass.png"), "EmptyGlass",
		Global.localize("glass"), "A glass, used for...tests...you know...")


func get_save_data() -> Dictionary:
	return {
		"name" : name,
		"display_name" : display_name,
		"message" : inspect_message,
		"texture" : texture.resource_path
	}
