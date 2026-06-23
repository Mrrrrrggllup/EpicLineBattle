class_name MatchStats
extends RefCounted

var damage_dealt: float = 0.0
var damage_taken: float = 0.0
var healing_done: float = 0.0
var kills: int = 0
var units_sent: int = 0
var start_ticks: int = 0

func _init() -> void:
	start_ticks = Time.get_ticks_msec()

func record_kill() -> void:
	kills += 1

func record_damage(amount: float) -> void:
	damage_dealt += amount

func record_damage_taken(amount: float) -> void:
	damage_taken += amount

func record_unit_sent() -> void:
	units_sent += 1

func get_duration_seconds() -> float:
	return (Time.get_ticks_msec() - start_ticks) / 1000.0

func format_duration() -> String:
	var s := int(get_duration_seconds())
	return "%dm %02ds" % [s / 60, s % 60]
