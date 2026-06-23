extends Node

func _ready() -> void:
	EventBus.spells_changed.connect(_recalculate_passives)

func _recalculate_passives(player_id: int) -> void:
	var hero := get_tree().get_first_node_in_group("hero_" + str(player_id))
	if hero == null:
		return
	hero._recalculate_base_stats()
