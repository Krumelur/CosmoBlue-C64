extends Node2D

class_name DialogDead

@onready var title_label : Label = $MarginContainer/MarginContainer/VBoxContainer/TitleLabel
@onready var message_label : Label = $MarginContainer/MarginContainer/VBoxContainer/MessageLabel
@onready var button_retry : TextureButton = $MarginContainer/MarginContainer/VBoxContainer/HBoxContainer/ButtonRetry
@onready var button_quit : TextureButton = $MarginContainer/MarginContainer/VBoxContainer/HBoxContainer/ButtonQuit

signal button_clicked(action : Global.ACTION_VERBS)

func set_text(title : String, message : String) -> void:
	title_label.text = title
	message_label.text = message
	
###################################################
# Action "RETRY"
###################################################
func _on_button_retry_pressed() -> void:
	button_retry.position = button_retry.position + Vector2(-1, -1)
	emit_signal(button_clicked.get_name(), Global.ACTION_VERBS.RETRY)

func _on_button_retry_down() -> void:
	button_retry.position = button_retry.position + Vector2(1, 1)


###################################################
# Action "QUIT"
###################################################
func _on_button_quit_pressed() -> void:
	button_quit.position = button_quit.position + Vector2(-1, -1)
	emit_signal(button_clicked.get_name(), Global.ACTION_VERBS.QUIT)
	
func _on_button_quit_down() -> void:
	button_quit.position = button_quit.position + Vector2(1, 1)
