extends Node2D

var radius: float = 120.0
var _progress: float = 0.0

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if _progress <= 0.0:
		return
	var r := radius * _progress
	draw_circle(Vector2.ZERO, r, Color(1.0, 0.9, 0.2, (1.0 - _progress) * 0.55))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(1.0, 1.0, 0.4, 1.0 - _progress), 3.0)
