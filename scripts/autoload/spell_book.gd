class_name SpellBook
extends Node

const ACTIVE_SLOT_COUNT: int = 4
# Index du slot ulti côté hero/SpellBar (après les 4 slots actifs).
const ULTI_SLOT: int = ACTIVE_SLOT_COUNT
const ULTI_LEVEL_INTERVAL: int = 10
const CHOICE_COUNT: int = 3

var player_id: int = 0
var chosen_families: Array[StringName] = []
var active_spells: Array[SpellData] = []
var ulti_spell: SpellData = null

func _ready() -> void:
	active_spells.resize(ACTIVE_SLOT_COUNT)

func set_chosen_families(families: Array[StringName]) -> void:
	chosen_families = families
	EventBus.families_chosen.emit(player_id, chosen_families)

func is_ulti_level(level: int) -> bool:
	return level % ULTI_LEVEL_INTERVAL == 0

## Slots 0..3 = actifs, ULTI_SLOT = ulti.
func get_spell_in_slot(slot_index: int) -> SpellData:
	if slot_index == ULTI_SLOT:
		return ulti_spell
	if slot_index >= 0 and slot_index < active_spells.size():
		return active_spells[slot_index]
	return null

func get_level_up_choices(level: int) -> Array[SpellData]:
	if is_ulti_level(level):
		# Ulti déjà choisi → seul choix : son rank up (évite de le remplacer par erreur).
		if ulti_spell != null:
			var rank_up: Array[SpellData] = [ulti_spell]
			return rank_up
		# Premier ulti : 1 carte par famille draftée (famille sans ulti → pas de carte).
		var choices: Array[SpellData] = []
		for family in chosen_families:
			choices.append_array(_random_pick(SpellLibrary.get_ultis(family), 1))
		return choices
	if _free_slot_index() == -1:
		var equipped: Array[SpellData] = []
		for spell in active_spells:
			if spell != null:
				equipped.append(spell)
		return equipped
	return _random_pick(_unequipped_family_spells(), CHOICE_COUNT)

func apply_choice(level: int, spell: SpellData) -> void:
	_do_apply_choice(level, spell)
	EventBus.spells_changed.emit(player_id)

func _do_apply_choice(level: int, spell: SpellData) -> void:
	if is_ulti_level(level):
		if ulti_spell != null and ulti_spell.id == spell.id:
			ulti_spell.level += 1
		else:
			ulti_spell = spell.duplicate()
		return
	var slot := _free_slot_index()
	if slot != -1:
		active_spells[slot] = spell.duplicate()
		EventBus.spell_equipped.emit(player_id, slot, active_spells[slot])
		return
	for active_spell in active_spells:
		if active_spell != null and active_spell.id == spell.id:
			active_spell.level += 1
			return

## Équipe directement un spell dans un slot (0..3 ou ULTI_SLOT), sans passer par
## le level up. Utilisé par la console de debug.
func force_equip(slot_index: int, spell: SpellData) -> void:
	var copy: SpellData = spell.duplicate()
	if slot_index == ULTI_SLOT:
		ulti_spell = copy
	else:
		active_spells[slot_index] = copy
		EventBus.spell_equipped.emit(player_id, slot_index, copy)
	EventBus.spells_changed.emit(player_id)

func reset() -> void:
	chosen_families.clear()
	for i in ACTIVE_SLOT_COUNT:
		active_spells[i] = null
	ulti_spell = null

func has_free_active_slot() -> bool:
	return _free_slot_index() != -1

func _free_slot_index() -> int:
	for i in active_spells.size():
		if active_spells[i] == null:
			return i
	return -1

func _unequipped_family_spells() -> Array[SpellData]:
	var equipped_ids: Array[StringName] = []
	for spell in active_spells:
		if spell != null:
			equipped_ids.append(spell.id)
	var candidates: Array[SpellData] = []
	for family in chosen_families:
		for spell in SpellLibrary.get_spells_by_family(family):
			if not equipped_ids.has(spell.id):
				candidates.append(spell)
	return candidates

func _random_pick(source: Array[SpellData], count: int) -> Array[SpellData]:
	var pool := source.duplicate()
	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))
