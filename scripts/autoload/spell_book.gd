class_name SpellBook
extends Node

const ACTIVE_SLOT_COUNT: int = 4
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

func get_level_up_choices(level: int) -> Array[SpellData]:
	if is_ulti_level(level):
		return _random_pick(SpellLibrary.get_ultis(), CHOICE_COUNT)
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
