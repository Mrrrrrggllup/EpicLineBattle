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
## Habillage animé (SpriteFx) : &"fire" (tapis de flammes), &"frost" (éclats de givre au sol),
## &"stun" (petits éclairs), &"heal" (cœurs) ; vide = disque coloré seul. Purement
## visuel, joué localement sur chaque PC (la copie réseau reçoit le même fx_kind).
var fx_kind: StringName = &""

const FX_INTERVAL: Dictionary = {&"frost": 0.15, &"stun": 0.35, &"heal": 0.45}
var _fx_timer: float = 0.0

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
	if fx_kind == &"fire" or fx_kind == &"frost":
		_move_to_ground.call_deferred()
	if fx_kind == &"fire":
		_spawn_flames()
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
	if mode == Mode.PERSISTENT and FX_INTERVAL.has(fx_kind):
		_fx_timer -= delta
		if _fx_timer <= 0.0:
			_fx_timer = FX_INTERVAL[fx_kind]
			_spawn_burst()
	if mode == Mode.TELEGRAPHED and not _triggered:
		_cast_elapsed = minf(_cast_elapsed + delta, cast_time)
		if on_visual_update.is_valid():
			on_visual_update.call(_cast_elapsed / cast_time if cast_time > 0.0 else 1.0)
	queue_redraw()

## Puits de feu : un tapis de petites flammèches (pointes des flammes seulement,
## recadrées) qui couvre le disque — motif en tournesol, identique sur tous les PC,
## décalées dans leur animation et parfois retournées pour varier.
const FLAME_SPACING: float = 21.0
const FLAME_SCALE: float = 0.55
const FLAME_CROP: float = 0.5

## Tapis au sol : la zone passe juste avant le calque GroundFx de la ligne, donc sous
## la base, les héros et les monstres (sinon elle recouvre ceux déjà présents).
func _move_to_ground() -> void:
	var parent := get_parent()
	var ground := parent.get_node_or_null(^"GroundFx") if parent else null
	if ground:
		parent.move_child(self, ground.get_index())

func _spawn_flames() -> void:
	var count := clampi(int(PI * radius * radius / (FLAME_SPACING * FLAME_SPACING)), 6, 90)
	for i in count:
		var r := radius * 0.9 * sqrt((i + 0.5) / count)
		var flame := SpriteFx.make_loop(&"fire_a" if i % 2 == 0 else &"fire_b",
			FLAME_SCALE * (0.8 + 0.4 * fmod(i * 0.618, 1.0)), FLAME_CROP)
		flame.position = Vector2.from_angle(i * 2.39996) * r
		flame.flip_h = i % 3 == 0
		flame.z_index = 0  # au sol, sous les unités
		flame.frame = i % 5
		flame.speed_scale = 0.8 + 0.4 * fmod(i * 0.381, 1.0)
		add_child(flame)

## Givre / étourdissement / soin : petits éclats à des endroits aléatoires du disque.
func _spawn_burst() -> void:
	var p := Vector2.from_angle(randf() * TAU) * radius * sqrt(randf()) * 0.85
	match fx_kind:
		&"frost":
			# Éclats de givre qui se dispersent au sol (zone déjà sous les unités)
			SpriteFx.play(self, &"frost_sparkle", global_position + p, 1.4)
		&"stun":
			SpriteFx.play(self, &"lightning_burst", global_position + p, 1.3)
		&"heal":
			SpriteFx.play(self, &"hearts", global_position + p, 0.8)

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
