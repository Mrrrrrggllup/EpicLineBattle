extends Node

const MATCH_SCENE: String = "res://scenes/game/match.tscn"
const MAIN_MENU_SCENE: String = "res://scenes/main_menu/main_menu.tscn"

## Modes de jeu → tous la même scène Match, configurée par une MatchConfig.
const MATCH_MODES: Array[String] = ["solo", "survival", "splitscreen", "coop"]

func goto(scene_name: String) -> void:
	if scene_name == "main_menu":
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		return
	if scene_name not in MATCH_MODES:
		push_error("SceneManager: unknown scene '%s'" % scene_name)
		return
	GameManager.setup_match(MatchConfig.preset(scene_name))
	get_tree().change_scene_to_file(MATCH_SCENE)

## Relance la partie en cours avec la même configuration.
func reload() -> void:
	get_tree().reload_current_scene()
