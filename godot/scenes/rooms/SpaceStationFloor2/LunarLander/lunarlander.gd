extends Room

class_name LunarLander

var click_to_exit : bool = false

@onready var rocket : StaticBody2D = $PositioningNode/NavigationRegion2D/RoomElements/LunarLanderPlayingArea/Rocket
@onready var rocket_sprite : AnimatedSprite2D = $PositioningNode/NavigationRegion2D/RoomElements/LunarLanderPlayingArea/Rocket/Sprite2D
@onready var label_fuel : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelFuel/LabelFuelValue
@onready var label_score : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelScore/LabelScoreValue
@onready var label_hiscore : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelHiscore/LabelHiscoreValue
@onready var label_status : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelStatus/LabelStatusValue
@onready var retry_quit : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/Controls/RetryQuit
@onready var thrust_controls : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/Controls/Thrust
@onready var medal : RoomObject = $PositioningNode/NavigationRegion2D/RoomElements/NasaMedal
@onready var rocket_crashed : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/LunarLanderPlayingArea/RocketCrashed
	
const GRAVITY := 0.25
const CONSUMPTION := -0.3
var thrust := Vector2.ZERO
var fuel := 100
var wind_force := 0.0   # Random wind force applied sideways
var velocity := Vector2.ZERO  # Velocity of the rocket
const THRUST_VERTICAL := -1.8
const THRUST_HORIZONTAL := 0.8
const MAX_WIND_FORCE := 0.3
var status := "INIT"
var touchdown_velocity : Vector2
const MAX_VERTICAL_TOUCHDOWN_VELOCITY : float = 0.5
var score : int = 0
const MIN_MEDAL_SCORE : int = 8000
	
func update_hiscore(score : int) -> void:
	var hiscore := int(get_global_memory("LUNARLANDER_HISCORE", "0"))
	if score > hiscore:
		hiscore = score
		set_global_memory("LUNARLANDER_HISCORE", str(hiscore))
	
	label_hiscore.text = "%d" % hiscore

func on_after_memory_updated() -> void:
	update_hiscore(-1)
	# Don't show instructions when retrying. Less annoying.
	if get_room_memory("IS_RETRYING", "NO") == "NO":
		await say(Global.localize("Welcome to Space WreX Mars Lander") % MIN_MEDAL_SCORE, true, true)
	
	say_localized("Tap to start!", true, false)

var prevent_input_timer : SceneTreeTimer

func _ready():
	super()
	
	# Prevent input for a bit.
	# On iPad when going to this rooms users tend to skip
	# the instructions because they tap the screen
	# accidentally.
	enable_input(false)
	var prevent_input_timer := get_tree().create_timer(0.8)
	prevent_input_timer.timeout.connect(
		func():
			GodotLogger.info("LunarLander: Input enabled")
			enable_input(true)
	)
	
	say_nothing()
	hud.show_menu_background(false)
	context_menu.hide_menu()
	#hud.set_status_text_vertical_pos(140)
	velocity.x = randf_range(-MAX_WIND_FORCE, MAX_WIND_FORCE)
	#velocity.x = MAX_WIND_FORCE
	rocket_sprite.play()
	
func _physics_process(delta):
	match status:
		"INIT":
			thrust_controls.visible = false
			retry_quit.visible = false
			rocket_crashed.visible = false
			rocket.visible = true
			
		"CRASHED":
			status = "GAMEOVER"
			label_status.text = Global.localize("CRASHED.")
			thrust_controls.visible = false
			retry_quit.visible = true
			rocket.visible = false
			rocket_crashed.visible = true
			rocket_crashed.position.x = rocket.position.x
			say_localized("Crashed! Next time, try to land on the tower's catch arm.")
			
		"TOO_FAST":
			status = "GAMEOVER"
			label_status.text = Global.localize("TOO FAST.")
			thrust_controls.visible = false
			retry_quit.visible = true
			rocket.visible = false
			rocket_crashed.visible = true
			rocket_crashed.position.x = rocket.position.x
			play_fx("Explosion")
			say_localized("Too fast! Next time, decrease vertical speed for a smoother landing.")
			
		"TOUCHDOWN":
			status = "LANDED"
			label_status.text = Global.localize("LANDED.")
			thrust_controls.visible = false
			retry_quit.visible = true
			rocket.visible = true
			rocket.position = $PositioningNode/NavigationRegion2D/RoomElements/LunarLanderPlayingArea/RocketTargetPos.position
			
			GodotLogger.info("Touchdown velocity", touchdown_velocity.y)
			var smooth_landing_bonus := (MAX_VERTICAL_TOUCHDOWN_VELOCITY - touchdown_velocity.y) * 15430
			
			if smooth_landing_bonus < 0:
				smooth_landing_bonus = 0
				
			score = (fuel * 137) + smooth_landing_bonus
			label_score.text = "%d" % score
			update_hiscore(score)
			
			if score >= MIN_MEDAL_SCORE:
				if medal.is_in_scene:
					pickup(medal)
					play_fx("WinMedal")
					await say_localized("Touchdown! You won the N.A.S.A. platinum medal replica! Congratulations!")
					go_to_room("RecreationRoom", "MarkerArcade")
				else:
					say_localized("Touchdown! You have already been awarded the N.A.S.A. platinum medal replica.")
			else:
				say(Global.localize("Touchdown! Well done! Get a score of %d or more points to receive the N.A.S.A. platinum medal replica." % MIN_MEDAL_SCORE))
			
				
		
		"LANDING":
			say_nothing()
			rocket.visible = true
			rocket_crashed.visible = false
			thrust_controls.visible = true
			retry_quit.visible = true
			velocity.y += GRAVITY * delta
			velocity += thrust * delta
			fuel += CONSUMPTION * thrust.length() * delta
			label_fuel.text = "%d%%" % floori(fuel)
			
			touchdown_velocity = velocity
			if velocity.y > MAX_VERTICAL_TOUCHDOWN_VELOCITY or velocity.y < 0:
				label_status.text = Global.localize("TOO FAST.")
			else:
				label_status.text = Global.localize("SPEED OK.")
				
			var collision : KinematicCollision2D = rocket.move_and_collide(velocity)
			if collision:
				match collision.get_collider().name:
					"BorderTop":
						velocity.y = 0
						thrust = Vector2.ZERO
						
					"BorderLeft":
						velocity.x = 0
						thrust = Vector2.ZERO
						
					"BorderRight":
						velocity.x = 0
						thrust = Vector2.ZERO
						
					"CrashArea":
						velocity = Vector2.ZERO
						thrust = Vector2.ZERO
						status = "CRASHED"
						play_fx("Explosion")
						say_localized("Crashed! You missed the tower.")
						
					"Tower":
						if velocity.y > MAX_VERTICAL_TOUCHDOWN_VELOCITY or velocity.y < 0:
							status = "TOO_FAST"
						else:
							status = "TOUCHDOWN"
						velocity = Vector2.ZERO
						thrust = Vector2.ZERO
						
		
	
func _process(delta: float) -> void:
	pass

func _unhandled_input(event: InputEvent) -> void:
	Global.handle_event()
	
	if not event.is_action_pressed("mouse_click"):
		return
		
	if not is_input_enabled:
		GodotLogger.info("LunarLander Room input not enabled. Ignoring click.")
		return
	
	if status == "INIT":	
		status = "LANDING"
	say_nothing()

func _on_button_thrust_right_up_pressed() -> void:
	if status == "INIT":
		status = "LANDING"
		return
		
	if fuel > 0:
		$RocketEngine.play()
		thrust = Vector2(THRUST_HORIZONTAL, 0)
		rocket_sprite.animation = "thrust"
	else:
		thrust = Vector2.ZERO
		rocket_sprite.animation = "default"


func _on_button_thrust_right_up_released() -> void:
	thrust = Vector2.ZERO
	$RocketEngine.stop()
	rocket_sprite.animation = "default"


func _on_button_thrust_left_up_pressed() -> void:
	if status == "INIT":
		status = "LANDING"
		return
		
	if fuel > 0:
		$RocketEngine.play()
		thrust = Vector2(-THRUST_HORIZONTAL, 0)
		rocket_sprite.animation = "thrust"
	else:
		thrust = Vector2.ZERO
		rocket_sprite.animation = "default"


func _on_button_thrust_left_up_releaed() -> void:
	thrust = Vector2.ZERO
	$RocketEngine.stop()
	rocket_sprite.animation = "default"


func _on_button_thrust_up_pressed() -> void:
	if status == "INIT":
		status = "LANDING"
		return
		
	if fuel > 0:
		$RocketEngine.play()
		thrust = Vector2(0, THRUST_VERTICAL)
		rocket_sprite.animation = "thrust"
	else:
		rocket_sprite.animation = "default"
		thrust = Vector2.ZERO


func _on_button_thrust_up_released() -> void:
	thrust = Vector2.ZERO
	$RocketEngine.stop()
	rocket_sprite.animation = "default"


func _on_button_retry_pressed() -> void:
	$RocketEngine.stop()
	set_room_memory("IS_RETRYING", "YES")
	go_to_room("LunarLander")

func _on_button_quit_pressed() -> void:
	$RocketEngine.stop()
	set_room_memory("IS_RETRYING", "NO")
	go_to_room("RecreationRoom", "MarkerArcade")
