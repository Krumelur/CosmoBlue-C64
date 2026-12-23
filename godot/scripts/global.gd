extends  Node

# Internal switch only. Legacy save preferences must not override the control scheme.
const CLASSIC_CONTROLS := true

# Save format version, independent of the game release number.
const SAVE_VERSION := 1

func localize(s : String) -> String:
	var localized = tr(s.strip_edges())
	return localized
	
enum ACTION_VERBS {
	WALK,
	INSPECT,
	PUSH,
	INTERACT,
	RETRY,
	QUIT,
	YES,
	NO
}

var active_room : Room
var game_resolution : Vector2 = Vector2(320, 200)
var global_memory : Dictionary = {}

func handle_event() -> void:
	get_viewport().set_input_as_handled()



## Saves data as JSON in the game's user directory.
## path is the relative folder, filename is the save file, and data is the value to serialize.
func _save_json(path : String, filename : String, data) -> void:
	var user_directory := ProjectSettings.globalize_path("user://")
	if not user_directory.is_absolute_path():
		user_directory = ProjectSettings.globalize_path("res://").path_join(user_directory)
	var save_directory := user_directory.path_join(path)
	if DirAccess.make_dir_recursive_absolute(save_directory) != OK:
		GodotLogger.error("Could not create save directory", save_directory)
		return

	var save_path := save_directory.path_join(filename)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if not file:
		GodotLogger.error("Could not open save file", save_path)
		return
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	
	
	
func _load_json(path : String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return null
	
	var json_string := file.get_as_text()
	file.close()
		
	var data : Variant = JSON.parse_string(json_string)
	if data == null:
		GodotLogger.error("Failed to load JSON from path", path)
	return data

	
func load_room_objects_memory(level : String, room_name :String) -> Dictionary:
	#GodotLogger.info("Loading room objects properties", {"Level": level, "Room" : room_name})
	var data : Variant = _load_json("user://gamestate/%s/%s_RoomObjects.json" % [level, room_name])
	if not data:
		GodotLogger.info("No saved room object properties found. Returning empty dictionary.")
		data = {}
	return data as Dictionary
	
func load_room_memory(level : String, room_name :String) -> Dictionary:
	#GodotLogger.info("Loading room objects properties", {"Level": level, "Room" : room_name})
	var data : Variant = _load_json("user://gamestate/%s/%s.json" % [level, room_name])
	if not data:
		GodotLogger.info("No saved room properties found. Returning empty dictionary.")
		data = {}
	return data as Dictionary
	
func load_global_memory() -> void:
	var data : Variant = _load_json("user://gamestate/global.json")
	if not data:
		GodotLogger.info("No saved global properties found. Returning empty dictionary.")
		data = {}
	self.global_memory = data
	
func load_inventory() -> Array[InventoryItem]:
	var data : Variant = _load_json("user://gamestate/inventory.json")
	if not data:
		GodotLogger.info("No saved inventory data found. Returning empty array.")
		return []
	else:
		var inventory : Array[InventoryItem] = []
		for item in data:
			var texture : Texture2D = load(item["texture"])
			var item_name :String = item["name"]
			var display_name : String = item["display_name"]
			var inspect_message : String = item.get("message", "")
			
			var inventory_item : InventoryItem = InventoryItem.new(texture, item_name, display_name, inspect_message)
			inventory.append(inventory_item)
		return inventory
	

func save_room_objects_properties(level : String, room_name : String, room_objects_memory : Dictionary) -> void:
	_save_json("gamestate/%s" % level, "%s_RoomObjects.json" % room_name, room_objects_memory)
	
func save_room_properties(level : String, room_name : String, room_memory : Dictionary) -> void:
	_save_json("gamestate/%s" % level, "%s.json" % room_name, room_memory)
	
func save_global_memory() -> void:
	_save_json("gamestate", "global.json", self.global_memory)
	
func save_player(level : String, room_name : String, player_marker_name : String) -> void:
	_save_json("gamestate", "player.json", {
		"save_version" : SAVE_VERSION,
		"level_name" : level,
		"room_name" : room_name,
		"player_marker_name" : player_marker_name
	})


func load_player() -> Dictionary:
	var data : Variant = _load_json("user://gamestate/player.json")
	if data:
		return data as Dictionary
	else:
		return {}
		
func has_played_game_before() -> bool:
	var player_data := load_player()
	if not player_data:
		return false
		
	if player_data.has("level_name") and not player_data["level_name"]:
		return false
		
	if player_data.has("room_name") and not player_data["room_name"]:
		return false
		
	if not player_data.has("level_name")  or not player_data["level_name"]:
		return false
		
	return true
		
		
	

func save_inventory(inventory : Array[InventoryItem]) -> void:
	# Save inventory.
	var inventory_data : Array[Dictionary] = []
	for item : InventoryItem in inventory:
		var item_save_data := item.get_save_data()
		inventory_data.append(item_save_data)
	_save_json("gamestate", "inventory.json", inventory_data)
	
func set_global_memory(key : String, value : String) -> void:
	if value == "":
		if self.global_memory.has(key):
			self.global_memory.erase(key)
	else:
		self.global_memory[key] = value
	debug_global_memory()

	
func get_global_memory(key : String, default_value : String = "") -> String:
	debug_global_memory()
	var value = global_memory.get(key, null)
	
	if value == null:
		return default_value
		
	return value as String
	
func debug_global_memory() -> void:
	GodotLogger.info("Global memory", self.global_memory)
	
func delete_game_state() -> void:
	# Delete only files but not entire folder structure.
	# Background: On macOs there can be .DS_Store files which Godot does not see.
	# If theses are not deleted, deleting the folder will fail (because it is not empty *sigh*).
	# If folder deletion fails, not all game state is erased and the came won't work as expected.
	# That's why we keep the folders and only care about the data in them.
	delete_files_in_folder_recursive("user://gamestate")
	#delete_folder("user://gamestate")


func delete_files_in_folder_recursive(folder_path: String) -> bool:
	var dir = DirAccess.open(folder_path)
	var err
	if dir:
		# Delete all files inside the folder first
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.begins_with("."):  # Skip '.' and '..'
				continue
				
			GodotLogger.info("DELETING", file_name)
			
			var file_path = folder_path + "/" + file_name
			if dir.file_exists(file_path):
				err = dir.remove(file_path)
				if err != OK:
					print("Failed to delete file: ", file_path)
					return false
			elif dir.dir_exists(file_path):
				if not delete_files_in_folder_recursive(file_path):  # Recursive call for subfolders
					return false
			
			file_name = dir.get_next()
		dir.list_dir_end()
		
		return true
	else:
		print("Folder does not exist or cannot be opened: ", folder_path)
		return false
		
func delete_folder(folder_path: String) -> bool:
	var dir = DirAccess.open(folder_path)
	var err
	if dir:
		# Delete all files inside the folder first
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			GodotLogger.info("DELETING", file_name)
			if file_name.begins_with(".") and not file_name.begins_with(".DS_Store"):  # Skip '.' and '..'
				continue
			
			var file_path = folder_path + "/" + file_name
			if dir.file_exists(file_path):
				err = dir.remove(file_path)
				if err != OK:
					print("Failed to delete file: ", file_path)
					return false
			elif dir.dir_exists(file_path):
				if not delete_folder(file_path):  # Recursive call for subfolders
					return false
			
			file_name = dir.get_next()
		dir.list_dir_end()
		
		# Now delete the empty folder
		err = dir.remove(folder_path)
		if err == OK:
			print("Folder deleted successfully: ", folder_path)
			return true
		else:
			print("Failed to delete folder: ", folder_path)
			return false
	else:
		print("Folder does not exist or cannot be opened: ", folder_path)
		return false
