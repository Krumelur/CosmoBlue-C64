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

enum Action { LOOK, HAND, ITEM }
const DOUBLE_CLICK_GRACE_MS := 400

var classic_controls : bool
var pending_action := Action.LOOK
var pending_item : InventoryItem
var pending_target : RoomObject
var hover_objects : Array[RoomObject]
var look_started_ms : int
var _show_room_name := true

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
	
## Place the room at the gameplay origin before its children enter the tree.
func _enter_tree() -> void:
	# Discard the placeholder's editor offset before navigation and actors use global coordinates.
	position = Vector2.ZERO


func _ready():
	GodotLogger._set_loglevel("info")
	
	update_language()
	
	context_menu = hud.context_menu
	classic_controls = Global.CLASSIC_CONTROLS
	context_menu.configure_controls(classic_controls)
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
	
	# Godot sends unhandled clicks in reverse scene order. Match that priority on hover.
	hover_objects = get_room_objects()
	hover_objects.reverse()
	for room_object in hover_objects:
		room_object.room_object_event.connect(_on_room_object_event)
		
	if classic_controls:
		# The HUD survives room changes. Replace any previous speech with the room name.
		hud.say_nothing()
		hud.status_text.visibility_changed.connect(_on_speech_visibility_changed)
		context_menu.show_action(false, null, null, get_display_name())
	else:
		say(get_display_name(), false, false)


## Suppresses the command throughout dialogue and refreshes it when speech ends.
func _on_speech_visibility_changed() -> void:
	if not is_inside_tree():
		return
	context_menu.action_line.visible = not hud.is_saying_something()
	if context_menu.action_line.visible:
		_refresh_action()
	else:
		context_menu.inventory_hover.hide()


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
		
## Returns whether a click on this object should try a room transition immediately.
func is_navigation_door(room_object : RoomObject) -> bool:
	return room_object.name.begins_with("DoorTo")


func auto_navigate_door(room_object : RoomObject) -> bool:
	# Helper function to navigate to a destination room and marker by using conventions.
	# Assumes that "DoorToFoo" will mean there is a room named "Foo" that the player can go
	# to.
	# The destination marker is built using the current room's name: "MarkerDoorToCurrenRoomName".
	if not room_object:
		return false
		
	if is_navigation_door(room_object):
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

## Shows the locked destination while walking, otherwise the object under the cursor.
## mouse_pos is the viewport position that triggered the refresh.
func _refresh_action(mouse_pos : Vector2 = get_viewport().get_mouse_position()) -> void:
	if hud.is_saying_something():
		# An arrival may reset the selected tile while the resulting text is open.
		context_menu.selection.hide()
		return
	var target := pending_target
	if not target and mouse_pos.y < context_menu.position.y - 2:
		for obj in hover_objects:
			if obj.is_under_mouse(mouse_pos):
				target = obj
				break
	var idle_text := get_display_name() if _show_room_name else ""
	context_menu.show_action(pending_action == Action.HAND, pending_item, target, idle_text, mouse_pos)


## Replaces any walk with the selected action and optional inventory item.
func _select_action(action : Action, item : InventoryItem = null) -> void:
	if player.nav_agent.target_position != Vector2.INF:
		player.stop_moving()
	pending_target = null
	pending_action = action
	pending_item = item
	_refresh_action()


func _on_inventory_item_selected(item : InventoryItem) -> void:
	#GodotLogger.info("Selected inventory item", obj)
	Global.handle_event()
	if classic_controls:
		if not is_input_enabled:
			return
		if item == pending_item:
			_select_action(Action.LOOK)
			# Some rooms count any item use as a puzzle attempt, even without a target.
			# Inspecting the tile must never trigger those effects.
			say_localized(item.inspect_message if item.inspect_message != "" else item.display_name)
		else:
			_select_action(Action.ITEM, item)
		return

	_use_item_on(item, active_room_object)


## Builds the puzzle key for item and its optional target in either control scheme.
func _use_item_on(item : InventoryItem, target : RoomObject) -> void:
	var action_id := "%s_%s" % [item.name, target.name] if target else item.name
	# Item handlers may free the item and synchronously refresh the HUD during dialogue.
	pending_item = null
	use_inventory_item(item, target, action_id)


func _on_context_menu_selected(action : Global.ACTION_VERBS) -> void:
	Global.handle_event()
	
	# 2025-10-31: Added this check to prevent user clicking something in the menu
	#             and triggering an action while there's still some text being displayed.
	if hud.is_saying_something():
		return
	
	if classic_controls and action == Global.ACTION_VERBS.INTERACT:
		if is_input_enabled:
			_select_action(Action.LOOK if pending_action == Action.HAND else Action.HAND)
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
		"event_roomobject_selected", "event_roomobject_double_clicked":
			if classic_controls:
				if not is_input_enabled or not context_menu.visible:
					return
				pending_target = obj
				if pending_action == Action.LOOK:
					look_started_ms = Time.get_ticks_msec()
					if event_type == "event_roomobject_double_clicked":
						pending_action = Action.HAND
				_refresh_action()
			# If an object is clicked, navigate to center of its collision shape.
			# This gets the character into pretty good positions.
			var projected_pos := obj.get_collisionshape_center_global()
			GodotLogger.info("Shape pos", projected_pos)
			player.set_target_pos(projected_pos)
			if not classic_controls:
				say(Global.localize("go to %s") % obj.get_display_name(), false, false)
			clear_active_room_object()
		
		"event_roomobject_did_move":
			# Can get velocity through args, if needed.
			#var velocity : Vector2 = args[0]
			#GodotLogger.info("RoomObject velocity", velocity)
			update_navigation_polygon()
	
## Handles automatic arrival effects and exits for the object reached, or null on the floor.
func player_arrived(at_object : RoomObject) -> void:
	if at_object and at_object.name.begins_with("DoorTo") and auto_navigate_door(at_object):
		return

	# The classic command is independent of whether a room calls this base method.
	if classic_controls:
		return

	# Touch auto-inspects only on first arrival.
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
		
## Check that target is still selected and gameplay still owns the input.
func _can_execute_action(target : RoomObject) -> bool:
	return (is_instance_valid(target) and target == pending_target and target.is_in_scene
		and is_input_enabled and context_menu.visible and not die_on_next_click
		and not hud.is_saying_something())


## Apply the selected command to target independently of the automatic arrival callback.
func _execute_pending_action(target : RoomObject) -> void:
	match pending_action:
		Action.LOOK:
			inspect_room_object(target)
		Action.HAND:
			interact_room_object(target)
		Action.ITEM:
			_use_item_on(pending_item, target)


## Resolves the collider at_object against the selected target before dispatching a command.
func _on_player_arrived_at_target_pos(at_object : RoomObject) -> void:
	if classic_controls:
		# A floor click may end beside an unrelated collider. Only act on explicit targets.
		if not pending_target:
			return
		# A blocked path can end at another object. Never act through it or use an item on it.
		if at_object != pending_target:
			_select_action(Action.LOOK)
			return
		# At close range the inspection text would swallow the second click.
		if pending_action == Action.LOOK and not is_navigation_door(at_object):
			var started := look_started_ms
			var remaining := DOUBLE_CLICK_GRACE_MS - (Time.get_ticks_msec() - started)
			if remaining > 0:
				await get_tree().create_timer(remaining / 1000.0).timeout
				if pending_target != at_object or pending_action != Action.LOOK or started != look_started_ms:
					return
		# A cutscene or death can start during the walk or the double-click window.
		if not is_inside_tree():
			return
		if not _can_execute_action(at_object):
			_select_action(Action.LOOK)
			return

	active_room_object = at_object
	
	if at_object:
		#GodotLogger.info("Player arrived", at_object.name)
		show_context_menu()
	else:
		GodotLogger.info("Player arrived")
	
	player_arrived(at_object)
	# A transition removes the old room synchronously and hands the HUD to the next room.
	if not classic_controls or not is_inside_tree():
		return
	# Recheck after the room hook. Exits, scripted dialogue and deaths consume the arrival.
	if _can_execute_action(at_object) and not is_navigation_door(at_object):
		_execute_pending_action(at_object)
	if is_inside_tree():
		_select_action(Action.LOOK)


func is_floor_at_global_position(global_pos : Vector2) -> bool:
	var tile_position := tilemap_floor.local_to_map(tilemap_floor.to_local(global_pos))
	var is_floor := tilemap_floor.get_cell_tile_data(tile_position) != null
	return is_floor

func _input(event: InputEvent) -> void:
	if classic_controls and is_input_enabled and context_menu.visible:
		# Only the idle label expires. Keep the click available for its normal action.
		if event.is_action_pressed("mouse_click") or event.is_action_pressed("mouse_cancel"):
			_show_room_name = false
		if event.is_action_pressed("mouse_cancel"):
			_select_action(Action.LOOK)
			Global.handle_event()
			return
		if event is InputEventMouseMotion and not pending_target and not hud.is_saying_something():
			_refresh_action(event.position)

	if not event.is_action_pressed("mouse_click"):
		return

	if die_on_next_click:
		die_on_next_click = false
		hud.show_you_died_dialog(die_title, die_message)
		die_message = ""
		Global.handle_event()
		return

	# Consume the press before GUI buttons or room objects can act on it.
	# Minigames hide the inventory and handle their own start clicks.
	if classic_controls and is_input_enabled and context_menu.visible and hud.is_saying_something():
		Global.handle_event()
		hud.status_text.advance()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("mouse_click"):
		return
		
	if not is_input_enabled:
		GodotLogger.info("Room input not enabled. Ignoring click.")
		return
		
	var global_mouse_pos := get_global_mouse_position()
	if classic_controls and event is InputEventMouseButton:
		global_mouse_pos = get_canvas_transform().affine_inverse() * event.position
	
	if classic_controls:
		_select_action(Action.LOOK)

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
	
