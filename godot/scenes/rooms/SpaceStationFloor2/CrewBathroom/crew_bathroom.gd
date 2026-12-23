
extends Room

class_name CrewBathroom

@onready var waterjets : Array = [
	$PositioningNode/NavigationRegion2D/RoomElements/WaterJet1,
	$PositioningNode/NavigationRegion2D/RoomElements/WaterJet2
]

@onready var waterjet_starter_positions : Array = [
	$PositioningNode/NavigationRegion2D/RoomElements/WaterJetStarterPos1,
	$PositioningNode/NavigationRegion2D/RoomElements/WaterJetStarterPos2
]

var waterjet_speeds : Array = [30, 40]

func on_after_memory_updated() -> void:
	say_room_introduction("What in the galaxy...? The sinks are hissing, the showers are steaming, and the toilet’s doing its best impression of a geyser. Some pipes must be blocked.")
	set_global_memory("HAS_SEEN_CREW_BATHROOM_MESS", "YES")
	play_fx("Dripping")

func _physics_process(delta: float) -> void:
	for i in range(0, 2):
		var wj : Sprite2D = waterjets[i]
		
		if i == 0 and $PositioningNode/NavigationRegion2D/RoomElements/SinkFixed1.is_in_scene:
			wj.visible = false
			continue
			
		if i == 1 and $PositioningNode/NavigationRegion2D/RoomElements/SinkFixed2.is_in_scene:
			wj.visible = false	
			continue
			
		wj.position += Vector2i(2, 1) * delta * waterjet_speeds[i]
		var wj_distance_travelled := wj.position.distance_to(waterjet_starter_positions[i].position)
		if wj_distance_travelled > 130:
			play_fx("Dripping")
			wj.position = waterjet_starter_positions[i].position

## A missing clip means the player already searched the drain, including in older saves.
func _drain_is_clogged() -> bool:
	return $PositioningNode/NavigationRegion2D/RoomElements/Clip.is_in_scene and get_room_memory("DRAIN_CLEANED") != "YES"


## Shows the obstruction when inspecting the exposed grate.
func inspect_room_object(obj : RoomObject) -> void:
	if obj.name == "DrainGrate" and _drain_is_clogged():
		say_localized("The drain is clogged with a thick layer of orbital poopcrete. Something’s glinting in there.")
	else:
		super(obj)


func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"DrainGrate":
			if _drain_is_clogged():
				say_localized("I’m not sticking my hand in there! I need drain cleaner. Or something just as corrosive.")
			elif $PositioningNode/NavigationRegion2D/RoomElements/Clip.is_in_scene:
				say_localized("There's something in there. Let me try and get it...CLIPPY!? No, just a regular paperclip.")
				pickup($PositioningNode/NavigationRegion2D/RoomElements/Clip)
			else:
				say_localized("There's nothinhg else in it.")
			
		"Shower1":
			say_localized("This shower would boil me like a lobster.")
			
		"Shower2":
			say_localized("This shower doesn't work.")
			
		_:
			if obj.name.begins_with("Sink"):
				say_localized("I cannot touch this, it's too hot.")
			elif obj.name.begins_with("ToiletFlooded"):
				say_localized("Ugh. I don't want to put my hands into this...stuff.")
			else:
				super(obj)

func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:	
	match action_id:
		"GlassOfSpaceCola_DrainGrate":
			if not _drain_is_clogged():
				super(inventory_item, on_room_object, action_id)
				return

			remove_inventory_item("GlassOfSpaceCola")
			context_menu.add_inventory_item(InventoryItem.empty_glass())
			set_room_memory("DRAIN_CLEANED", "YES")
			say_localized("It hisses. It bubbles. The poopcrete dissolves.")

		"Plunger_ToiletFlooded1":
			say_localized("Success! This one's unblocked! The water pressure is falling.")
			$PositioningNode/NavigationRegion2D/RoomElements/ToiletFlooded1.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/Toilet1.set_is_in_scene(true)
			
			$PositioningNode/NavigationRegion2D/RoomElements/FloodedTile1.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/FloodedTile2.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/FloodedTile3.set_is_in_scene(false)
			
			$PositioningNode/NavigationRegion2D/RoomElements/Sink1.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/SinkFixed1.set_is_in_scene(true)
			$PositioningNode/NavigationRegion2D/RoomElements/Sink2.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/SinkFixed2.set_is_in_scene(true)
			
			check_puempel()
			
		"Plunger_ToiletFlooded2":
			say_localized("Achievement unlocked: Toilet fixed. The water pressure is much lower now.")
			$PositioningNode/NavigationRegion2D/RoomElements/ToiletFlooded2.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/Toilet2.set_is_in_scene(true)
			
			$PositioningNode/NavigationRegion2D/RoomElements/FloodedTile4.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/FloodedTile5.set_is_in_scene(false)
			
			
			$PositioningNode/NavigationRegion2D/RoomElements/Shower1.set_is_in_scene(false)
			$PositioningNode/NavigationRegion2D/RoomElements/ShowerFixed1.set_is_in_scene(true)
			
			check_puempel()
			
		_:
			super(inventory_item, on_room_object, action_id)

func check_puempel() -> void:
	if $PositioningNode/NavigationRegion2D/RoomElements/Toilet1.is_in_scene and $PositioningNode/NavigationRegion2D/RoomElements/Toilet2.is_in_scene:
		$PositioningNode/NavigationRegion2D/RoomElements/DrainGrate.set_is_in_scene(true)
		remove_inventory_item("Plunger")
		say_localized("My selfmade Pümpel 3000 broke and the parts got sucked down the toilet. What a sad day. But at least the blockage is cleared.")

var is_dead : bool = false

func _on_area_entered(area: Area2D) -> void:
	var parent_name := area.get_parent().name
	if parent_name == "WaterJet1" and $PositioningNode/NavigationRegion2D/RoomElements/SinkFixed1.is_in_scene:
		return
		
	if parent_name == "WaterJet2" and $PositioningNode/NavigationRegion2D/RoomElements/SinkFixed2.is_in_scene:
		return
		
	if parent_name == "WaterJet3" and $PositioningNode/NavigationRegion2D/RoomElements/ShowerFixed1.is_in_scene:
		return
	
	if parent_name.begins_with("WaterJet") and not is_dead:
		is_dead = true
		die("Boiled Over: You Are Dead.", "The scorching water jet hits you square on, sending you sprawling. As the burning sensation overtakes you, a single thought bubbles up: ‘At least I’m cleaner than ever.’ Retry or give up?", false)
