extends Node

signal state_changed(gold: int, income_per_tick: int)

# 20 → 50 avec la hausse des coûts d'envoi (Grunt 10 → 25) : ~2 monstres par tick
const AI_INCOME_BASE: int = 50

var gold: int = 0
var income_level: int = 0
var _target_lane: Node = null
var _income_timer: Timer = null

func init(target_lane: Node) -> void:
	_target_lane = target_lane
	_income_timer = Timer.new()
	_income_timer.wait_time = PlayerState.PASSIVE_INCOME_INTERVAL
	_income_timer.autostart = true
	_income_timer.timeout.connect(_on_income_tick)
	add_child(_income_timer)

func get_income_per_tick() -> int:
	return AI_INCOME_BASE + income_level

func _on_income_tick() -> void:
	gold += get_income_per_tick()
	_spend_all()
	state_changed.emit(gold, get_income_per_tick())

func _spend_all() -> void:
	if not is_instance_valid(_target_lane):
		return
	# L'IA envoie des Grunts / Archers du roster (T1, sans limite de stock)
	var melee_cost := MonsterRoster.get_cost(&"grunt")
	var ranged_cost := MonsterRoster.get_cost(&"archer")
	while gold >= melee_cost:
		var monster_id: StringName = &"grunt"
		var cost := melee_cost
		if gold >= ranged_cost and randf() < 0.35:
			monster_id = &"archer"
			cost = ranged_cost
		gold -= cost
		income_level += cost / 10
		_target_lane.receive_monster(monster_id)
