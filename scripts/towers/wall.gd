class_name Wall
extends StaticBody2D

## Muraille (ulti Fortify) : arc de cercle centré sur la base, ouvert côté base,
## qui BLOQUE physiquement les monstres (layer "wall", ajoutée au collision_mask des
## BaseUnit). Le héros (collision_mask 0) passe à travers. Durée limitée, pas de PV
## (évolution possible : murs attaquables). Construit en code.

const COLLISION_LAYER_WALL: int = 16  # layer 5 "wall"
const SEGMENT_COUNT: int = 18
const THICKNESS: float = 16.0

var radius: float = 200.0
var duration: float = 10.0
## Arc couvert, centré sur la direction d'arrivée des monstres (vers -x = spawn)
var arc_center_angle: float = PI
var arc_span: float = PI

var _time_left: float

func _ready() -> void:
	_time_left = duration
	collision_layer = COLLISION_LAYER_WALL
	collision_mask = 0
	# Arc découpé en rectangles qui se chevauchent légèrement (pas de trou)
	var seg_len := radius * arc_span / SEGMENT_COUNT + 4.0
	for i in SEGMENT_COUNT:
		var a := arc_center_angle - arc_span * 0.5 + arc_span * (i + 0.5) / SEGMENT_COUNT
		var shape := RectangleShape2D.new()
		shape.size = Vector2(seg_len, THICKNESS)
		var cs := CollisionShape2D.new()
		cs.shape = shape
		cs.position = Vector2.from_angle(a) * radius
		cs.rotation = a + PI * 0.5
		add_child(cs)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

func _process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		set_process(false)
		collision_layer = 0
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.25)
		t.tween_callback(queue_free)
		return
	queue_redraw()

func _draw() -> void:
	var from := arc_center_angle - arc_span * 0.5
	var to := arc_center_angle + arc_span * 0.5
	draw_arc(Vector2.ZERO, radius, from, to, 48, Color(0.35, 0.3, 0.25), THICKNESS)
	draw_arc(Vector2.ZERO, radius - THICKNESS * 0.5, from, to, 48, Color(0.6, 0.55, 0.45), 2.0)
	# Durée restante : liseré qui raccourcit
	var ratio := clampf(_time_left / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	draw_arc(Vector2.ZERO, radius + THICKNESS * 0.5 + 3.0, from, from + (to - from) * ratio, 48, Color(0.9, 0.8, 0.5, 0.8), 2.0)
