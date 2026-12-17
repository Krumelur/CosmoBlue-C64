extends Room

class_name SpaceFlight

var is_initializing : bool = false
var click_to_exit : bool = false
@onready var shuttle : PlayerShuttle = $PositioningNode/NavigationRegion2D/RoomElements/PlayerShuttle
@onready var first_asteroid_next_to_road : Asteroid = $PositioningNode/NavigationRegion2D/RoomElements/AsteroidsNextToRoad/FirstAsteroidNextToRoad
@onready var first_asteroid_on_road : Asteroid = $PositioningNode/NavigationRegion2D/RoomElements/AsteroidsOnRoad/FirstAsteroidOnRoad
@onready var last_asteroid_on_road : Asteroid = $PositioningNode/NavigationRegion2D/RoomElements/AsteroidsOnRoad/LastAsteroidOnRoad

var all_asteroids : Array[Asteroid] = []
var flight_state := "STARTING"
var distance_to_go : float = 0
var total_distance : float = 1008
var damage := 0
	
func _ready() -> void:
	super()
	hud.show_spaceflight_stats(true)
	context_menu.visible = false
	
	$ShuttleFlying.play()
	
	for asteroid : Asteroid in find_children("*", "Asteroid"):
		all_asteroids.append(asteroid)
		
	# Prevent input for a bit.
	# On iPad when going to this rooms users tend to skip
	# the instructions because they tap the screen
	# accidentally.
	enable_input(false)
	var prevent_input_timer := get_tree().create_timer(1)
	prevent_input_timer.timeout.connect(
		func():
			GodotLogger.info("LunarLander: Input enabled")
			enable_input(true)
	)


func on_after_memory_updated() -> void:
	if get_room_memory("SKIP_INTRO") == "YES":
		move_asteroids(true)
		flight_state = "EVADING"
	else:
		handle_flight_state()
	
	
func _process(delta: float) -> void:
	if flight_state == "DEAD" or flight_state == "GAME_OVER":
		return
		
	var num_asteroids_passed : int = 0
	var total_num_asteroids : int = 0
	var passed_all_asteroids := true
	for asteroid : Asteroid in all_asteroids:
		total_num_asteroids += 1
		if asteroid.global_position.y < shuttle.global_position.y:
			passed_all_asteroids = false
		else:
			num_asteroids_passed += 1
			
	var ratio = float(num_asteroids_passed) / float(total_num_asteroids)
	distance_to_go = total_distance - (ratio * total_distance)
	
	hud.update_spaceflight_stats(int(distance_to_go), damage)
		
	if flight_state == "IN_FLIGHT" and first_asteroid_next_to_road.global_position.y >= shuttle.global_position.y:
		flight_state = "PAST_FIRST_ASTEROID"
		say_localized("Phew, looks like the asteroids got the memo! Staying right on the shoulder. Let’s hope they keep their distance.", true, false)
		
	if flight_state == "PAST_FIRST_ASTEROID" and first_asteroid_on_road.global_position.y >= 0:
		flight_state = "EVADING"
		say_localized("Great. Buckle up!", true, false)
		
	if flight_state == "EVADING" and last_asteroid_on_road.global_position.y >= 0:
		flight_state = "EVADING"
		say_nothing()
		
	if flight_state == "EVADING":
		if passed_all_asteroids:
			flight_state = "ARRIVED"
			say_localized("Made it! That was intense! I think my reactions are officially on a-steroids now!", true, false)

func move_asteroids(should_move : bool) -> void:
	for asteroid : Asteroid in all_asteroids:
		asteroid.is_moving = should_move

func handle_flight_state() -> void:
	match flight_state:
		"DEAD":
			$ShuttleFlying.stop()
			return
			
		"GAME_OVER":
			$ShuttleFlying.stop()
			return
			
		"STARTING":
			say_localized("Ah, nothing like a smooth ride on Astro Beltway 42! Just me, the stars, and hopefully no asteroids. Or, if there are any, let’s keep them on the shoulder, yeah?", true, false)
			move_asteroids(true)
			flight_state = "IN_FLIGHT"
			
		"ARRIVED":
			# Clear inventory when going to hangar because player
			# will pick the required items from the car.
			context_menu.clear_inventory()
			$ShuttleFlying.stop()
			go_to_room_in_other_level("SpaceStationFloor1", "Hangar")
			return
			
		"EVADING":
			say_nothing()

func _unhandled_input(event: InputEvent) -> void:
	Global.handle_event()
	
	if not event.is_action_pressed("mouse_click"):
		return
		
	if not is_input_enabled:
		GodotLogger.info("SpaceFlight Room input not enabled. Ignoring click.")
		return
		
	handle_flight_state()
		
	var mouse_pos := get_global_mouse_position()
	shuttle.set_target_pos(mouse_pos)
	

func _on_player_shuttle_hit_asteroid() -> void:
	if flight_state == "EVADING":
		play_fx("HitAsteroid")
		if damage < 75:
			damage += 25
		else:
			# Go from 75 to 99, not 100.
			damage += 24
			
		if damage >= 100:
			damage = 100
			hud.update_spaceflight_stats(distance_to_go, damage)
			flight_state = "DEAD"
	
	if flight_state == "DEAD":
		play_fx("Explosion")
		$ShuttleFlying.stop()
		flight_state = "GAME_OVER"
		shuttle.visible = false
		move_asteroids(false)
		set_room_memory("SKIP_INTRO", "YES")
		die(
			Global.localize("Astro Beltway Blues: You are dead"),
			Global.localize("Asteroid collisions are the leading cause of shuttle fatalities on the Astro Beltway. Turns out dodging asteroids is harder than it looks! Give up or retry?"),
			false
		)
