extends Node

## Scène de partie unique (Phase 22), pour tous les modes : construit le monde
## (une TeamLine par équipe active, avec ses héros) et une PlayerView par joueur
## local, d'après GameManager.config (MatchConfig).
##
## - 1 joueur local : monde + vue directement dans la fenêtre.
## - 2 joueurs locaux : écran partagé haut/bas. Le monde vit dans le SubViewport du
##   joueur 0 (souris : get_global_mouse_position du héros reste juste) ; le
##   SubViewport du joueur 1 partage le même World2D et n'a que sa caméra + son UI.

const TEAM_LINE_SCENE: PackedScene = preload("res://scenes/game/team_line.tscn")
const PLAYER_VIEW_SCENE: PackedScene = preload("res://scenes/game/player_view.tscn")
const AI_OPPONENT_SCRIPT: GDScript = preload("res://scripts/ai/ai_opponent.gd")
const SURVIVAL_HUD_SCRIPT: GDScript = preload("res://scripts/survival/survival.gd")
const TUTORIAL_DIRECTOR_SCRIPT: GDScript = preload("res://scripts/tutorial/tutorial_director.gd")

var lines: Dictionary = {}  # team_id → TeamLine
var views: Array[PlayerView] = []
var _pending_setup: Array[int] = []
var _split: bool = false
var _top_viewport: SubViewport = null

func _ready() -> void:
	# Toujours actif (confinement souris, coordination) ; le monde et les vues sont
	# PAUSABLE explicitement.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := GameManager.config
	_split = cfg.local_players.size() > 1

	# Où vivent le monde et chaque vue
	var view_parents: Array[Node] = []
	if _split:
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_theme_constant_override("separation", 2)
		add_child(box)
		for i in cfg.local_players.size():
			var container := SubViewportContainer.new()
			container.stretch = true
			container.size_flags_vertical = Control.SIZE_EXPAND_FILL
			container.process_mode = Node.PROCESS_MODE_ALWAYS
			var vp := SubViewport.new()
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			container.add_child(vp)
			box.add_child(container)
			view_parents.append(vp)
		_top_viewport = view_parents[0] as SubViewport
	else:
		view_parents.append(self)

	var world := Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	view_parents[0].add_child(world)
	if _split:
		for i in range(1, view_parents.size()):
			(view_parents[i] as SubViewport).world_2d = _top_viewport.world_2d
		# Chaque vue ne dessine que le calque commun (1) + le calque privé de son joueur
		# (ex. fantôme de placement visible uniquement par celui qui place)
		for i in view_parents.size():
			var pid: int = cfg.local_players[i]
			(view_parents[i] as SubViewport).canvas_cull_mask = 1 | PlayerInput.private_visibility_layer(pid)

	# Une ligne par équipe active, empilées ; tous les héros de l'équipe dessus
	var active := cfg.active_team_ids()
	for i in active.size():
		var tid: int = active[i]
		var line: TeamLine = TEAM_LINE_SCENE.instantiate()
		line.name = "Line%d" % tid  # chemins identiques sur tous les PC (réplication)
		line.team_id = tid
		line.origin = Vector2(0.0, i * LaneConstants.LINE_SPACING)
		if cfg.tutorial:  # vagues pilotées par le didacticiel
			line.get_node("WaveSpawner").set("auto_waves", false)
		world.add_child(line)
		lines[tid] = line
		var pids: Array = cfg.teams[tid]
		for j in pids.size():
			line.add_hero(pids[j], j, pids.size())

	# Une vue par joueur local
	for i in cfg.local_players.size():
		var pid: int = cfg.local_players[i]
		var tid := GameManager.team_of(pid).team_id
		var view: PlayerView = PLAYER_VIEW_SCENE.instantiate()
		view.player_id = pid
		view.own_line = lines[tid]
		view.enemy_line = _enemy_line_of(tid)
		view.hero = (lines[tid] as TeamLine).get_hero(pid)
		view.spawn_enabled = cfg.spawn_enabled
		view.setup_finished.connect(_on_view_setup_finished)
		view_parents[i].add_child(view)
		views.append(view)
		_pending_setup.append(pid)

	if cfg.ai_opponent and lines.has(0):
		var ai: Node = AI_OPPONENT_SCRIPT.new()
		ai.name = "AIOpponent"
		ai.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(ai)
		ai.init(lines[0])
		var ai_hud: CanvasLayer = SURVIVAL_HUD_SCRIPT.new()
		view_parents[0].add_child(ai_hud)
		ai_hud.setup(ai)

	if Network.is_online():
		_setup_online()

	if cfg.tutorial:
		var director: Node = TUTORIAL_DIRECTOR_SCRIPT.new()
		director.name = "TutorialDirector"
		add_child(director)
		director.call("setup", views[0], lines)

	# Menu Échap / Start (au-dessus des vues, sur toute la fenêtre)
	var pause_menu := PauseMenu.new()
	for view in views:
		pause_menu.heroes.append(view.hero)
	add_child(pause_menu)

	# Pause pendant la sélection de héros / le draft (écrans en PROCESS_MODE_ALWAYS)
	get_tree().paused = true

func _enemy_line_of(team_id: int) -> TeamLine:
	for tid in lines:
		if tid != team_id:
			return lines[tid]
	return null

func _on_view_setup_finished(player_id: int) -> void:
	_pending_setup.erase(player_id)
	if not _pending_setup.is_empty():
		return
	if not Network.is_online():
		get_tree().paused = false
		return
	# En ligne : la partie démarre chez tous quand TOUS les joueurs ont fini héros + draft
	_local_setup_done = true
	_refresh_status_overlay()
	if Network.is_host():
		_mark_ready(player_id)
	else:
		_net_player_ready.rpc_id(1, player_id)

# --- En ligne : démarrage, déconnexions, reconnexion (B3b / B3c) ---
# L'hôte décide si la partie tourne : tous les joueurs ont fini héros + draft, et
# personne n'est déconnecté. Il diffuse cet état (_net_status) chaque seconde pendant
# une déconnexion (compte à rebours de reconnexion), et à chaque changement.

const RECONNECT_TIME: float = 60.0

var _ready_players: Array[int] = []  # hôte : joueurs qui ont fini héros + draft
var _disconnected: Dictionary = {}   # hôte : player_id → secondes restantes (0 = décision)
var _match_over: bool = false
var _local_setup_done: bool = false
var _status: Dictionary = {}         # dernier état reçu de l'hôte
var _status_tick: float = 0.0
var _status_layer: CanvasLayer
var _status_label: Label
var _decision_box: HBoxContainer
var _continue_button: Button
var _decision_pid: int = -1

func _setup_online() -> void:
	# Joueur qui revient en cours de partie : archétypes des héros déjà choisis
	var archetypes: Dictionary = Network.rejoin_info.get("archetypes", {})
	for pid in archetypes:
		var hero := get_tree().get_first_node_in_group("hero_%d" % pid)
		if hero:
			hero.archetype = HeroLibrary.get_by_id(archetypes[pid])
	# Joueurs partis pour de bon avant son retour : héros retirés
	for pid in Network.abandoned_players:
		_remove_hero(pid)
	_build_status_layer()
	EventBus.match_ended.connect(_on_match_ended)
	if Network.is_host():
		Network.player_disconnected.connect(_on_player_disconnected)
		Network.scene_peer_ready.connect(_on_scene_peer_ready)
	Network.notify_scene_ready()

func _process(delta: float) -> void:
	# Hôte : compte à rebours des joueurs déconnectés (Match tourne même en pause)
	if not Network.is_host() or _disconnected.is_empty() or _match_over:
		return
	for pid in _disconnected:
		_disconnected[pid] = maxf(_disconnected[pid] - delta, 0.0)
	_status_tick -= delta
	if _status_tick <= 0.0:
		_status_tick = 1.0
		_broadcast_status()

@rpc("any_peer", "reliable")
func _net_player_ready(player_id: int) -> void:
	if Network.is_host() and Network.sender_controls(player_id):
		_mark_ready(player_id)

func _mark_ready(player_id: int) -> void:
	if player_id not in _ready_players:
		_ready_players.append(player_id)
	_broadcast_status()

func _all_ready() -> bool:
	for team in GameManager.config.teams:
		for pid in team:
			if pid not in _ready_players and pid not in Network.abandoned_players:
				return false
	return true

## Hôte → tous : la partie tourne-t-elle, et pourquoi pas.
func _broadcast_status() -> void:
	if _match_over:
		return
	var disconnected := {}
	for pid in _disconnected:
		disconnected[pid] = ceili(_disconnected[pid])
	_net_status.rpc({
		"running": _all_ready() and _disconnected.is_empty(),
		"waiting_setup": not _all_ready(),
		"disconnected": disconnected,
	})

@rpc("authority", "call_local", "reliable")
func _net_status(state: Dictionary) -> void:
	if _match_over:
		return
	_status = state
	get_tree().paused = not state["running"]
	_refresh_status_overlay()

func _on_match_ended(_winning_team_id: int) -> void:
	_match_over = true
	_status = {}
	_refresh_status_overlay()
	Network.match_finished = true  # plus de pause ni de reconnexion après la fin
	if Network.is_host():
		_disconnected.clear()
		Network.disconnected_names.clear()

# --- Déconnexion / reconnexion (hôte) ---

func _on_player_disconnected(player_id: int) -> void:
	if _match_over:
		return
	_disconnected[player_id] = RECONNECT_TIME
	_status_tick = 1.0
	_broadcast_status()

## Un peer a chargé sa scène de partie. Si c'est un joueur qui revient : on lui
## renvoie tout l'état (joueurs, équipes) et la partie peut reprendre. Les monstres,
## tours et héros lui arrivent d'eux-mêmes (synchroniseurs visibles pour lui).
func _on_scene_peer_ready(peer_id: int) -> void:
	var pid: int = Network.player_of_peer(peer_id)
	if pid < 0 or not _disconnected.has(pid):
		return
	_disconnected.erase(pid)
	for ps in GameManager.players:
		ps.send_full_state_to(peer_id)
	for ts in GameManager.teams:
		ts.send_full_state_to(peer_id)
	_broadcast_status()

## Délai écoulé, choix de l'hôte : la partie continue sans ce joueur.
func _continue_without(player_id: int) -> void:
	_disconnected.erase(player_id)
	Network.disconnected_names.erase(player_id)
	var team := GameManager.team_of(player_id)
	_net_abandon.rpc(player_id)
	# Équipe vide (ex. 1v1) : elle a perdu
	if team.player_ids.is_empty():
		team.damage_base(team.base_health)
	_broadcast_status()

@rpc("authority", "call_local", "reliable")
func _net_abandon(player_id: int) -> void:
	if player_id not in Network.abandoned_players:
		Network.abandoned_players.append(player_id)
	GameManager.team_of(player_id).player_ids.erase(player_id)
	_remove_hero(player_id)

func _remove_hero(player_id: int) -> void:
	if Network.is_simulation_authority():
		for tower in get_tree().get_nodes_in_group("towers_%d" % player_id):
			tower.remove()
	var hero := get_tree().get_first_node_in_group("hero_%d" % player_id)
	if hero:
		hero.queue_free()

## Délai écoulé, choix de l'hôte : tout le monde revient au salon.
func _stop_match(player_id: int) -> void:
	Network.return_to_lobby("Partie arrêtée : %s ne s'est pas reconnecté." % _player_name(player_id))

func _player_name(player_id: int) -> String:
	return Network.player_names.get(player_id, "Joueur %d" % (player_id + 1))

# --- Bandeau d'état (attente, déconnexion, décision de l'hôte) ---

func _build_status_layer() -> void:
	_status_layer = CanvasLayer.new()
	_status_layer.layer = 20
	_status_layer.visible = false
	add_child(_status_layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_top = 80.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.9)
	style.border_color = Color(0.95, 0.6, 0.2, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16.0)
	panel.add_theme_stylebox_override("panel", style)
	_status_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_status_label)
	_decision_box = HBoxContainer.new()
	_decision_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_decision_box.add_theme_constant_override("separation", 16)
	_decision_box.visible = false
	box.add_child(_decision_box)
	_continue_button = Button.new()
	_continue_button.custom_minimum_size = Vector2(220.0, 40.0)
	_continue_button.pressed.connect(func() -> void: _continue_without(_decision_pid))
	_decision_box.add_child(_continue_button)
	var stop := Button.new()
	stop.text = "Arrêter la partie"
	stop.custom_minimum_size = Vector2(220.0, 40.0)
	stop.pressed.connect(func() -> void: _stop_match(_decision_pid))
	_decision_box.add_child(stop)

func _refresh_status_overlay() -> void:
	if _status_layer == null:
		return
	var messages: Array[String] = []
	_decision_pid = -1
	var disconnected: Dictionary = _status.get("disconnected", {})
	for pid in disconnected:
		var player_name := _player_name(pid)
		if disconnected[pid] > 0:
			messages.append("%s s'est déconnecté — reconnexion possible encore %d s\n(Multijoueur → Rejoindre, avec le même pseudo)" \
				% [player_name, disconnected[pid]])
		else:
			messages.append("%s ne s'est pas reconnecté.%s" % [player_name,
				"" if Network.is_host() else " L'hôte décide de la suite…"])
			if _decision_pid < 0:
				_decision_pid = pid
	if messages.is_empty() and _local_setup_done and _status.get("waiting_setup", true) and not _match_over:
		messages.append("En attente des autres joueurs…")
	_status_label.text = "\n".join(messages)
	_status_layer.visible = not messages.is_empty()
	_decision_box.visible = Network.is_host() and _decision_pid >= 0
	if _decision_pid >= 0:
		_continue_button.text = "Continuer sans %s" % _player_name(_decision_pid)

## Écran partagé : la souris (joueur 0) reste dans la moitié haute.
func _input(event: InputEvent) -> void:
	if _split and event is InputEventMouseMotion:
		var half := get_viewport().get_visible_rect().size.y / 2.0
		var pos := get_viewport().get_mouse_position()
		if pos.y > half - 1.0:
			Input.warp_mouse(Vector2(pos.x, half - 1.0))
