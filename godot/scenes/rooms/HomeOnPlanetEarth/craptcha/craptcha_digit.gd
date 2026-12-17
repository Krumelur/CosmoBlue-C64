extends Node2D

class_name CraptchaDigit

@onready var segments_root : Node2D = $SegmentsRoot
var enabled : bool = false

signal segment_toggled

func _ready() -> void:
	set_value(8)

var segment_values = {
	0: ["SegmentTop", "SegmentTopLeft", "SegmentTopRight", "SegmentBottomLeft", "SegmentBottomRight", "SegmentBottom"],
	1: ["SegmentTopRight", "SegmentBottomRight"],
	2: ["SegmentTop", "SegmentTopRight", "SegmentCenter", "SegmentBottomLeft", "SegmentBottom"],
	3: ["SegmentTop", "SegmentTopRight", "SegmentCenter", "SegmentBottomRight", "SegmentBottom"],
	4: ["SegmentTopLeft", "SegmentTopRight", "SegmentCenter", "SegmentBottomRight"],
	5: ["SegmentTop", "SegmentTopLeft", "SegmentCenter", "SegmentBottomRight", "SegmentBottom"],
	6: ["SegmentTop", "SegmentTopLeft", "SegmentCenter", "SegmentBottomLeft", "SegmentBottomRight", "SegmentBottom"],
	7: ["SegmentTop", "SegmentTopRight", "SegmentBottomRight"],
	8: ["SegmentTop", "SegmentTopLeft", "SegmentTopRight", "SegmentCenter", "SegmentBottomLeft", "SegmentBottomRight", "SegmentBottom"],
	9: ["SegmentTop", "SegmentTopLeft", "SegmentTopRight", "SegmentCenter", "SegmentBottomRight", "SegmentBottom"]
}

func set_enabled(is_enabled : bool) -> void:
	self.enabled = is_enabled

func _unhandled_input(event: InputEvent) -> void:
	if not self.enabled:
		return
		
	if event.is_action_pressed("mouse_click"):
		for segment : Sprite2D in segments_root.get_children():
			var sprite_local_pos := segment.get_local_mouse_position()
			if segment.is_pixel_opaque(sprite_local_pos):
				segment.visible = not segment.visible
				GodotLogger.info("Value", get_value())
				emit_signal(segment_toggled.get_name())
				
func get_value() -> int:
	# Function coded by ChatGPT Model 4o
	
	# Check the visibility of each segment under "SegmentsRoot"
	var visible_segments = []
	for segment_name in segment_values[8]: # Using segment_values[8] as it contains all possible segment_values
		var segment_node = segments_root.get_node(segment_name)
		if segment_node and segment_node.visible:
			visible_segments.append(segment_name)
	
	# Find the digit based on the pattern of visible segment_values
	visible_segments.sort()
	for digit in segment_values.keys():
		segment_values[digit].sort()
		if segment_values[digit] == visible_segments:
			return digit
	
	# Return -1 if no valid digit pattern is matched
	return -1
	
func set_value(digit: int) -> void:
	# Validate the digit, exit if invalid
	if not segment_values.has(digit):
		return
	
	# List of segment_values to be visible for the given digit
	var target_segments = segment_values[digit]

	# Set the visibility of each segment based on the target pattern
	for segment_name in segment_values[8]: # Using segment_values[8] to access all possible segment_values
		var segment_node = segments_root.get_node(segment_name)
		if segment_node:
			segment_node.visible = segment_name in target_segments
