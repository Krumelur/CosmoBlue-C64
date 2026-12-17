extends Area2D

class_name Asteroid

@export var asteroid_speed : float = 20
@export var is_moving : bool = false

# Regular process function for visibility control in runtime.

# Physics process for movement, only applies when not in the editor.
func _physics_process(delta: float) -> void:
	if not is_moving:
		return
		
	var velocity := Vector2.DOWN * asteroid_speed
	position += velocity * delta
