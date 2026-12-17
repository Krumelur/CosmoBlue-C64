extends Room

class_name WasteProcessing

@onready var vacuum_bot : VacuumBot = $PositioningNode/NavigationRegion2D/RoomElements/Vacuumbot
var vacuum_bot_is_disabled : bool

func _ready() -> void:
	super()
	
func on_after_memory_updated() -> void:
	# Forward saved bot state to bot.
	match get_global_memory("VACCUMBOT_STATE", "CLEANING"):
		"IDLING":
			vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.IDLING)
			vacuum_bot.global_position = $PositioningNode/NavigationRegion2D/RoomElements/BotIdlingMarker.global_position
			vacuum_bot.visible = false
			$PositioningNode/NavigationRegion2D/RoomElements/VacuumBotDisabled.set_is_in_scene(true)
			update_navigation_polygon()
		"CLEANING":
			vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.CLEANING)
		"CLOSING_IN_ON_PLAYER":
			vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.CLOSING_IN_ON_PLAYER)
			vacuum_bot.global_position = $PositioningNode/NavigationRegion2D/RoomElements/BotClosingInOnPlayerMarker.global_position
		"TRACKING_PLAYER":
			vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.TRACKING_PLAYER)
			
	if get_room_memory("SKIP_INTRO", "NO") == "NO":
		if vacuum_bot.bot_state == vacuum_bot.BOT_STATE.CLEANING:
			set_room_memory("SKIP_INTRO", "YES")
			say_localized("What's with the cleaning bot? Looks like it’s completely lost its marbles. Something’s not right here. Either it’s malfunctioning, or it’s got a vendetta against trash.")


func inspect_room_object(obj : RoomObject) -> void:
	match obj.name:
		"TrashWithRubberBall":
			if get_room_memory("FOUND_RUBBER_BALL", "NO") == "NO":
				say_localized("Hmm...there’s something round and kinda elastic in here. No clue what it is, but hey, maybe it’ll be useful?", true, false)
			else:
				say_localized("Nothing else I need.", true, false)
		_:
			super(obj)

func interact_room_object(obj : RoomObject) -> void:
	match obj.name:
		"BotEmergencyOffSwitch":
			if vacuum_bot.bot_state == vacuum_bot.BOT_STATE.IDLING:
				say_localized("The bot is already disabled.")
			else:
				play_fx("Click")
				say_localized("Click...nothing. Maybe I can find a different way to disable this crazy bot.")
			
		"TrashWithRubberBall":
			if vacuum_bot.bot_state == VacuumBot.BOT_STATE.CLEANING:
				vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.CLOSING_IN_ON_PLAYER)
				vacuum_bot.set_target_pos($PositioningNode/NavigationRegion2D/RoomElements/BotClosingInOnPlayerMarker.global_position)
				say_localized("Uh-oh..is it just me, or does this bot look a little too interested in me suddenly? Guess it doesn’t like me taking its precious junk.")
			elif vacuum_bot.bot_state == VacuumBot.BOT_STATE.CLOSING_IN_ON_PLAYER:
				say_localized("Maybe I’ll leave it alone. That robot’s giving off some serious ‘stay back’ vibes.")
			elif vacuum_bot.bot_state == VacuumBot.BOT_STATE.IDLING:
				if get_room_memory("FOUND_RUBBER_BALL", "NO") == "NO":
					say_localized("There's an old ball in this trash bag. It's made of thick rubber.")
					pickup($PositioningNode/NavigationRegion2D/RoomElements/RubberBall, true)
					set_room_memory("FOUND_RUBBER_BALL", "YES")
				else:
					say_localized("I don't want to dig in there more than needed.")

		_:
			super(obj)
			
func use_inventory_item(inventory_item : InventoryItem, on_room_object : RoomObject, action_id : String) -> void:
	match action_id:
		_:
			super(inventory_item, on_room_object, action_id)


func _on_vacuumbot_bot_colliding(node_name: String) -> void:
	if node_name == "Player" and vacuum_bot.bot_state != VacuumBot.BOT_STATE.IDLING:
		die("Game Over: Dust to Dust.", "As the Kinamo VacuBot 3000 vigorously sucks your brain through your nose, you can’t help but admire that it not only kills 99.9% of dust but also any organic material. Maybe next time you better stay out of its way? Retry or give up?", false)
		vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.KILLED_PLAYER)
		
func _physics_process(delta: float) -> void:
	if vacuum_bot and vacuum_bot.bot_state == VacuumBot.BOT_STATE.TRACKING_PLAYER:
		vacuum_bot.set_target_pos(player.global_position)


func _on_mouse_clicked() -> void:
	if vacuum_bot.bot_state == VacuumBot.BOT_STATE.CLOSING_IN_ON_PLAYER:
		vacuum_bot.set_bot_state(VacuumBot.BOT_STATE.TRACKING_PLAYER)
