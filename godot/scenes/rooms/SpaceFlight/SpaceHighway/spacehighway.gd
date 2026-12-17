extends Node2D
class_name SpaceHighway

@export var scroll_speed : float = 20.0  # Speed of scrolling in pixels per second
@onready var sprite1 : Sprite2D = $ScrollingArea/Spacehighway1
@onready var sprite2 : Sprite2D = $ScrollingArea/Spacehighway2

func _ready():
	# Position the sprites initially
	sprite1.position = Vector2(0, 0)
	sprite2.position = Vector2(0, sprite1.texture.get_height())

func _process(delta):
	# Move both sprites downwards
	sprite1.position.y += scroll_speed * delta
	sprite2.position.y += scroll_speed * delta

	# Check if sprite1 has moved completely off-screen
	if sprite1.position.y >= sprite1.texture.get_height():
		# Move sprite1 to the top
		sprite1.position.y = sprite2.position.y - sprite1.texture.get_height()

	# Check if sprite2 has moved completely off-screen
	if sprite2.position.y >= sprite2.texture.get_height():
		# Move sprite2 to the top
		sprite2.position.y = sprite1.position.y - sprite2.texture.get_height()
