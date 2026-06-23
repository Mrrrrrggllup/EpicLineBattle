extends Node

var smartcast: bool = true

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		smartcast = cfg.get_value("input", "smartcast", true)

func save_smartcast(value: bool) -> void:
	smartcast = value
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("input", "smartcast", value)
	cfg.save("user://settings.cfg")
