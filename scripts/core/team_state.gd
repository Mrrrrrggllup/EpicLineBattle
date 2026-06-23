class_name TeamState
extends Node

const BASE_MAX_HEALTH: int = 20

var team_id: int = 0
var player_ids: Array[int] = []
var base_health: int = BASE_MAX_HEALTH
var base_max_health: int = BASE_MAX_HEALTH
var is_eliminated: bool = false

func _ready() -> void:
	base_health = BASE_MAX_HEALTH
	base_max_health = BASE_MAX_HEALTH

func damage_base(amount: int = 1) -> void:
	if is_eliminated:
		return
	base_health = max(0, base_health - amount)
	EventBus.base_health_changed.emit(team_id, base_health, base_max_health)
	if base_health <= 0:
		is_eliminated = true
		EventBus.base_destroyed.emit(team_id)

func reset() -> void:
	base_health = BASE_MAX_HEALTH
	is_eliminated = false
	EventBus.base_health_changed.emit(team_id, base_health, base_max_health)
