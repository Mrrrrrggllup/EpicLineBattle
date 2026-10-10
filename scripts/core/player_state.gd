class_name PlayerState
extends Node

const PASSIVE_INCOME_BASE: int = 5
const PASSIVE_INCOME_INTERVAL: float = 20.0
const BASE_XP: float = 20.0
const XP_LEVEL_EXPONENT: float = 1.5

var player_id: int = 0
var current_wave: int = 0
var gold: int = 0
var income_level: int = 0
var hero_level: int = 1
var hero_xp: float = 0.0
var spell_book: SpellBook
var stats: MatchStats
var _gold_remainder: float = 0.0
# Multiplicateurs de test, réglés par la console de debug (xp*N / gold*N).
var debug_xp_multiplier: float = 1.0
var debug_gold_multiplier: float = 1.0

func _ready() -> void:
	stats = MatchStats.new()
	spell_book = SpellBook.new()
	spell_book.player_id = player_id
	spell_book.name = "SpellBook"
	add_child(spell_book)
	EventBus.spells_changed.connect(_on_spells_changed)

	var income_timer := Timer.new()
	income_timer.wait_time = PASSIVE_INCOME_INTERVAL
	income_timer.autostart = true
	income_timer.timeout.connect(_on_passive_income)
	add_child(income_timer)

## Or gagné (kills, income) — applique le bonus Gold Rush de l'équipe.
## Les fractions sont conservées dans _gold_remainder pour ne rien perdre à l'arrondi.
func add_gold(amount: int) -> void:
	var boosted := amount * get_gold_multiplier() * debug_gold_multiplier + _gold_remainder
	var whole := floori(boosted)
	_gold_remainder = boosted - whole
	gold += whole
	EventBus.gold_changed.emit(player_id, gold)

func get_gold_multiplier() -> float:
	var team := GameManager.team_of(player_id)
	if team == null:
		return 1.0
	return 1.0 + team.get_stacked_passive_value(&"assist_gold_rush", "gold_bonus_percent")

func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	EventBus.gold_changed.emit(player_id, gold)
	return true

func add_xp(amount: float) -> void:
	hero_xp += amount * debug_xp_multiplier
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

func reset() -> void:
	current_wave = 0
	gold = 0
	income_level = 0
	_gold_remainder = 0.0
	hero_level = 1
	hero_xp = 0.0
	stats = MatchStats.new()
	spell_book.reset()

func add_income(cost: int) -> void:
	income_level += cost / 10
	EventBus.income_changed.emit(player_id, get_effective_income_per_tick())

func get_income_per_tick() -> int:
	return PASSIVE_INCOME_BASE + income_level

## Income affiché au joueur, bonus Gold Rush inclus.
func get_effective_income_per_tick() -> int:
	return roundi(get_income_per_tick() * get_gold_multiplier())

# Un coéquipier qui équipe/rank up Gold Rush change notre income affiché.
func _on_spells_changed(changed_pid: int) -> void:
	var team := GameManager.team_of(player_id)
	if team and changed_pid in team.player_ids:
		EventBus.income_changed.emit(player_id, get_effective_income_per_tick())

func _on_passive_income() -> void:
	add_gold(get_income_per_tick())
