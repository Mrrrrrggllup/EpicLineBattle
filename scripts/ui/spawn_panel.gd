extends CanvasLayer

const MELEE_SCENE: PackedScene = preload("res://scenes/units/unit_melee.tscn")
const RANGED_SCENE: PackedScene = preload("res://scenes/units/unit_ranged.tscn")
const MELEE_COST: int = 10
const RANGED_COST: int = 20

var player_id: int = 0

var spawn_point: Node2D  # set by lane.gd

@onready var melee_spawn_button: Button = $CardsContainer/MeleeCard/SpawnButton
@onready var melee_max_button: Button = $CardsContainer/MeleeCard/MaxButton
@onready var ranged_spawn_button: Button = $CardsContainer/RangedCard/SpawnButton
@onready var ranged_max_button: Button = $CardsContainer/RangedCard/MaxButton

func _ready() -> void:
	visible = false
	melee_spawn_button.pressed.connect(_on_spawn_pressed.bind(MELEE_SCENE, MELEE_COST))
	melee_max_button.pressed.connect(_on_max_pressed.bind(MELEE_SCENE, MELEE_COST))
	ranged_spawn_button.pressed.connect(_on_spawn_pressed.bind(RANGED_SCENE, RANGED_COST))
	ranged_max_button.pressed.connect(_on_max_pressed.bind(RANGED_SCENE, RANGED_COST))
	EventBus.gold_changed.connect(_on_gold_changed)
	_on_gold_changed(player_id, GameManager.player(player_id).gold)

func _on_gold_changed(pid: int, new_gold: int) -> void:
	if pid != player_id:
		return
	melee_spawn_button.disabled = new_gold < MELEE_COST
	melee_max_button.disabled = new_gold < MELEE_COST
	ranged_spawn_button.disabled = new_gold < RANGED_COST
	ranged_max_button.disabled = new_gold < RANGED_COST

func _on_spawn_pressed(scene: PackedScene, cost: int) -> void:
	var ps := GameManager.player(player_id)
	if ps.spend_gold(cost):
		ps.add_income(cost)
		_spawn_unit(scene)

func _on_max_pressed(scene: PackedScene, cost: int) -> void:
	var ps := GameManager.player(player_id)
	var count := int(floor(ps.gold / float(cost)))
	for i in count:
		if ps.spend_gold(cost):
			ps.add_income(cost)
			_spawn_unit(scene)

func get_wheel_entries() -> Array:
	var entries: Array = []
	var e1 := RadialWheelEntry.new()
	e1.label = "Mêlée"
	e1.unit_scene = MELEE_SCENE
	e1.cost = MELEE_COST
	e1.color = Color(0.2, 0.75, 0.2)
	entries.append(e1)
	var e2 := RadialWheelEntry.new()
	e2.label = "Distance"
	e2.unit_scene = RANGED_SCENE
	e2.cost = RANGED_COST
	e2.color = Color(0.2, 0.7, 0.85)
	entries.append(e2)
	return entries

func spawn_unit_from_entry(entry: RadialWheelEntry, count: int) -> void:
	var ps := GameManager.player(player_id)
	for i in count:
		if ps.spend_gold(entry.cost):
			ps.add_income(entry.cost)
			ps.stats.record_unit_sent()
			_spawn_unit(entry.unit_scene)

func _spawn_unit(scene: PackedScene) -> void:
	var opponent_id := 1 - player_id
	var sender_team_id := GameManager.team_of(player_id).team_id
	var opponent_lane = get_tree().get_first_node_in_group("lane_" + str(opponent_id))
	if opponent_lane:
		opponent_lane.receive_unit(scene, sender_team_id)
	else:
		# Solo fallback: spawn on own lane
		var unit := scene.instantiate()
		unit.player_id = player_id
		unit.sender_team_id = sender_team_id
		unit.position = spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-10.0, 10.0))
		get_parent().add_child(unit)
