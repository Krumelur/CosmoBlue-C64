extends Sprite2D

class_name Teleporter


func _ready() -> void:
	var ring_tween = create_tween()
	ring_tween.tween_property($TeleporterRings, "position:y", $TeleporterRings.position.y - 10, 1.0).set_trans(Tween.TRANS_SINE)
	ring_tween.tween_property($TeleporterRings, "position:y", $TeleporterRings.position.y, 1.0).set_trans(Tween.TRANS_SINE)
	
	ring_tween.set_loops()
	

func power_on(on : bool) -> void:
	if on:
		$TeleporterOn.visible = true
		$TeleporterRings.visible = true
	else:
		$TeleporterOn.visible = false
		$TeleporterRings.visible = false
	pass
