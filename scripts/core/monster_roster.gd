class_name MonsterRoster
extends RefCounted

## Roster des monstres ENVOYABLES — source de vérité : docs/MONSTERS.md §5.
## Données uniquement. Le stock et le palier d'un joueur sont dans PlayerState,
## l'envoi dans SpawnPanel / lane.receive_monster().

const MELEE_SCENE: PackedScene = preload("res://scenes/units/unit_melee.tscn")
const RANGED_SCENE: PackedScene = preload("res://scenes/units/unit_ranged.tscn")

## Monstres par page de la roue radiale.
const PAGE_SIZE: int = 5

## Ordre d'affichage dans la roue (par palier de déblocage).
const IDS: Array[StringName] = [
	&"grunt", &"archer", &"runner", &"swarm", &"brute",
	&"sapper", &"shaman", &"kamikaze", &"assassin", &"saboteur",
]

## Monstres jouables (un monstre ajouté au roster mais pas encore codé reste hors de la roue).
const IMPLEMENTED: Array[StringName] = [
	&"grunt", &"archer", &"runner", &"swarm", &"brute",
	&"sapper", &"shaman", &"kamikaze", &"assassin", &"saboteur",
]

## Stats T1. tier = palier qui débloque le monstre ; stock = stock max ; regen =
## secondes pour récupérer 1 unité ; count = monstres créés par envoi ;
## ranged = scène distance (sinon mêlée).
const DATA: Dictionary = {
	&"grunt": {"name": "Grunt", "tier": 1, "cost": 25, "stock": 12, "regen": 2.0, "health": 24.0,
		"damage": 1.8, "speed": 90.0, "range": 20.0, "color": Color(0.2, 0.75, 0.2), "sheet": "stronghold/goblin/sprite_sheet_goblin"},
	&"archer": {"name": "Archer", "tier": 1, "cost": 30, "stock": 8, "regen": 3.0, "health": 18.0,
		"damage": 1.5, "speed": 90.0, "range": 150.0, "ranged": true, "color": Color(0.2, 0.7, 0.85), "sheet": "castle/archer/sprite_sheet_archer"},
	&"runner": {"name": "Coureur", "tier": 2, "cost": 60, "stock": 8, "regen": 4.0, "health": 15.0,
		"damage": 1.5, "speed": 180.0, "range": 20.0, "rush_base": true,
		"color": Color(0.95, 0.85, 0.3), "sheet": "stronghold/wolf rider/sprite_sheet_wolf_rider", "scale": 1.0},
	&"swarm": {"name": "Essaim", "tier": 2, "cost": 70, "stock": 4, "regen": 6.0, "health": 8.0,
		"damage": 1.0, "speed": 130.0, "range": 20.0, "count": 5,
		"color": Color(0.6, 0.9, 0.4), "sheet": "wizards/gremlin/sprite_sheet_gremlin", "scale": 0.7},
	&"brute": {"name": "Brute", "tier": 2, "cost": 100, "stock": 4, "regen": 8.0, "health": 100.0,
		"damage": 3.0, "speed": 60.0, "range": 25.0,
		"color": Color(0.7, 0.35, 0.25), "sheet": "wizards/golem/sprite_sheet_golem", "scale": 1.35},
	&"sapper": {"name": "Sapeur", "tier": 2, "cost": 80, "stock": 4, "regen": 8.0, "health": 35.0,
		"damage": 3.0, "speed": 80.0, "range": 20.0, "siege": true,
		"color": Color(0.75, 0.6, 0.35), "sheet": "great elf/dwarf/sprite_sheet_dwarf", "scale": 1.0},
	&"shaman": {"name": "Chaman", "tier": 2, "cost": 120, "stock": 3, "regen": 12.0, "health": 30.0,
		"damage": 1.0, "speed": 80.0, "range": 120.0, "ranged": true,
		"heal_amount": 10.0, "heal_interval": 1.5, "heal_radius": 120.0,
		"color": Color(0.4, 0.9, 0.7), "sheet": "stronghold/shaman/sprite_sheet_shaman", "scale": 1.0},
	&"kamikaze": {"name": "Kamikaze", "tier": 3, "cost": 75, "stock": 5, "regen": 6.0, "health": 20.0,
		"damage": 0.0, "speed": 140.0, "range": 20.0,
		"explosion_damage": 30.0, "explosion_radius": 60.0,
		"color": Color(0.95, 0.4, 0.2), "sheet": "elementals/magma elemental/sprite_sheet_magma_elemental", "scale": 0.9},
	&"assassin": {"name": "Assassin", "tier": 3, "cost": 180, "stock": 2, "regen": 20.0, "health": 40.0,
		"damage": 8.0, "speed": 120.0, "range": 20.0, "ignore_towers": true, "aggro_range": 400.0,
		"color": Color(0.5, 0.3, 0.7), "sheet": "necropolis/vampire/sprite_sheet_vampire", "scale": 1.0},
	&"saboteur": {"name": "Saboteur", "tier": 3, "cost": 300, "stock": 1, "regen": 30.0, "health": 50.0,
		"damage": 2.0, "speed": 90.0, "range": 20.0, "silence_duration": 4.0,
		"color": Color(0.3, 0.3, 0.4), "sheet": "necropolis/lich/sprite_sheet_lich", "scale": 1.1},
}

## Paliers globaux par joueur (MONSTERS.md §5).
const MAX_TIER: int = 3
const TIER_UNLOCK_COSTS: Dictionary = {2: 700, 3: 3000}
const TIER_STAT_MULT: Dictionary = {1: 1.0, 2: 1.8, 3: 3.2}
const TIER_COST_MULT: Dictionary = {1: 1.0, 2: 1.6, 3: 2.5}

static func get_data(id: StringName) -> Dictionary:
	return DATA.get(id, {})

static func get_display_name(id: StringName) -> String:
	return get_data(id).get("name", String(id))

## Multiplicateur d'un palier RELATIF au palier de déblocage du monstre : les valeurs
## de DATA sont celles du monstre au moment où on le débloque (Brute T2 = 100 PV en T2,
## ×3.2/1.8 en T3). Sinon un monstre T3 aurait toujours ses stats "T1" ×3.2.
static func _relative_mult(table: Dictionary, id: StringName, tier: int) -> float:
	var unlock := get_unlock_tier(id)
	var effective := maxi(tier, unlock)
	return float(table.get(effective, 1.0)) / float(table.get(unlock, 1.0))

## Multiplicateur de PV / dégâts d'un monstre au palier donné (relatif à son déblocage).
static func get_stat_mult(id: StringName, tier: int) -> float:
	return _relative_mult(TIER_STAT_MULT, id, tier)

## Coût d'envoi au palier donné (l'income gagné, lui, suit le coût au palier de
## déblocage : cf. PlayerState.consume_monster_send).
static func get_cost(id: StringName, tier: int = 1) -> int:
	return roundi(float(get_data(id).get("cost", 0)) * _relative_mult(TIER_COST_MULT, id, tier))

## Palier qui débloque ce monstre (1 = disponible dès le départ).
static func get_unlock_tier(id: StringName) -> int:
	return int(get_data(id).get("tier", 1))

static func get_unlocked_names(tier: int) -> String:
	var names: Array[String] = []
	for id in IDS:
		if get_unlock_tier(id) == tier:
			names.append(get_display_name(id))
	return ", ".join(names)

static func get_max_stock(id: StringName) -> int:
	return int(get_data(id).get("stock", 0))

static func get_regen_time(id: StringName) -> float:
	return float(get_data(id).get("regen", 1.0))

static func get_count(id: StringName) -> int:
	return int(get_data(id).get("count", 1))

static func get_scene(id: StringName) -> PackedScene:
	return RANGED_SCENE if get_data(id).get("ranged", false) else MELEE_SCENE

## Monstres jouables, découpés en pages pour la roue.
static func get_pages() -> Array:
	var pages: Array = []
	var page: Array[StringName] = []
	for id in IDS:
		if id not in IMPLEMENTED:
			continue
		page.append(id)
		if page.size() == PAGE_SIZE:
			pages.append(page)
			page = []
	if not page.is_empty():
		pages.append(page)
	return pages

## Stats du monstre au palier donné — AVANT add_child (BaseUnit._ready lit max_health
## et attack_range).
static func configure(unit: Node, id: StringName, tier: int) -> void:
	var d := get_data(id)
	var stat_mult := _relative_mult(TIER_STAT_MULT, id, tier)
	unit.max_health = float(d.get("health", 30.0)) * stat_mult
	unit.attack_damage = float(d.get("damage", 5.0)) * stat_mult
	unit.speed = float(d.get("speed", 90.0))
	unit.attack_range = float(d.get("range", 20.0))
	unit.cost = get_cost(id, tier)
	unit.monster_id = id
	unit.aggro_range = float(d.get("aggro_range", 150.0))
	# Comportements spéciaux (MONSTERS.md §5)
	unit.rush_base = bool(d.get("rush_base", false))                 # Coureur
	unit.ignore_towers = bool(d.get("ignore_towers", false))         # Assassin
	if d.get("siege", false):                                        # Sapeur
		unit.prioritize_towers = true
		unit.tower_damage_multiplier = WaveUpgrades.SIEGE_TOWER_DAMAGE_MULT
	unit.heal_amount = float(d.get("heal_amount", 0.0)) * stat_mult  # Chaman (mono-cible)
	unit.heal_interval = float(d.get("heal_interval", 1.5))
	unit.heal_radius = float(d.get("heal_radius", 0.0))
	unit.explosion_damage = float(d.get("explosion_damage", 0.0)) * stat_mult  # Kamikaze
	unit.explosion_radius = float(d.get("explosion_radius", 0.0))
	unit.silence_duration = float(d.get("silence_duration", 0.0))    # Saboteur

## Agrandissement des planches HAS des monstres envoyés (× "scale" du monstre).
const SPRITE_SCALE: float = 3.0

## Sprite du monstre — AVANT add_child (le Visual construit ses animations au _ready).
## Planche HAS "sheet" (docs/ASSETS.md) : version `_1` quand le palier du joueur dépasse
## le palier de déblocage du monstre (monstre « amélioré »), sinon `_0`.
static func apply_visual(unit: Node, id: StringName, tier: int = 1) -> void:
	var d := get_data(id)
	var visual := unit.get_node_or_null("Visual")
	var base: String = d.get("sheet", "")
	if visual and base != "":
		var variant := 1 if tier > get_unlock_tier(id) else 0
		var path := WaveUpgrades.HAS_ROOT + base + "_%d_16x16.png" % variant
		if not ResourceLoader.exists(path):
			path = WaveUpgrades.HAS_ROOT + base + "_0_16x16.png"
		visual.sprite_sheet = load(path)
		visual.has_sheet = true
		visual.scale = Vector2.ONE * SPRITE_SCALE * float(d.get("scale", 1.0))
		return
	if d.has("tint") or d.has("scale"):
		unit.apply_variant_visual(d.get("tint", Color.WHITE), float(d.get("scale", 1.0)))

## Icône 32 px du monstre (roue d'envoi), ou null.
static func get_icon(id: StringName) -> Texture2D:
	var base: String = get_data(id).get("sheet", "")
	if base == "":
		return null
	var path := WaveUpgrades.HAS_ROOT + base.replace("sprite_sheet_", "icon_") + "_0_32x32.png"
	return load(path) if ResourceLoader.exists(path) else null
