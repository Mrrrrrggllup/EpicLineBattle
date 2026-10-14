extends Control

## Écran Multijoueur (Phase 23, étape B2), construit en code — habillage du menu
## principal (MenuTheme, fond animé de ligne vivante).
## 1) Connexion : pseudo, manette oui/non, Héberger (affiche ses IP) ou Rejoindre (IP).
## 2) Salon : une colonne bois par équipe (couleur d'équipe), « Rejoindre » sous chaque
##    colonne, « Lancer » (hôte). Navigation manette ; Échap / B = retour / quitter.
## Toute la logique réseau est dans l'autoload Network.

const SETTINGS_PATH: String = "user://settings.cfg"
const MENU_BACKDROP_SCRIPT: GDScript = preload("res://scripts/main_menu/menu_backdrop.gd")
const ROW_WIDTH: float = 460.0

var _connect_box: VBoxContainer
var _room_box: VBoxContainer
var _name_edit: LineEdit
var _pad_check: CheckBox
var _ip_edit: LineEdit
var _status: Label
var _host_ips: Label
var _host_ip_field: LineEdit
var _team_lists: Array[VBoxContainer] = []
var _team_buttons: Array[Button] = []
var _launch_button: Button
var _room_status: Label
var _room_message: Label  # message au retour de partie (ex. partie arrêtée)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var backdrop_layer := CanvasLayer.new()
	backdrop_layer.layer = -1
	add_child(backdrop_layer)
	backdrop_layer.add_child(MENU_BACKDROP_SCRIPT.new())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	MenuTheme.apply(center)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var holder := VBoxContainer.new()
	panel.add_child(holder)
	_build_connect_box(holder)
	_build_room_box(holder)
	_load_settings()

	Network.lobby_updated.connect(_refresh_room)
	Network.connected_to_lobby.connect(_show_room)
	Network.connection_failed.connect(_on_connection_failed)
	# Retour de partie (B3c) : toujours connecté → directement dans le salon
	if Network.is_online() and Network.lobby.has(Network.my_peer_id()):
		_show_room()
		_room_message.text = Network.pending_message
		Network.pending_message = ""
	else:
		_show_connect()

## Échap / B : retour au menu (connexion) ou quitter le salon.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if _room_box.visible:
		_on_leave_pressed()
	else:
		_on_back_pressed()

# --- Construction ---

func _title(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"TitleBanner"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func _button(text: String, callback: Callable, width: float = 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 44.0)
	b.pressed.connect(callback)
	return b

func _label(text: String, color: Color = MenuTheme.TEXT_COLOR, size: int = 14) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	return l

## Filet séparateur assorti au parchemin (le HSeparator par défaut est gris).
func _separator() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(MenuTheme.TEXT_MUTED, 0.5)
	r.custom_minimum_size = Vector2(0.0, 2.0)
	return r

func _build_connect_box(parent: Control) -> void:
	_connect_box = VBoxContainer.new()
	_connect_box.add_theme_constant_override("separation", 10)
	_connect_box.custom_minimum_size = Vector2(ROW_WIDTH, 0.0)
	parent.add_child(_connect_box)
	_connect_box.add_child(_title("Multijoueur"))

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	_connect_box.add_child(name_row)
	var name_label := _label("Pseudo")
	name_label.custom_minimum_size = Vector2(90.0, 0.0)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_row.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 20
	_name_edit.placeholder_text = "Ton pseudo"
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_name_edit)

	_pad_check = CheckBox.new()
	_pad_check.text = "Jouer à la manette (sinon clavier / souris)"
	_connect_box.add_child(_pad_check)

	_connect_box.add_child(_separator())
	_connect_box.add_child(_label("Héberger : les autres te rejoignent avec ton IP (celle du VPN)",
		MenuTheme.TEXT_MUTED, 13))
	_connect_box.add_child(_button("Héberger une partie", _on_host_pressed, ROW_WIDTH))

	_connect_box.add_child(_separator())
	_connect_box.add_child(_label("Rejoindre : IP de l'hôte (port %d)" % Network.DEFAULT_PORT,
		MenuTheme.TEXT_MUTED, 13))
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 10)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "ex. 26.123.45.67"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.text_submitted.connect(func(_t: String) -> void: _on_join_pressed())
	join_row.add_child(_ip_edit)
	join_row.add_child(_button("Rejoindre", _on_join_pressed, 150.0))
	_connect_box.add_child(join_row)

	_status = _label("", MenuTheme.ACCENT_BAD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_connect_box.add_child(_status)
	var back := _button("Retour au menu", _on_back_pressed, ROW_WIDTH)
	back.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	_connect_box.add_child(back)

func _build_room_box(parent: Control) -> void:
	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 10)
	_room_box.custom_minimum_size = Vector2(640.0, 0.0)
	parent.add_child(_room_box)
	_room_box.add_child(_title("Salon"))
	_host_ips = _label("", MenuTheme.TEXT_MUTED, 13)
	_host_ips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_box.add_child(_host_ips)
	# IP de l'hôte dans un champ en lecture seule : sélectionnable pour la copier
	_host_ip_field = LineEdit.new()
	_host_ip_field.editable = false
	_host_ip_field.selecting_enabled = true
	_host_ip_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_host_ip_field.custom_minimum_size = Vector2(360.0, 0.0)
	_host_ip_field.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_room_box.add_child(_host_ip_field)

	var teams_row := HBoxContainer.new()
	teams_row.add_theme_constant_override("separation", 20)
	teams_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_room_box.add_child(teams_row)
	for t in Network.TEAM_COUNT:
		var team_color: Color = TeamState.color_of(t)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		teams_row.add_child(col)
		# Colonne bois : nom de l'équipe à sa couleur, liste des joueurs
		var wood := PanelContainer.new()
		wood.theme_type_variation = &"WoodPanel"
		wood.custom_minimum_size = Vector2(290.0, 0.0)
		col.add_child(wood)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 6)
		wood.add_child(inner)
		var head := Label.new()
		head.text = "Équipe %d" % (t + 1)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_theme_font_override("font", MenuTheme.title_font())
		head.add_theme_font_size_override("font_size", 28)
		head.add_theme_color_override("font_color", team_color.lightened(0.25))
		head.add_theme_color_override("font_outline_color", team_color.darkened(0.7))
		head.add_theme_constant_override("outline_size", 4)
		inner.add_child(head)
		var bar := ColorRect.new()
		bar.color = team_color
		bar.custom_minimum_size = Vector2(0.0, 3.0)
		inner.add_child(bar)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		list.custom_minimum_size = Vector2(0.0, 92.0)
		inner.add_child(list)
		var btn := _button("Rejoindre l'équipe %d" % (t + 1), Network.request_team.bind(t), 290.0)
		col.add_child(btn)
		_team_lists.append(list)
		_team_buttons.append(btn)

	_room_status = _label("", MenuTheme.TEXT_COLOR)
	_room_box.add_child(_room_status)
	_room_message = _label("", MenuTheme.ACCENT_GOLD)
	_room_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_box.add_child(_room_message)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	_launch_button = _button("Lancer la partie", Network.launch, 240.0)
	_launch_button.add_theme_color_override("font_color", MenuTheme.ACCENT_GOOD)
	buttons.add_child(_launch_button)
	var leave := _button("Quitter le salon", _on_leave_pressed, 240.0)
	leave.add_theme_color_override("font_color", MenuTheme.TEXT_MUTED)
	buttons.add_child(leave)
	_room_box.add_child(buttons)

## Ligne d'un joueur dans une colonne d'équipe (texte clair sur bois, étiquettes).
func _player_row(text: String, tags: Array[String], empty: bool) -> Label:
	var l := Label.new()
	l.theme_type_variation = &"LightLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	if empty:
		l.text = "— libre —"
		l.modulate = Color(1.0, 1.0, 1.0, 0.45)
	else:
		l.text = text + ("   [%s]" % ", ".join(tags) if not tags.is_empty() else "")
	return l

# --- Écrans ---

func _show_connect() -> void:
	_connect_box.visible = true
	_room_box.visible = false
	_focus_first(_connect_box)

func _show_room() -> void:
	_connect_box.visible = false
	_room_box.visible = true
	_refresh_room()
	_focus_first(_room_box)

## Focus manette / clavier sur le premier bouton actif (ou champ) de l'écran.
func _focus_first(box: Control) -> void:
	for node in box.find_children("*", "Control", true, false):
		var c := node as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() \
				and not (c is BaseButton and (c as BaseButton).disabled) \
				and not (c is LineEdit and not (c as LineEdit).editable):
			c.grab_focus.call_deferred()
			return

func _refresh_room() -> void:
	if not _room_box.visible:
		return
	if Network.is_host():
		_host_ips.text = "Tu héberges. Donne une de ces IP aux autres joueurs :"
		_host_ip_field.text = "   ·   ".join(_local_ipv4s())
		_host_ip_field.visible = true
	else:
		_host_ips.text = "Connecté au salon de l'hôte."
		_host_ip_field.visible = false
	var my_team: int = Network.lobby.get(Network.my_peer_id(), {}).get("team", -1)
	for t in Network.TEAM_COUNT:
		for child in _team_lists[t].get_children():
			child.queue_free()
		var members := Network.team_members(t)
		for peer_id in members:
			var entry: Dictionary = Network.lobby[peer_id]
			var tags: Array[String] = []
			if peer_id == 1:
				tags.append("hôte")
			if peer_id == Network.my_peer_id():
				tags.append("toi")
			var row := _player_row(entry["name"], tags, false)
			if peer_id == Network.my_peer_id():
				row.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
			_team_lists[t].add_child(row)
		for i in range(members.size(), Network.MAX_PER_TEAM):
			_team_lists[t].add_child(_player_row("", [], true))
		_team_buttons[t].disabled = my_team == t or members.size() >= Network.MAX_PER_TEAM
	_launch_button.visible = Network.is_host()
	_launch_button.disabled = not Network.can_launch()
	if Network.is_host():
		_room_status.text = "Chaque équipe doit avoir au moins un joueur pour lancer." \
			if not Network.can_launch() else "Prêt : tu peux lancer la partie."
	else:
		_room_status.text = "En attente du lancement par l'hôte…"

func _local_ipv4s() -> Array[String]:
	var ips: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		ips.append(ip)
	return ips

# --- Actions ---

func _player_name() -> String:
	var n := _name_edit.text.strip_edges()
	return n if n != "" else "Joueur"

func _apply_local_choices() -> void:
	Network.local_device = MatchConfig.Device.GAMEPAD if _pad_check.button_pressed \
		else MatchConfig.Device.KEYBOARD_MOUSE
	_save_settings()

func _on_host_pressed() -> void:
	_apply_local_choices()
	var err := Network.host(_player_name())
	if err != "":
		_status.text = err

func _on_join_pressed() -> void:
	if _ip_edit.text.strip_edges() == "":
		_status.text = "Entre l'IP de l'hôte."
		return
	_apply_local_choices()
	var err := Network.join(_ip_edit.text, _player_name())
	_status.text = err if err != "" else "Connexion en cours…"

func _on_connection_failed(message: String) -> void:
	_show_connect()
	_status.text = message

func _on_leave_pressed() -> void:
	Network.leave()
	_status.text = ""
	_show_connect()

func _on_back_pressed() -> void:
	Network.leave()
	SceneManager.goto("main_menu")

# --- Préférences (pseudo, dernière IP, manette) ---

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	_name_edit.text = cfg.get_value("network", "name", "")
	_ip_edit.text = cfg.get_value("network", "last_ip", "")
	_pad_check.button_pressed = cfg.get_value("network", "gamepad", false)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # garde les autres sections (audio, input)
	cfg.set_value("network", "name", _name_edit.text.strip_edges())
	cfg.set_value("network", "last_ip", _ip_edit.text.strip_edges())
	cfg.set_value("network", "gamepad", _pad_check.button_pressed)
	cfg.save(SETTINGS_PATH)
