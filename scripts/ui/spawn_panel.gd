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
	if GameManager.player(player_id).spend_gold(cost):
		_spawn_unit(scene)

func _on_max_pressed(scene: PackedScene, cost: int) -> void:
	var count := int(floor(GameManager.player(player_id).gold / float(cost)))
	for i in count:
		if GameManager.player(player_id).spend_gold(cost):
			_spawn_unit(scene)

func _spawn_unit(scene: PackedScene) -> void:
	var opponent_id := 1 - player_id
	var opponent_lane = get_tree().get_first_node_in_group("lane_" + str(opponent_id))
	if opponent_lane:
		opponent_lane.receive_unit(scene)
	else:
		# Solo fallback: spawn on own lane
		var unit := scene.instantiate()
		unit.player_id = player_id
		unit.position = spawn_point.position + Vector2(randf_range(-20.0, 20.0), randf_range(-10.0, 10.0))
		get_parent().add_child(unit)
