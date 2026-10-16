class_name ChainLightning
extends Node2D

## Visuel selon le rang (SPELLBOOK.md) : trait 3 px + 0.5 / rang (≤ 6), éclat +10 % / rang (≤ ×1.5)
const LINE_WIDTH: float = 3.0
const LINE_WIDTH_PER_RANK: float = 0.5
const LINE_WIDTH_MAX: float = 6.0
const BURST_SCALE: float = 1.6
const BURST_GROWTH_PER_RANK: float = 0.1
const BURST_GROWTH_MAX: float = 1.5

var _positions: PackedVector2Array = []
var _alpha: float = 1.0
var _width: float = LINE_WIDTH

static func cast(parent: Node, caster: Node2D, spell: SpellData) -> void:
	var base_damage: float = SpellLibrary.get_value(spell, "damage", -1, caster) + float(caster.attack_damage) * 0.3
	# +1 rebond tous les deux rangs (SpellLibrary.STEP_KEYS) : 2 au rang 1, 3 au rang 3…
	var chain_count := int(SpellLibrary.get_value(spell, "chain_count"))
	var chain_range: float = spell.base_values["chain_range"]
	var falloff: float = spell.base_values["damage_falloff"]
	var cast_range_val: float = spell.cast_range
	var caster_pid: int = caster.player_id

	# Uniquement les ennemis de la lane du lanceur (cf. hero.get_lane_hostiles).
	var candidates: Array[Node2D] = caster.get_lane_hostiles()
	var first := _find_nearest(caster.global_position, cast_range_val, [], candidates)
	if not first:
		return

	var targets: Array[Node] = [first]
	for _i in chain_count:
		var prev := targets.back() as Node2D
		var next := _find_nearest(prev.global_position, chain_range, targets, candidates)
		if not next:
			break
		targets.append(next)

	var paralysis := SpellEvolutions.param(spell, "stun")  # évolution Paralysie
	for i in targets.size():
		var dmg := base_damage * pow(falloff, i)
		(targets[i] as Node2D).take_damage(dmg, caster_pid)
		if paralysis > 0.0 and is_instance_valid(targets[i]):
			targets[i].status_manager.apply_status(&"stun", paralysis, 1.0, caster_pid)

	var positions := PackedVector2Array([caster.global_position])
	for t in targets:
		positions.append((t as Node2D).global_position)
	NetFx.chain(parent, positions, spell.level)  # visible par tous les PC (en ligne)

## Dessin seul de l'éclair (lanceur puis cibles), appelé par NetFx.
static func spawn_visual(parent: Node, positions: PackedVector2Array, rank: int = 1) -> void:
	var node := ChainLightning.new()
	node._positions = positions
	node._width = minf(LINE_WIDTH + LINE_WIDTH_PER_RANK * (rank - 1), LINE_WIDTH_MAX)
	parent.add_child(node)
	# Éclat électrique sur chaque cible (le premier point est le lanceur)
	var burst := BURST_SCALE * minf(1.0 + BURST_GROWTH_PER_RANK * (rank - 1), BURST_GROWTH_MAX)
	for i in range(1, positions.size()):
		SpriteFx.play(parent, &"lightning_burst", positions[i], burst)
	node.queue_redraw()
	var tween := node.create_tween()
	tween.tween_property(node, "_alpha", 0.0, 0.3)
	tween.tween_callback(node.queue_free)

static func _find_nearest(from: Vector2, max_dist: float, exclude: Array, candidates: Array[Node2D]) -> Node2D:
	var nearest: Node2D = null
	var nearest_dist := INF
	for body in candidates:
		if not is_instance_valid(body) or body in exclude:
			continue
		var d := from.distance_to(body.global_position)
		if d <= max_dist and d < nearest_dist:
			nearest_dist = d
			nearest = body
	return nearest

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if _positions.size() < 2:
		return
	var col := Color(0.4, 0.7, 1.0, _alpha)
	for i in _positions.size() - 1:
		draw_line(_positions[i] - global_position, _positions[i + 1] - global_position, col, _width)
		var dot_pos := _positions[i + 1] - global_position
		draw_circle(dot_pos, _width + 1.0, col)
