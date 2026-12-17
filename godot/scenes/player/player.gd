extends CharacterBody2D

class_name Player

@export var SPEED := 40.0
@onready var nav_agent : NavigationAgent2D = $NavigationAgent2D
@onready var fx_walk : AudioStreamPlayer = $FX_Step

@export var default_facing = "south"

signal arrived_at_target_pos(at_object : Node)
	
func wear_tin_foil_hat(wear_it : bool) -> void:
	$IconGummibearTornOpen.visible = wear_it

func set_target_pos(global_target_pos : Vector2):
	# Test to fix a Godot 4.5 problem.
	# The new version of Godot will make the player walk direction
	# up and left, no matter where you click and output a warning
	# about a problem with the navigation mesh.
	# I'm not doinh anything sophisticated with the nav area and I 
	# belive it is a bug. But, baking the mesh whenever user clicks
	# seems to fix the problem and does not cause any lagging.
	if Global.active_room:
		GodotLogger.info("Player, Godot 4.5 fix: Updating navigation polygon.")
		Global.active_room.update_navigation_polygon()
	nav_agent.target_position = global_target_pos
	
func stop_moving():
	set_target_pos(Vector2.INF)
	fx_walk.stop()
		
func emit_player_arrive_signal(obj : Node) -> void:
	# Emits a signal that the player arrived at the target position.
	# Emits only if the player's position changed since last emitting the signal.
	emit_signal(arrived_at_target_pos.get_name(), obj)

func _ready():
	set_physics_process(false)
	call_deferred("setup")
	$Character.animation = default_facing  + "_stop"
	$Character.play()

func setup():
	# Wait for the first physics frame so the NavigationServer can sync.
	await get_tree().physics_frame
	set_physics_process(true)
	
	
func get_closest_room_object() -> RoomObject:
	# Gets the room object the player is currently interacting
	# with because they are colliding with it.
	# Exclude room boundaries temporarily because we only want to report room objects.
	# It can happen that the player collides with the boundaries *and* an object, but
	# the boundaries are reported first.
	add_collision_exception_with(Global.active_room.room_boundaries)
	var collision : KinematicCollision2D = move_and_collide(Vector2.ZERO, true, 0.08, true)
	remove_collision_exception_with(Global.active_room.room_boundaries)
	if collision:
		var collider := collision.get_collider()
		#GodotLogger.info("Collider", collider)
		var room_obj : RoomObject = collider as RoomObject
		if room_obj:
			#GodotLogger.info("Closest room object", room_obj.name)
			return room_obj
	
	#GodotLogger.info("No closest room object")
	return null
	
var angle_anim_map : Dictionary = {
	"east" : [45, 134],
	"south" : [135, 225],
	"west" : [226, 315]
}


func _physics_process(delta: float) -> void:
	if nav_agent.target_position == Vector2.INF:
		$Character.play(default_facing + "_stop")
		return
		
	if not fx_walk.playing:
		fx_walk.play()
		
	var current_agent_position: Vector2 = global_position
	var next_path_position: Vector2 = nav_agent.get_next_path_position()
	var direction_to_target: Vector2 = (next_path_position - current_agent_position).normalized()
	velocity = direction_to_target * SPEED
	position = position + velocity * delta
	
	# Get angle to next path position so we can decide which animation to use.
	# rad_to_dec(angle_to_point()) returns an angle between -180 and +180 degrees:
	# 0 = East
	# 90 = South
	# 180 = West
	# -90 = North
	# For better human-brain compatibility, change to 0 = North, 90 = East, 180 = South, and 270 = West.
	var angle_target = rad_to_deg(global_position.angle_to_point(next_path_position))
	# Normalize into 0..360
	if angle_target < 0:
		angle_target += 360.0
	# Rotate so that north = 0
	angle_target = int((angle_target + 90)) % 360
	#GodotLogger.info("angle", {"angle": angle_target, "dir" : direction_to_target})

	var anim : String = "default"
	if angle_target >= angle_anim_map["east"][0] and angle_target <= angle_anim_map["east"][1]:
		anim = "east"
	elif angle_target >= angle_anim_map["south"][0] and angle_target <= angle_anim_map["south"][1]:
		anim = "south"
	elif angle_target >= angle_anim_map["west"][0] and angle_target <= angle_anim_map["west"][1]:
		anim = "west"
	else:
		anim = "north"
	
	#$Character.animation = anim
	$Character.play(anim)
	
	if nav_agent.is_navigation_finished():
		stop_moving()
		emit_player_arrive_signal(get_closest_room_object())
		$Character.play(anim + "_stop")
		return
