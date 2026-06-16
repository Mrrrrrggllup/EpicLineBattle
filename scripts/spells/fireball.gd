extends Area2D

var spell_data: SpellData
var direction: Vector2 = Vector2.UP
var _speed: float = 400.0
var _damage: float = 25.0

func _ready() -> void:
	if spell_data:
		_speed = SpellLibrary.get_value(spell_data, "speed")
		_damage = SpellLibrary.get_value(spell_data, "damage")
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	position += direction * _speed * delta
	if not get_viewport_rect().grow(50.0).has_point(global_position):
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		body.take_damage(_damage)
		queue_free()
