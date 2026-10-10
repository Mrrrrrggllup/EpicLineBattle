extends Node2D

# Monstre neutre de base (T1) et scaling — source de vérité : docs/MONSTERS.md §2
const BASE_HEALTH: float = 25.0
const BASE_DAMAGE: float = 4.0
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
@export var player_id: int = 0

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
			EventBus.wave_countdown.emit(player_id, float(secs))
	elif _last_countdown_second != 0:
		_last_countdown_second = 0
		EventBus.wave_countdown.emit(player_id, 0.0)

func _start_wave() -> void:
	if GameManager.team_of(player_id).is_eliminated:
		return
	var ps := GameManager.player(player_id)
	var wave_number := ps.start_next_wave()
	enemies_to_spawn = mini(BASE_COUNT + floori(wave_number / 2.0), MAX_COUNT)
	spawn_timer.start()

## Niveau moyen (arrondi à l'inférieur) des héros de l'équipe qui reçoit la vague.
func _defending_team_level() -> int:
	var ids := GameManager.team_of(player_id).player_ids
	if ids.is_empty():
		return 1
	var total := 0
	for pid in ids:
		total += GameManager.player(pid).hero_level
	return maxi(1, floori(float(total) / ids.size()))

## Stats du monstre neutre : base × scaling de niveau. Récompenses indépendantes
## du niveau (cf. MONSTERS.md §1). Appliqué AVANT add_child (BaseUnit._ready lit max_health).
func _configure_enemy(enemy: Node) -> void:
	var level_mult := 1.0 + SCALING_PER_LEVEL * (_defending_team_level() - 1)
	enemy.max_health = BASE_HEALTH * level_mult
	enemy.attack_damage = BASE_DAMAGE * level_mult
	enemy.attack_cooldown = BASE_ATTACK_COOLDOWN
	enemy.speed = BASE_SPEED
	enemy.gold_reward = BASE_GOLD
	enemy.xp_reward = BASE_XP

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
	enemy.player_id = player_id
	_configure_enemy(enemy)
	get_parent().add_child(enemy)
