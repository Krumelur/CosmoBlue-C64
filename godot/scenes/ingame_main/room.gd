extends Node2D

class_name Room

signal mouse_clicked

@export var display_name : String
@onready var player : Player = $PositioningNode/NavigationRegion2D/RoomElements/Player
@onready var room_objects_root = $PositioningNode/NavigationRegion2D/RoomElements
@onready var tilemap_floor : TileMapLayer = $PositioningNode/TileMaps/TileMapFloor
@onready var nav_region : NavigationRegion2D = $PositioningNode/NavigationRegion2D
@onready var ingame_main : InGameMain = $"/root/InGameMain"
@onready var hud : Hud = $"/root/InGameMain/HUD"
@onready var room_boundaries : StaticBody2D = $PositioningNode/RoomBoundaries

var context_menu : ContextMenu
var active_room_object : RoomObject
var room_objects_memory : Dictionary = {}
var room_memory : Dictionary = {}
var is_waiting_for_status_text_click : bool = false
var is_input_enabled : bool = true

func enable_input(is_enabled : bool) -> void:
	is_input_enabled = is_enabled
	hud.enable_input(is_enabled)

func update_language() -> void:
	Global.load_global_memory()
	var current_language = Global.get_global_memory("GAME_LANGUAGE", "en")
	TranslationServer.set_locale(current_language)
	#TranslationServer.set_locale("de")
	
# Called when the node enters the scene tree for the first time.
func _ready():
	GodotLogger._set_loglevel("info")
	
	update_language()
	
	context_menu = hud.context_menu
	context_menu.button_quit.visible = true
	clear_active_room_object()
	
	player.arrived_at_target_pos.connect(_on_player_arrived_at_target_pos)
	context_menu.context_menu_selected.connect(_on_context_menu_selected)
	context_menu.inventory_item_selected.connect(_on_inventory_item_selected)
	hud.dialog_dead.button_clicked.connect(_on_you_died_button_clicked)

	hud.show_menu_background(true)
	# Set status text position to its default.
	hud.set_status_text_vertical_pos(-1)
		
	update_navigation_polygon()
	
	GodotLogger.info("Room ready", name)
	
	for room_object in get_room_objects():
		#GodotLogger.info("Found room object", room_object.name)
		room_object.room_object_event.connect(_on_room_object_event)
		
	# Show current room's name but don't swallow the next mouse click.
	say(get_display_name(), false, false)
		
func say_room_introduction(message : String) -> void:
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		set_room_memory("SKIP_INTRO", "YES")
		say_localized(message, true, true)
		
func check_icicle_melting() -> bool:
	if not context_menu.has_inventory_item("Icicle"):
		return false
		
	var icicle_melt_count := get_global_memory("ICICLE_MELT_COUNT", "-1") as int
	if icicle_melt_count < 0:
		return false
		
	icicle_melt_count -= 1
	set_global_memory("ICICLE_MELT_COUNT", str(icicle_melt_count))
	GodotLogger.info("Icicle melt count", icicle_melt_count)
	if icicle_melt_count <= 0:
		context_menu.remove_inventory_item("Icicle")
		play_fx("Dripping")
		say_localized("Why am I leaking? And where did the icicle go?")
		return true
	
	return false
		
func auto_navigate_door(room_object : RoomObject) -> bool:
	# Helper function to navigate to a destination room and marker by using conventions.
	# Assumes that "DoorToFoo" will mean there is a room named "Foo" that the player can go
	# to.
	# The destination marker is built using the current room's name: "MarkerDoorToCurrenRoomName".
	if not room_object:
		return false
		
	if room_object.name.begins_with("DoorTo"):
		var level_name : String = get_parent().name
		if level_name == "HomeOnPlanetEarth":
			play_fx("Door")
		elif level_name.begins_with("SpaceStationFloor"):
			play_fx("AutomaticDoorOpen")
		
		var destination_room_name := room_object.name.substr(len("DoorTo"))
		# The current room's name is prefixed with "Room_". See ingame.gd for details why.
		var marker_name := "MarkerDoorTo%s" % self.name.substr(len("Room_"))
		GodotLogger.info("Auto navigating door", { "ToRoom" : destination_room_name, "Marker" : marker_name })
		go_to_room(destination_room_name, marker_name)
		return true
		
	return false
	
		
func _on_you_died_button_clicked(action : Global.ACTION_VERBS) -> void:
	if action == Global.ACTION_VERBS.QUIT:
		hud.hide_you_died_dialog()
		go_to_main_menu()
	elif action == Global.ACTION_VERBS.RETRY:
		hud.hide_you_died_dialog()
		# Go to current room to retry.
		#go_to_room(self.name.substr(len("Room_")))
		ingame_main.load_savegame()
		#say_localized("Game loaded")
		
func set_room_memory(key : String, value : String) -> void:
	room_memory[key] = value
	debug_room_memory()

	
func get_room_memory(key : String, default_value : String = "") -> String:
	#debug_room_memory()
	var value = room_memory.get(key, default_value)
	
	return value as String
	
func debug_room_memory() -> void:
	GodotLogger.info("Room memory", room_memory)
	
func set_global_memory(key : String, value : String) -> void:
	Global.set_global_memory(key, value)
	
func get_global_memory(key : String, default_value : String = "") -> String:
	var value : String = Global.get_global_memory(key, default_value)
	return value

func set_room_object_memory(obj_name : String, property_name : String, value : Variant) -> void:
	var key := "%s" % obj_name
	var obj_info : Dictionary = room_objects_memory.get_or_add(key, {})
	obj_info[property_name] = value
	room_objects_memory[key] = obj_info

	
func get_room_object_memory(obj_name : String, property_name : String, default_value : Variant = null) -> Variant:
	var key := "%s" % obj_name
	var obj_info = room_objects_memory.get(key, null)
	
	if not obj_info:
		return default_value

	var value : Variant = obj_info.get(property_name, null)
	if value == null:
		return default_value
	
	return value


func collect_room_objects_memory() -> void:
	# Reads properties that should be saved and remembered from all room objects
	# and sets them in a dictionary.
	for room_obj in get_room_objects():
		# Remember if the object is in the scene or not (it's then invisible while the game is running)
		set_room_object_memory(room_obj.name, "is_in_scene", room_obj.is_in_scene)
		
		# Remember if the object can be moved.
		set_room_object_memory(room_obj.name, "can_move", room_obj.can_move)
		# Remember where the object is positioned in case it got moved.
		if room_obj.can_move:
			set_room_object_memory(room_obj.name, "position", room_obj.position)
		
		

func update_room_objects_memory(room_objects_properties : Dictionary) -> void:
	room_objects_memory = room_objects_properties
	for room_object in get_room_objects():
		var value = get_room_object_memory(room_object.name, "is_in_scene")
		if value != null:
			room_object.set_is_in_scene(value as bool)
			
		value = get_room_object_memory(room_object.name, "can_move")
		if value != null:
			room_object.can_move = value as bool
			
		value = get_room_object_memory(room_object.name, "position")
		if value:
			# See: https://www.reddit.com/r/godot/comments/1f29jqy/how_to_convert_a_json_string_back_into_vector/
			room_object.position = str_to_var("Vector2" + value)
			
	update_navigation_polygon()
			
func update_room_memory(room_properties : Dictionary) -> void:
	self.room_memory = room_properties
	debug_room_memory()
	
func on_after_memory_updated() -> void:
	# Does nothing in base class.
	pass

func set_player_position_to_marker(marker_name : String) -> void:
	# Position player at first Marker2D we find, unless we're supposed to 
	# put the player to a specific marker's location.
	var marker_nodes := room_objects_root.find_children("*", "Marker2D")
	
	if marker_name == "" and len(marker_nodes) > 0:
		GodotLogger.info("No marker name specified. Positioning player at first marker found: ", marker_nodes[0].name)
		player.global_position = marker_nodes[0].global_position
		return
	
	for marker_node : Marker2D in marker_nodes:
		if marker_node.name == marker_name:
			GodotLogger.info("Positioning player at marker", marker_node.name)
			player.global_position = marker_node.global_position
			return
			
	GodotLogger.error("Cannot find marker position Player will be at default position.", {"marker": marker_name, "room": name})


func go_to_room(room_name : String, player_marker_name : String = "", save_current_state : bool = true) -> void:
	var level_name : String = get_parent().name
	go_to_room_in_other_level(level_name, room_name, player_marker_name, save_current_state)
	
func go_to_room_in_other_level(level_name : String, room_name : String, player_marker_name : String = "", save_current_state : bool = true) -> void:
	ingame_main.go_to_room(level_name, room_name, player_marker_name, save_current_state)

func get_display_name() -> String:
	if display_name:
		return Global.localize(display_name)
	else:
		return "[NO DISPLAY NAME] (%s)" % name

func say_localized(msg : String, animate : bool = true, swallow_next_click : bool = false) -> Signal:
	return hud.say(Global.localize(msg), animate, swallow_next_click)
	
func say(msg : String, animate : bool = true, swallow_next_click : bool = false) -> Signal:
	return hud.say(msg, animate, swallow_next_click)
	
func say_multiple_localized(messages: Array[String]) -> void:
	var  localized_messages : Array[String]
	for msg in messages:
		localized_messages.append(Global.localize(msg))
	hud.status_text.say_multiple(localized_messages, true)
	
func say_nothing():
	hud.say_nothing()
	
	
var die_on_next_click : bool = false
var die_title : String = ""
var die_message : String = ""

func die(title : String, message : String, wait_for_next_click : bool = true) -> void:
	if player:
		player.stop_moving()
		
	if wait_for_next_click:
		die_on_next_click = true
		die_title = title
		die_message = message
	else:
		die_on_next_click = false
		hud.show_you_died_dialog(Global.localize(title), Global.localize(message))
		die_message = ""
		
func ask_yes_no(title : String, message : String, wait_for_next_click : bool = true) -> void:
	hud.show_yes_no_dialog(title, message)
	
func pickup(obj : RoomObject, ignore_is_in_scene : bool = false, should_clear_active_room_object : bool = true) -> void:
	if not ignore_is_in_scene and not obj.is_in_scene:
		return
		
	if should_clear_active_room_object:
		clear_active_room_object()
		
	context_menu.add_inventory_item(obj.to_inventory_item())
	obj.set_is_in_scene(false)
	update_navigation_polygon()
	
	play_fx("Take")


func play_fx(name : String) -> void:
	await ingame_main.play_fx(name)


func remove_inventory_item(item_name : String, just_hide : bool = false) -> void:
	context_menu.remove_inventory_item(item_name, just_hide)

func get_room_object(obj_name : String) -> RoomObject:
	for obj in get_room_objects():
		if obj.name == obj_name:
			return obj
	return null


func get_room_objects() -> Array[RoomObject]:
	# Gets all nodes of type RoomObject under the "RoomElements" node.
	var untyped_room_objects = room_objects_root.find_children("*", "RoomObject")
	var room_objects : Array[RoomObject] = []
	room_objects.assign(untyped_room_objects)
	return room_objects


func inspect_room_object(obj : RoomObject) -> void:
	# Show inspection message if there is one, otherwise just the object name.
	var message : String = obj.inspect_message
	if len(message.strip_edges()) <= 0:
		say_localized(obj.get_display_name(), false, false)
	else:
		say_localized(message, true, false)
	
	

	
func interact_room_object(obj : RoomObject) -> void:
	# Disable move action. There's no puzzle in the game that would require moving things
	# and it rather confuses players.
	say(get_random_interaction_phrase())
	#if obj.can_move:
		#try_move_room_object(obj)
	#else:
		#say(get_random_interaction_phrase())

func get_random_interaction_phrase() -> String:
	var phrases = [
		"I don't know what to do with it.",
		"That doesn't seem useful right now.",
		"I can't figure out how to use this.",
		"Hmm...",
		"No idea what to do with this.",
		"That won't work.",
		"I'm not sure what to do.",
		"Use? But how?",
		"I don't care about it."
	]

	# Pick a random phrase from the list
	var random_index = randi() % phrases.size()
	return Global.localize(phrases[random_index])
	
func get_random_cannot_combine_phrase(item1: String, item2: String) -> String:
	var phrases = [
		"I don't know how to use %s and %s together.",
		"Hmm, %s and %s? That doesn’t seem right.",
		"I don’t think combining %s with %s will work.",
		"%s and %s? That’s not a good idea.",
		"Not sure how to make %s fit with %s.",
		"That’s a strange combo… %s with %s?",
		"%s and %s don’t seem to go together.",
		"Nope, I can’t think of how %s would work with %s.",
		"What would I even do with %s and %s together?",
		"I don’t see how %s would help with %s.",
		"No idea how %s and %s would interact."
	]

	# Pick a random phrase from the list
	var random_index = randi() % phrases.size()
	var random_phrase = phrases[random_index]
	# Replace %s with item1 and item2
	return Global.localize(random_phrase) % [item1, item2]

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	GodotLogger.info("Using inventory item. Action ID", action_id)
	if on_room_object:
		say(get_random_cannot_combine_phrase(inventory_item.display_name, on_room_object.get_display_name()))
	else:
		if inventory_item.inspect_message != "":
			say(Global.localize("%s") % [inventory_item.inspect_message])
		else:
			say(Global.localize("%s") % [inventory_item.display_name])

	
func try_move_room_object(obj : RoomObject) -> void:
	if obj.can_move:
		clear_active_room_object()
		obj.action_move(player.global_position)
		play_fx("Move")

func _on_inventory_item_selected(item : InventoryItem) -> void:
	#GodotLogger.info("Selected inventory item", obj)
	Global.handle_event()
	var action_id : String
	if active_room_object:
		action_id = "%s_%s" % [item.name, active_room_object.name]
	else:
		action_id = "%s" % item.name
	use_inventory_item(item, active_room_object, action_id)


func _on_context_menu_selected(action : Global.ACTION_VERBS) -> void:
	Global.handle_event()
	
	# 2025-10-31: Added this check to prevent user clicking something in the menu
	#             and triggering an action while there's still some text being displayed.
	if hud.is_saying_something():
		return
	
	match action:
		Global.ACTION_VERBS.QUIT:
			go_to_main_menu()
			
		Global.ACTION_VERBS.INSPECT:
			if active_room_object:
				inspect_room_object(active_room_object)
			else:
				say_localized("I don't see anything interesting here.")
				return

		Global.ACTION_VERBS.INTERACT:
			if active_room_object:
				interact_room_object(active_room_object)
			else:
				GodotLogger.info("Times")
				say_localized("What should I use?")
				return

		#Global.ACTION_VERBS.PUSH:
			#if active_room_object:
				#try_move_room_object(active_room_object)
			#else:
				#say_localized("There's nothing to be pushed.")
				#return
	
	
func show_context_menu() -> void:
	context_menu.show_menu()
	
	
func clear_active_room_object() -> void:
	active_room_object = null
	
	
func update_navigation_polygon() -> void:
	nav_region.bake_navigation_polygon(false)
	

	
func _on_room_object_event(obj : RoomObject, event_type : String) -> void:
	# Do nothing if we're waiting for a mouse click to complete a textbox.
	if is_waiting_for_status_text_click:
		return
		
	match event_type:
		"event_roomobject_selected":
			var global_mouse_pos := get_global_mouse_position()
			# If an object is clicked, navigate to center of its collision shape.
			# This gets the character into pretty good positions.
			var projected_pos := obj.get_collisionshape_center_global()
			GodotLogger.info("Shape pos", projected_pos)
			player.set_target_pos(projected_pos)
			# Say where we're headed to but don't swallow the next click so that the player can navigate somwehere else by clicking.
			say(Global.localize("go to %s") % obj.get_display_name(), false, false)
			clear_active_room_object()
		
		"event_roomobject_did_move":
			# Can get velocity through args, if needed.
			#var velocity : Vector2 = args[0]
			#GodotLogger.info("RoomObject velocity", velocity)
			update_navigation_polygon()
	
func player_arrived(at_object : RoomObject) -> void:
	# If player arrives at a door, try navigating through it.
	if at_object and at_object.name.begins_with("DoorTo") and auto_navigate_door(at_object):
		return
		
	# In other cases if arriving at an object, inspect the object.
	if at_object:
		# Test: Always inspect? Or is this annoying?
		if not at_object.has_been_inspected:
			# Some exceptions where constant repetitions are annoying.
			# For these we're remembering in the object whether it has been inspected and persist the inspection status.
			if at_object.name in [
				"ElevatorButtonUp",
				"ElevatorButtonDown",
				"Elevator"
			]:
				if get_room_object_memory(at_object.name, "IS_AUTO_INSPECTED", "NO") == "NO":
					at_object.has_been_inspected = true
					set_room_object_memory(at_object.name, "IS_AUTO_INSPECTED", "YES")
					inspect_room_object(at_object)
					return
				else:
					say_localized(at_object.get_display_name(), false, false)
					return
			else:
				at_object.has_been_inspected = true
				inspect_room_object(at_object)
				return
		else:
			say_localized(at_object.get_display_name(), false, false)
			return
			
		#if get_room_object_memory(at_object.name, "IS_AUTO_INSPECTED", "NO") == "NO":
			#set_room_object_memory(at_object.name, "IS_AUTO_INSPECTED", "YES")
			#inspect_room_object(at_object)
		#else:
			#say_localized(at_object.get_display_name(), false, false)
		
func _on_player_arrived_at_target_pos(at_object : RoomObject) -> void:
	active_room_object = at_object
	
	if at_object:
		#GodotLogger.info("Player arrived", at_object.name)
		show_context_menu()
	else:
		GodotLogger.info("Player arrived")
	
	player_arrived(at_object)


func is_floor_at_global_position(global_pos : Vector2) -> bool:
	var tile_position := tilemap_floor.local_to_map(tilemap_floor.to_local(global_pos))
	var is_floor := tilemap_floor.get_cell_tile_data(tile_position) != null
	return is_floor

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("mouse_click"):
		return

	if die_on_next_click:
		die_on_next_click = false
		hud.show_you_died_dialog(die_title, die_message)
		die_message = ""
		Global.handle_event()
		return
	


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("mouse_click"):
		return
		
	if not is_input_enabled:
		GodotLogger.info("Room input not enabled. Ignoring click.")
		return
		
	var global_mouse_pos := get_global_mouse_position()
	
	if is_floor_at_global_position(global_mouse_pos):
		clear_active_room_object()
		player.set_target_pos(global_mouse_pos)
	else:
		# When not clicking on a floor tile, don't move.
		player.stop_moving()
	
	emit_signal(mouse_clicked.get_name())

var is_transitioning : bool = false	

func go_to_main_menu() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	Transition.transition()
	await Transition.on_transition_finished
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
	is_transitioning = false
	
