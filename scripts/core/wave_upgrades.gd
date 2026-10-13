class_name WaveUpgrades
extends RefCounted

## Améliorations des vagues neutres (achat d'équipe) — source de vérité :
## docs/MONSTERS.md §3. Données uniquement ; l'état d'une équipe est dans TeamState,
## l'effet sur les vagues dans WaveSpawner.

const MAX_TIER: int = 3

## Coût (or d'équipe) pour PASSER au tier indiqué.
const COSTS: Dictionary = {
	2: 600,
	3: 1800,
}

## Options proposées pour chaque tier (choix définitif).
const OPTIONS: Dictionary = {
	2: [&"swarm", &"brutes"],
	3: [&"siege", &"elite"],
}

const NAMES: Dictionary = {
	&"swarm": "Nuée",
	&"brutes": "Brutes",
	&"siege": "Siège",
	&"elite": "Élites",
}

const DESCRIPTIONS: Dictionary = {
	&"swarm": "Beaucoup de monstres faibles et rapides. Contre les héros mono-cible.",
	&"brutes": "Peu de monstres, très résistants et puissants. Contre les dégâts de zone.",
	&"siege": "Ciblent les tours en priorité, dégâts ×3 contre elles. Contre Fortify.",
	&"elite": "Bouclier à l'apparition, slows et stuns réduits de moitié. Contre le contrôle.",
}

## Multiplicateurs par option (MONSTERS.md §3). Clés absentes = ×1.
## count : nombre de monstres ; reward : or et XP par kill.
const MULTIPLIERS: Dictionary = {
	&"swarm": {"count": 2.5, "health": 0.8, "damage": 0.8, "speed": 1.3, "reward": 0.8},
	&"brutes": {"count": 0.5, "health": 4.0, "damage": 2.0, "speed": 0.8, "reward": 4.0},
	&"siege": {"health": 1.6, "damage": 1.6, "reward": 1.5},
	&"elite": {"health": 1.6, "damage": 1.6, "reward": 1.5},
}

## Traits T3 (comportement, en plus des multiplicateurs)
const SIEGE_TOWER_DAMAGE_MULT: float = 3.0
const ELITE_SHIELD_PERCENT: float = 0.30
const ELITE_CC_RESISTANCE: float = 0.50

## Visuel provisoire par option, en attendant les sprites dédiés : teinte + échelle.
const VISUALS: Dictionary = {
	&"swarm": {"tint": Color(0.75, 1.0, 0.6), "scale": 0.75},
	&"brutes": {"tint": Color(1.0, 0.55, 0.45), "scale": 1.45},
	&"siege": {"tint": Color(0.85, 0.75, 0.5), "scale": 1.0},
	&"elite": {"tint": Color(0.8, 0.7, 1.0), "scale": 1.0},
}

## Produit des multiplicateurs `key` de toutes les options choisies.
static func get_multiplier(choices: Array[StringName], key: String) -> float:
	var m := 1.0
	for c in choices:
		m *= float((MULTIPLIERS.get(c, {}) as Dictionary).get(key, 1.0))
	return m

static func get_cost(tier: int) -> int:
	return COSTS.get(tier, 0)

static func get_options(tier: int) -> Array:
	return OPTIONS.get(tier, [])

static func get_display_name(option: StringName) -> String:
	return NAMES.get(option, String(option))

static func get_description(option: StringName) -> String:
	return DESCRIPTIONS.get(option, "")

## Libellé court d'un état de vagues : "T1", "T2 Nuée", "T3 Nuée + Siège".
static func describe(tier: int, choices: Array[StringName]) -> String:
	if choices.is_empty():
		return "T%d" % tier
	var names: Array[String] = []
	for c in choices:
		names.append(get_display_name(c))
	return "T%d %s" % [tier, " + ".join(names)]
