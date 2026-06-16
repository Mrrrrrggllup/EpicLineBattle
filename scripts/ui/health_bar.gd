extends Node2D

const BAR_WIDTH: float = 36.0

@onready var fill: ColorRect = $Background/Fill

func set_ratio(ratio: float) -> void:
	fill.offset_right = BAR_WIDTH * clamp(ratio, 0.0, 1.0)
