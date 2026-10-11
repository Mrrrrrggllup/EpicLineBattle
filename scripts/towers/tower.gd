class_name Tower
extends StaticBody2D

## Tour de défense générique (famille Fortify). Ne connaît aucun id de spell :
## son comportement (tir, impulsion, aura) est dans `on_tick`, passé par le sort
## — même principe que Zone. Construite entièrement en code (pas de .tscn).
## Attaquable par les monstres (layer "tower"), ne bloque pas le passage.

signal tower_removed(tower: Tower)

## Layer 4 "tower" (bit 8). Les AttackArea/AggroArea des monstres l'ajoutent à leur mask.
const COLLISION_LAYER_TOWER: int = 8
const BODY_RADIUS: float = 14.0
const HEALTH_BAR_SCENE: PackedScene = preload("res://scenes/ui/health_bar.tscn")

var spell_id: StringName
var owner_player_id: int = 0
var team_id: int = 0  # ligne où la tour est posée
var max_health: float = 50.0
var duration: float = 30.0
var attack_range: float = 150.0
var tick_interval: float = 1.0
var tower_color: Color = Color(0.8, 0.8, 0.8)
var visual_scale: float = 1.0  # taille du dessin (Mortier = tour géante)
## func(tower: Tower, targets: Array[Node2D]) -> void — appelée à chaque tick
var on_tick: Callable

var health: float
var _time_left: float
var _range_area: Area2D
var _range_shape: CircleShape2D
var _tick_timer: Timer
var _health_bar: Node2D
# Bastion : surcharge temporaire
var _overcharge_left: float = 0.0
var _base_tick_interval: float
var _base_attack_range: float
var _net_last_health: float  # hors hôte : PV précédents (flash / chiffres de dégâts)

func _ready() -> void:
	health = max_health
	_time_left = duration
	collision_layer = COLLISION_LAYER_TOWER
	collision_mask = 0
	add_to_group(&"towers")
	add_to_group("towers_%d" % owner_player_id)   # tours du joueur (Bastion)
	add_to_group("towers_team_%d" % team_id)      # tours de la ligne (Kamikaze)

	var body_shape := CircleShape2D.new()
	body_shape.radius = BODY_RADIUS
	var body_cs := CollisionShape2D.new()
	body_cs.shape = body_shape
	add_child(body_cs)

	# Détection des cibles par la physique (les lignes sont espacées : pas de débordement)
	_range_area = Area2D.new()
	_range_area.collision_layer = 0
	_range_area.collision_mask = 6  # enemy (2) + player_unit (4)
	_range_shape = CircleShape2D.new()
	_range_shape.radius = attack_range
	var range_cs := CollisionShape2D.new()
	range_cs.shape = _range_shape
	_range_area.add_child(range_cs)
	add_child(_range_area)

	_health_bar = HEALTH_BAR_SCENE.instantiate()
	_health_bar.position = Vector2(-18.0, -30.0 * visual_scale)
	add_child(_health_bar)
	_health_bar.set_ratio(1.0)

	_tick_timer = Timer.new()
	_tick_timer.wait_time = tick_interval
	_tick_timer.timeout.connect(_tick)
	add_child(_tick_timer)
	_net_last_health = health
	# En ligne, hors hôte : copie visuelle (PV, durée, surcharge arrivent de l'hôte)
	if Network.is_simulation_authority():
		_tick_timer.start()

func _process(delta: float) -> void:
	if not Network.is_simulation_authority():
		_sync_from_host_state()
		queue_redraw()
		return
	if _overcharge_left > 0.0:
		_overcharge_left -= delta
		if _overcharge_left <= 0.0:
			_end_overcharge()
	else:
		_time_left -= delta  # pas d'usure pendant le Bastion
	if _time_left <= 0.0:
		remove()
		return
	queue_redraw()

## Bastion : vitesse d'action ×speed_mult, portée ×(1 + range_bonus), invulnérable,
## durée de vie remise au max. Relancer pendant l'effet le prolonge.
func overcharge(duration_s: float, speed_mult: float, range_bonus: float) -> void:
	if _overcharge_left <= 0.0:
		_base_tick_interval = tick_interval
		_base_attack_range = attack_range
	_overcharge_left = duration_s
	_time_left = duration
	tick_interval = _base_tick_interval / maxf(speed_mult, 0.01)
	attack_range = _base_attack_range * (1.0 + range_bonus)
	_tick_timer.wait_time = tick_interval
	_range_shape.radius = attack_range

func _end_overcharge() -> void:
	_overcharge_left = 0.0
	tick_interval = _base_tick_interval
	attack_range = _base_attack_range
	_tick_timer.wait_time = tick_interval
	_range_shape.radius = attack_range

## Hors hôte : barre de vie, flash et chiffres de dégâts déduits des PV reçus.
func _sync_from_host_state() -> void:
	if health < _net_last_health - 0.01:
		EventBus.damage_dealt.emit(global_position, _net_last_health - health, team_id)
		_hit_flash()
	_net_last_health = health
	_health_bar.set_ratio(health / max_health if max_health > 0.0 else 0.0)

func is_overcharged() -> bool:
	return _overcharge_left > 0.0

func _tick() -> void:
	if on_tick.is_valid():
		on_tick.call(self, get_hostiles_in_range())

## Monstres (vague + envoyés) dans la portée de la tour.
func get_hostiles_in_range() -> Array[Node2D]:
	var result: Array[Node2D] = []
	for body in _range_area.get_overlapping_bodies():
		if is_instance_valid(body) and (body.is_in_group(&"enemies") or body.is_in_group(&"player_units")):
			result.append(body)
	return result

## Appelé par les monstres (BaseUnit) qui attaquent la tour.
func take_damage(amount: float, _attacker_player_id: int = -1) -> void:
	if amount <= 0.0 or health <= 0.0 or is_overcharged():  # invulnérable pendant le Bastion
		return
	health -= amount
	_health_bar.set_ratio(health / max_health)
	EventBus.damage_dealt.emit(global_position, amount, team_id)
	_hit_flash()
	if health <= 0.0:
		remove()

func _hit_flash() -> void:
	modulate = Color(1.5, 0.5, 0.5, 1.0)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.15)

## FX de tir : trait de la tour vers la cible, fondu rapide.
func spawn_shot_fx(target_pos: Vector2) -> void:
	NetFx.line(get_parent(), global_position + Vector2(0.0, -10.0), target_pos,
		tower_color.lightened(0.3), 2.0, 0.15)

## Détruite, expirée ou remplacée par une nouvelle tour du même type.
func remove() -> void:
	if is_queued_for_deletion():
		return
	tower_removed.emit(self)
	queue_free()

func _draw() -> void:
	# Portée (discrète)
	draw_circle(Vector2.ZERO, attack_range, Color(tower_color, 0.06))
	draw_arc(Vector2.ZERO, attack_range, 0.0, TAU, 48, Color(tower_color, 0.25), 1.0)
	# Corps : socle sombre + sommet coloré
	var s := visual_scale
	draw_rect(Rect2(-11.0 * s, -11.0 * s, 22.0 * s, 22.0 * s), Color(0.15, 0.15, 0.18))
	draw_rect(Rect2(-7.0 * s, -15.0 * s, 14.0 * s, 14.0 * s), tower_color)
	var outline := Color(1.0, 0.85, 0.2) if is_overcharged() else Color(0.0, 0.0, 0.0, 0.8)
	draw_rect(Rect2(-11.0 * s, -11.0 * s, 22.0 * s, 22.0 * s), outline, false, 2.5 if is_overcharged() else 1.5)
	# Durée de vie restante (arc qui se vide)
	var ratio := clampf(_time_left / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	draw_arc(Vector2.ZERO, BODY_RADIUS * s + 6.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 32, Color(tower_color, 0.9), 2.0)
