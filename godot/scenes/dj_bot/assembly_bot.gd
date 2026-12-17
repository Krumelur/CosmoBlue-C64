extends Node2D

class_name AssemblyBot

@onready var robot : AnimatedSprite2D = $Robot
@onready var dust : AnimatedSprite2D = $Dust

func _ready() -> void:
	robot.animation = "idle"
	dust.visible = false

func build() -> void:
	robot.play("working")
	dust.visible = true
	await get_tree().create_timer(3.0).timeout  # Wait for 3 seconds
	robot.animation = "idle"
	dust.visible = false
