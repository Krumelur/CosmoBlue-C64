extends CharacterBody2D

class_name VacuumBot

enum BOT_STATE {
	IDLING,
	CLEANING,
	CLOSING_IN_ON_PLAYER,
	TRACKING_PLAYER,
	KILLED_PLAYER
}

@export var SPEED := 40.0
@export var max_x_distance: float = 20.0
@export var max_y_distance: float = 20.0

var bot_state : BOT_STATE
@onready var bot_sprite : AnimatedSprite2D = $BotSprite
@onready var nav_agent : NavigationAgent2D = $NavigationAgent2D

signal bot_colliding(node_name : String)

func set_target_pos(global_target_pos : Vector2):
	nav_agent.target_position = global_target_pos
	
func stop_moving():
	set_target_pos(Vector2.INF)
	
func set_bot_state(state : BOT_STATE) -> void:
	bot_state = state
	if bot_state == BOT_STATE.CLEANING:
		$VacuumCleaner.play()
		bot_sprite.animation = "cleaning"
		bot_sprite.play()
		var random_offset_x = randf_range(-max_x_distance, max_x_distance)
		var random_offset_y = randf_range(-max_y_distance, max_y_distance)
		var new_random_target_pos = global_position + Vector2(random_offset_x, random_offset_y)
		set_target_pos(new_random_target_pos)
	elif bot_state == BOT_STATE.CLOSING_IN_ON_PLAYER:
		$VacuumCleaner.play()
		SPEED = 80
		bot_sprite.animation = "cleaning"
		bot_sprite.play()
	elif bot_state == BOT_STATE.TRACKING_PLAYER:
		$VacuumCleaner.play()
		SPEED = 50
		bot_sprite.animation = "cleaning"
		bot_sprite.play()
	elif bot_state == BOT_STATE.KILLED_PLAYER:
		$VacuumCleaner.stop()
		SPEED = 0
	elif bot_state == BOT_STATE.IDLING:
		$VacuumCleaner.stop()
		bot_sprite.animation = "idling"
		SPEED = 0
		
	
func _ready():
	set_physics_process(false)
	call_deferred("setup")
	set_bot_state(BOT_STATE.CLEANING)

func setup():
	# Wait for the first physics frame so the NavigationServer can sync.
	await get_tree().physics_frame
	set_physics_process(true)
	
func _physics_process(delta: float) -> void:
	if nav_agent.is_navigation_finished():
		if bot_state == BOT_STATE.CLEANING:
			set_bot_state(bot_state)
		else:
			stop_moving()
	
	var current_agent_position: Vector2 = global_position
	var next_path_position: Vector2 = nav_agent.get_next_path_position()
	var direction_to_target: Vector2 = (next_path_position - current_agent_position).normalized()
	velocity = direction_to_target * SPEED
	position = position + velocity * delta
	
	var collision : KinematicCollision2D = move_and_collide(Vector2.ZERO, true, 0.08, true)
	if collision and bot_state != BOT_STATE.KILLED_PLAYER and bot_state != BOT_STATE.IDLING:
		var collider := collision.get_collider()
		emit_signal(bot_colliding.get_name(), collider.name)
