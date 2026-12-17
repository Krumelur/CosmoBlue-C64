
extends Node2D

class_name DialogYesNo

@onready var title_label : Label = $MarginContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var message_label : Label = $MarginContainer/MarginContainer/VBoxContainer/MessageLabel
@onready var button_yes : TextureButton = $MarginContainer/MarginContainer/VBoxContainer/HBoxContainer/ButtonYes
@onready var button_no : TextureButton = $MarginContainer/MarginContainer/VBoxContainer/HBoxContainer/ButtonNo

signal button_clicked(action : Global.ACTION_VERBS)

func set_text(title : String, message : String) -> void:
	title_label.text = title
	message_label.text = message
	
###################################################
# Action "YES"
###################################################
func _on_button_yes_pressed() -> void:
	button_yes.position = button_yes.position + Vector2(-1, -1)
	emit_signal(button_clicked.get_name(), Global.ACTION_VERBS.YES)

func _on_button_yes_down() -> void:
	button_yes.position = button_yes.position + Vector2(1, 1)


###################################################
# Action "NO"
###################################################
func _on_button_no_pressed() -> void:
	button_no.position = button_no.position + Vector2(-1, -1)
	emit_signal(button_clicked.get_name(), Global.ACTION_VERBS.NO)
	
func _on_button_no_down() -> void:
	button_no.position = button_no.position + Vector2(1, 1)
