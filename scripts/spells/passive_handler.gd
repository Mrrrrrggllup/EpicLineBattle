extends Node

func _ready() -> void:
	EventBus.spells_changed.connect(_recalculate_passives)

func _recalculate_passives(player_id: int) -> void:
	var hero := get_tree().get_first_node_in_group("hero_" + str(player_id))
	if hero == null:
		return
	hero.damage_reduction = 0.0
	for spell in GameManager.player(player_id).spell_book.active_spells:
		if spell == null or not spell.is_passive:
			continue
		match spell.id:
			&"tank_iron_skin":
				hero.damage_reduction = SpellLibrary.get_value(spell, "damage_reduction")
