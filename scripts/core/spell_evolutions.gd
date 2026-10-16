class_name SpellEvolutions
extends RefCounted

## Évolutions des sorts au rang 5 — source de vérité : docs/SPELLBOOK.md « Évolutions
## (rang 5) ». Deux par sort (actifs et passifs, pas les ultis) ; le choix est rangé
## dans SpellData.evolution.
## - "mult" / "add" : appliqués par SpellLibrary.get_value() sur les clés du sort ;
## - "params" : valeurs propres à l'effet, lues par le code du sort (param / scaled).

const RANK: int = 5

const DATA: Dictionary = {
	# --- DPS
	&"dps_fireball": [
		{"id": &"fireball_burst", "name": "Éclatement",
			"desc": "À l'impact, des éclats touchent les 5 monstres les plus proches pour 30 % des dégâts.",
			"params": {"count": 5, "ratio": 0.3, "radius": 120.0}},
		{"id": &"fireball_pierce", "name": "Perforante",
			"desc": "La boule de feu traverse jusqu'à 3 monstres.",
			"params": {"pierce": 3}},
	],
	&"dps_execute": [
		{"id": &"execute_harvest", "name": "Moisson",
			"desc": "Si l'Exécution tue, les monstres proches subissent 50 % des dégâts.",
			"params": {"ratio": 0.5, "radius": 100.0}},
		{"id": &"execute_chain", "name": "Enchaînement",
			"desc": "Si l'Exécution tue, sa recharge tombe à 0.5 s.",
			"params": {"cooldown": 0.5}},
	],
	&"dps_chain_lightning": [
		{"id": &"chain_overload", "name": "Surcharge",
			"desc": "+2 rebonds.", "add": {"chain_count": 2.0}},
		{"id": &"chain_paralysis", "name": "Paralysie",
			"desc": "Chaque cible touchée est étourdie 0.5 s.",
			"params": {"stun": 0.5}},
	],
	&"dps_fire_pit": [
		{"id": &"firepit_blaze", "name": "Brasier",
			"desc": "Rayon du puits +40 %.", "mult": {"radius": 1.4}},
		{"id": &"firepit_burn", "name": "Brûlure",
			"desc": "Les monstres continuent de brûler 3 s après être sortis du puits.",
			"params": {"duration": 3.0}},
	],
	# --- Tank
	&"tank_stun_field": [
		{"id": &"stun_shock", "name": "Onde de choc",
			"desc": "Le champ inflige aussi 20 dégâts à l'impact.",
			"params": {"damage": 20.0}},
		{"id": &"stun_prison", "name": "Prison",
			"desc": "La zone reste 3 s et étourdit les monstres qui y entrent.",
			"params": {"duration": 3.0}},
	],
	&"tank_charge": [
		{"id": &"charge_crash", "name": "Fracas",
			"desc": "Les monstres touchés sont étourdis 0.75 s.",
			"params": {"stun": 0.75}},
		{"id": &"charge_momentum", "name": "Élan",
			"desc": "Une deuxième charge est possible dans les 3 s.",
			"params": {"window": 3.0}},
	],
	&"tank_taunt": [
		{"id": &"taunt_riposte", "name": "Riposte",
			"desc": "Pendant la provocation, 30 % des dégâts subis sont renvoyés.",
			"params": {"reflect": 0.3}},
		{"id": &"taunt_rampart", "name": "Rempart",
			"desc": "Pendant la provocation, −30 % de dégâts subis.",
			"params": {"reduction": 0.3}},
	],
	&"tank_iron_skin": [
		{"id": &"ironskin_thorns", "name": "Épines",
			"desc": "20 % des dégâts subis sont renvoyés au monstre le plus proche.",
			"params": {"reflect": 0.2, "radius": 90.0}},
		{"id": &"ironskin_last_stand", "name": "Dos au mur",
			"desc": "Sous 30 % de PV, la réduction de dégâts compte double.",
			"params": {"threshold": 0.3}},
	],
	# --- Heal
	&"heal_flash_heal": [
		{"id": &"flash_lingering", "name": "Rémanence",
			"desc": "Rend en plus 50 % du soin sur 4 s.",
			"params": {"ratio": 0.5, "duration": 4.0}},
		{"id": &"flash_share", "name": "Partage",
			"desc": "Soigne aussi les héros alliés proches de 50 %.",
			"params": {"ratio": 0.5, "radius": 200.0}},
	],
	&"heal_sanctuary": [
		{"id": &"sanctuary_consecration", "name": "Consécration",
			"desc": "Les monstres dans la zone subissent +20 % de dégâts.",
			"params": {"vulnerability": 0.2}},
		{"id": &"sanctuary_blessing", "name": "Bénédiction",
			"desc": "Les héros alliés dans la zone gagnent +20 % de vitesse d'attaque.",
			"params": {"attack_speed": 0.2}},
	],
	&"heal_life_drain": [
		{"id": &"drain_leech", "name": "Sangsue",
			"desc": "Draine jusqu'à 10 ennemis.", "add": {"max_targets": 4.0}},
		{"id": &"drain_surplus", "name": "Surplus",
			"desc": "Le soin au-delà des PV max devient un bouclier (6 s).",
			"params": {"shield_duration": 6.0}},
	],
	&"heal_retribution_shield": [
		{"id": &"retribution_armor", "name": "Cuirasse",
			"desc": "Bouclier +50 %.", "mult": {"shield_amount": 1.5}},
		{"id": &"retribution_nova", "name": "Nova",
			"desc": "L'explosion étourdit aussi 1 s.",
			"params": {"stun": 1.0}},
	],
	# --- Assist
	&"assist_frost_strikes": [
		{"id": &"frost_freeze", "name": "Gel",
			"desc": "L'onde étourdit 0.5 s les monstres déjà ralentis (toute l'équipe).",
			"params": {"stun": 0.5}},
		{"id": &"frost_rhythm", "name": "Rythme",
			"desc": "L'onde part toutes les 3 attaques au lieu de 5 (toute l'équipe).",
			"add": {"hits_required": -2.0}},
	],
	&"assist_gold_rush": [
		{"id": &"gold_bounty", "name": "Prime",
			"desc": "+1 or par monstre neutre tué par l'équipe.",
			"params": {"gold": 1}},
		{"id": &"gold_interest", "name": "Intérêts",
			"desc": "Toutes les 20 s, chaque joueur de l'équipe gagne 2 % de son or (20 max).",
			"params": {"rate": 0.02, "cap": 20}},
	],
	&"assist_slow_field": [
		{"id": &"slow_swamp", "name": "Marécage",
			"desc": "Les monstres dans la zone subissent +15 % de dégâts.",
			"params": {"vulnerability": 0.15}},
		{"id": &"slow_glaciation", "name": "Glaciation",
			"desc": "Rayon +40 % et durée +3 s.",
			"mult": {"radius": 1.4}, "add": {"duration": 3.0}},
	],
	# --- Fortify
	&"fortify_archer_tower": [
		{"id": &"archer_garrison", "name": "Garnison",
			"desc": "2 tours d'archers en même temps.",
			"params": {"max_towers": 2}},
		{"id": &"archer_volley", "name": "Salve",
			"desc": "La tour tire sur 3 cibles à la fois.",
			"params": {"targets": 3}},
	],
	&"fortify_frost_tower": [
		{"id": &"frost_tower_garrison", "name": "Garnison",
			"desc": "2 tours de givre en même temps.",
			"params": {"max_towers": 2}},
		{"id": &"frost_tower_blizzard", "name": "Blizzard",
			"desc": "Ralentissement ×1.5 et 5 dégâts à chaque impulsion.",
			"mult": {"slow_percent": 1.5}, "params": {"pulse_damage": 5.0}},
	],
	&"fortify_breach_tower": [
		{"id": &"breach_gaping", "name": "Brèche béante",
			"desc": "+15 % de dégâts subis en plus dans la zone.",
			"add": {"vulnerability": 0.15}},
		{"id": &"breach_plunder", "name": "Pillage",
			"desc": "Les monstres neutres tués dans la zone rapportent +50 % d'or.",
			"params": {"gold_bonus": 0.5}},
	],
	&"fortify_master_builder": [
		{"id": &"builder_repairs", "name": "Réparations",
			"desc": "Vos tours regagnent 2 % de leurs PV max par seconde.",
			"params": {"regen": 0.02}},
		{"id": &"builder_architect", "name": "Architecte",
			"desc": "Recharge de vos tours ×0.7.",
			"params": {"cooldown_mult": 0.7}},
	],
}

## Les deux évolutions proposées pour ce sort ([] si aucune, ex. un ulti).
static func options(spell_id: StringName) -> Array:
	return DATA.get(spell_id, [])

## Définition de l'évolution choisie pour ce sort ({} si aucune).
static func chosen(spell: SpellData) -> Dictionary:
	if spell == null or spell.evolution == &"":
		return {}
	for evo: Dictionary in options(spell.id):
		if evo["id"] == spell.evolution:
			return evo
	return {}

static func has(spell: SpellData, evo_id: StringName) -> bool:
	return spell != null and spell.evolution == evo_id

## Paramètre de l'effet de l'évolution choisie (default si absente).
static func param(spell: SpellData, key: String, default: float = 0.0) -> float:
	return float((chosen(spell).get("params", {}) as Dictionary).get(key, default))

## Paramètre de dégâts / soin de l'effet : suit le rang et le bonus de famille du héros,
## comme les dégâts du sort (SpellLibrary.SCALING_PER_LEVEL).
static func scaled(spell: SpellData, key: String, hero = null) -> float:
	var v := param(spell, key) * (1.0 + SpellLibrary.SCALING_PER_LEVEL * (spell.level - 1))
	if hero and hero.archetype:
		v *= hero.archetype.get_family_bonus(spell.family)
	return v

## Applique les "mult" / "add" de l'évolution choisie à une valeur du sort.
static func apply(spell: SpellData, key: String, value: float) -> float:
	var evo := chosen(spell)
	if evo.is_empty():
		return value
	value *= float((evo.get("mult", {}) as Dictionary).get(key, 1.0))
	return value + float((evo.get("add", {}) as Dictionary).get(key, 0.0))

## Paramètre d'une évolution désignée par son id (passifs d'équipe : l'évolution d'un
## coéquipier s'applique, sans passer par son sort).
static func def_param(evo_id: StringName, key: String, default: float = 0.0) -> float:
	for list: Array in DATA.values():
		for evo: Dictionary in list:
			if evo["id"] == evo_id:
				return float((evo.get("params", {}) as Dictionary).get(key, default))
	return default
