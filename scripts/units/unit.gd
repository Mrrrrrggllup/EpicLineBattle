extends BaseUnit

@export var cost: int = 10

func _ready() -> void:
	super()
	add_to_group("lane_units_" + str(player_id))
