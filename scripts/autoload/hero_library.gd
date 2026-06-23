extends Node

const HEROES_DIR: String = "res://resources/heroes/"

var heroes: Array[HeroArchetype] = []

func _ready() -> void:
	_load_heroes()

func _load_heroes() -> void:
	var dir := DirAccess.open(HEROES_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var resource := load(HEROES_DIR + file_name)
			if resource is HeroArchetype:
				heroes.append(resource)
		file_name = dir.get_next()
	dir.list_dir_end()

func get_all() -> Array[HeroArchetype]:
	return heroes

func get_by_id(id: StringName) -> HeroArchetype:
	for h in heroes:
		if h.id == id:
			return h
	return null
