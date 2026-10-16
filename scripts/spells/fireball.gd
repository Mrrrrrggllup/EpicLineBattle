extends Area2D

## Boule de feu (DPS). Créée par TeamLine.spawn_unit (répliquée en ligne) : elle avance
## seule en ligne droite chez tous les PC ; seul l'hôte lui donne ses dégâts (posés par
## le héros après l'apparition) et la détruit : à l'impact, après max_range, ou si elle
## sort de sa ligne (elle ne doit jamais atteindre la ligne adverse).

const LANE_MARGIN: float = 20.0

var direction: Vector2 = Vector2.UP
var speed: float = 400.0
var max_range: float = 600.0
var lane_rect: Rect2 = Rect2()  # vide = pas de limite (sécurité)
var damage: float = 0.0
## + cette part des PV max de la cible à l'impact (SPELLBOOK.md)
var max_health_ratio: float = 0.0
var caster_player_id: int = -1
## Évolutions (rang 5) : Éclatement (éclats sur les monstres proches), Perforante
var burst_count: int = 0
var burst_ratio: float = 0.0
var burst_radius: float = 0.0
var pierce: int = 1
var _hit: Array = []

var _travelled: float = 0.0

const CORE_SCALE: float = 0.2  # boule CodeManu (173×193) → ~35 px

func _ready() -> void:
	# Visuel : boule de feu animée (SpriteFx) à la place du carré orange
	var square := get_node_or_null("Visual") as CanvasItem
	if square:
		square.visible = false
	var core := SpriteFx.make_loop(&"fireball_core", CORE_SCALE)
	core.rotation = direction.angle() + PI * 0.5  # traînée derrière la boule
	add_child(core)
	if Network.is_simulation_authority():
		body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	var step := speed * delta
	position += direction * step
	_travelled += step
	if not Network.is_simulation_authority():
		return
	var out_of_lane := lane_rect.has_area() and not lane_rect.grow(LANE_MARGIN).has_point(global_position)
	if _travelled > max_range or out_of_lane:
		NetFx.sprite(get_parent(), &"smoke", global_position, 1.2)  # s'éteint
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if (body.is_in_group("enemies") or body.is_in_group("player_units")) and not body in _hit:
		_hit.append(body)
		var bonus := float(body.get("max_health")) * max_health_ratio if body.get("max_health") != null else 0.0
		body.take_damage(damage + bonus, caster_player_id)
		NetFx.sprite(get_parent(), &"explosion", global_position, 1.6)
		if burst_count > 0:
			_burst(body)
		if _hit.size() >= pierce:
			queue_free()

## Éclatement : petites boules vers les monstres les plus proches de l'impact.
func _burst(main: Node2D) -> void:
	var near: Array[Node2D] = []
	for n in get_parent().get_children():
		if n == main or not (n is Node2D) or not (n.is_in_group("enemies") or n.is_in_group("player_units")):
			continue
		if float(n.get("health")) > 0.0 and global_position.distance_to(n.global_position) <= burst_radius:
			near.append(n)
	near.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	for t in near.slice(0, burst_count):
		NetFx.projectile(get_parent(), global_position, t.global_position, Color(1.0, 0.55, 0.15), 0.15, 4.5)
		t.take_damage(damage * burst_ratio, caster_player_id)
