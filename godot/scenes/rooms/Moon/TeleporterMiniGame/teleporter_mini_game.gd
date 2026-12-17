extends Room
class_name TeleporterMiniGame

@onready var label_target_lock : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelLock/LabelLock
@onready var label_time        : Label = $PositioningNode/NavigationRegion2D/RoomElements/LabelTime/LabelTimeValue
@onready var retry_quit        : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/Controls/RetryQuit
@onready var scanline_controls : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/Controls/ScanLines
@onready var crosshair        : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/Crosshair
@onready var moon        : Node2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/TeleporterMoon
@onready var control_knob      : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/Controls/TeleporterTargetBackground/ControlKnob
@onready var scanline_horizontal : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/ScanLines/ScanLineHorizontal
@onready var scanline_vertical   : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/ScanLines/ScanLineVertical
@onready var scanline_horizontal_highlight : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/ScanLines/ScanLineHorizontalHighlight
@onready var scanline_vertical_highlight   : Sprite2D = $PositioningNode/NavigationRegion2D/RoomElements/TeleporterPlayingArea/ScanLines/ScanLineVerticallHighlight
@onready var timer = $Timer

@export var moon_idle_radius_px := 3.0          # tiny path radius
@export var moon_idle_speed_deg_s := 50.0       # angular speed
@export var moon_idle_ellipse_ratio := 0.6      # 1.0 = circle, <1 = ellipse
@export var moon_idle_precession_deg_s := 10.0   # slow axis rotation

var moon_idle_phase := 0.0
var moon_idle_precession := 0.0

@export var knob_pad_radius_pixels := 18.0
@export var knob_touch_radius_pixels := 36.0
@export var knob_return_speed := 8.0
@export var knob_deadzone := 0.12   # per-axis deadzone

@export var jerky_node_limit_radius := 28.0
@export var jerk_interval_min := 0.5
@export var jerk_interval_max := 1.0
@export var jerk_impulse_min := 8.0      # px/s added to velocity
@export var jerk_impulse_max := 10.0
@export var jerky_node_player_deaccelaration := 25.0   # decel when pressing against drift

# lock
@export var lock_radius := 13.0
@export var lock_gain_per_sec := 0.20
@export var lock_loss_per_sec := 0.05

# field
const FIELD_MIN := Vector2(0, 0)
const FIELD_MAX := Vector2(159, 159)
const CENTER := Vector2(80, 80)
const MAX_TIME_SECONDS := 30

# state
var status := "INIT"
var lock_value := 0.0


# knob state
var knob_home_local := Vector2.ZERO
var knob_dragging := false
var knob_input := Vector2.ZERO

var jerky_node_veloctiy := Vector2.ZERO
var jerk_t := 0.0
var jerk_next := 0.3

func _ready():
	super()
	say_nothing()
	hud.show_menu_background(false)
	context_menu.hide_menu()
	randomize()
	
	crosshair.position = CENTER + Vector2(5, 4)
	jerky_node_veloctiy = Vector2(randf_range(-25,25), randf_range(-25,25))

	knob_home_local = control_knob.position
	jerk_next = randf_range(jerk_interval_min, jerk_interval_max)
	
	scanline_vertical.visible = true
	scanline_horizontal.visible = true
	scanline_vertical_highlight.visible = false
	scanline_horizontal_highlight.visible = false

	# Prevent input for a bit.
	# On iPad when going to this rooms users tend to skip
	# the instructions because they tap the screen
	# accidentally.
	enable_input(false)
	var prevent_input_timer := get_tree().create_timer(2)
	prevent_input_timer.timeout.connect(
		func():
			GodotLogger.info("LunarLander: Input enabled")
			enable_input(true)
	)

	await say_localized("The calibration system sends a high powered laser beam into space for 30 seconds before it has to cool down again. I need to keep the beam pointed at moon long enough to acquire a lock. Clicking and dragging the control knob allows me to move the crosshair.", true, true)
	say_localized("Ready? Scott me up, Beamy! Tap to start.", true, false)

func _physics_process(delta):
	_update_moon_idle(delta)
	scanline_vertical.position.x = crosshair.position.x
	scanline_horizontal.position.y = crosshair.position.y
	scanline_vertical_highlight.position.x = crosshair.position.x
	scanline_horizontal_highlight.position.y = crosshair.position.y
	
	match status:
		"INIT":
			retry_quit.visible = false
			label_time.text = "0:%02d" % MAX_TIME_SECONDS
			
		"TIME_OVER":
			status = "GAMEOVER"
			label_target_lock.text = "0%"
			retry_quit.visible = true
			set_global_memory("SPACE_STATION_TELEPORTER_STATUS", "FAILED")
			await say_localized("Dang. That did not go as planned. I need to try harder.", true, true)
			go_to_room("SpaceStationTeleporterRoom")
			
		"TELEPORTING":
			say_nothing()
			retry_quit.visible = true
			label_time.text = "0:%02d" % floori(timer.time_left)
			
			_update_jerky_node_physics(delta, crosshair)
			_update_lock(delta, crosshair)
			
			if timer.time_left <= 0:
				status = "TIME_OVER"
				
			if lock_value >= 1:
				status = "TARGET_ACQUIRED"

		"TARGET_ACQUIRED":
			status = "GAMEOVER"
			retry_quit.visible = false
			set_global_memory("SPACE_STATION_TELEPORTER_STATUS", "SUCCESS")
			play_fx("Correct")
			await say_localized("Success! Coordinates calibration done!", true, true)
			go_to_room("SpaceStationTeleporterRoom", "MarkerConsole")

func _process(delta: float) -> void:
	if not knob_dragging:
		control_knob.position = control_knob.position.lerp(knob_home_local, 1.0 - pow(0.0001, delta * knob_return_speed))

func _update_lock(delta: float, jerky_node : Node2D) -> void:
	var inside := jerky_node.position.distance_to(CENTER) <= lock_radius
	if inside:
		if not $TeleporterTracking.playing:
			$TeleporterTracking.play()
		lock_value += lock_gain_per_sec * delta
	else:
		$TeleporterTracking.stop()
		lock_value -= lock_loss_per_sec * delta
		
	scanline_vertical.visible = not inside
	scanline_horizontal.visible = not inside
	scanline_vertical_highlight.visible = inside
	scanline_horizontal_highlight.visible = inside
	
	lock_value = clamp(lock_value, 0.0, 1.0)
	label_target_lock.text = str(int(round(lock_value * 100.0))) + "%"

func _unhandled_input(event: InputEvent) -> void:
	Global.handle_event()
	
	if not is_input_enabled:
		GodotLogger.info("Teleporter MiniGame Room input not enabled. Ignoring click.")
		return

	if event.is_action_pressed("mouse_click") and status == "INIT":
		status = "TELEPORTING"
		timer.stop()
		timer.start(MAX_TIME_SECONDS)
		say_nothing()

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var touch_global := st.position
			var knob_global2 := control_knob.get_global_position()
			if knob_global2.distance_to(touch_global) <= knob_touch_radius_pixels:
				knob_dragging = true
		else:
			knob_dragging = false

	if knob_dragging and event is InputEventScreenDrag:
		_drag_knob_to((event as InputEventScreenDrag).position)

func _drag_knob_to(pointer_global: Vector2) -> void:
	var parent := control_knob.get_parent() as Node2D
	var pointer_local := parent.to_local(pointer_global)
	var offset := pointer_local - knob_home_local
	if offset.length() > knob_pad_radius_pixels:
		offset = offset.normalized() * knob_pad_radius_pixels
	control_knob.position = knob_home_local + offset
	_update_knob_input_from_knob()

func _update_knob_input_from_knob() -> void:
	var offset := control_knob.position - knob_home_local
	var v: Vector2 = offset / max(1.0, knob_pad_radius_pixels)

	var ix := 0.0
	var iy := 0.0
	if v.x >  knob_deadzone: ix = 1.0
	if v.x < -knob_deadzone: ix = -1.0
	if v.y < -knob_deadzone: iy = -1.0
	if v.y >  knob_deadzone: iy = 1.0
	knob_input = Vector2(ix, iy)
	
# Apply braking opposite to current jerky node velocity when knob matches drift direction.
static func _same_dir(a: float, b: float) -> bool:
	return (a > 0.0 and b > 0.0) or (a < 0.0 and b < 0.0)

# Minimal jerky motion inside a circle; press against drift to brake
func _update_jerky_node_physics(delta: float, jerky_node : Node2D) -> void:
	# random jerk
	jerk_t += delta
	if jerk_t >= jerk_next:
		jerk_t = 0.0
		jerk_next = randf_range(jerk_interval_min, jerk_interval_max)
		var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		var impulse := randf_range(jerk_impulse_min, jerk_impulse_max)
		jerky_node_veloctiy += dir * impulse

	# player counter-thrust (softer)
	jerky_node_veloctiy += knob_input * jerky_node_player_deaccelaration * delta

	# cap max speed to avoid runaway
	jerky_node_veloctiy = jerky_node_veloctiy.limit_length(25.0)

	# integrate
	jerky_node.position += jerky_node_veloctiy * delta

	# hard circular boundary with soft bounce
	var off := jerky_node.position - CENTER
	var d := off.length()
	if d > jerky_node_limit_radius and d > 0.0:
		var n := off / d
		jerky_node.position = CENTER + n * jerky_node_limit_radius
		jerky_node_veloctiy = jerky_node_veloctiy.bounce(n) * 0.7

	# safety to field
	jerky_node.position.x = clamp(jerky_node.position.x, FIELD_MIN.x, FIELD_MAX.x)
	jerky_node.position.y = clamp(jerky_node.position.y, FIELD_MIN.y, FIELD_MAX.y)
	
func _update_moon_idle(delta: float) -> void:
	# advance phases
	moon_idle_phase = fposmod(moon_idle_phase + deg_to_rad(moon_idle_speed_deg_s) * delta, TAU)
	moon_idle_precession = fposmod(moon_idle_precession + deg_to_rad(moon_idle_precession_deg_s) * delta, TAU)

	# tiny ellipse that slowly rotates
	var a := moon_idle_radius_px
	var b := moon_idle_radius_px * moon_idle_ellipse_ratio
	var local := Vector2(cos(moon_idle_phase) * a, sin(moon_idle_phase) * b).rotated(moon_idle_precession)

	# apply around center and clamp for safety
	var p := CENTER + local
	p.x = clamp(p.x, FIELD_MIN.x, FIELD_MAX.x)
	p.y = clamp(p.y, FIELD_MIN.y, FIELD_MAX.y)
	moon.position = p


func _on_button_retry_pressed() -> void:
	go_to_room("SpaceStationTeleporterMiniGameRoom")


func _on_button_quit_pressed() -> void:
	go_to_room("SpaceStationTeleporterRoom", "MarkerConsole")
