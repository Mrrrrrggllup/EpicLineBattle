class_name Zone
extends Area2D

enum Mode { TELEGRAPHED, PERSISTENT }

var mode: Mode = Mode.PERSISTENT
var radius: float = 80.0
var cast_time: float = 0.0
var duration: float = 5.0
var tick_interval: float = 1.0
var caster_player_id: int = -1
var target_groups: Array[StringName] = []
var zone_color: Color = Color(0.3, 0.6, 1.0, 0.3)

var on_tick: Callable
var on_visual_update: Callable

var _cast_elapsed: float = 0.0
var _triggered: bool = false

func _ready() -> void:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	match mode:
		Mode.TELEGRAPHED:
			_start_telegraphed()
		Mode.PERSISTENT:
			_start_persistent()

func _start_telegraphed() -> void:
	if cast_time <= 0.0:
		call_deferred(&"_on_cast_complete")
		return
	get_tree().create_timer(cast_time).timeout.connect(_on_cast_complete)

func _on_cast_complete() -> void:
	_triggered = true
	_trigger()
	queue_redraw()
	get_tree().create_timer(0.15).timeout.connect(queue_free)

func _start_persistent() -> void:
	var tick_timer := Timer.new()
	tick_timer.wait_time = tick_interval
	tick_timer.timeout.connect(_trigger)
	add_child(tick_timer)
	tick_timer.start()
	var dur_timer := Timer.new()
	dur_timer.wait_time = duration
	dur_timer.one_shot = true
	dur_timer.timeout.connect(queue_free)
	add_child(dur_timer)
	dur_timer.start()

func _process(delta: float) -> void:
	if mode == Mode.TELEGRAPHED and not _triggered:
		_cast_elapsed = minf(_cast_elapsed + delta, cast_time)
		if on_visual_update.is_valid():
			on_visual_update.call(_cast_elapsed / cast_time if cast_time > 0.0 else 1.0)
	queue_redraw()

func _trigger() -> void:
	if not on_tick.is_valid():
		return
	for body in get_overlapping_bodies():
		for g: StringName in target_groups:
			if body.is_in_group(g):
				on_tick.call(body)
				break

func _draw() -> void:
	match mode:
		Mode.TELEGRAPHED:
			_draw_telegraphed()
		Mode.PERSISTENT:
			_draw_persistent()

func _draw_telegraphed() -> void:
	if _triggered:
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.3, 0.3, 0.6))
		return
	draw_circle(Vector2.ZERO, radius, Color(1.0, 0.2, 0.2, 0.25))
	if cast_time > 0.0:
		var progress := _cast_elapsed / cast_time
		draw_arc(Vector2.ZERO, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, Color(1.0, 0.3, 0.3, 0.9), 2.0)

func _draw_persistent() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var pulse := 0.7 + 0.3 * sin(t * PI)
	var c := zone_color
	draw_circle(Vector2.ZERO, radius, Color(c.r, c.g, c.b, c.a * pulse))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(c.r, c.g, c.b, minf(0.8, c.a * pulse * 2.0)), 1.5)
