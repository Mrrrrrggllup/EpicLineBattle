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
	_show_waiting(true)
	if Network.is_host():
		_mark_ready(player_id)
	else:
		_net_player_ready.rpc_id(1, player_id)

# --- Démarrage en ligne (B3b) ---

var _ready_players: Array[int] = []  # hôte : joueurs qui ont fini leur sélection
var _waiting_layer: CanvasLayer = null

@rpc("any_peer", "reliable")
func _net_player_ready(player_id: int) -> void:
	if Network.is_host() and Network.sender_controls(player_id):
		_mark_ready(player_id)

func _mark_ready(player_id: int) -> void:
	if player_id not in _ready_players:
		_ready_players.append(player_id)
	for team in GameManager.config.teams:
		for pid in team:
			if pid not in _ready_players:
				return
	_net_begin.rpc()

@rpc("authority", "call_local", "reliable")
func _net_begin() -> void:
	_show_waiting(false)
	get_tree().paused = false

func _show_waiting(shown: bool) -> void:
	if _waiting_layer == null:
		_waiting_layer = CanvasLayer.new()
		_waiting_layer.layer = 20
		var label := Label.new()
		label.text = "En attente des autres joueurs…"
		label.set_anchors_preset(Control.PRESET_CENTER)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		label.grow_vertical = Control.GROW_DIRECTION_BOTH
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		_waiting_layer.add_child(label)
		add_child(_waiting_layer)
	_waiting_layer.visible = shown

## Écran partagé : la souris (joueur 0) reste dans la moitié haute.
func _input(event: InputEvent) -> void:
	if _split and event is InputEventMouseMotion:
		var half := get_viewport().get_visible_rect().size.y / 2.0
		var pos := get_viewport().get_mouse_position()
		if pos.y > half - 1.0:
			Input.warp_mouse(Vector2(pos.x, half - 1.0))
