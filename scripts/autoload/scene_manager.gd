extends Node

const SCENES: Dictionary = {
	"main_menu": "res://scenes/main_menu/main_menu.tscn",
	"solo": "res://scenes/main/main.tscn",
	"splitscreen": "res://scenes/splitscreen/splitscreen.tscn",
	"survival": "res://scenes/survival/survival.tscn",
}

func goto(scene_name: String) -> void:
	if not SCENES.has(scene_name):
		push_error("SceneManager: unknown scene '%s'" % scene_name)
		return
	get_tree().change_scene_to_file(SCENES[scene_name])

func reload() -> void:
	get_tree().reload_current_scene()
