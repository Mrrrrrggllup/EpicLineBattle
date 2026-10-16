class_name PlayerView
extends Node

## Tout ce qui est propre à UN joueur local (Phase 22) : sa caméra et son interface
## (HUD, sélection de héros, draft, level up, barre de sorts, roue d'envoi, minimap,
## fin de partie, améliorations). Reprend la logique de l'ancien lane.gd.
##
## Caméra : suit son héros dans sa ligne ; Espace (clavier) / R3 (manette) bascule
## la vue sur la ligne adverse et retour. Zoom : molette / croix haut-bas.

signal setup_finished(player_id: int)

const WAVE_UPGRADE_UI_SCRIPT: GDScript = preload("res://scripts/ui/wave_upgrade_ui.gd")
## Largeur de monde visible au zoom initial (échelle des sprites inchangée)
const VIEW_WORLD_WIDTH: float = 1280.0
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 4.0

## À renseigner AVANT add_child (Match)
var player_id: int = 0
var hero: Node = null
var own_line: TeamLine = null
var enemy_line: TeamLine = null  # null si aucune équipe adverse (solo, coop, survie)
var spawn_enabled: bool = true

@onready var camera: Camera2D = $Camera2D
@onready var hud: CanvasLayer = $HUD
@onready var level_up_screen: CanvasLayer = $LevelUpScreen
@onready var spawn_panel: CanvasLayer = $SpawnPanel
@onready var spell_bar: CanvasLayer = $SpellBar
@onready var game_over_screen: CanvasLayer = $GameOverScreen
@onready var radial_wheel: CanvasLayer = $RadialWheel
@onready var minimap: CanvasLayer = $Minimap

var hero_select_screen: Node = null
var draft_screen: Node = null
var pending_levels: Array[int] = []
var is_choice_active: bool = false
var _viewing_enemy: bool = false
## Vue de la ligne adverse : unité suivie par la caméra (didacticiel : le monstre envoyé)
## au lieu du centre de la ligne.
var camera_focus: Node2D = null
var _enemy_view_overlay: CanvasLayer  # cadre rouge quand on regarde la ligne adverse
var _wave_upgrade_ui: CanvasLayer = null
# Tableau des scores en cours de partie : Alt (clavier) / L3 (manette) maintenu
var _live_scores: CanvasLayer = null
var _live_scoreboard: Scoreboard = null
var _live_scores_refresh: float = 0.0
var _match_over: bool = false
var _zoom_initialized: bool = false
var _dpad_up_prev: bool = false
var _dpad_down_prev: bool = false
var _r3_prev: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	camera.make_current()

	hud.player_id = player_id
	spawn_panel.player_id = player_id
	spell_bar.player_id = player_id
	game_over_screen.player_id = player_id
	minimap.player_id = player_id
	minimap.camera = camera
	if spawn_enabled:
		radial_wheel.player_id = player_id
		radial_wheel.process_mode = Node.PROCESS_MODE_ALWAYS
		if PlayerInput.uses_keyboard_mouse(player_id):
			radial_wheel.mouse_spawn_pressed.connect(_on_wheel_mouse_spawn)
	else:
		radial_wheel.process_mode = Node.PROCESS_MODE_DISABLED
		hud.set_gold_visible(false)
	# UI des améliorations (vagues d'équipe + arbre de monstres), construite en code
	_wave_upgrade_ui = WAVE_UPGRADE_UI_SCRIPT.new()
	_wave_upgrade_ui.player_id = player_id
	_wave_upgrade_ui.status_target = hud.upgrades_label  # état des vagues dans le bloc gauche
	add_child(_wave_upgrade_ui)

	var sb := GameManager.player(player_id).spell_book
	level_up_screen.spell_book = sb
	level_up_screen.player_id = player_id
	# Seul joueur local hors ligne : le choix de sort met le jeu en pause
	level_up_screen.pause_game = not Network.is_online() and GameManager.config.local_players.size() == 1
	spell_bar.spell_book = sb

	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)
	EventBus.match_ended.connect(_on_match_ended)
	level_up_screen.spell_chosen.connect(_on_spell_chosen)
	level_up_screen.evolution_chosen.connect(_on_evolution_chosen)
	spell_bar.spell_ranked_up.connect(_on_spell_ranked_up)

	_build_enemy_view_overlay()
	_build_live_scores()

	hero_select_screen = $HeroSelectScreen
	hero_select_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	hero_select_screen.player_id = player_id
	hero_select_screen.hero_chosen.connect(_on_hero_chosen)
	$DraftScreen.visible = false
	# Retour dans une partie en ligne (B3c) : héros et draft déjà choisis
	if Network.rejoin_info.get("setup_done", false):
		hero_select_screen.queue_free()
		hero_select_screen = null
		setup_finished.emit.call_deferred(player_id)

# --- Flux de début de partie : héros → familles → prêt ---

func _on_hero_chosen(archetype: HeroArchetype) -> void:
	if Network.is_online():
		hero.net_set_archetype.rpc(archetype.id)  # tous les PC (sprite + stats)
	else:
		hero.archetype = archetype
	hero_select_screen.queue_free()
	hero_select_screen = null
	draft_screen = $DraftScreen
	draft_screen.visible = true
	draft_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	draft_screen.player_id = player_id
	draft_screen.families_confirmed.connect(_on_families_confirmed)

func _on_families_confirmed(families: Array[StringName]) -> void:
	GameManager.player(player_id).spell_book.set_chosen_families(families)
	draft_screen.queue_free()
	draft_screen = null
	setup_finished.emit(player_id)  # Match dépause quand tous les joueurs locaux sont prêts

# --- Level up / rank up ---

func _on_hero_leveled_up(pid: int, new_level: int) -> void:
	if pid != player_id:
		return
	pending_levels.append(new_level)
	_show_next_level_up()

func _show_next_level_up() -> void:
	if is_choice_active:
		return
	var sb := GameManager.player(player_id).spell_book
	# Un sort vient d'atteindre le rang 5 : son évolution d'abord (SpellEvolutions)
	var evolving := sb.spell_needing_evolution()
	if evolving != null:
		is_choice_active = true
		level_up_screen.show_evolutions(evolving)
		return
	if pending_levels.is_empty():
		return
	is_choice_active = true
	var level: int = pending_levels.pop_front()
	if sb.is_ulti_level(level) or sb.has_free_active_slot():
		var choices := sb.get_level_up_choices(level)
		if choices.is_empty():
			# Ex. aucune famille draftée n'a d'ulti : rien à choisir, on passe.
			is_choice_active = false
			_show_next_level_up()
			return
		level_up_screen.show_choices(level, choices)
	else:
		spell_bar.show_rank_up_buttons(level)

func _on_spell_chosen(level: int, spell: SpellData) -> void:
	GameManager.player(player_id).spell_book.apply_choice(level, spell)
	is_choice_active = false
	_show_next_level_up()

func _on_evolution_chosen(spell_id: StringName, evo_id: StringName) -> void:
	GameManager.player(player_id).spell_book.apply_evolution(spell_id, evo_id)
	is_choice_active = false
	_show_next_level_up()

func _on_spell_ranked_up() -> void:
	is_choice_active = false
	_show_next_level_up()

# --- Caméra ---

func _process(delta: float) -> void:
	if not _zoom_initialized:
		var vp_size := camera.get_viewport_rect().size
		if vp_size.x > 0.0:
			# Échelle fixe : 1280 px de monde sur la largeur de la vue (solo 1280×720,
			# splitscreen 1280×360). La ligne est plus large (1600 depuis le test n°1) :
			# la caméra suit le héros, bornée à la ligne.
			var z := vp_size.x / VIEW_WORLD_WIDTH
			camera.zoom = Vector2(z, z)
			_zoom_initialized = true
			_update_camera(true)
	_update_camera(false)
	if PlayerInput.uses_gamepad(player_id):
		_poll_gamepad_camera()
	_update_live_scores(delta)

## Tableau des scores tant que la touche est maintenue (rafraîchi 2× par seconde).
func _update_live_scores(delta: float) -> void:
	var held := false
	if not _match_over:
		if PlayerInput.uses_keyboard_mouse(player_id):
			held = Input.is_key_pressed(KEY_ALT)
		elif PlayerInput.uses_gamepad(player_id):
			held = Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK)
	if held and not _live_scores.visible:
		_live_scores_refresh = 0.0
	_live_scores.visible = held
	if not held:
		return
	_live_scores_refresh -= delta
	if _live_scores_refresh <= 0.0:
		_live_scores_refresh = 0.5
		_live_scoreboard.refresh()

func _build_live_scores() -> void:
	_live_scores = CanvasLayer.new()
	_live_scores.layer = 12
	_live_scores.visible = false
	add_child(_live_scores)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MenuTheme.apply(center)  # parchemin Kenney, comme l'écran de fin
	_live_scores.add_child(center)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	_live_scoreboard = Scoreboard.new()
	panel.add_child(_live_scoreboard)

func _viewed_line() -> TeamLine:
	return enemy_line if _viewing_enemy and enemy_line != null else own_line

func _update_camera(snap: bool) -> void:
	var line := _viewed_line()
	if line == null:
		return
	var rect := line.get_rect()
	var target := rect.get_center()
	if line == own_line and is_instance_valid(hero):
		# Héros mort : caméra sur le château, où il va réapparaître
		target = line.base.global_position if hero.is_dead else hero.global_position
	elif line != own_line and is_instance_valid(camera_focus) and line.is_ancestor_of(camera_focus):
		target = camera_focus.global_position
	# Bornée à la ligne : on ne voit pas au-delà quand la ligne est plus grande que la vue
	var half := camera.get_viewport_rect().size / camera.zoom / 2.0
	target.x = clampf(target.x, rect.position.x + half.x, rect.end.x - half.x) \
		if rect.size.x > half.x * 2.0 else rect.get_center().x
	target.y = clampf(target.y, rect.position.y + half.y, rect.end.y - half.y) \
		if rect.size.y > half.y * 2.0 else rect.get_center().y
	camera.global_position = target
	if snap:
		camera.reset_smoothing()

func toggle_view() -> void:
	if enemy_line == null:
		return
	_viewing_enemy = not _viewing_enemy
	_enemy_view_overlay.visible = _viewing_enemy

## Fin de partie : ferme tout ce qui pourrait masquer l'écran des scores ou garder la
## main (roue, choix de sort, panneau d'améliorations, vote, placement en cours).
func _close_all_panels() -> void:
	if radial_wheel.visible:
		radial_wheel.close()
	level_up_screen.close()
	spell_bar.hide_rank_up_buttons()
	if _wave_upgrade_ui:
		_wave_upgrade_ui.close_all()
	if is_instance_valid(hero):
		hero._destroy_zone_indicator()
	if _viewing_enemy:
		toggle_view()

## Repère visuel "tu regardes la ligne adverse" : cadre rouge autour de la vue.
func _build_enemy_view_overlay() -> void:
	_enemy_view_overlay = CanvasLayer.new()
	_enemy_view_overlay.layer = 4
	_enemy_view_overlay.visible = false
	add_child(_enemy_view_overlay)
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color(0.95, 0.25, 0.2, 0.9)
	style.set_border_width_all(5)
	frame.add_theme_stylebox_override("panel", style)
	_enemy_view_overlay.add_child(frame)

func _zoom(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clamp(Vector2(ZOOM_MIN, ZOOM_MIN), Vector2(ZOOM_MAX, ZOOM_MAX))

## Manette : croix haut/bas = zoom, R3 = bascule de vue (détection de front montant).
func _poll_gamepad_camera() -> void:
	var dpad_up := Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP)
	var dpad_down := Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN)
	var r3 := Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_STICK)
	if dpad_down and not _dpad_down_prev:
		_zoom(1.0 / 1.1)
	elif dpad_up and not _dpad_up_prev:
		_zoom(1.1)
	if r3 and not _r3_prev:
		toggle_view()
	_dpad_down_prev = dpad_down
	_dpad_up_prev = dpad_up
	_r3_prev = r3

func _on_match_ended(_winning_team_id: int) -> void:
	_match_over = true
	_close_all_panels()
	# Secousse d'écran (sur la caméra de CE joueur)
	var tween := create_tween()
	for offset in [Vector2(12.0, -7.0), Vector2(-12.0, 9.0), Vector2(9.0, -11.0),
			Vector2(-9.0, 7.0), Vector2(6.0, -5.0), Vector2(-5.0, 3.0), Vector2.ZERO]:
		tween.tween_property(camera, "offset", offset, 0.05)

# --- Entrées propres à la vue (roue, rank up, caméra) ---

func _unhandled_input(event: InputEvent) -> void:
	if PlayerInput.uses_keyboard_mouse(player_id):
		_handle_keyboard_mouse(event)
	elif PlayerInput.uses_gamepad(player_id):
		_handle_gamepad(event)

func _handle_keyboard_mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.1)
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0 / 1.1)
			get_viewport().set_input_as_handled()
			return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.physical_keycode == KEY_SPACE:
		toggle_view()
		get_viewport().set_input_as_handled()
		return
	# Roue radiale — Tab ouvre / ferme (bascule)
	if spawn_enabled and key.physical_keycode == KEY_TAB:
		if radial_wheel.visible:
			radial_wheel.close()
		else:
			radial_wheel.open(spawn_panel.get_wheel_pages())
		return
	# Rank-up — Ctrl + 1/2/3/4
	if not radial_wheel.visible and Input.is_key_pressed(KEY_CTRL):
		match key.physical_keycode:
			KEY_1: spell_bar.try_rank_up_slot(0)
			KEY_2: spell_bar.try_rank_up_slot(1)
			KEY_3: spell_bar.try_rank_up_slot(2)
			KEY_4: spell_bar.try_rank_up_slot(3)

func _handle_gamepad(event: InputEvent) -> void:
	if spawn_enabled:
		# Roue radiale — LT maintenu
		if event.is_action_pressed("p2_wheel_open"):
			radial_wheel.open(spawn_panel.get_wheel_pages())
		elif event.is_action_released("p2_wheel_open"):
			radial_wheel.close()
		# Envoi depuis la roue — A (1) ou Y (max), la roue reste ouverte
		if radial_wheel.visible:
			if event.is_action_pressed("p2_spell_1"):
				_wheel_spawn(1)
			elif event.is_action_pressed("p2_spell_3"):
				_wheel_spawn_max()
	# Rank-up — RT + A/B/X/Y (roue fermée)
	if not radial_wheel.visible and Input.is_action_pressed("p2_modifier"):
		if event.is_action_pressed("p2_spell_1"): spell_bar.try_rank_up_slot(0)
		elif event.is_action_pressed("p2_spell_2"): spell_bar.try_rank_up_slot(1)
		elif event.is_action_pressed("p2_spell_3"): spell_bar.try_rank_up_slot(2)
		elif event.is_action_pressed("p2_spell_4"): spell_bar.try_rank_up_slot(3)

func _wheel_spawn(count: int) -> void:
	var entry: RadialWheelEntry = radial_wheel.get_selected()
	if entry:
		spawn_panel.send_monster(entry.monster_id, count)

## "Max" = autant que le permettent l'or ET le stock (send_monster s'arrête au premier échec).
func _wheel_spawn_max() -> void:
	var entry: RadialWheelEntry = radial_wheel.get_selected()
	if entry:
		spawn_panel.send_monster(entry.monster_id, MonsterRoster.get_max_stock(entry.monster_id))

## Souris : la roue reste ouverte après un envoi (Tab / Échap / clic hors roue pour fermer).
func _on_wheel_mouse_spawn(is_max: bool) -> void:
	if is_max:
		_wheel_spawn_max()
	else:
		_wheel_spawn(1)
