class_name SpellBook
extends Node

const ACTIVE_SLOT_COUNT: int = 4
# Index du slot ulti côté hero/SpellBar (après les 4 slots actifs).
const ULTI_SLOT: int = ACTIVE_SLOT_COUNT
const ULTI_LEVEL_INTERVAL: int = 10
const CHOICE_COUNT: int = 3
## Relances du tirage de sorts au level up, par partie (retour de test : la chance du
## tirage frustre quand on vise un build). Locales au joueur, non synchronisées.
const REROLLS_PER_MATCH: int = 1

var player_id: int = 0
var chosen_families: Array[StringName] = []
var active_spells: Array[SpellData] = []
var ulti_spell: SpellData = null
var rerolls_left: int = REROLLS_PER_MATCH

func _ready() -> void:
	active_spells.resize(ACTIVE_SLOT_COUNT)

## En ligne, hors hôte, les choix du joueur (draft, level up, rank up) sont appliqués
## tout de suite ici (l'écran suivant en dépend) ET envoyés à l'hôte, qui fait foi :
## son état revient par PlayerState (net_import).
func set_chosen_families(families: Array[StringName]) -> void:
	chosen_families = families
	EventBus.families_chosen.emit(player_id, chosen_families)
	if not Network.is_simulation_authority():
		_net_request_families.rpc_id(1, families)

@rpc("any_peer", "reliable")
func _net_request_families(families: Array) -> void:
	if not Network.is_simulation_authority() or not Network.sender_controls(player_id):
		return
	var typed: Array[StringName] = []
	for f in families:
		typed.append(StringName(f))
	set_chosen_families(typed)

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
	return _random_pick(_new_spell_pool(), CHOICE_COUNT)

## Sorts tirables pour un nouveau slot.
func _new_spell_pool() -> Array[SpellData]:
	var pool := _unequipped_family_spells()
	if GameManager.config and GameManager.config.tutorial:
		# Didacticiel : il y a toujours un sort à lancer (docs/TUTORIAL.md)
		pool = pool.filter(func(s: SpellData) -> bool: return not s.is_passive)
	return pool

## Le tirage de ce niveau peut-il être relancé ? Seulement s'il reste une relance et que
## le tirage est aléatoire avec d'autres sorts possibles (pas les montées de rang des
## sorts équipés, ni le rang d'un ulti déjà choisi).
func can_reroll(level: int, current: Array[SpellData]) -> bool:
	if rerolls_left <= 0:
		return false
	if is_ulti_level(level):
		if ulti_spell != null:
			return false
		for family in chosen_families:
			if SpellLibrary.get_ultis(family).size() > 1:
				return true
		return false
	if _free_slot_index() == -1:
		return false
	return _new_spell_pool().size() > current.size()

## Nouveau tirage (consomme la relance) : on évite les sorts qui viennent d'être
## proposés tant que c'est possible.
func reroll_choices(level: int, current: Array[SpellData]) -> Array[SpellData]:
	if not can_reroll(level, current):
		return current
	rerolls_left -= 1
	var shown: Array[StringName] = []
	for spell in current:
		shown.append(spell.id)
	var not_shown := func(s: SpellData) -> bool: return not shown.has(s.id)
	if is_ulti_level(level):
		var ultis: Array[SpellData] = []
		for family in chosen_families:
			var options := SpellLibrary.get_ultis(family)
			var fresh := options.filter(not_shown)
			ultis.append_array(_random_pick(fresh if not fresh.is_empty() else options, 1))
		return ultis
	var pool := _new_spell_pool()
	var fresh: Array[SpellData] = []
	fresh.assign(pool.filter(not_shown))
	var picks := _random_pick(fresh, CHOICE_COUNT)
	if picks.size() < CHOICE_COUNT:  # pas assez de sorts neufs : on complète
		var rest: Array[SpellData] = []
		rest.assign(pool.filter(func(s: SpellData) -> bool: return not picks.has(s)))
		picks.append_array(_random_pick(rest, CHOICE_COUNT - picks.size()))
	return picks

# --- Évolutions du rang 5 (SpellEvolutions) ---

## Sort équipé arrivé au rang d'évolution sans évolution choisie (null sinon).
func spell_needing_evolution() -> SpellData:
	for spell in active_spells:
		if spell != null and spell.level >= SpellEvolutions.RANK and spell.evolution == &"" \
				and not SpellEvolutions.options(spell.id).is_empty():
			return spell
	return null

## Choix de l'évolution d'un sort équipé (définitif). Hors hôte : appliqué ici puis
## demandé à l'hôte, qui fait foi (comme les autres choix du grimoire).
func apply_evolution(spell_id: StringName, evo_id: StringName) -> void:
	for spell in active_spells:
		if spell != null and spell.id == spell_id and spell.evolution == &"":
			spell.evolution = evo_id
			EventBus.spells_changed.emit(player_id)
			if not Network.is_simulation_authority():
				_net_request_evolution.rpc_id(1, spell_id, evo_id)
			return

@rpc("any_peer", "reliable")
func _net_request_evolution(spell_id: StringName, evo_id: StringName) -> void:
	if Network.is_simulation_authority() and Network.sender_controls(player_id):
		apply_evolution(spell_id, evo_id)

## Ce joueur a-t-il ce sort équipé avec cette évolution ?
func has_evolution(spell_id: StringName, evo_id: StringName) -> bool:
	for spell in active_spells:
		if spell != null and spell.id == spell_id and spell.evolution == evo_id:
			return true
	return false

func apply_choice(level: int, spell: SpellData) -> void:
	_do_apply_choice(level, spell)
	EventBus.spells_changed.emit(player_id)
	if not Network.is_simulation_authority():
		_net_request_choice.rpc_id(1, level, spell.id)

@rpc("any_peer", "reliable")
func _net_request_choice(level: int, spell_id: StringName) -> void:
	if not Network.is_simulation_authority() or not Network.sender_controls(player_id):
		return
	var spell := SpellLibrary.get_by_id(spell_id)
	if spell:
		apply_choice(level, spell)

# --- Réseau : état du grimoire (hôte → autres PC, via PlayerState) ---

## {"families": [...], "active": [[id, rang, évolution] ou null ×4], "ulti": [id, rang] ou null}
func net_export() -> Dictionary:
	var active: Array = []
	for s in active_spells:
		active.append([s.id, s.level, s.evolution] if s != null else null)
	return {
		"families": Array(chosen_families),
		"active": active,
		"ulti": [ulti_spell.id, ulti_spell.level] if ulti_spell != null else null,
	}

## Hors hôte : aligne le grimoire sur celui de l'hôte, en n'émettant les signaux
## (HUD, SpellBar, passifs) que pour ce qui a réellement changé.
func net_import(data: Dictionary) -> void:
	var families: Array[StringName] = []
	for f in data["families"]:
		families.append(StringName(f))
	if families != chosen_families:
		chosen_families = families
		EventBus.families_chosen.emit(player_id, chosen_families)
	var changed := false
	var active: Array = data["active"]
	for i in ACTIVE_SLOT_COUNT:
		var entry = active[i] if i < active.size() else null
		var current: SpellData = active_spells[i]
		if entry == null:
			if current != null:
				active_spells[i] = null
				changed = true
		elif current == null or current.id != StringName(entry[0]):
			active_spells[i] = _net_spell(entry)
			changed = true
			if active_spells[i] != null:
				EventBus.spell_equipped.emit(player_id, i, active_spells[i])
		else:
			if current.level != int(entry[1]):
				current.level = int(entry[1])
				changed = true
			var evo := StringName(entry[2]) if entry.size() > 2 else &""
			if current.evolution != evo:
				current.evolution = evo
				changed = true
	var ulti = data["ulti"]
	if ulti == null:
		if ulti_spell != null:
			ulti_spell = null
			changed = true
	elif ulti_spell == null or ulti_spell.id != StringName(ulti[0]):
		ulti_spell = _net_spell(ulti)
		changed = true
	elif ulti_spell.level != int(ulti[1]):
		ulti_spell.level = int(ulti[1])
		changed = true
	if changed:
		EventBus.spells_changed.emit(player_id)

## Copie d'un sort de la bibliothèque au rang donné ([id, rang]).
func _net_spell(entry: Array) -> SpellData:
	var base := SpellLibrary.get_by_id(StringName(entry[0]))
	if base == null:
		return null
	var copy: SpellData = base.duplicate()
	copy.level = int(entry[1])
	if entry.size() > 2:
		copy.evolution = StringName(entry[2])
	return copy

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
	rerolls_left = REROLLS_PER_MATCH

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
