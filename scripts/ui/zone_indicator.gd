extends Node2D

var radius: float = 60.0
var color: Color = Color(1.0, 1.0, 1.0, 0.25)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(color.r, color.g, color.b, minf(color.a * 3.0, 1.0)), 2.0)
