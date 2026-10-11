extends Node2D

## Fantôme de placement d'un sort posé (zone / tour). Rouge quand l'emplacement est
## interdit (ex. tour dans la moitié de ligne côté spawn) : la pose y est refusée.

const INVALID_COLOR := Color(1.0, 0.15, 0.15, 0.3)

var radius: float = 60.0
var color: Color = Color(1.0, 1.0, 1.0, 0.25)
var valid: bool = true

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var c := color if valid else INVALID_COLOR
	draw_circle(Vector2.ZERO, radius, c)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(c.r, c.g, c.b, minf(c.a * 3.0, 1.0)), 2.0)
