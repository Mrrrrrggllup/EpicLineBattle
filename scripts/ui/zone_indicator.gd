extends Node2D

## Fantôme de placement d'un sort posé (zone / tour). Rouge quand l'emplacement est
## interdit (ex. tour hors de la zone autorisée) : la pose y est refusée.
## Tours : `ghost` = le sprite de la tour, translucide (posé par le héros).

const INVALID_COLOR := Color(1.0, 0.15, 0.15, 0.3)
const GHOST_ALPHA: float = 0.55

var radius: float = 60.0
var color: Color = Color(1.0, 1.0, 1.0, 0.25)
var valid: bool = true
var ghost: Sprite2D = null

func _process(_delta: float) -> void:
	if ghost:
		ghost.modulate = Color(1.0, 1.0, 1.0, GHOST_ALPHA) if valid else Color(1.0, 0.3, 0.3, GHOST_ALPHA)
	queue_redraw()

func _draw() -> void:
	var c := color if valid else INVALID_COLOR
	draw_circle(Vector2.ZERO, radius, c)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(c.r, c.g, c.b, minf(c.a * 3.0, 1.0)), 2.0)
