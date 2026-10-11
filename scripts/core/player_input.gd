class_name PlayerInput
extends RefCounted

## Périphérique qui contrôle un joueur local (réseau, étape B1). Remplace l'ancienne
## convention "joueur 0 = clavier/souris, joueur 1 = manette" : en réseau, chaque PC
## n'a qu'un joueur local, quel que soit son id. La correspondance vient de
## MatchConfig.local_devices (aligné sur local_players).
##
## Les actions de la manette gardent le préfixe "p2_" dans project.godot (manette n°0).
## L'énumération des périphériques est MatchConfig.Device (évite une dépendance circulaire).

## Périphérique du joueur (MatchConfig.Device), ou -1 s'il n'est pas contrôlé sur ce PC.
static func device_of(player_id: int) -> int:
	var cfg := GameManager.config
	var idx := cfg.local_players.find(player_id)
	if idx == -1:
		return -1
	return cfg.local_devices[idx] if idx < cfg.local_devices.size() else MatchConfig.Device.KEYBOARD_MOUSE

static func uses_gamepad(player_id: int) -> bool:
	return device_of(player_id) == MatchConfig.Device.GAMEPAD

static func uses_keyboard_mouse(player_id: int) -> bool:
	return device_of(player_id) == MatchConfig.Device.KEYBOARD_MOUSE

## Préfixe des actions de jeu (move_*, spell_*, ulti…) : "p2_" pour la manette.
static func action_prefix(player_id: int) -> String:
	return "p2_" if uses_gamepad(player_id) else ""

## Calque de visibilité "privé" d'un joueur local : un CanvasItem du monde partagé sur
## ce calque (ex. fantôme de placement) n'est dessiné que dans SA vue en écran partagé
## (Match règle canvas_cull_mask de chaque SubViewport = calque 1 + son calque privé).
## Calque 1 = commun ; calques 2, 3… = joueurs locaux dans l'ordre d'affichage.
static func private_visibility_layer(player_id: int) -> int:
	var idx := GameManager.config.local_players.find(player_id)
	return 1 << (1 + maxi(idx, 0))

## Premier joueur local (celui de l'écran du haut) : pause de fin de partie, console…
static func primary_local_player() -> int:
	var locals := GameManager.config.local_players
	return locals[0] if not locals.is_empty() else 0
