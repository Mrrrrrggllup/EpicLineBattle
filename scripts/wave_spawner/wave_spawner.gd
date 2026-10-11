extends Node2D

# Monstre neutre de base (T1) et scaling — source de vérité : docs/MONSTERS.md §2
const BASE_HEALTH: float = 16.0
const BASE_DAMAGE: float = 1.2
const BASE_ATTACK_COOLDOWN: float = 1.0
const BASE_SPEED: float = 100.0
const BASE_GOLD: int = 5
const BASE_XP: float = 10.0
## +6% PV et dégâts par niveau moyen de l'équipe qui DÉFEND (anti-snowball)
const SCALING_PER_LEVEL: float = 0.06
const BASE_COUNT: int = 3
const MAX_COUNT: int = 12

@export var enemy_scene: PackedScene
@export var enemy_scenes: Array[PackedScene] = []
@export var time_between_spawns: float = 0.6
@export var time_between_waves: float = 15.0
## Équipe (= ligne) dont ce spawner alimente les vagues neutres
@export var team_id: int = 0

@onready var spawn_point: Node2D = get_parent().get_node("SpawnPoint")
@onready var spawn_timer: Timer = $SpawnTimer
@onready var wave_timer: Timer = $WaveTimer

var enemies_to_spawn: int = 0
var _last_countdown_second: int = -1

func _ready() -> void:
	spawn_timer.wait_time = time_between_spawns
	wave_timer.wait_time = time_between_waves
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	wave_timer.timeout.connect(_start_wave)
	_start_wave.call_deferred()

func _process(_delta: float) -> void:
	if not wave_timer.is_stopped():
		var secs := int(ceil(wave_timer.time_left))
		if secs != _last_countdown_second:
			_last_countdown_second = secs
			EventBus.wave_countdown.emit(team_id, float(secs))
	elif _last_countdown_second != 0:
		_last_countdown_second = 0
		EventBus.wave_countdown.emit(team_id, 0.0)

func _start_wave() -> void:
	var team := GameManager.team(team_id)
	if team.is_eliminated:
		return
	var wave_number := team.start_next_wave()
	# Plafond sur le nombre de BASE, puis ×nombre de héros de la ligne (même pression
	# par héros en 2v2+), puis multiplicateur du type (Nuée ×2.5)
	var base_count := mini(BASE_COUNT + floori(wave_number / 2.0), MAX_COUNT)
	var heroes := maxi(1, team.player_ids.size())
	var count_mult := WaveUpgrades.get_multiplier(_incoming_choices(), "count")
	enemies_to_spawn = maxi(1, roundi(base_count * heroes * count_mult))
	spawn_timer.start()

## Améliorations qui s'appliquent aux vagues de CETTE ligne = celles achetées par
## l'équipe ADVERSE (MONSTERS.md §1 : l'amélioration est offensive).
func _incoming_choices() -> Array[StringName]:
	for t in GameManager.teams:
		if t.team_id != team_id:
			return t.wave_choices
	var none: Array[StringName] = []
	return none

## Niveau moyen (arrondi à l'inférieur) des héros de l'équipe qui reçoit la vague.
func _defending_team_level() -> int:
	var ids := GameManager.team(team_id).player_ids
	if ids.is_empty():
		return 1
	var total := 0
	for pid in ids:
		total += GameManager.player(pid).hero_level
	return maxi(1, floori(float(total) / ids.size()))

## Stats du monstre neutre : base × scaling de niveau × multiplicateurs des
## améliorations adverses. Récompenses : selon le type, jamais selon le niveau
## (MONSTERS.md §1). Appliqué AVANT add_child (BaseUnit._ready lit max_health).
func _configure_enemy(enemy: Node) -> void:
	var choices := _incoming_choices()
	var level_mult := 1.0 + SCALING_PER_LEVEL * (_defending_team_level() - 1)
	enemy.max_health = BASE_HEALTH * level_mult * WaveUpgrades.get_multiplier(choices, "health")
	enemy.attack_damage = BASE_DAMAGE * level_mult * WaveUpgrades.get_multiplier(choices, "damage")
	enemy.attack_cooldown = BASE_ATTACK_COOLDOWN
	enemy.speed = BASE_SPEED * WaveUpgrades.get_multiplier(choices, "speed")
	var reward_mult := WaveUpgrades.get_multiplier(choices, "reward")
	enemy.gold_reward = maxi(1, roundi(BASE_GOLD * reward_mult))
	enemy.xp_reward = BASE_XP * reward_mult
	if &"siege" in choices:
		enemy.prioritize_towers = true
		enemy.tower_damage_multiplier = WaveUpgrades.SIEGE_TOWER_DAMAGE_MULT

## Ce qui dépend du _ready() du monstre (status_manager, sprite) : traits + visuel.
func _apply_post_spawn_traits(enemy: Node) -> void:
	var choices := _incoming_choices()
	if &"elite" in choices:
		enemy.status_manager.cc_resistance = WaveUpgrades.ELITE_CC_RESISTANCE
		enemy.status_manager.apply_status(&"shield", INF, enemy.max_health * WaveUpgrades.ELITE_SHIELD_PERCENT, -1)
	for c in choices:
		var visual: Dictionary = WaveUpgrades.VISUALS.get(c, {})
		if not visual.is_empty():
			enemy.apply_variant_visual(visual["tint"], visual["scale"])

func _on_spawn_timer_timeout() -> void:
	_spawn_enemy()
	enemies_to_spawn -= 1
	if enemies_to_spawn <= 0:
		spawn_timer.stop()
		wave_timer.start()

func _spawn_enemy() -> void:
	var scene: PackedScene = enemy_scene
	if not enemy_scenes.is_empty():
		scene = enemy_scenes[randi() % enemy_scenes.size()]
	var enemy := scene.instantiate()
	enemy.global_position = spawn_point.global_position
	enemy.team_id = team_id
	_configure_enemy(enemy)
	get_parent().add_child(enemy)
	_apply_post_spawn_traits(enemy)
