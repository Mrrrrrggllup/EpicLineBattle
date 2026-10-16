class_name TeamLine
extends Node2D

## Ligne d'une équipe (Phase 22) : fond, point d'apparition, base, vagues neutres et
## TOUS les héros de l'équipe. Les lignes vivent dans un seul monde, empilées
## verticalement (LaneConstants.LINE_SPACING).
##
## Le nœud reste à l'origine du monde : c'est son CONTENU qui est décalé de `origin`.
## Ainsi, tout ce qui est ajouté dans la ligne avec une position monde (zones,
## projectiles, effets, tours, monstres) reste correct sans conversion.

const HERO_SCENE: PackedScene = preload("res://scenes/hero/hero.tscn")
const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/fx/damage_number.tscn")
const FIREBALL_SCENE: PackedScene = preload("res://scenes/spells/fireball.tscn")
const ENEMY_HAS_SCENE: PackedScene = preload("res://scenes/enemy/enemy_has.tscn")
const LANE_DECOR_SCRIPT: GDScript = preload("res://scripts/game/lane_decor.gd")
const SPAWN_PORTAL_SCRIPT: GDScript = preload("res://scripts/game/spawn_portal.gd")

const LANE_WIDTH: float = LaneConstants.LANE_WIDTH
const LANE_HEIGHT: float = LaneConstants.LANE_HEIGHT

## À renseigner AVANT add_child (Match)
var team_id: int = 0
var origin: Vector2 = Vector2.ZERO

var heroes: Array[Node] = []

@onready var spawn_point: Marker2D = $SpawnPoint
@onready var base: Node2D = $Base
@onready var wave_spawner: Node2D = $WaveSpawner

# En ligne (Phase 23 B3) : l'hôte crée les monstres via ce spawner → copie chez tous
var _spawner: MultiplayerSpawner = null
var _spawn_counter: int = 0
var _portal: Node2D = null  # portail d'apparition (visuel), s'illumine à chaque monstre

func _ready() -> void:
	add_to_group("line_%d" % team_id)
	if Network.is_online():
		_spawner = MultiplayerSpawner.new()
		_spawner.name = "UnitSpawner"
		_spawner.spawn_function = _build_unit
		add_child(_spawner)
		_spawner.spawn_path = _spawner.get_path_to(self)
	var mid_y := origin.y + LANE_HEIGHT / 2.0
	var bg := $Background as ColorRect
	bg.position = origin + Vector2(-2000.0, -(LaneConstants.LINE_SPACING - LANE_HEIGHT) / 2.0)
	bg.size = Vector2(LANE_WIDTH + 4000.0, LaneConstants.LINE_SPACING)
	var lane_bg := $LaneBg as ColorRect
	lane_bg.position = origin
	lane_bg.size = Vector2(LANE_WIDTH, LANE_HEIGHT)
	spawn_point.position = Vector2(origin.x + LaneConstants.LANE_MARGIN_TOP, mid_y)
	base.position = Vector2(origin.x + LANE_WIDTH - LaneConstants.LANE_MARGIN_BOTTOM, mid_y)
	_build_scenery(lane_bg)
	base.team_id = team_id
	base.add_to_group("base_team_%d" % team_id)
	wave_spawner.team_id = team_id  # son 1er _start_wave est différé : team_id est prêt
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.match_ended.connect(_on_match_ended)

## Habillage (polish) : décor en tuiles Kenney + portail d'apparition au spawn, juste
## au-dessus du fond — donc sous la base, les héros et les monstres.
func _build_scenery(lane_bg: ColorRect) -> void:
	var decor: Node2D = LANE_DECOR_SCRIPT.new()
	decor.name = "Decor"
	decor.rect = get_rect()
	decor.team_id = team_id
	decor.spawn_x = spawn_point.position.x - origin.x
	decor.base_x = base.position.x - origin.x
	add_child(decor)
	move_child(decor, lane_bg.get_index() + 1)
	lane_bg.visible = false  # remplacé par le décor
	($Background as ColorRect).color = Color(0.16, 0.26, 0.14)  # forêt sombre au-delà
	_portal = SPAWN_PORTAL_SCRIPT.new()
	_portal.name = "Portal"
	_portal.position = spawn_point.position
	add_child(_portal)
	move_child(_portal, decor.get_index() + 1)
	# Calque des effets au sol (flammes, givre) : sous la base, les héros et les monstres
	var ground_fx := Node2D.new()
	ground_fx.name = "GroundFx"
	add_child(ground_fx)
	move_child(ground_fx, _portal.get_index() + 1)

## Rectangle de la ligne dans le monde (caméra, minimap, bornes).
func get_rect() -> Rect2:
	return Rect2(origin, Vector2(LANE_WIDTH, LANE_HEIGHT))

## Ajoute le héros d'un joueur. Plusieurs héros sont répartis sur la hauteur.
func add_hero(player_id: int, index: int, count: int) -> Node:
	var hero := HERO_SCENE.instantiate()
	hero.player_id = player_id
	hero.team_id = team_id
	hero.lane_origin = origin
	hero.lane_bounds = Vector2(LANE_WIDTH, LANE_HEIGHT)
	var y := origin.y + LANE_HEIGHT * float(index + 1) / float(count + 1)
	hero.position = Vector2(origin.x + LANE_WIDTH - 280.0, y)
	hero.spawn_position = hero.position
	hero.name = "Hero%d" % player_id  # chemin identique sur tous les PC (réplication)
	hero.add_to_group("hero_%d" % player_id)
	hero.add_to_group("heroes_team_%d" % team_id)
	add_child(hero)
	heroes.append(hero)
	return hero

func get_hero(player_id: int) -> Node:
	for h in heroes:
		if is_instance_valid(h) and h.player_id == player_id:
			return h
	return null

## Fait apparaître dans CETTE ligne un monstre du roster (MonsterRoster), au palier
## donné, envoyé par sender_team_id / sender_player_id (-1 = IA de survie, pas de
## joueur à créditer). Essaim : plusieurs unités.
func receive_monster(monster_id: StringName, tier: int = 1, sender_team_id: int = -1,
		sender_player_id: int = -1) -> void:
	for i in MonsterRoster.get_count(monster_id):
		spawn_unit({
			"kind": "monster", "id": monster_id, "tier": tier, "sender_team": sender_team_id,
			"sender_player": sender_player_id,
			# Étalés en hauteur comme les neutres : ils se traversent (pas de collision
			# entre monstres, MONSTERS.md) et avancent en groupe plutôt qu'en file
			"pos": spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-50.0, 50.0)),
		})

# --- Apparition des unités (monstres de vague et envoyés) ---

## Point d'entrée UNIQUE pour faire apparaître une entité dans la ligne, à n'appeler
## que sur le PC qui simule (hôte / hors ligne). `data` la décrit entièrement :
## - "kind" = "neutral" : "scene_idx" (WaveSpawner.enemy_scenes), "stats" {propriété:
##   valeur}, "choices" (améliorations de vagues reçues, pour le visuel / Élites) ;
## - "kind" = "monster" : "id", "tier", "sender_team" (roster envoyable) ;
## - "kind" = "tower" / "fireball" : cf. _build_tower / _build_fireball (sorts) ;
## - "pos" (position monde).
## En ligne, le MultiplayerSpawner rejoue _build_unit(data) chez tous les PC. Renvoie
## l'entité créée (null hors simulation) : l'appelant y branche la logique propre à
## l'hôte (ex. on_tick d'une tour, dégâts d'une boule de feu).
func spawn_unit(data: Dictionary) -> Node:
	if not Network.is_simulation_authority():
		return null
	_spawn_counter += 1
	data["name"] = "U%d_%d" % [team_id, _spawn_counter]
	if _spawner:
		return _spawner.spawn(data)
	var node := _build_unit(data)
	add_child(node)
	return node

## Construit l'entité depuis `data` — appelé sur TOUS les PC en ligne (spawn_function).
func _build_unit(data: Dictionary) -> Node:
	if data["kind"] == "tower":
		return _build_tower(data)
	if data["kind"] == "fireball":
		return _build_fireball(data)
	var unit: Node
	if data["kind"] == "neutral":
		# Apparence tirée par l'hôte (WaveUpgrades.pick_neutral_look) : planche HAS ou
		# ancienne scène (Nuée), échelle, teinte de trait
		var sheet_path: String = data.get("sheet", "")
		var tint: Color = data.get("tint", Color.WHITE)
		if sheet_path != "":
			unit = ENEMY_HAS_SCENE.instantiate()
			unit.sheet = load(sheet_path)
			unit.sheet_scale = data.get("visual_scale", 3.0)
			unit.apply_variant_visual(tint, 1.0)
		else:
			var scenes: Array = wave_spawner.enemy_scenes
			var idx: int = data["scene_idx"]
			var scene: PackedScene = scenes[idx] if idx >= 0 and idx < scenes.size() else wave_spawner.enemy_scene
			unit = scene.instantiate()
			unit.apply_variant_visual(tint, data.get("visual_scale", 1.0))
		var stats: Dictionary = data["stats"]
		for prop in stats:
			unit.set(prop, stats[prop])
		unit.team_id = team_id
		var choices: Array = data.get("choices", [])
		# Traits qui touchent la simulation : seulement chez l'hôte, après le _ready
		if &"elite" in choices and Network.is_simulation_authority():
			unit.ready.connect(_apply_elite_trait.bind(unit), CONNECT_ONE_SHOT)
	else:
		var monster_id: StringName = data["id"]
		unit = MonsterRoster.get_scene(monster_id).instantiate()
		unit.team_id = team_id
		unit.sender_team_id = data["sender_team"]
		unit.sender_player_id = data.get("sender_player", -1)
		MonsterRoster.configure(unit, monster_id, data["tier"])
		MonsterRoster.apply_visual(unit, monster_id, data["tier"])
	if _portal:
		_portal.pulse()  # le monstre sort du portail (chez tous les PC)
	unit.name = data["name"]
	unit.position = data["pos"]
	if Network.is_online():
		# Position à 20 Hz (lissée chez les autres, qui en déduisent la vitesse pour les
		# animations) ; PV, statuts visibles et attaques seulement quand ils changent.
		# Allégé après le test n°1 (ralentissements chez les clients sur les grosses vagues).
		unit.add_child(Network.make_synchronizer([".:net_position"], 1, 0.05, "Sync",
			[".:health", ".:net_status_flags", ".:net_attack_count"]))
	return unit

## Tour Fortify (visuel + PV). Son comportement (on_tick) est branché par le héros
## chez l'hôte après l'apparition ; ailleurs, la tour n'est qu'une copie visuelle.
## data : "spell_id", "owner", "color", "visual_scale", "max_health", "duration",
## "range", "tick_interval".
func _build_tower(data: Dictionary) -> Node:
	var tower := Tower.new()
	tower.spell_id = data["spell_id"]
	tower.owner_player_id = data["owner"]
	tower.team_id = team_id
	tower.max_health = data["max_health"]
	tower.duration = data["duration"]
	tower.attack_range = data["range"]
	tower.tick_interval = data["tick_interval"]
	tower.tower_color = data["color"]
	tower.visual_scale = data["visual_scale"]
	tower.name = data["name"]
	tower.position = data["pos"]
	if Network.is_online():
		tower.add_child(Network.make_synchronizer(
			[".:health", ".:attack_range", ".:_time_left", ".:_overcharge_left"], 1, 0.1))
	return tower

## Boule de feu : avance seule en ligne droite chez tous ; les dégâts (et sa
## disparition à l'impact) sont gérés par l'hôte. data : "dir", "speed", "max_range".
func _build_fireball(data: Dictionary) -> Node:
	var fireball: Node2D = FIREBALL_SCENE.instantiate()
	fireball.direction = data["dir"]
	fireball.speed = data["speed"]
	fireball.max_range = data.get("max_range", 600.0)
	fireball.lane_rect = get_rect()
	fireball.name = data["name"]
	fireball.position = data["pos"]
	if Network.is_online():
		# Corrige la dérive, et rend l'apparition soumise à la visibilité (scène prête)
		fireball.add_child(Network.make_synchronizer([".:position"], 1, 0.1))
	return fireball

func _apply_elite_trait(unit: Node) -> void:
	unit.status_manager.cc_resistance = WaveUpgrades.ELITE_CC_RESISTANCE
	unit.status_manager.apply_status(&"shield", INF, unit.max_health * WaveUpgrades.ELITE_SHIELD_PERCENT, -1)

func _on_damage_dealt(world_pos: Vector2, amount: float, line_team_id: int) -> void:
	if line_team_id != team_id or amount <= 0.0:
		return
	var dn := DAMAGE_NUMBER_SCENE.instantiate()
	dn.amount = amount
	dn.global_position = world_pos + Vector2(randf_range(-6.0, 6.0), -10.0)
	add_child(dn)

func _on_match_ended(winning_team_id: int) -> void:
	if winning_team_id != team_id:
		base.modulate = Color(3.0, 0.2, 0.2, 1.0)
		var base_tween := create_tween()
		base_tween.tween_property(base, "modulate", Color(1.0, 0.1, 0.1, 1.0), 1.0)
