extends Area2D

## Boule de feu (DPS). Créée par TeamLine.spawn_unit (répliquée en ligne) : elle avance
## seule en ligne droite chez tous les PC ; seul l'hôte lui donne ses dégâts (posés par
## le héros après l'apparition) et la détruit à l'impact ou en fin de course.

const MAX_LIFETIME: float = 4.0

var direction: Vector2 = Vector2.UP
var speed: float = 400.0
var damage: float = 0.0
var caster_player_id: int = -1

var _lifetime: float = 0.0

func _ready() -> void:
	if Network.is_simulation_authority():
		body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	position += direction * speed * delta
	_lifetime += delta
	if _lifetime > MAX_LIFETIME and Network.is_simulation_authority():
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_queued_for_deletion():
		return
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		body.take_damage(damage, caster_player_id)
		queue_free()
