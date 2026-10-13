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
var caster_player_id: int = -1

var _travelled: float = 0.0

func _ready() -> void:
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
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		body.take_damage(damage, caster_player_id)
		queue_free()
