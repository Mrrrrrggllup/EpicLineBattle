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

const LANE_WIDTH: float = LaneConstants.LANE_WIDTH
const LANE_HEIGHT: float = LaneConstants.LANE_HEIGHT

## À renseigner AVANT add_child (Match)
var team_id: int = 0
var origin: Vector2 = Vector2.ZERO

var heroes: Array[Node] = []

@onready var spawn_point: Marker2D = $SpawnPoint
@onready var base: Node2D = $Base
@onready var wave_spawner: Node2D = $WaveSpawner

func _ready() -> void:
	add_to_group("line_%d" % team_id)
	var mid_y := origin.y + LANE_HEIGHT / 2.0
	var bg := $Background as ColorRect
	bg.position = origin + Vector2(-2000.0, -(LaneConstants.LINE_SPACING - LANE_HEIGHT) / 2.0)
	bg.size = Vector2(LANE_WIDTH + 4000.0, LaneConstants.LINE_SPACING)
	var lane_bg := $LaneBg as ColorRect
	lane_bg.position = origin
	lane_bg.size = Vector2(LANE_WIDTH, LANE_HEIGHT)
	spawn_point.position = Vector2(origin.x + LaneConstants.LANE_MARGIN_TOP, mid_y)
	base.position = Vector2(origin.x + LANE_WIDTH - LaneConstants.LANE_MARGIN_BOTTOM, mid_y)
	base.team_id = team_id
	base.add_to_group("base_team_%d" % team_id)
	wave_spawner.team_id = team_id  # son 1er _start_wave est différé : team_id est prêt
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.match_ended.connect(_on_match_ended)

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
## donné, envoyé par sender_team_id (-1 = IA de survie). Essaim : plusieurs unités.
func receive_monster(monster_id: StringName, tier: int = 1, sender_team_id: int = -1) -> void:
	for i in MonsterRoster.get_count(monster_id):
		var unit := MonsterRoster.get_scene(monster_id).instantiate()
		unit.team_id = team_id
		unit.sender_team_id = sender_team_id
		MonsterRoster.configure(unit, monster_id, tier)
		unit.position = spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-14.0, 14.0))
		add_child(unit)
		MonsterRoster.apply_visual(unit, monster_id)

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
