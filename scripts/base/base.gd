extends Area2D

@export var player_id: int = 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		body.queue_free()
		GameManager.player(player_id).damage_base(1)
