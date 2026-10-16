extends Node

const SPELLS_DIR: String = "res://resources/spells/"

# Scaling par rang : seul endroit à modifier pour changer la courbe de progression.
const SCALING_PER_LEVEL: float = 0.15
# Clés jamais scalées (ni rang, ni bonus de famille) — cf. SPELLBOOK.md "Valeurs fixes".
const FIXED_KEYS: Array[String] = [
	"cooldown", "execute_threshold", "execute_multiplier", "hits_required",
	"slow_cap", "impact_delay", "size_scale", "reward_multiplier", "max_targets",
	"attack_interval", "pulse_interval", "wall_radius", "attack_speed_multiplier",
	"shot_interval", "base_health_bonus", "max_range", "gold_bonus_cap",
]
## Clés qui gagnent +1 tous les N rangs (entiers, sans bonus de famille).
const STEP_KEYS: Dictionary = {"chain_count": 2}
## Clés fixes propres à un sort (SPELLBOOK.md « Valeurs fixes ») : ni rang ni bonus de
## famille. Avant le 2026-10-16, seul le Grimoire les connaissait → affichées fixes mais
## scalées en jeu (Puits de Feu qui grossissait de 15 % par rang…).
const SPELL_FIXED_KEYS: Dictionary = {
	&"dps_chain_lightning": ["chain_range", "damage_falloff"],
	&"dps_fire_pit": ["radius", "duration"],
	&"dps_fireball": ["target_max_health_ratio"],
	&"dps_execute": ["missing_health_ratio"],
	&"tank_stun_field": ["radius"],
	&"tank_charge": ["charge_distance", "radius"],
	&"tank_taunt": ["radius", "duration"],
	&"heal_sanctuary": ["radius", "duration"],
	&"heal_life_drain": ["radius"],
	&"heal_retribution_shield": ["explosion_radius"],
}

## Familles draftables, dans l'ordre d'affichage, et leur couleur (HUD, draft)
const FAMILIES: Array[StringName] = [&"DPS", &"Tank", &"Heal", &"Assist", &"Fortify"]
const FAMILY_COLORS: Dictionary = {
	&"DPS": Color(0.85, 0.2, 0.2),
	&"Tank": Color(0.2, 0.4, 0.85),
	&"Heal": Color(0.2, 0.75, 0.35),
	&"Assist": Color(0.85, 0.75, 0.2),
	&"Fortify": Color(0.5, 0.5, 0.55),
}

var spells: Array[SpellData] = []

func _ready() -> void:
	_load_spells()

## ResourceLoader.list_directory (et non DirAccess) : dans un jeu exporté, les .tres
## deviennent des ".tres.remap" — DirAccess ne les trouverait plus.
func _load_spells() -> void:
	var files := Array(ResourceLoader.list_directory(SPELLS_DIR))
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".tres"):
			var resource := load(SPELLS_DIR + file_name)
			if resource is SpellData:
				spells.append(resource)

func get_spells_by_family(family: StringName) -> Array[SpellData]:
	var result: Array[SpellData] = []
	for spell in spells:
		if spell.family == family and not spell.is_ulti:
			result.append(spell)
	return result

func get_by_id(id: StringName) -> SpellData:
	for spell in spells:
		if spell.id == id:
			return spell
	return null

const ICONS_DIR: String = "res://assets/sprites/icons/"
var _icon_cache: Dictionary = {}

## Icône du sort (assets/sprites/icons/<id>.svg), ou null si elle n'existe pas encore.
func get_icon(spell: SpellData) -> Texture2D:
	if spell == null:
		return null
	if not _icon_cache.has(spell.id):
		var path := ICONS_DIR + "%s.svg" % spell.id
		_icon_cache[spell.id] = load(path) if ResourceLoader.exists(path) else null
	return _icon_cache[spell.id]

## Ultis d'une famille (toutes familles si family est vide).
func get_ultis(family: StringName = &"") -> Array[SpellData]:
	var result: Array[SpellData] = []
	for spell in spells:
		if spell.is_ulti and (family.is_empty() or spell.family == family):
			result.append(spell)
	return result

func get_value(spell: SpellData, key: String, at_level: int = -1, hero = null) -> float:
	var level: int = spell.level if at_level < 0 else at_level
	# Clés « à paliers » : +1 tous les N rangs, sans bonus de famille (rebonds de la
	# Chaîne d'éclairs : 2 au rang 1, 3 au rang 3, 4 au rang 5…)
	if STEP_KEYS.has(key):
		return SpellEvolutions.apply(spell, key,
			float(spell.base_values[key]) + floori((level - 1) / float(STEP_KEYS[key])))
	if is_fixed_key(spell, key):
		return SpellEvolutions.apply(spell, key, float(spell.base_values[key]))
	var base: float = spell.base_values[key] * (1 + SCALING_PER_LEVEL * (level - 1))
	# Évolution du rang 5 (mult / add), avant le bonus de famille
	base = SpellEvolutions.apply(spell, key, base)
	if hero and hero.archetype:
		base *= hero.archetype.get_family_bonus(spell.family)
	return base

## Clé jamais scalée (pour tous les sorts, ou pour ce sort-là).
func is_fixed_key(spell: SpellData, key: String) -> bool:
	return key in FIXED_KEYS or key in SPELL_FIXED_KEYS.get(spell.id, [])

## Remplace {value} dans spell.description par la valeur (au rang at_level,
## ou au rang actuel par défaut) de la première clé de base_values.
## hero optionnel : si fourni, applique le bonus de famille de l'archétype.
## Les appels UI (LevelUpScreen, SpellBar) n'en passent pas — valeur "pure" affichée intentionnellement.
func format_description(spell: SpellData, at_level: int = -1, hero = null) -> String:
	if spell.base_values.is_empty():
		return spell.description
	var key: String = spell.base_values.keys()[0]
	var value := get_value(spell, key, at_level, hero)
	return spell.description.replace("{value}", _format_value(value))

func _format_value(value: float) -> String:
	if absf(value) < 1.0:
		return "%d" % roundi(value * 100.0)
	return "%.1f" % value
