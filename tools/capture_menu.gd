extends SceneTree
# Renders the main menu scene (godot/scenes/main_menu/main_menu.tscn) at 320x200 for the
# C64 main menu (#17, tools/menu_gfx.py), without its script.
# Usage: Godot --path godot -s <this file> -- <out_prefix>
# Writes <out_prefix>_bg.png (moon, shuttle, stars: no buttons, no texts, no HUD) and
# <out_prefix>_full.png (everything, for comparison). The particles of the star field get
# a fixed seed, so every render shows the same stars. The shuttle's exhaust is left out
# of the background: the menu animates it as a sprite (frames from tools/intro_gfx.py).

func _initialize() -> void:
	capture.call_deferred()

func _strip(node: Node) -> void:
	node.set_script(null)
	if node is CPUParticles2D:
		var p := node as CPUParticles2D
		p.use_fixed_seed = true
		p.seed = 17
		p.speed_scale = 0.0
		p.restart()
	for child in node.get_children():
		_strip(child)

func _frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	var prefix: String = ProjectSettings.globalize_path(args[0]) if args[0].begins_with("res://") else args[0]
	var scene: Node = (load("res://scenes/main_menu/main_menu.tscn") as PackedScene).instantiate()
	_strip(scene)
	var pointer := root.get_node_or_null("ClassicCursor") as CanvasLayer    # as in capture_room.gd
	if pointer:
		pointer.process_mode = Node.PROCESS_MODE_DISABLED
		pointer.visible = false
	root.add_child(scene)
	for n in ["MenuRoot", "Copyright", "ObjectShuttleTopView/Exhausts"]:
		(scene.get_node(n) as CanvasItem).visible = false
	(scene.get_node("HUD") as CanvasLayer).visible = false
	await _frames(4)
	root.get_texture().get_image().save_png(prefix + "_bg.png")
	for n in ["MenuRoot", "Copyright"]:
		(scene.get_node(n) as CanvasItem).visible = true
	await _frames(3)
	root.get_texture().get_image().save_png(prefix + "_full.png")
	quit()
