extends Area2D

class_name PlayerShuttle

@export var SPEED := 90.0
var target_position : Vector2 = Vector2.INF

signal arrived_at_target_pos(at_object : Node)
signal hit_asteroid
	
func set_target_pos(global_target_pos : Vector2):
	target_position = global_target_pos
	
func stop_moving():
	set_target_pos(Vector2.INF)
		
func emit_shuttle_arrive_signal() -> void:
	# Emits a signal that the player arrived at the target position.
	# Emits only if the player's position changed since last emitting the signal.
	emit_signal(arrived_at_target_pos.get_name())
	
func _physics_process(delta: float) -> void:
	if target_position == Vector2.INF:
		return
		
	var direction_to_target: Vector2 = (target_position - global_position).normalized()
	var velocity = direction_to_target * SPEED
	position = position + velocity * delta
	
	
	
	if velocity.x <= 0 and global_position.x <= target_position.x:
		target_position = Vector2.INF
	
	if velocity.x > 0 and global_position.x > target_position.x:
		target_position = Vector2.INF
		
	if position.x < 90:
		position.x = 90
		
	if position.x > 230:
		position.x = 230
		
	if position.y < 40:
		position.y = 40
		
	if position.y > 160:
		position.y = 160

func _on_area_entered(area: Area2D) -> void:
	GodotLogger.info("Shuttle collided with", area.name)
	emit_signal(hit_asteroid.get_name())
