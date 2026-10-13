extends Node

const HEROES_DIR: String = "res://resources/heroes/"

var heroes: Array[HeroArchetype] = []

func _ready() -> void:
	_load_heroes()

## ResourceLoader.list_directory (et non DirAccess) : dans un jeu exporté, les .tres
## deviennent des ".tres.remap" — DirAccess ne les trouverait plus.
func _load_heroes() -> void:
	var files := Array(ResourceLoader.list_directory(HEROES_DIR))
	files.sort()
	for file_name: String in files:
		if file_name.ends_with(".tres"):
			var resource := load(HEROES_DIR + file_name)
			if resource is HeroArchetype:
				heroes.append(resource)

func get_all() -> Array[HeroArchetype]:
	return heroes

func get_by_id(id: StringName) -> HeroArchetype:
	for h in heroes:
		if h.id == id:
			return h
	return null
