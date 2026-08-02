extends Node2D

@export var enemy_scene: PackedScene
@export var enemy_scenes: Array[PackedScene] = []
@export var enemies_per_wave_base: int = 3
@export var time_between_spawns: float = 0.6
@export var time_between_waves: float = 15.0
@export var speed_increase_per_wave: float = 5.0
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
	enemies_to_spawn = enemies_per_wave_base + wave_number
	spawn_timer.start()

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
	enemy.speed += (GameManager.player(player_id).current_wave - 1) * speed_increase_per_wave
	get_parent().add_child(enemy)
