extends CanvasLayer

const CURSOR_TEXTURE := preload("res://assets/mouse_cursor.png")

var pointer := Sprite2D.new()
var _blank_cursor : ImageTexture
var _using_mouse := true


## Draws the cursor above the HUD in the same low-resolution viewport as the game.
func _ready() -> void:
	add_child(pointer)
	if not Global.CLASSIC_CONTROLS or DisplayServer.get_name() == "headless":
		set_process(false)
		set_process_input(false)
		return

	# A sprite never intercepts UI clicks. An integer offset centers the aiming gap.
	layer = 100
	pointer.texture = CURSOR_TEXTURE
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pointer.centered = false
	pointer.offset = -(CURSOR_TEXTURE.get_size() / 2.0).floor()
	_using_mouse = OS.has_feature("macos") or not DisplayServer.is_touchscreen_available()
	pointer.hide()
	get_window().mouse_exited.connect(_set_pointer_visible.bind(false))
	if OS.has_feature("macos"):
		# AppKit can restore the arrow after Cmd+Tab even when Godot still reports HIDDEN.
		# Use a transparent native cursor only while the crosshair is on screen.
		_blank_cursor = ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8))
		get_window().focus_exited.connect(_set_pointer_visible.bind(false))
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_update_pointer()


## Changes both pointers together when the crosshair should appear or disappear.
func _set_pointer_visible(show_crosshair : bool) -> void:
	if pointer.visible == show_crosshair:
		return
	pointer.visible = show_crosshair
	if _blank_cursor:
		Input.set_custom_mouse_cursor(_blank_cursor if show_crosshair else null)


## Uses physical mouse events to resume drawing after touch input or window exit.
func _input(event : InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_using_mouse = false
		_set_pointer_visible(false)
	elif event is InputEventMouse:
		_using_mouse = true
		_update_pointer()


## Samples the viewport each frame, independent of elapsed time (_delta) and camera zoom.
func _process(_delta : float) -> void:
	_update_pointer()


## Rechecks the viewport after focus changes, even when the mouse hasn't moved.
func _update_pointer() -> void:
	var viewport := get_viewport()
	pointer.position = viewport.get_mouse_position().floor()
	var inside := viewport.get_visible_rect().has_point(pointer.position)
	_set_pointer_visible(_using_mouse and get_window().has_focus() and inside)


## Restores the system pointer when the cursor layer leaves the game.
func _exit_tree() -> void:
	_set_pointer_visible(false)
	if pointer.texture and not _blank_cursor:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
