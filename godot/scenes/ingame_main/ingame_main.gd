extends Node

class_name InGameMain

@onready var rooms_root : Node = $Rooms
@onready var hud : Hud = $HUD
@onready var fx : Node = $FX

func play_fx(name : String) -> void:
	var audio : AudioStreamPlayer = fx.find_child(name, false)
	
	if not audio:
		GodotLogger.error("Missing audio file", name)
		return
	
	audio.play()
	await audio.finished

func go_to_room(level_name : String, room_name : String, player_marker_name : String = "", save_current_state : bool = true) -> void:
	hud.show_spaceflight_stats(false)
	
	if Global.active_room != null:
		if save_current_state:
			var current_level_name : String = Global.active_room.get_parent().name
			GodotLogger.info("Current level and room", {'level': current_level_name, 'room': Global.active_room.name})
			
			# Save room object properties of the room we're about to leave.
			Global.active_room.collect_room_objects_memory()
			Global.save_room_objects_properties(current_level_name, Global.active_room.name, Global.active_room.room_objects_memory)
			
			# Save room properties.
			Global.save_room_properties(current_level_name, Global.active_room.name, Global.active_room.room_memory)
			
			# Save inventory so that it is available if the game is continued later.
			Global.save_inventory(hud.context_menu.inventory)
			
			# Save global settings.
			Global.save_global_memory()
		
		# Remove active room from scene tree.
		Global.active_room.get_parent().remove_child(Global.active_room)
		Global.active_room.queue_free()
		Global.active_room = null
	
	GodotLogger.info("New level and room", {'level': level_name, 'room': room_name})
	# Create instance of new room and add to scene tree.
	var room : Room = null
	var level_node := rooms_root.find_child(level_name, false)
	var room_placeholders := level_node.get_children().filter(func x(room_node): return room_node is InstancePlaceholder)
	for room_placeholder : InstancePlaceholder in room_placeholders:
		if room_placeholder.name == room_name:
			room = room_placeholder.create_instance()
			# When using create_instance() the node's name (in this case the room) is not set 
			# to what the name is in the scene tree. For example, the "LivingRoom" would not be named like that,
			# but instead "@Node2D@". 
			# We're using the room name as a key in a dictionary to remember object properties and therefore need
			# a predictable name. Using the placeholder's name directly won't work because node names must be unique within
			# the same parent. We'd end up with "LivingRoom2". To avoid this, we construct the room node's name using a prefix
			# plus the placeholder name.
			room.name = "Room_%s" % room_placeholder.name
			GodotLogger.info("Activating room", room.name)
			room.set_player_position_to_marker(player_marker_name)
			# Updating room properties could happen in _ready() of the room but then the "name" is not set yet,
			# because _ready() is called while running create_instance() and only afterwards do we get an opportunity to set
			# the correct name.
			var room_objects_properties := Global.load_room_objects_memory(level_name, room.name)
			room.update_room_objects_memory(room_objects_properties)
			
			var room_properties := Global.load_room_memory(level_name, room.name)
			room.update_room_memory(room_properties)
			
			if save_current_state:
				# Save where the player is in the new room.
				Global.save_player(level_name, room_placeholder.name, player_marker_name)
			
			# Callback to give rooms a chance to use now set memory.
			room.on_after_memory_updated()
			
			break
			
	if not room:
		GodotLogger.fatal("Failed to go to room", room_name)
		return
	
	Global.active_room = room
	Global.active_room.position = Vector2.ZERO

func load_savegame(force_level : String = "", force_room :String = "", force_player_marker_name :String = "") -> void:
	# Read global properties.
	Global.load_global_memory()
	
	# Read inventory from disk.
	var loaded_inventory := Global.load_inventory()
	hud.context_menu.clear_inventory()
	for loaded_item in loaded_inventory:
		hud.context_menu.add_inventory_item(loaded_item)
	
	# Read player data (info about last room)
	var player_data := Global.load_player()
	var room_name : String = force_room
	var level_name : String = force_level
	var player_marker_name : String = ""
	
	if force_level != "" or force_room != "":
		level_name = force_level
		room_name = force_room
		player_marker_name = force_player_marker_name
		go_to_room(level_name, room_name, player_marker_name, true)
		return
		
	if Global.has_played_game_before():
		room_name = player_data["room_name"]
		level_name = player_data["level_name"]
		player_marker_name = player_data["player_marker_name"]
		# Saving current state here seems wrong. 
		# Eymple: Player is in hangar and has taken inventory from shuttle.
		#         Then player presses hangar door button which opens door and player will die.
		#         Die dialog's retry will call load_savegame().
		#         If last param below is TRUE, go_to_room() will store current room memory and this means
		#         it will save HAS_GRABBED_INVENTORY = YES.
		#         After retry, player is back in hangar without inventory but cannot get
		#         it either because room memory was saved and indicates player has inventory already.
		#go_to_room(level_name, room_name, player_marker_name, true)
		go_to_room(level_name, room_name, player_marker_name, false)
	else:
		room_name = "MainMenu"
		level_name = "Menu"
		go_to_room(level_name, room_name, player_marker_name, false)
		

func position_window() -> void:
	pass
	# Get the size of the primary screen
	#var screen_size = DisplayServer.screen_get_size()

	# Set window width to what you've configured in the project settings or define here
	#var window_width = DisplayServer.window_get_size().x
	
	# Calculate the position to place the window on the far right edge
	#var position_x = 3640
	#var position_y = -200  # You can adjust this value for the desired vertical positioning

	# Set the window position to the calculated coordinates
	#DisplayServer.window_set_position(Vector2(position_x, position_y))

func _ready() -> void:
	position_window()
	
	if not Global.has_played_game_before():
		load_savegame("HomeOnPlanetEarth", "Bedroom")
	else:
		load_savegame()
		
	#load_savegame("SpaceStationFloor2", "RecreationRoom")
	#load_savegame("SpaceStationFloor1", "DisableVacuumBot")
	#load_savegame("SpaceStationFloor1", "WasteProcessing")
	#load_savegame("SpaceStationFloor1", "ControlRoom")
	#load_savegame("HomeOnPlanetEarth", "LivingRoom")
	#load_savegame("HomeOnPlanetEarth", "Garage")
	#load_savegame("Moon", "MoonTeleporter")
	#load_savegame("Moon", "MoonSecretCave2")
	#load_savegame("SpaceStationFloor1", "Hangar")
	#load_savegame("SpaceStationFloor1", "PowerCore")
	#load_savegame("SpaceStationFloor2", "LunarLander")
	#load_savegame("SpaceStationFloor2", "CrewBathroom")
	#load_savegame("SpaceStationFloor2", "MainAisleFloor2")
	#load_savegame("SpaceStationFloor2", "MasterCabin")
	#load_savegame("FlightToSpaceStation", "SpaceFlight")
	#load_savegame("SpaceStationFloor3", "SpaceStationTeleporterRoom")
	#load_savegame("SpaceStationFloor3", "SecurityLock")
	#load_savegame("SpaceStationFloor3", "MainAisleFloor3")
	#load_savegame("SpaceStationFloor3", "Reception")
	#load_savegame("SpaceStationFloor3", "VRDeck")
	#load_savegame("SpaceStationFloor3", "ChompChampVR")
	#load_savegame("SpaceStationFloor3", "OrbitalInvadersVR")
	#load_savegame("SpaceStationFloor3", "SpaceStationTeleporterRoom")
	#load_savegame("SpaceStationFloor3", "TeleporterMiniGameRoom")∫
	#load_savegame("SpaceStationFloor3", "CrewGalleyRoom")
	#load_savegame("TheEnd", "Kitchen")
	
