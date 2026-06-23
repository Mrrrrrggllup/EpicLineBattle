extends Area2D

var spell_data: SpellData
var direction: Vector2 = Vector2.UP
var caster_player_id: int = -1
var caster_hero = null
var _speed: float = 400.0
var _damage: float = 25.0

func _ready() -> void:
	if spell_data:
		_speed = SpellLibrary.get_value(spell_data, "speed")
		_damage = SpellLibrary.get_value(spell_data, "damage", -1, caster_hero)
		if caster_hero:
			_damage += caster_hero.attack_damage * 0.3
	body_entered.connect(_on_body_entered)

var _lifetime: float = 0.0
const MAX_LIFETIME: float = 4.0

func _process(delta: float) -> void:
	position += direction * _speed * delta
	_lifetime += delta
	if _lifetime > MAX_LIFETIME:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		body.take_damage(_damage, caster_player_id)
		queue_free()
