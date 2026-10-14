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
## Faux : pas de vagues automatiques (didacticiel : TutorialDirector fait sortir les
## monstres avec start_scripted_wave, puis enable_auto_waves en partie libre)
var auto_waves: bool = true
var _scripted: bool = false

func _ready() -> void:
	# En ligne, seul l'hôte fait les vagues (les autres reçoivent les monstres répliqués)
	if not Network.is_simulation_authority():
		set_process(false)
		return
	spawn_timer.wait_time = time_between_spawns
	wave_timer.wait_time = time_between_waves
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	wave_timer.timeout.connect(_start_wave)
	if auto_waves:
		_start_wave.call_deferred()

## Didacticiel : fait sortir count neutres maintenant, sans lancer le minuteur de vagues.
func start_scripted_wave(count: int) -> void:
	_scripted = true
	enemies_to_spawn = count
	spawn_timer.start()

## Didacticiel → partie libre : les vagues normales démarrent.
func enable_auto_waves() -> void:
	auto_waves = true
	_scripted = false
	_start_wave()

func _process(_delta: float) -> void:
	if not wave_timer.is_stopped():
		var secs := int(ceil(wave_timer.time_left))
		if secs != _last_countdown_second:
			_last_countdown_second = secs
			GameManager.team(team_id).broadcast(&"wave_countdown", [team_id, float(secs)])
	elif _last_countdown_second != 0:
		_last_countdown_second = 0
		GameManager.team(team_id).broadcast(&"wave_countdown", [team_id, 0.0])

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
## l'équipe ADVERSE (MONSTERS.md §1 : l'amélioration est offensive) ; sans adversaire
## (solo, coop, survie) : celles de l'équipe elle-même (GameManager.wave_upgrade_source).
func _incoming_choices() -> Array[StringName]:
	return GameManager.wave_upgrade_source(team_id).wave_choices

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
## (MONSTERS.md §1). Renvoyées en {propriété: valeur} pour TeamLine.spawn_unit().
func _enemy_stats(choices: Array[StringName]) -> Dictionary:
	var level_mult := 1.0 + SCALING_PER_LEVEL * (_defending_team_level() - 1)
	var reward_mult := WaveUpgrades.get_multiplier(choices, "reward")
	var stats := {
		"max_health": BASE_HEALTH * level_mult * WaveUpgrades.get_multiplier(choices, "health"),
		"attack_damage": BASE_DAMAGE * level_mult * WaveUpgrades.get_multiplier(choices, "damage"),
		"attack_cooldown": BASE_ATTACK_COOLDOWN,
		"speed": BASE_SPEED * WaveUpgrades.get_multiplier(choices, "speed"),
		"gold_reward": maxi(1, roundi(BASE_GOLD * reward_mult)),
		"xp_reward": BASE_XP * reward_mult,
	}
	if &"siege" in choices:
		stats["prioritize_towers"] = true
		stats["tower_damage_multiplier"] = WaveUpgrades.SIEGE_TOWER_DAMAGE_MULT
	return stats

func _on_spawn_timer_timeout() -> void:
	_spawn_enemy()
	enemies_to_spawn -= 1
	if enemies_to_spawn <= 0:
		spawn_timer.stop()
		if auto_waves:
			wave_timer.start()

## Décrit le neutre et le confie à la ligne (qui le crée, et le réplique en ligne).
func _spawn_enemy() -> void:
	var choices := _incoming_choices()
	var look := WaveUpgrades.pick_neutral_look(choices)
	get_parent().spawn_unit({
		"kind": "neutral",
		"scene_idx": look["scene_idx"],
		"sheet": look["sheet"],
		"visual_scale": look["scale"],
		"tint": look["tint"],
		"stats": _enemy_stats(choices),
		"choices": choices,
		# Légèrement étalés : une grosse vague ne s'empile pas sur un seul point
		"pos": spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-50.0, 50.0)),
	})
