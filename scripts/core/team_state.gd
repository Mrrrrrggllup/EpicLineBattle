class_name TeamState
extends Node

const BASE_MAX_HEALTH: int = 20
# Cumul des passifs d'équipe : chaque copie supplémentaire vaut ×0.5 de la précédente.
const TEAM_STACK_DECAY: float = 0.5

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

func heal_base(amount: int) -> void:
	if is_eliminated:
		return
	base_health = mini(base_health + amount, base_max_health)
	EventBus.base_health_changed.emit(team_id, base_health, base_max_health)

## Toutes les copies équipées d'un passif d'équipe, tous joueurs de l'équipe confondus.
func get_team_passive_copies(spell_id: StringName) -> Array[SpellData]:
	var copies: Array[SpellData] = []
	for pid in player_ids:
		for spell in GameManager.player(pid).spell_book.active_spells:
			if spell != null and spell.id == spell_id:
				copies.append(spell)
	return copies

## Copie de plus haut rang (null si personne dans l'équipe ne l'a équipé).
func get_best_team_passive(spell_id: StringName) -> SpellData:
	var best: SpellData = null
	for spell in get_team_passive_copies(spell_id):
		if best == null or spell.level > best.level:
			best = spell
	return best

## Valeur cumulée d'une clé : copies triées de la plus forte à la plus faible,
## pondérées 1, 0.5, 0.25… (cf. SPELLBOOK.md "Passifs d'équipe — cumul").
## Valeur pure, sans bonus de famille d'archétype.
func get_stacked_passive_value(spell_id: StringName, key: String) -> float:
	var values: Array[float] = []
	for spell in get_team_passive_copies(spell_id):
		values.append(SpellLibrary.get_value(spell, key))
	values.sort()
	values.reverse()
	var total := 0.0
	var weight := 1.0
	for v in values:
		total += v * weight
		weight *= TEAM_STACK_DECAY
	return total

func reset() -> void:
	base_health = BASE_MAX_HEALTH
	is_eliminated = false
	EventBus.base_health_changed.emit(team_id, base_health, base_max_health)
