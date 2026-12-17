extends Room

class_name PowerCore


@onready var active_reactor_objects = [
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorActive1,
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorActive2,
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorActive3
]

@onready var inactive_reactor_objects = [
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorInactive1,
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorInactive2,
	$PositioningNode/NavigationRegion2D/RoomElements/BioReactorInactive3
]

var plant_objects = [
	null,
	null,
	null
]

func set_plant_object(index : int, plant_name : String) -> void:
	plant_objects[index] = plant_name
	set_room_memory("PLANT_OBJECTS", JSON.stringify(plant_objects))

func on_after_memory_updated():
	var plant_json := get_room_memory("PLANT_OBJECTS", '["", "ChuckThePlant2", ""]')
	plant_objects = JSON.parse_string(plant_json)
	GodotLogger.info("Plant objects", plant_objects)
	say_room_introduction("The station's power core is using bio reactors. Something about chloroplasts cranking out electrons, which are siphoned off through bio-engineered conduits. Basic bio-genetic processes.")
	
func is_reactor_active(num : int) -> bool:
	return (active_reactor_objects[num - 1].is_in_scene == true) and (inactive_reactor_objects[num - 1].is_in_scene == false)
	
func get_num_active_reactors() -> int:
	var num_active : int = 0
	for i in range(1, 4):
		if is_reactor_active(i):
			num_active = num_active + 1
	return num_active
	
func take_plant_from_reactor(num : int) -> void:
	pickup(room_objects_root.find_child(plant_objects[num - 1]), true)
	set_plant_object(num -1, "")
	active_room_object = inactive_reactor_objects[num -1]
	active_reactor_objects[num - 1].set_is_in_scene(false)
	inactive_reactor_objects[num - 1].set_is_in_scene(true)
	update_control_panel()
	if get_num_active_reactors() <= 0:
		await say_localized("This is the last active bio reactor. If I remove...")
		play_fx("TurnOff")
		go_to_room("PowerCoreDark", "", false)
	
func put_plant_into_reactor(plant_name : String, num : int) -> void:
	context_menu.remove_inventory_item(plant_name)
	var plant_obj : RoomObject = room_objects_root.find_child(plant_name, false) as RoomObject
	set_plant_object(num - 1, plant_obj.name)
			
	active_room_object = active_reactor_objects[num -1]
	active_reactor_objects[num - 1].set_is_in_scene(true)
	inactive_reactor_objects[num - 1].set_is_in_scene(false)
	say_localized("I've put the plant into the reactor and it started running.")
	play_fx("Startup")
	update_control_panel()
	
func update_control_panel() -> void:
	if get_num_active_reactors() == 3:
		set_global_memory("POWER_CORE_FIXED", "YES")
		$PositioningNode/NavigationRegion2D/RoomElements/ControlPanelWarning.set_is_in_scene(false)
		$PositioningNode/NavigationRegion2D/RoomElements/ControlPanelOk.set_is_in_scene(true)
	else:
		set_global_memory("POWER_CORE_FIXED", "NO")
		$PositioningNode/NavigationRegion2D/RoomElements/ControlPanelWarning.set_is_in_scene(true)
		$PositioningNode/NavigationRegion2D/RoomElements/ControlPanelOk.set_is_in_scene(false)
		
func interact_room_object(obj: RoomObject) -> void:
	if obj.name.begins_with("BrokenPlant"):
		say_localized("There's nothing I can do for these poor creatures.")
		return
		
	match obj.name:
		"BioReactorActive1":
			take_plant_from_reactor(1)
				
		"BioReactorActive2":
			take_plant_from_reactor(2)
				
		"BioReactorActive3":
			take_plant_from_reactor(3)
			
		"BioReactorInactive1":
			say_localized("There's nothing in this reactor I could take or use.")
		
		"BioReactorInactive2":
			say_localized("There's nothing in this reactor I could take or use.")
			
		"BioReactorInactive3":
			say_localized("There's nothing in this reactor I could take or use.")
			
		"ControlPanelWarning":
			say_localized("I should focus on the reactors.")
		
		"ControlPanelOk":
			say_localized("Never change a running sytem.")

		_:
			super(obj)

func inspect_room_object(obj : RoomObject) -> void:
	match  obj.name:
		"ControlPanelWarning":
			var num_active : int = get_num_active_reactors()
			if num_active == 1:
				super(obj)
			elif num_active == 2:
				say_localized("The panel is showing two reactors being online and power levels are semi-stable.")
		
		_ :
			super(obj)


func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	if on_room_object != null and inventory_item.name.begins_with("ChuckThePlant"):
		if on_room_object.name.begins_with("BioReactorActive"):
			say_localized("This reactor is already active.")
			return
		elif on_room_object.name.begins_with("BioReactorInactive"):
			match on_room_object.name:
				"BioReactorInactive1":
					put_plant_into_reactor(inventory_item.name, 1)
					return
					
				"BioReactorInactive2":
					put_plant_into_reactor(inventory_item.name, 2)
					return
					
				"BioReactorInactive3":
					put_plant_into_reactor(inventory_item.name, 3)
					return

	super(inventory_item, on_room_object, action_id)
