class_name PlayerState
extends Node

const BASE_MAX_HEALTH: int = 20
const PASSIVE_INCOME_AMOUNT: int = 1
const PASSIVE_INCOME_INTERVAL: float = 5.0
const BASE_XP: float = 20.0
const XP_LEVEL_EXPONENT: float = 1.5

var player_id: int = 0
var current_wave: int = 0
var base_health: int = BASE_MAX_HEALTH
var is_game_over: bool = false
var gold: int = 0
var hero_level: int = 1
var hero_xp: float = 0.0
var spell_book: SpellBook

func _ready() -> void:
	spell_book = SpellBook.new()
	spell_book.player_id = player_id
	spell_book.name = "SpellBook"
	add_child(spell_book)

	var income_timer := Timer.new()
	income_timer.wait_time = PASSIVE_INCOME_INTERVAL
	income_timer.autostart = true
	income_timer.timeout.connect(_on_passive_income)
	add_child(income_timer)

func add_gold(amount: int) -> void:
	gold += amount
	EventBus.gold_changed.emit(player_id, gold)

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(player_id, gold)
	return true

func add_xp(amount: float) -> void:
	hero_xp += amount
	var required := xp_required_for_level(hero_level)
	while hero_xp >= required:
		hero_xp -= required
		hero_level += 1
		EventBus.hero_leveled_up.emit(player_id, hero_level)
		required = xp_required_for_level(hero_level)
	EventBus.hero_xp_changed.emit(player_id, hero_xp, required, hero_level)

func xp_required_for_level(level: int) -> float:
	return BASE_XP * pow(level, XP_LEVEL_EXPONENT)

func start_next_wave() -> int:
	current_wave += 1
	EventBus.wave_started.emit(player_id, current_wave)
	return current_wave

func damage_base(amount: int) -> void:
	if is_game_over:
		return
	base_health = max(base_health - amount, 0)
	EventBus.base_health_changed.emit(player_id, base_health, BASE_MAX_HEALTH)
	if base_health == 0:
		is_game_over = true
		EventBus.base_destroyed.emit(player_id)

func reset() -> void:
	current_wave = 0
	base_health = BASE_MAX_HEALTH
	is_game_over = false
	gold = 0
	hero_level = 1
	hero_xp = 0.0
	spell_book.reset()

func _on_passive_income() -> void:
	add_gold(PASSIVE_INCOME_AMOUNT)
