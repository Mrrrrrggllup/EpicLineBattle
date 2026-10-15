class_name WaveUpgrades
extends RefCounted

## Améliorations des vagues neutres (achat d'équipe) — source de vérité :
## docs/MONSTERS.md §3. Données uniquement ; l'état d'une équipe est dans TeamState,
## l'effet sur les vagues dans WaveSpawner.

const MAX_TIER: int = 3

## Coût PAR JOUEUR de l'équipe pour PASSER au tier indiqué (payé sur la cagnotte) :
## le prix total suit la taille de l'équipe (MONSTERS.md §3). Toujours plus cher que le
## palier de monstres personnel du même rang (700 / 3000).
const COSTS: Dictionary = {
	2: 800,
	3: 3200,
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

## Teintes des traits T3 — secours seulement : les combinaisons T2 + T3 ont leurs propres
## créatures (T3_LOOKS). Cf. pick_neutral_look().
const VISUALS: Dictionary = {
	&"siege": {"tint": Color(0.85, 0.75, 0.5), "scale": 1.0},
	&"elite": {"tint": Color(0.8, 0.7, 1.0), "scale": 1.0},
}

const HAS_ROOT: String = "res://assets/third_party/has_creature_pack/"
## Apparence des neutres selon le type T2 reçu (docs/ASSETS.md) :
## - "sheets" : planches HAS (chemin sans le suffixe "_<variante>_16x16.png") ; Élites =
##   variante `_1` ;
## - "scenes" : anciennes scènes animées (index dans WaveSpawner.enemy_scenes : demon,
##   blood monster) ;
## - "scale" : agrandissement du sprite (pixel art, filtre nearest).
const NEUTRAL_LOOKS: Dictionary = {
	&"": {"sheets": ["necropolis/skeleton/sprite_sheet_skeleton",
		"necropolis/zombie/sprite_sheet_zombie"], "scale": 3.0},
	&"brutes": {"sheets": ["stronghold/troll/sprite_sheet_troll",
		"stronghold/cyclop/sprite_sheet_cyclop"], "scale": 4.0},
	# Nuée : petits monstres (×2.5, plus petits que la base) ; avant : demon / blood
	# monster (anciennes scènes, "scenes": [0, 1]), remplacés pour la cohérence de style
	&"swarm": {"sheets": ["necropolis/spider/sprite_sheet_spider",
		"dark bastion/imp/sprite_sheet_imp"], "scale": 2.5},
}

## Apparence des vagues T3 : 2 créatures HAS par trait (docs/ASSETS.md), les mêmes quel
## que soit le type T2 (lisible : la créature dit le trait, la taille dit le type) ;
## "variant" = planche améliorée (1) si elle existe, sinon celle de base.
const T3_LOOKS: Dictionary = {
	&"siege": {"sheets": ["great elf/treant/sprite_sheet_treant",
		"elementals/diamond elemental/sprite_sheet_diamond_elemental"], "variant": 0},
	&"elite": {"sheets": ["dark bastion/devil/sprite_sheet_devil",
		"elementals/ice elemental/sprite_sheet_ice_elemental"], "variant": 1},
}

## Tire l'apparence d'un neutre (chez l'hôte : le résultat part dans les données
## d'apparition, identiques chez tous). {"sheet": chemin ou "", "scene_idx": int ou -1,
## "scale": float, "tint": Color}.
static func pick_neutral_look(choices: Array[StringName]) -> Dictionary:
	var t2: StringName = choices[0] if not choices.is_empty() else &""
	# T3 : créatures du trait (plus de simple teinte), à la taille du type T2
	if choices.size() >= 2 and T3_LOOKS.has(choices[1]):
		var t3_look: Dictionary = T3_LOOKS[choices[1]]
		var base3: String = (t3_look["sheets"] as Array).pick_random()
		var path3 := HAS_ROOT + base3 + "_%d_16x16.png" % int(t3_look["variant"])
		if not ResourceLoader.exists(path3):
			path3 = HAS_ROOT + base3 + "_0_16x16.png"
		var t2_scale := float(NEUTRAL_LOOKS.get(t2, NEUTRAL_LOOKS[&""])["scale"])
		return {"sheet": path3, "scene_idx": -1, "scale": t2_scale, "tint": Color.WHITE}
	var look: Dictionary = NEUTRAL_LOOKS.get(t2, NEUTRAL_LOOKS[&""])
	var elite := &"elite" in choices
	var tint := Color.WHITE
	if &"siege" in choices:
		tint = VISUALS[&"siege"]["tint"]
	var result := {"sheet": "", "scene_idx": -1, "scale": float(look["scale"])}
	if look.has("sheets"):
		var base: String = (look["sheets"] as Array).pick_random()
		var path := HAS_ROOT + base + ("_1_16x16.png" if elite else "_0_16x16.png")
		if not ResourceLoader.exists(path):
			path = HAS_ROOT + base + "_0_16x16.png"
			if elite:
				tint *= VISUALS[&"elite"]["tint"]
		result["sheet"] = path
	else:
		result["scene_idx"] = (look["scenes"] as Array).pick_random()
		if elite:
			tint *= VISUALS[&"elite"]["tint"]
	result["tint"] = tint
	return result

## Produit des multiplicateurs `key` de toutes les options choisies.
static func get_multiplier(choices: Array[StringName], key: String) -> float:
	var m := 1.0
	for c in choices:
		m *= float((MULTIPLIERS.get(c, {}) as Dictionary).get(key, 1.0))
	return m

## Coût total pour une équipe de `players` joueurs (1 = coût par joueur).
static func get_cost(tier: int, players: int = 1) -> int:
	return int(COSTS.get(tier, 0)) * maxi(players, 1)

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
