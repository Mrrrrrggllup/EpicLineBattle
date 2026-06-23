class_name StatusEffect
extends RefCounted

var id: StringName
var duration: float
var remaining: float
var value: float
var source_player_id: int = -1
var stacks: bool = false

func _init(p_id: StringName, p_duration: float, p_value: float, p_source: int = -1, p_stacks: bool = false) -> void:
	id = p_id
	duration = p_duration
	remaining = p_duration
	value = p_value
	source_player_id = p_source
	stacks = p_stacks
