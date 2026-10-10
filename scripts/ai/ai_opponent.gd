extends Node

signal state_changed(gold: int, income_per_tick: int)

const MELEE_SCENE: PackedScene = preload("res://scenes/units/unit_melee.tscn")
const RANGED_SCENE: PackedScene = preload("res://scenes/units/unit_ranged.tscn")
const MELEE_COST: int = 10
const RANGED_COST: int = 20
const AI_INCOME_BASE: int = 20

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
	while gold >= MELEE_COST:
		var scene: PackedScene
		var cost: int
		if gold >= RANGED_COST and randf() < 0.35:
			scene = RANGED_SCENE
			cost = RANGED_COST
		else:
			scene = MELEE_SCENE
			cost = MELEE_COST
		gold -= cost
		income_level += cost / 10
		_target_lane.receive_unit(scene)
