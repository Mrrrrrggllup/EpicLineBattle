extends CanvasLayer

## UI des améliorations pour UN joueur (créée par lane.gd).
## - Panneau d'achat : U (joueur 0, clavier/souris) / Select (joueur 1, manette ;
##   croix ←/→ pour choisir, A pour valider, B pour fermer). Deux sections :
##   vagues ennemies (équipe, vote) et arbre de monstres envoyables (personnel).
## - Notification de vote : Valider / Refuser (clic ou O / N ; manette : croix ← / →),
##   barre de délai qui se vide (15 s, non-réponse = refus).
## - Message de résultat + rappel permanent des vagues reçues / envoyées.
## Toute la logique (cagnotte, seuil, revérification de l'or) est dans TeamState.

const PANEL_SIZE := Vector2(540.0, 380.0)
const VOTE_BOX_WIDTH: float = 440.0
const VOTE_BAR_WIDTH: float = VOTE_BOX_WIDTH - 32.0  # moins les marges du panneau bois

var player_id: int = 0
## Label du bloc gauche du HUD où écrire l'état des vagues (posé par PlayerView avant
## add_child) ; à défaut, un label libre en haut à gauche.
var status_target: Label = null
## Didacticiel (étape 13) : améliorations de vagues grisées, seul le palier de monstres
## est achetable.
var lock_wave_options: bool = false

var _status_label: Label
var _panel: PanelContainer
var _panel_info: Label
var _option_boxes: Array[VBoxContainer] = []
var _option_buttons: Array[Button] = []
var _option_labels: Array[Label] = []
var _panel_options: Array = []
var _monster_info: Label
var _monster_button: Button
var _gamepad_idx: int = 0
var _vote_box: PanelContainer
var _vote_label: Label
var _vote_buttons: HBoxContainer
var _vote_bar: ColorRect
var _vote_time_left: float = 0.0
var _vote_duration: float = 1.0
var _toast: Label
var _toast_tween: Tween

func _ready() -> void:
	layer = 8
	_build_status_label()
	_build_panel()
	_build_vote_box()
	_build_toast()
	EventBus.wave_upgrade_vote_started.connect(_on_vote_started)
	EventBus.wave_upgrade_vote_cast.connect(_on_vote_cast)
	EventBus.wave_upgrade_vote_resolved.connect(_on_vote_resolved)
	EventBus.wave_upgrade_purchased.connect(func(tid: int, tier: int, opt: StringName) -> void:
		_refresh_status()
		if _panel.visible:
			_refresh_panel()
		# Survie : annonce des améliorations choisies par l'ordinateur
		if GameManager.config.ai_opponent and tid != GameManager.team_of(player_id).team_id:
			show_toast("L'ordinateur renforce ses vagues : %s (T%d)" % [WaveUpgrades.get_display_name(opt), tier],
				Color(1.0, 0.6, 0.4))
	)
	EventBus.monster_tier_changed.connect(func(pid: int, _tier: int) -> void:
		if pid == player_id:
			_refresh_status()
	)
	_refresh_status()

func _process(delta: float) -> void:
	if _panel.visible:
		_refresh_panel_gold()
	if _vote_box.visible and _vote_time_left > 0.0:
		_vote_time_left = maxf(_vote_time_left - delta, 0.0)
		_vote_bar.size.x = VOTE_BAR_WIDTH * (_vote_time_left / _vote_duration)

# --- Construction de l'UI (en code ; habillage Kenney via MenuTheme) ---

func _build_status_label() -> void:
	if status_target != null:
		_status_label = status_target
		return
	_status_label = Label.new()
	_status_label.position = Vector2(16.0, 70.0)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.modulate = Color(1.0, 1.0, 1.0, 0.85)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status_label)

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = PANEL_SIZE
	_panel.offset_left = -PANEL_SIZE.x * 0.5
	_panel.offset_top = -PANEL_SIZE.y * 0.5
	_panel.offset_right = PANEL_SIZE.x * 0.5
	_panel.offset_bottom = PANEL_SIZE.y * 0.5
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH  # reste centré s'il s'agrandit
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	MenuTheme.apply(_panel)  # parchemin
	_panel.visible = false
	add_child(_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Améliorer les vagues ennemies (équipe)"
	title.theme_type_variation = &"TitleBanner"
	title.add_theme_font_size_override("font_size", 24)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	_panel_info = Label.new()
	_panel_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_info.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_panel_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)
	for i in 2:
		var box := VBoxContainer.new()
		box.custom_minimum_size = Vector2(245.0, 0.0)
		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.custom_minimum_size = Vector2(245.0, 52.0)
		box.add_child(desc)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(245.0, 38.0)
		btn.pressed.connect(_on_option_pressed.bind(i))
		box.add_child(btn)
		row.add_child(box)
		_option_boxes.append(box)
		_option_labels.append(desc)
		_option_buttons.append(btn)
	var hint := Label.new()
	hint.text = "Coût par joueur de l'équipe, réparti équitablement · vote à la majorité"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)
	# Section 2 : arbre de monstres envoyables (personnel, or du joueur)
	vbox.add_child(HSeparator.new())
	var monster_title := Label.new()
	monster_title.text = "Vos monstres envoyables (personnel)"
	monster_title.add_theme_font_size_override("font_size", 18)
	monster_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(monster_title)
	_monster_info = Label.new()
	_monster_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monster_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_monster_info.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_monster_info)
	_monster_button = Button.new()
	_monster_button.custom_minimum_size = Vector2(300.0, 36.0)
	_monster_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_monster_button.pressed.connect(_on_monster_tier_pressed)
	vbox.add_child(_monster_button)

func _build_vote_box() -> void:
	_vote_box = PanelContainer.new()
	_vote_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_vote_box.custom_minimum_size = Vector2(VOTE_BOX_WIDTH, 0.0)
	_vote_box.offset_left = -VOTE_BOX_WIDTH * 0.5
	_vote_box.offset_right = VOTE_BOX_WIDTH * 0.5
	_vote_box.offset_top = 90.0
	MenuTheme.apply(_vote_box)
	_vote_box.theme_type_variation = &"WoodPanel"  # bois, texte clair
	_vote_box.visible = false
	add_child(_vote_box)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_vote_box.add_child(vbox)
	_vote_label = Label.new()
	_vote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vote_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vote_label.add_theme_font_size_override("font_size", 14)
	_vote_label.theme_type_variation = &"LightLabel"
	vbox.add_child(_vote_label)
	_vote_buttons = HBoxContainer.new()
	_vote_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_vote_buttons.add_theme_constant_override("separation", 16)
	vbox.add_child(_vote_buttons)
	var accept := Button.new()
	accept.custom_minimum_size = Vector2(150.0, 32.0)
	accept.add_theme_color_override("font_color", MenuTheme.ACCENT_GOOD)
	accept.add_theme_color_override("font_hover_color", MenuTheme.ACCENT_GOOD)
	accept.pressed.connect(_answer_vote.bind(true))
	_vote_buttons.add_child(accept)
	var refuse := Button.new()
	refuse.custom_minimum_size = Vector2(150.0, 32.0)
	refuse.add_theme_color_override("font_color", MenuTheme.ACCENT_BAD)
	refuse.add_theme_color_override("font_hover_color", MenuTheme.ACCENT_BAD)
	refuse.pressed.connect(_answer_vote.bind(false))
	_vote_buttons.add_child(refuse)
	_update_vote_button_labels()
	# Barre de délai qui se vide
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.0, 0.0, 0.0, 0.5)
	bar_bg.custom_minimum_size = Vector2(VOTE_BAR_WIDTH, 5.0)
	vbox.add_child(bar_bg)
	_vote_bar = ColorRect.new()
	_vote_bar.color = Color(1.0, 0.8, 0.3)
	_vote_bar.size = Vector2(VOTE_BAR_WIDTH, 5.0)
	bar_bg.add_child(_vote_bar)

func _build_toast() -> void:
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -300.0
	_toast.offset_right = 300.0
	_toast.offset_top = 60.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 4)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	add_child(_toast)

func _update_vote_button_labels() -> void:
	var accept := _vote_buttons.get_child(0) as Button
	var refuse := _vote_buttons.get_child(1) as Button
	if PlayerInput.uses_gamepad(player_id):
		accept.text = "← Valider"
		refuse.text = "Refuser →"
	else:
		accept.text = "Valider (O)"
		refuse.text = "Refuser (N)"

# --- Affichage ---

func _refresh_status() -> void:
	var mine := GameManager.team_of(player_id)
	var source := GameManager.wave_upgrade_source(mine.team_id)  # soi-même sans adversaire
	var incoming := WaveUpgrades.describe(source.wave_tier, source.wave_choices)
	if GameManager.config.ai_opponent:
		_status_label.text = "Vagues reçues : %s\n(choisies par l'ordinateur)" % incoming
		return
	var key := "Select" if PlayerInput.uses_gamepad(player_id) else "U"
	_status_label.text = "Vagues reçues : %s\nVos vagues : %s\nVos monstres : T%d\n[%s] Améliorer" % [
		incoming, WaveUpgrades.describe(mine.wave_tier, mine.wave_choices),
		GameManager.player(player_id).monster_tier, key]

func _refresh_panel() -> void:
	var team := GameManager.team_of(player_id)
	var tier := team.get_next_upgrade_tier()
	_panel_options = WaveUpgrades.get_options(tier) if tier > 0 else []
	for i in _option_boxes.size():
		if i < _panel_options.size():
			var opt: StringName = _panel_options[i]
			_option_boxes[i].visible = true
			_option_labels[i].text = WaveUpgrades.get_description(opt)
			_option_buttons[i].text = "%s — %d or" % [WaveUpgrades.get_display_name(opt),
				WaveUpgrades.get_cost(tier, team.player_ids.size())]
		else:
			_option_boxes[i].visible = false
	_update_gamepad_highlight()
	_refresh_panel_gold()

func _refresh_panel_gold() -> void:
	var team := GameManager.team_of(player_id)
	var tier := team.get_next_upgrade_tier()
	var state := "Vos vagues : %s" % WaveUpgrades.describe(team.wave_tier, team.wave_choices)
	if tier == 0:
		_panel_info.text = "%s — niveau maximum atteint." % state
	elif team.is_vote_active():
		_panel_info.text = "%s — un vote est en cours." % state
	else:
		_panel_info.text = "%s → T%d  ·  Or d'équipe : %d / %d" % [
			state, tier, team.get_team_gold(), WaveUpgrades.get_cost(tier, team.player_ids.size())]
	var can_buy := tier > 0 and not team.is_vote_active() \
		and team.get_team_gold() >= WaveUpgrades.get_cost(tier, team.player_ids.size()) \
		and not lock_wave_options
	for btn in _option_buttons:
		btn.disabled = not can_buy
	# Section monstres (or personnel)
	var ps := GameManager.player(player_id)
	if ps.monster_tier >= MonsterRoster.MAX_TIER:
		_monster_info.text = "Palier T%d — tous les monstres sont débloqués." % ps.monster_tier
		_monster_button.text = "Palier maximum"
		_monster_button.disabled = true
	else:
		var next := ps.monster_tier + 1
		var cost: int = MonsterRoster.TIER_UNLOCK_COSTS.get(next, 0)
		_monster_info.text = "Palier actuel : T%d. T%d débloque : %s — et renforce tous vos monstres (×%s PV et dégâts)." % [
			ps.monster_tier, next, MonsterRoster.get_unlocked_names(next),
			str(MonsterRoster.TIER_STAT_MULT.get(next, 1.0))]
		_monster_button.text = "Débloquer T%d — %d or (vous : %d)" % [next, cost, ps.gold]
		_monster_button.disabled = ps.gold < cost

## Boutons navigables à la manette, dans l'ordre : options de vagues visibles, puis
## le bouton de palier de monstres.
func _selectable_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	for i in _option_buttons.size():
		if _option_boxes[i].visible:
			buttons.append(_option_buttons[i])
	buttons.append(_monster_button)
	return buttons

func _update_gamepad_highlight() -> void:
	var buttons := _selectable_buttons()
	_gamepad_idx = clampi(_gamepad_idx, 0, buttons.size() - 1)
	for i in buttons.size():
		var selected := PlayerInput.uses_gamepad(player_id) and i == _gamepad_idx
		buttons[i].modulate = Color(1.3, 1.2, 0.6) if selected else Color.WHITE

func toggle_panel() -> void:
	# Survie : c'est l'ordinateur qui améliore les vagues, et le joueur n'envoie rien
	if GameManager.config.ai_opponent:
		show_toast("Mode survie : c'est l'ordinateur qui choisit les améliorations des vagues.")
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		_refresh_panel()

## Fin de partie : panneau d'achat et vote fermés.
func close_all() -> void:
	_panel.visible = false
	_vote_box.visible = false

func show_toast(text: String, color: Color = Color.WHITE) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: _toast.visible = false)

# --- Actions ---

func _on_option_pressed(index: int) -> void:
	if index >= _panel_options.size():
		return
	var err := GameManager.team_of(player_id).propose_upgrade(player_id, _panel_options[index])
	if err != "":
		show_toast(err, Color(1.0, 0.5, 0.5))
		return
	_panel.visible = false

func _on_monster_tier_pressed() -> void:
	var ps := GameManager.player(player_id)
	var next := ps.monster_tier + 1  # en ligne, hors hôte, le palier arrive un peu après
	var err := ps.unlock_next_monster_tier()
	if err != "":
		show_toast(err, Color(1.0, 0.5, 0.5))
		return
	show_toast("Monstres T%d débloqués : %s" % [next, MonsterRoster.get_unlocked_names(next)],
		Color(0.5, 1.0, 0.5))
	_panel.visible = false  # comme pour les vagues : l'achat fait, on revient au jeu

func _answer_vote(accepted: bool) -> void:
	GameManager.team_of(player_id).cast_vote(player_id, accepted)

# --- Événements du vote ---

func _on_vote_started(team_id: int, proposer_id: int, tier: int, option: StringName, cost: int, duration: float) -> void:
	if team_id != GameManager.team_of(player_id).team_id:
		return
	_vote_duration = maxf(duration, 0.01)
	_vote_time_left = duration
	var label := "%s (T%d, %d or)" % [WaveUpgrades.get_display_name(option), tier, cost]
	if proposer_id == player_id:
		_vote_label.text = "Vote lancé : %s\nEn attente des coéquipiers…" % label
		_vote_buttons.visible = false
	else:
		_vote_label.text = "Joueur %d a voté pour l'amélioration %s" % [proposer_id + 1, label]
		_vote_buttons.visible = true
	_vote_box.visible = true

func _on_vote_cast(team_id: int, pid: int, _accepted: bool) -> void:
	if team_id != GameManager.team_of(player_id).team_id or pid != player_id:
		return
	if _vote_box.visible and _vote_buttons.visible:
		_vote_buttons.visible = false
		_vote_label.text += "\nVote envoyé — en attente des autres joueurs…"

func _on_vote_resolved(team_id: int, success: bool, message: String) -> void:
	if team_id != GameManager.team_of(player_id).team_id:
		return
	_vote_box.visible = false
	show_toast(message, Color(0.5, 1.0, 0.5) if success else Color(1.0, 0.5, 0.5))

# --- Input (joueur 0 = clavier/souris, joueur 1 = manette) ---

func _input(event: InputEvent) -> void:
	if PlayerInput.uses_keyboard_mouse(player_id):
		_handle_keyboard(event)
	else:
		_handle_gamepad(event)

func _handle_keyboard(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if _vote_box.visible and _vote_buttons.visible:
		if key.physical_keycode == KEY_O:
			_answer_vote(true)
			get_viewport().set_input_as_handled()
			return
		if key.physical_keycode == KEY_N:
			_answer_vote(false)
			get_viewport().set_input_as_handled()
			return
	if key.physical_keycode == KEY_U:
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_ESCAPE and _panel.visible:
		_panel.visible = false
		get_viewport().set_input_as_handled()

func _handle_gamepad(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton) or not event.pressed:
		return
	var btn := (event as InputEventJoypadButton).button_index
	# Le vote est prioritaire sur le panneau
	if _vote_box.visible and _vote_buttons.visible:
		if btn == JOY_BUTTON_DPAD_LEFT:
			_answer_vote(true)
			get_viewport().set_input_as_handled()
			return
		if btn == JOY_BUTTON_DPAD_RIGHT:
			_answer_vote(false)
			get_viewport().set_input_as_handled()
			return
	if btn == JOY_BUTTON_BACK:
		toggle_panel()
		get_viewport().set_input_as_handled()
		return
	if not _panel.visible:
		return
	# Panneau ouvert : il capte les boutons (pas de sort lancé par erreur)
	match btn:
		JOY_BUTTON_DPAD_LEFT:
			_gamepad_idx = maxi(_gamepad_idx - 1, 0)
			_update_gamepad_highlight()
		JOY_BUTTON_DPAD_RIGHT:
			_gamepad_idx = mini(_gamepad_idx + 1, _selectable_buttons().size() - 1)
			_update_gamepad_highlight()
		JOY_BUTTON_A:
			var selected: Button = _selectable_buttons()[_gamepad_idx]
			if not selected.disabled:
				selected.pressed.emit()
		JOY_BUTTON_B:
			_panel.visible = false
	get_viewport().set_input_as_handled()
