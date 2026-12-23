extends SceneTree
# Renders a room scene at 320x200 without game logic.
# Usage: Godot --path Godot -s <this file> -- <scene.tscn> <out_prefix> [<art_objects_dir>]
# Writes <out_prefix>_full/_bg/_obj/_env.png.
# With <art_objects_dir>: object textures are replaced by their C64 versions
# (<dir>/fixed/<name>.png, else <dir>/auto/<name>.png, MC-native = half width) and every
# sprite is snapped to an even x position so its C64 pixels line up with the screen.

func _initialize() -> void:
	capture.call_deferred()

var objinfo := {}   # name -> exported RoomObject properties (read before scripts are removed)

func _strip(node: Node, hidden: Array) -> void:
	var in_scene = node.get("is_in_scene")
	if in_scene == false:
		hidden.append(node)
	var scr = node.get_script()
	if scr and scr.resource_path.ends_with("room_object.gd"):
		objinfo[node.name] = {
			"display_name": node.get("display_name"),
			"inspect_message": node.get("inspect_message"),
			"inventory_description": node.get("inventory_description"),
			"is_in_scene": in_scene != false,
		}
	node.set_script(null)
	if node is CPUParticles2D:      # the star field: the same stars in every render, standing still
		var p := node as CPUParticles2D
		p.use_fixed_seed = true
		p.seed = 17
		p.speed_scale = 0.0
		p.restart()
	for child in node.get_children():
		_strip(child, hidden)

# The game's own mouse pointer (autoload ClassicCursor, Godot 1.2.0) is drawn into the
# viewport, so it would be in the renders wherever the mouse happens to be.
func _hide_pointer() -> void:
	var c := root.get_node_or_null("ClassicCursor") as CanvasLayer
	if c:
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.visible = false

var art_dir := ""

func _c64_texture(tex: Texture2D, anim := "") -> Texture2D:
	if tex == null:
		return null
	var file := tex.resource_path
	if tex is AtlasTexture and tex.atlas and tex.atlas.resource_path == "res://assets/cat.png":
		# Jerrick: all frames are the same picture, only the sleeping one is drawn for the C64
		file = "res://assets/objects/cat%s.png" % ("_sleeping" if anim == "sleeping" else "")
	var name := file.get_file().get_basename()
	var subs := ["fixed", "auto"]
	if not file.begins_with("res://assets/objects/"):
		subs = ["fixed"]                        # other pictures: only when redrawn by hand
		if not FileAccess.file_exists(art_dir.path_join("fixed").path_join(name + ".png")):
			return null
	for sub in subs:
		var path := art_dir.path_join(sub).path_join(name + ".png")
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			img.resize(img.get_width() * 2, img.get_height(), Image.INTERPOLATE_NEAREST)
			return ImageTexture.create_from_image(img)
	print("no C64 version for ", name)
	return null

# Where Godot really draws a node: with "snap 2D transforms to pixel" every level of the
# tree is rounded on its own (floor(parent + position + 0.5)), so a parent at x=-6.5 ends
# up at -7, not -6.5. Node2D chain only, no scaling or rotation (true for the rooms).
func _drawn_origin(node: Node) -> Vector2:
	var chain: Array = []
	var n := node
	while n != null and n is Node2D:
		chain.push_front(n)
		n = n.get_parent()
	var o := Vector2.ZERO
	for c in chain:
		o = (o + (c as Node2D).position + Vector2(0.5, 0.5)).floor()
	return o

# Moves a sprite so that its left edge is on an even screen x (its C64 pixels line up with
# the screen). Works on the drawn (snapped) x: with the unsnapped global position the sprite
# could land one pixel off, and every C64 pixel was smeared over two. y as before.
func _snap(node: Node2D, width: float, centered: bool, offset: Vector2) -> void:
	var gy: float = node.global_position.y + offset.y
	node.global_position.y += round(gy) - gy
	offset.x = round(offset.x)
	node.set("offset", Vector2(offset.x, node.get("offset").y))
	var left: float = offset.x - (width / 2.0 if centered else 0.0)
	var tx: float = 2.0 * round((node.global_position.x + left) / 2.0)
	node.position.x = tx - left - _drawn_origin(node.get_parent()).x

func _replace(node: Node) -> void:
	if node is Sprite2D and not node.region_enabled:
		var t: Texture2D = _c64_texture(node.texture)
		if t:
			node.texture = t
			_snap(node, t.get_width(), node.centered, node.offset)
	elif node is AnimatedSprite2D:
		var frames: SpriteFrames = node.sprite_frames.duplicate(true)
		var w := 0.0
		for anim in frames.get_animation_names():
			for i in range(frames.get_frame_count(anim)):
				var t: Texture2D = _c64_texture(frames.get_frame_texture(anim, i), anim)
				if t:
					frames.set_frame(anim, i, t, frames.get_frame_duration(anim, i))
					w = t.get_width()
		var frame: int = node.frame
		node.sprite_frames = frames     # (goes back to frame 0)
		if node.autoplay == "":         # standing still: the frame the scene shows
			node.frame = frame
		if w > 0:
			_snap(node, w, node.centered, node.offset)
	for child in node.get_children():
		_replace(child)

func _walk_replace(node: Node, skip: Node) -> void:
	if node == skip:
		return
	if node is Sprite2D or node is AnimatedSprite2D:
		_replace(node)
		return
	for child in node.get_children():
		_walk_replace(child, skip)

func _v(p: Vector2) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01)]

func _export_objects(scene: Node, prefix: String) -> void:
	var elements := scene.find_child("RoomElements", true, false)
	var data := {"room": scene.name, "display_name": "", "objects": [], "markers": {}, "nav": []}
	for m in elements.find_children("*", "Marker2D", true, false):
		data["markers"][m.name] = _v(m.global_position)
	var nav := scene.find_child("NavigationRegion2D", true, false) as NavigationRegion2D
	if nav and nav.navigation_polygon:
		var np := nav.navigation_polygon
		var verts := np.get_vertices()
		for i in range(np.get_polygon_count()):
			var poly := []
			for idx in np.get_polygon(i):
				poly.append(_v(nav.global_transform * verts[idx]))
			data["nav"].append(poly)
	# objects: properties + one render each (alone, on magenta)
	var tilemaps := scene.find_child("TileMaps", true, false) as CanvasItem
	var menu := scene.find_child("MenuArea", true, false) as CanvasItem
	var objs := []
	for c in elements.get_children():
		if c is StaticBody2D and objinfo.has(c.name):
			objs.append(c)
	var saved := {}
	for c in elements.get_children():
		if c is CanvasItem:
			saved[c] = c.visible
	RenderingServer.set_default_clear_color(Color(1, 0, 1))
	if tilemaps: tilemaps.visible = false
	if menu: menu.visible = false
	var stars := scene.find_child("StarField", true, false) as CanvasItem
	var stars_vis := stars.visible if stars else false
	if stars: stars.visible = false
	for o in objs:
		var info: Dictionary = objinfo[o.name].duplicate()
		info["name"] = String(o.name)
		info["origin"] = _v(o.global_position)
		var cs: CollisionShape2D = null
		for ch in o.get_children():
			if ch is CollisionShape2D:
				cs = ch
		if cs and cs.shape:
			var r: Rect2 = cs.shape.get_rect()
			var t := cs.global_transform
			var pts := [t * r.position, t * Vector2(r.end.x, r.position.y), t * r.end, t * Vector2(r.position.x, r.end.y)]
			var mn: Vector2 = pts[0]
			var mx: Vector2 = pts[0]
			for p in pts:
				mn = mn.min(p)
				mx = mx.max(p)
			info["shape_center"] = _v(cs.global_position + r.get_center())
			info["shape_bbox"] = _v(mn) + _v(mx)
		var ms := {}
		for m in o.find_children("*", "Marker2D", true, false):
			ms[m.name] = _v(m.global_position)
		info["markers"] = ms
		for c in saved.keys():
			c.visible = (c == o)
		# An object whose sprites are all hidden (the dark garage: you feel your way around)
		# is still clickable in the original, so its hidden sprite is rendered for the click
		# area; "hidden_sprite" tells the build not to hide the player behind it.
		var forced := []
		var any_shown := false
		for ch in o.get_children():
			if (ch is Sprite2D or ch is AnimatedSprite2D) and ch.visible:
				any_shown = true
		if not any_shown:
			for ch in o.get_children():
				if ch is Sprite2D:
					ch.visible = true
					forced.append(ch)
			if forced:
				info["hidden_sprite"] = true
		await _frames(3)
		root.get_texture().get_image().save_png(prefix + "_o_" + String(o.name) + ".png")
		for ch in forced:
			ch.visible = false
		data["objects"].append(info)
	for c in saved.keys():
		c.visible = saved[c]
	if tilemaps: tilemaps.visible = true
	if menu: menu.visible = true
	if stars: stars.visible = stars_vis
	RenderingServer.set_default_clear_color(Color(0, 0, 0))
	var f := FileAccess.open(prefix + "_room.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame
	await RenderingServer.frame_post_draw

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	_hide_pointer()
	var scene := (load(args[0]) as PackedScene).instantiate()
	var hidden: Array = []
	_strip(scene, hidden)
	for n in hidden:
		n.visible = false
	# Options: hide=A,B  show=C  frame=Name:1  shift=N  objects
	var opts := {}
	for a in args.slice(3):
		var kv: PackedStringArray = a.split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else ""
	for n in str(opts.get("hide", "")).split(",", false):
		var nd := scene.find_child(n, true, false) as CanvasItem
		if nd: nd.visible = false
	for n in str(opts.get("show", "")).split(",", false):
		var nd := scene.find_child(n, true, false) as CanvasItem
		if nd: nd.visible = true
	root.add_child(scene)
	# shift=N moves the picture N pixels down (room for the text window at the top);
	# the exported json keeps the original coordinates.
	root.canvas_transform = Transform2D(0, Vector2(0, float(opts.get("shift", "0"))))
	if args.size() > 2:
		art_dir = args[2]
		var player_node := scene.find_child("Player", true, false)
		for child in scene.get_children():
			_walk_replace(child, player_node)
	for spec in str(opts.get("frame", "")).split(",", false):
		var parts: PackedStringArray = spec.split(":")
		var holder := scene.find_child(parts[0], true, false)
		if holder:
			var sprites := holder.find_children("*", "AnimatedSprite2D", true, false)
			for c in sprites:
				if sprites.size() > 1 and c.autoplay == "":
					continue            # stands still there too (the music player of the idle D.J.)
				c.stop()
				c.frame = int(parts[1])
	var player := scene.find_child("Player", true, false) as CanvasItem
	if opts.has("objects"):
		await _export_objects(scene, args[1])

	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_full.png")
	if player:
		player.visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_bg.png")
	# Objects only, on magenta: gives an exact object mask.
	var tilemaps := scene.find_child("TileMaps", true, false) as CanvasItem
	var menu := scene.find_child("MenuArea", true, false) as CanvasItem
	RenderingServer.set_default_clear_color(Color(1, 0, 1))
	if tilemaps:
		tilemaps.visible = false
	if menu:
		menu.visible = false
	# the star field is background, not an object (its stars would end up in the mask)
	var stars := scene.find_child("StarField", true, false) as CanvasItem
	var stars_vis := stars.visible if stars else false
	if stars:
		stars.visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_obj.png")
	if stars:
		stars.visible = stars_vis
	if tilemaps:
		tilemaps.visible = true
	if menu:
		menu.visible = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0))

	var elements := scene.find_child("RoomElements", true, false) as CanvasItem
	if elements:
		elements.visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_env.png")

	# Layer masks on magenta: floor only, walls only (without decorations like windows).
	var floor_layer := scene.find_child("TileMapFloor", true, false) as CanvasItem
	var walls_layer := scene.find_child("TileMapWalls", true, false) as CanvasItem
	var deco_layer := scene.find_child("TileMapWallDecorations", true, false) as CanvasItem
	RenderingServer.set_default_clear_color(Color(1, 0, 1))
	if menu:
		menu.visible = false
	if deco_layer:
		deco_layer.visible = false
	if walls_layer:
		walls_layer.visible = false
	if stars:
		stars.visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_floormask.png")
	if walls_layer:
		walls_layer.visible = true
	if floor_layer:
		floor_layer.visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(args[1] + "_wallmask.png")
	if stars:
		stars.visible = stars_vis
	print("captured ", args[1], " size=", root.get_texture().get_size())
	quit()
