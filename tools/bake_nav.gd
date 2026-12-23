extends SceneTree
# Rebakes the walk area (NavigationPolygon) of a room scene, like the Godot editor's
# "Bake NavigationPolygon" button: the outline(s) minus the static colliders of the room
# objects, grown by the polygon's agent_radius. Prints the result as JSON on one line
# starting with "NAV ". tools/tscn.py writes it back into the .tscn.
# Usage: Godot --headless --path godot -s tools/bake_nav.gd -- <res://scene.tscn> [x,y;x,y;...] [hide=A,B] [show=C]
# Without an outline argument the scene's own outlines are used.

func _initialize() -> void:
	run.call_deferred()

# An object that is not in the scene has no collider at run time (room_object.gd,
# set_is_in_scene), so the walk area goes through its place. hide/show override the scene.
func _strip(n: Node, hide: Array, show: Array) -> void:
	var out: bool = n.get("is_in_scene") == false
	if String(n.name) in hide:
		out = true
	elif String(n.name) in show:
		out = false
	if out:
		for c in n.get_children():
			if c is CollisionShape2D:
				c.disabled = true
	n.set_script(null)
	for c in n.get_children():
		_strip(c, hide, show)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load(args[0]) as PackedScene).instantiate()
	var hide: Array = []
	var show: Array = []
	var outline := ""
	for a in args.slice(1):
		if a.begins_with("hide="):
			hide = Array(a.substr(5).split(",", false))
		elif a.begins_with("show="):
			show = Array(a.substr(5).split(",", false))
		else:
			outline = a
	_strip(scene, hide, show)
	root.add_child(scene)
	await process_frame
	await physics_frame
	var region := scene.find_child("NavigationRegion2D", true, false) as NavigationRegion2D
	var np := (region.navigation_polygon as NavigationPolygon).duplicate() as NavigationPolygon
	if outline:
		np.clear_outlines()
		var pts := PackedVector2Array()
		for p in outline.split(";", false):
			var xy: PackedStringArray = p.split(",")
			pts.append(Vector2(float(xy[0]), float(xy[1])))
		np.add_outline(pts)
	var geo := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(np, geo, region)
	NavigationServer2D.bake_from_source_geometry_data(np, geo)
	var polys := []
	for i in range(np.get_polygon_count()):
		polys.append(Array(np.get_polygon(i)))
	var outs := []
	for i in range(np.get_outline_count()):
		var o := []
		for v in np.get_outline(i):
			o.append([v.x, v.y])
		outs.append(o)
	var verts := []
	for v in np.get_vertices():
		verts.append([v.x, v.y])
	print("NAV ", JSON.stringify({"vertices": verts, "polygons": polys, "outlines": outs}))
	quit()
