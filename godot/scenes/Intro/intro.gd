extends Node2D

var flash_tween: Tween
var flash_duration := 0.15
var shuttle_is_bobbing : bool = false
var shuttle_is_leaving : bool = false


@onready var shuttle: Node2D = $ObjectShuttleTopView
@onready var scroller: Label = $Scroller
@onready var flash_rect: ColorRect = $ColorRect

# Shuttle bob
var shuttle_base_y: float
@export var shuttle_bob_amplitude: float = 2.0
@export var shuttle_bob_speed: float = 0.5

# Scroller
var scroller_base_pos: Vector2
@export var scroll_speed: float = 50.0        # pixels per second, right -> left
@export var scroll_wave_amplitude: float = 0.0 # set to make scroller move up and down
@export var scroll_wave_speed: float = 0.5    # vertical wave cycles per second

var t: float = 0.0
@export var shuttle_speed : float = 15
var flash_seconds  = [15, 23, 19, 43, 58, 73, 86, 108]
var flash_index = 0
var previous_rasterbar_y : float = 0


func _ready() -> void:
	shuttle_base_y = shuttle.position.y
	scroller_base_pos = scroller.position
	$Rasterbar1.visible = false

func _process(delta: float) -> void:
	t += delta

	# Scroller horizontal move
	var pos := scroller.position
	pos.x -= scroll_speed * delta

	# Vertical sine offset around original label Y
	pos.y = scroller_base_pos.y \
		+ sin(t * scroll_wave_speed * TAU) * scroll_wave_amplitude

	# Wrap scroller when it leaves the left side
	var text_width := scroller.size.x
	var viewport_width := get_viewport_rect().size.x
	if pos.x < -text_width:
		pos.x = viewport_width

	scroller.position = pos
	
	if flash_index < flash_seconds.size() and t > flash_seconds[flash_index]:
		flash_index += 1
		flash()
		if flash_index == 2:
			rasterbar_action()
		
	if shuttle_is_bobbing:
		# Shuttle bob
		shuttle.position.y = shuttle_base_y + sin(t * shuttle_bob_speed * TAU) * shuttle_bob_amplitude
		if t >= 106:
			shuttle_is_bobbing = false 
			shuttle_is_leaving = true
	else:
		if shuttle_is_leaving:
			shuttle.position.y -= shuttle_speed * delta
		else:
			if shuttle.position.y > $ShuttleTarget.position.y:
				shuttle.position.y -= shuttle_speed * delta
				if shuttle.position.y <= $ShuttleTarget.position.y:
					shuttle_is_bobbing = true
					shuttle_base_y = shuttle.position.y
		
	if $Rasterbar1.position.y >= previous_rasterbar_y:
		$Rasterbar1.z_index = 20
	else:
		$Rasterbar1.z_index = 1
	previous_rasterbar_y = $Rasterbar1.position.y
	
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mouse_click"):
		go_to_main_menu()

func fade_out(duration: float = 1.5) -> void:
	var player = $Music

	var tw = create_tween()
	tw.tween_property(player, 
	"volume_db", 
	-80.0,          # effectively silent
	duration)
	tw.tween_callback(Callable(player, "stop"))
	await  tw.finished

func flash() -> void:
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()

	flash_rect.color = Color.WHITE

	flash_tween = create_tween()
	flash_tween.tween_property(flash_rect, "color", Color.WHITE, 0.1) # instant
	flash_tween.tween_interval(0.03)                                 # hold
	flash_tween.tween_property(flash_rect, "color", Color.BLACK, flash_duration)

func go_to_main_menu() -> void:
	fade_out(1.0)
	Transition.transition()
	await Transition.on_transition_finished
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")

func on_music_finished() -> void:
	go_to_main_menu()
	
func rasterbar_action() -> void:
	var rasterbar = $Rasterbar1
	var raster_duration = 1.5
	
	var fade_tween = create_tween()
	rasterbar.modulate.a = 0.0
	rasterbar.visible = true
	fade_tween.tween_property(rasterbar, "modulate:a", 1.0, raster_duration)
	
	var raster_tween = create_tween()
	raster_tween.set_ease(Tween.EASE_IN_OUT)
	raster_tween.set_trans(Tween.TRANS_SINE)
	raster_tween.set_loops(0)
	raster_tween.tween_property(rasterbar, "position:y", rasterbar.position.y + 20, raster_duration)
	raster_tween.tween_property(rasterbar, "position:y", rasterbar.position.y - 20, raster_duration)
