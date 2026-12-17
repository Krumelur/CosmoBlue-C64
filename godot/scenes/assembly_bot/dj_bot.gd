extends Node2D

class_name DjBot

@onready var robot : AnimatedSprite2D = $Robot
@onready var music_player : AnimatedSprite2D = $MusicPlayer

func _ready() -> void:
	robot.animation = "idle"
	music_player.stop()

func build() -> void:
	robot.play("working")
	music_player.play()
	await get_tree().create_timer(3.0).timeout  # Wait for 3 seconds
	robot.animation = "idle"
	music_player.stop()
