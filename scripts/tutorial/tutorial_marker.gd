extends Node2D

## Didacticiel (étape 4) : repère au sol — cercle doré pulsant et flèche qui rebondit.

const COLOR := Color(1.0, 0.8, 0.25)

func _ready() -> void:
	z_index = 5

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	draw_circle(Vector2.ZERO, 30.0, Color(COLOR, 0.18 + 0.12 * pulse))
	draw_arc(Vector2.ZERO, 30.0 + 4.0 * pulse, 0.0, TAU, 40, Color(COLOR, 0.9), 3.0)
	var y := -70.0 - 8.0 * sin(t * 4.0)
	var pts := PackedVector2Array([Vector2(0.0, y + 26.0), Vector2(-14.0, y), Vector2(14.0, y)])
	draw_colored_polygon(pts, COLOR)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0.3, 0.15, 0.03), 3.0)
