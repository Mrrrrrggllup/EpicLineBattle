class_name WaveUpgrades
extends RefCounted

## Améliorations des vagues neutres (achat d'équipe) — source de vérité :
## docs/MONSTERS.md §3. Données uniquement ; l'état d'une équipe est dans TeamState,
## l'effet sur les vagues dans WaveSpawner.

const MAX_TIER: int = 3

## Coût (or d'équipe) pour PASSER au tier indiqué.
const COSTS: Dictionary = {
	2: 300,
	3: 900,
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
