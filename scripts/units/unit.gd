extends CharacterBody2D

@export var max_health: float = 30.0
@export var speed: float = 60.0
@export var attack_damage: float = 5.0
@export var attack_range: float = 20.0
@export var attack_cooldown: float = 1.0
@export var aggro_range: float = 150.0
@export var cost: int = 10
## 1 = vers le bas (lane actuelle), -1 = vers le haut (lane adverse en multi-lane)
@export var direction: int = 1
@export var player_id: int = 0

@onready var attack_area: Area2D = $AttackArea
@onready var aggro_area: Area2D = $AggroArea
@onready var attack_timer: Timer = $AttackTimer
@onready var health_bar: Node2D = $HealthBar

var health: float
var base_node: Node2D

func _ready() -> void:
	health = max_health
	health_bar.set_ratio(1.0)
	attack_timer.wait_time = attack_cooldown
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	base_node = get_tree().get_first_node_in_group("base_" + str(player_id))

func _physics_process(_delta: float) -> void:
	var hero := _find_hero_in_aggro_range()
	if hero:
		velocity = global_position.direction_to(hero.global_position) * speed
	elif base_node:
		velocity = global_position.direction_to(base_node.global_position) * speed
	else:
		velocity = Vector2.DOWN * direction * speed
	move_and_slide()

func _find_hero_in_aggro_range() -> Node2D:
	for body in aggro_area.get_overlapping_bodies():
		if body.is_in_group("hero") and not body.is_dead:
			return body
	return null

func take_damage(amount: float) -> void:
	health -= amount
	health_bar.set_ratio(health / max_health)
	EventBus.damage_dealt.emit(global_position, amount)
	_flash()
	if health <= 0.0:
		queue_free()

func _flash() -> void:
	modulate = Color(1.5, 0.5, 0.5, 1.0)
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.15)

func _on_attack_timer_timeout() -> void:
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("hero"):
			body.take_damage(attack_damage)
