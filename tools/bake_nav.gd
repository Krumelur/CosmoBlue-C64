extends SceneTree
# Rebakes the walk area (NavigationPolygon) of a room scene, like the Godot editor's
# "Bake NavigationPolygon" button: the outline(s) minus the static colliders of the room
# objects, grown by the polygon's agent_radius. Prints the result as JSON on one line
# starting with "NAV ". tools/tscn.py writes it back into the .tscn.
# Usage: Godot --headless --path godot -s tools/bake_nav.gd -- <res://scene.tscn> [x,y;x,y;...]
# Without an outline argument the scene's own outlines are used.

func _initialize() -> void:
	run.call_deferred()

func _strip(n: Node) -> void:
	n.set_script(null)
	for c in n.get_children():
		_strip(c)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load(args[0]) as PackedScene).instantiate()
	_strip(scene)
	root.add_child(scene)
	await process_frame
	await physics_frame
	var region := scene.find_child("NavigationRegion2D", true, false) as NavigationRegion2D
	var np := (region.navigation_polygon as NavigationPolygon).duplicate() as NavigationPolygon
	if args.size() > 1:
		np.clear_outlines()
		var pts := PackedVector2Array()
		for p in args[1].split(";", false):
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
