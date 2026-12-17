extends Node2D
@onready var hud = $HUD

var current_language : String

# Shuttle bob
@onready var shuttle: Node2D = $ObjectShuttleTopView

var shuttle_base_y: float
@export var shuttle_bob_amplitude: float = 2.0
@export var shuttle_bob_speed: float = 0.5


func _ready() -> void:
	Global.load_global_memory()
	current_language = Global.get_global_memory("GAME_LANGUAGE", "en")
	update_ui_language(false)
	
	$Copyright.text = $Copyright.text % ProjectSettings.get_setting("application/config/version")
	if not Global.has_played_game_before():
		$MenuRoot.position.y -= 30
		$MenuRoot/BtnContinue.visible = false
		
	shuttle_base_y = shuttle.position.y


var t = 0

func _process(delta: float) -> void:
	t += delta
	# Shuttle bob
	shuttle.position.y = shuttle_base_y + sin(t * shuttle_bob_speed * TAU) * shuttle_bob_amplitude
	

func fade_out(duration: float = 1.5) -> void:
	var player = $Music

	var tw = create_tween()
	tw.tween_property(player, 
	"volume_db", 
	-80.0,          # effectively silent
	duration)
	tw.tween_callback(Callable(player, "stop"))
	await  tw.finished

var is_transitioning : bool = false
func start_game() -> void:
	if is_transitioning:
		return
		
	
	is_transitioning = true
	fade_out(1.0)
	Transition.transition()
	await Transition.on_transition_finished
	get_tree().change_scene_to_file("res://scenes/ingame_main/ingame_main.tscn")
	is_transitioning = false

func on_continue() -> void:
	start_game()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mouse_click"):
		GodotLogger.info("CLICK")


func on_new() -> void:
	if Global.has_played_game_before():
		hud.show_yes_no_dialog(Global.localize("Abandon game progress?"), Global.localize("Are you sure you want to delete all progress and start a new game? This cannot be undone."))
		var result : Global.ACTION_VERBS = await hud.dialog_yes_no.button_clicked
		hud.hide_yes_no_dialog()
		if result == Global.ACTION_VERBS.YES:
			Global.delete_game_state()
			# Must call this to save language back to global settings which
			# just got deleted.
			save_ui_language()
			hud.say_localized("Game progress reset.")
			await get_tree().create_timer(1.0).timeout
			start_game()
	else:
		start_game()


func on_info() -> void:
	# This is just a text file but Godot seems to not export
	# .txt when creating a game project.
	var path = "res://assets/about_%s.txt.json" % Global.get_global_memory("GAME_LANGUAGE", "en")
	var file = FileAccess.open(path, FileAccess.READ)
	var about_text = file.get_as_text()
	hud.show_info_dialog(Global.localize("About"), about_text)
	var result : Global.ACTION_VERBS = await hud.dialog_info.button_clicked
	hud.hide_info_dialog()

var languages = ["en", "de"]

func update_ui_language(show_status : bool) -> void:
	TranslationServer.set_locale(current_language)
	
	match current_language:
		"en":
			$MenuRoot/BtnLanguage.text = "Switch language"
			if show_status:
				hud.say("Language set to English.")
			
		"de":
			$MenuRoot/BtnLanguage.text = "Sprache wechseln"
			if show_status:
				hud.say("Sprache Deutsch eingestellt.")

func save_ui_language() -> void:
	GodotLogger.info("Saving language", current_language)
	Global.load_global_memory()
	Global.set_global_memory("GAME_LANGUAGE", current_language)
	Global.save_global_memory()
	
func on_language() -> void:
	# Find and increase language index.
	var lang_index := languages.find(current_language)
	lang_index += 1
	lang_index = lang_index % languages.size()
	
	current_language = languages[lang_index]
	save_ui_language()
	
	update_ui_language(true)
	
