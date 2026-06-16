extends CharacterBody2D

const FIREBALL_SCENE: PackedScene = preload("res://scenes/spells/fireball.tscn")

@export var speed: float = 300.0
@export var max_health: float = 50.0
@export var attack_damage: float = 10.0
@export var attack_cooldown: float = 0.5
@export var attack_range: float = 120.0
@export var respawn_time: float = 5.0

@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackTimer
@onready var respawn_timer: Timer = $RespawnTimer
@onready var visual: ColorRect = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var health_bar: Node2D = $HealthBar

var player_id: int = 0
var health: float
var is_dead: bool = false
var spawn_position: Vector2
var damage_reduction: float = 0.0

var _spell_timers: Array[Timer] = []

func _ready() -> void:
	health = max_health
	spawn_position = global_position
	health_bar.set_ratio(1.0)
	attack_timer.wait_time = attack_cooldown
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	respawn_timer.wait_time = respawn_time
	respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	for i in SpellBook.ACTIVE_SLOT_COUNT:  # class constant, accessible sans instance
		var t := Timer.new()
		t.one_shot = true
		add_child(t)
		_spell_timers.append(t)

func _physics_process(_delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return
	var prefix := "p2_" if player_id == 1 else ""
	var input_vector := Input.get_vector(
		prefix + "move_left", prefix + "move_right",
		prefix + "move_up", prefix + "move_down"
	)
	velocity = input_vector * speed
	move_and_slide()
	var viewport_size := get_viewport_rect().size
	position.x = clamp(position.x, 0.0, viewport_size.x)
	position.y = clamp(position.y, 0.0, viewport_size.y)
	if player_id == 1:
		var aim := Input.get_vector("p2_aim_left", "p2_aim_right", "p2_aim_up", "p2_aim_down")
		if aim.length_squared() > 0.01:
			visual.rotation = aim.angle()
	else:
		visual.rotation = global_position.direction_to(get_global_mouse_position()).angle()

func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	var prefix := "p2_" if player_id == 1 else ""
	if event.is_action_pressed(prefix + "spell_1"):
		_try_cast_slot(0)
	elif event.is_action_pressed(prefix + "spell_2"):
		_try_cast_slot(1)
	elif event.is_action_pressed(prefix + "spell_3"):
		_try_cast_slot(2)
	elif event.is_action_pressed(prefix + "spell_4"):
		_try_cast_slot(3)

func _try_cast_slot(slot_index: int) -> void:
	var sb := GameManager.player(player_id).spell_book
	if slot_index >= sb.active_spells.size():
		return
	var spell: SpellData = sb.active_spells[slot_index]
	if spell == null or spell.is_passive:
		return
	if not _spell_timers[slot_index].is_stopped():
		return
	match spell.id:
		&"dps_fireball":
			_cast_fireball(spell, slot_index)

func _cast_fireball(spell: SpellData, slot_index: int) -> void:
	var dir := Vector2.from_angle(visual.rotation)
	var fireball := FIREBALL_SCENE.instantiate()
	fireball.spell_data = spell
	fireball.direction = dir
	fireball.global_position = global_position
	get_parent().add_child(fireball)
	_spell_timers[slot_index].start(SpellLibrary.get_value(spell, "cooldown"))

func get_spell_cooldown_ratio(slot_index: int) -> float:
	if slot_index >= _spell_timers.size():
		return 0.0
	var spell: SpellData = GameManager.player(player_id).spell_book.active_spells[slot_index]
	if spell == null or spell.is_passive or _spell_timers[slot_index].is_stopped():
		return 0.0
	var total: float = SpellLibrary.get_value(spell, "cooldown")
	return clamp(_spell_timers[slot_index].time_left / total, 0.0, 1.0) if total > 0.0 else 0.0

func take_damage(amount: float) -> void:
	if is_dead:
		return
	amount *= (1.0 - damage_reduction)
	health = maxf(health - amount, 0.0)
	health_bar.set_ratio(health / max_health)
	EventBus.hero_health_changed.emit(player_id, health, max_health)
	EventBus.damage_dealt.emit(global_position, amount)
	_flash()
	if health <= 0.0:
		_die()

func _flash() -> void:
	visual.modulate = Color(1.5, 0.5, 0.5, 1.0)
	var tween := create_tween()
	tween.tween_property(visual, "modulate", Color.WHITE, 0.2)

func _on_attack_timer_timeout() -> void:
	if is_dead:
		return
	var target := _find_nearest_enemy()
	if target:
		target.take_damage(attack_damage)

func _find_nearest_enemy() -> Node2D:
	var facing := Vector2.from_angle(visual.rotation)
	var nearest: Node2D = null
	var nearest_distance := INF
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("enemies") or body.is_in_group("player_units"):
			var to_body := (body.global_position - global_position).normalized()
			if facing.dot(to_body) < 0.0:
				continue
			var distance := global_position.distance_to(body.global_position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = body
	return nearest

func _die() -> void:
	is_dead = true
	health = 0.0
	visual.visible = false
	health_bar.visible = false
	collision_shape.set_deferred("disabled", true)
	attack_timer.stop()
	respawn_timer.start()

func _on_respawn_timer_timeout() -> void:
	global_position = spawn_position
	health = max_health
	is_dead = false
	visual.visible = true
	health_bar.visible = true
	health_bar.set_ratio(1.0)
	EventBus.hero_health_changed.emit(player_id, max_health, max_health)
	collision_shape.set_deferred("disabled", false)
	attack_timer.start()
