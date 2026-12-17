extends StaticBody2D

class_name RoomObject

@export var display_name : String
@export var inventory_description : String
@export_multiline var inspect_message : String
@export var can_move : bool = false
@export var can_interact : bool = false # Currently unused. Originally, this disabled the context menu action to interact.
@export var inventory_item_texture : Texture2D
# Used to indicate if the object is part of the scene. If false it will be invisible at runtime. 
# Use case: an object that can be discovered and picked up.
@export var is_in_scene : bool = true 

@export var move_speed : int = 30
@export var max_move_distance : int = 10
var sprites : Array[Node2D]
var collision_shape : CollisionShape2D
var move_direction : Vector2 = Vector2.INF
var move_start_pos : Vector2

# In-memory only flag if object has been inspected.
# Object lifetime is tied to room. Anytime user comes back into a room,
# objects will be auto inspected again (their description will be displayed).
var has_been_inspected : bool = false

signal room_object_event(obj : RoomObject, event_type : String)

var flash_tween : Tween

func flash(start_color : Color = Color.WHITE, end_color : Color = Color.DARK_GRAY) -> void:
	var flash_sprite : Node2D
	
	if sprites and sprites.size() > 0:
		flash_sprite = sprites[0]
		
	if not flash_sprite:
		return
		
	if flash_tween and flash_tween.is_valid():
		flash_tween.kill()

	flash_sprite.modulate = Color.WHITE

	flash_tween = create_tween()
	flash_tween.tween_property(flash_sprite, "modulate", start_color, 0.8) 
	flash_tween.tween_property(flash_sprite, "modulate", end_color, 0.8)
	flash_tween.set_loops(0)

func to_inventory_item() -> InventoryItem:
	var desc : String = inventory_description
	if desc.is_empty():
		desc = inspect_message
	return InventoryItem.new(get_inventory_item_texture(), name, get_display_name(), desc)

func get_inventory_item_texture() -> Texture2D:
	if inventory_item_texture:
		return inventory_item_texture
	
	# Fallback to sprite texture. Resize.
	# This is only meant to be used during development.
	if len(sprites) > 0:
		GodotLogger.warn("Object has no inventory item texture. Falling back to first sprite.", name)
		if sprites[0] is Sprite2D:
			# Load the original texture
			var original_texture: Texture2D = sprites[0].texture.duplicate()
			# Get the image data from the texture
			var image: Image = original_texture.get_image()
			# Resize the image
			image.resize(16, 16, Image.INTERPOLATE_LANCZOS)
			# Create a new texture from the resized image
			var new_texture: Texture2D = ImageTexture.create_from_image(image)
			return new_texture
		else:
			GodotLogger.warn("First sprite is no Sprite2D! Cannot get texture!", name)
		
	return null


func action_move(global_player_pos : Vector2) -> void:
	move_direction = (global_position - global_player_pos).normalized()
	move_start_pos = position

func get_display_name() -> String:
	if display_name:
		return Global.localize(display_name)
	else:
		return "[NO DISPLAY NAME] (%s)" % name

func _ready() -> void:
	# Find all sprites which are children so that we can detect clicks on them.
	for node in find_children("*", "", true):
		if node is Sprite2D or node is AnimatedSprite2D:
			sprites.append(node)
			
		if node is CollisionShape2D:
			collision_shape = node as CollisionShape2D
			
	set_is_in_scene(is_in_scene)
		

func set_is_in_scene(in_scene : bool) -> void:
	if in_scene:
		is_in_scene = true
		visible = true
		collision_shape.disabled = false
	else:
		is_in_scene = false
		visible = false
		collision_shape.disabled = true
	
func is_point_in_collisionshape(shape : CollisionShape2D, global_pos : Vector2) -> bool:
	# Checks if a point is within the collision shape of a RoomObject.
	var query := PhysicsPointQueryParameters2D.new()
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.position = global_pos
	
	var result := get_world_2d().direct_space_state.intersect_point(query, 1)
	
	for entry in result:
		if not entry.collider is RoomObject:
			continue
		#GodotLogger.info("Collided with:", entry)
		if entry.collider.collision_shape == shape:
			return true
			
	return false
	
func get_collisionshape_center_global() -> Vector2:
	var rect : Rect2 = collision_shape.shape.get_rect()
	var rect_center : Vector2 = rect.get_center()
	return collision_shape.global_position + rect_center

func _unhandled_input(event: InputEvent) -> void:
	# Don't report clicks on objects that should currently not be part of the scene.
	if not is_in_scene:
		return
		
	if event.is_action_pressed("mouse_click"):
		var global_mouse_pos = get_global_mouse_position()
		for sprite in sprites:
			var sprite_local_pos = sprite.get_local_mouse_position()
			if sprite is Sprite2D:
				if sprite.is_pixel_opaque(sprite_local_pos):
					GodotLogger.info("Clicked room object", name)
					emit_signal(room_object_event.get_name(), self, "event_roomobject_selected")
					Global.handle_event()
					break
				elif sprite.texture.resource_path.contains("/object_passage") or sprite.texture.resource_path.contains("/object_slidingdoor") :
					# Special treatment for objects  using textures "object_passage*".
					# If the empty area of the door frame is clicked we still want to detect it as a click on
					# the object.
					var sprite_rect : Rect2 = sprite.get_rect()
					if sprite_rect.has_point(sprite_local_pos):
						GodotLogger.info("Clicked passage/door frame of object", sprite.name)
						emit_signal(room_object_event.get_name(), self, "event_roomobject_selected")
						Global.handle_event()
						break
			elif sprite is AnimatedSprite2D:
				var anim := sprite as AnimatedSprite2D
				var frames := anim.sprite_frames
				if frames and anim.animation != "":
					# Use current frame texture to build a rect, similar idea to get_rect()
					var tex := frames.get_frame_texture(anim.animation, anim.frame)
					if tex:
						var size := tex.get_size()
						# If your AnimatedSprite2D is centered, this matches Sprite2D’s rect logic
						var sprite_rect : Rect2 = Rect2(-size * 0.5, size)
						if sprite_rect.has_point(sprite_local_pos):
							GodotLogger.info("Clicked AnimatedSprite2D of room object", anim.name)
							emit_signal(room_object_event.get_name(), self, "event_roomobject_selected")
							Global.handle_event()
							break

func _physics_process(delta: float) -> void:
	if not is_in_scene:
		return
		
	if move_direction != Vector2.INF:
		# Check if we're currently colliding, this can happen if two object overlap,
		# for example a chair standing near or partially under a table.
		var does_currently_collide := move_and_collide(Vector2.ZERO, true, 0.08, true) != null
		if does_currently_collide:
			move_direction = Vector2.INF
			return
			
		var velocity := move_direction * move_speed
		#var did_collide := move_and_collide(velocity * delta) != null
		var did_collide := move_and_collide(velocity * delta, false, 0.08, true) != null
		if did_collide or position.distance_to(move_start_pos) > max_move_distance:
			move_direction = Vector2.INF
			velocity = Vector2.ZERO
			
		emit_signal("room_object_event", self, "event_roomobject_did_move")
			
