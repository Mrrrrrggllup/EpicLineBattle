extends Control

## Écran Multijoueur (Phase 23, étape B2), construit en code.
## 1) Connexion : pseudo, manette oui/non, Héberger (affiche ses IP) ou Rejoindre (IP).
## 2) Salon : deux colonnes d'équipe, "Rejoindre" sous chaque colonne, "Lancer" (hôte).
## Toute la logique réseau est dans l'autoload Network.

const SETTINGS_PATH: String = "user://settings.cfg"
const BG_COLOR := Color(0.05, 0.05, 0.05)

var _connect_box: VBoxContainer
var _room_box: VBoxContainer
var _name_edit: LineEdit
var _pad_check: CheckBox
var _ip_edit: LineEdit
var _status: Label
var _host_ips: Label
var _team_lists: Array[VBoxContainer] = []
var _team_buttons: Array[Button] = []
var _launch_button: Button
var _room_status: Label
var _room_message: Label  # message au retour de partie (ex. partie arrêtée)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var holder := VBoxContainer.new()
	center.add_child(holder)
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

# --- Construction ---

func _title(text: String, size: int = 28) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _button(text: String, callback: Callable, width: float = 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 40.0)
	b.pressed.connect(callback)
	return b

func _build_connect_box(parent: Control) -> void:
	_connect_box = VBoxContainer.new()
	_connect_box.add_theme_constant_override("separation", 12)
	_connect_box.custom_minimum_size = Vector2(440.0, 0.0)
	parent.add_child(_connect_box)
	_connect_box.add_child(_title("Multijoueur"))

	_connect_box.add_child(_label("Pseudo"))
	_name_edit = LineEdit.new()
	_name_edit.max_length = 20
	_name_edit.placeholder_text = "Ton pseudo"
	_connect_box.add_child(_name_edit)

	_pad_check = CheckBox.new()
	_pad_check.text = "Jouer à la manette (sinon clavier / souris)"
	_connect_box.add_child(_pad_check)

	_connect_box.add_child(HSeparator.new())
	_connect_box.add_child(_label("Héberger : les autres te rejoignent avec ton IP (celle du VPN)"))
	_connect_box.add_child(_button("Héberger une partie", _on_host_pressed, 440.0))

	_connect_box.add_child(HSeparator.new())
	_connect_box.add_child(_label("Rejoindre : IP de l'hôte (port %d)" % Network.DEFAULT_PORT))
	var join_row := HBoxContainer.new()
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "ex. 26.123.45.67"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ip_edit)
	join_row.add_child(_button("Rejoindre", _on_join_pressed, 140.0))
	_connect_box.add_child(join_row)

	_status = _label("")
	_status.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_connect_box.add_child(_status)
	_connect_box.add_child(_button("Retour au menu", _on_back_pressed, 440.0))

func _build_room_box(parent: Control) -> void:
	_room_box = VBoxContainer.new()
	_room_box.add_theme_constant_override("separation", 12)
	_room_box.custom_minimum_size = Vector2(620.0, 0.0)
	parent.add_child(_room_box)
	_room_box.add_child(_title("Salon"))
	_host_ips = _label("")
	_host_ips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_box.add_child(_host_ips)

	var teams_row := HBoxContainer.new()
	teams_row.add_theme_constant_override("separation", 24)
	teams_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_room_box.add_child(teams_row)
	for t in Network.TEAM_COUNT:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(280.0, 0.0)
		col.add_child(_title("Équipe %d" % (t + 1), 20))
		var list := VBoxContainer.new()
		list.custom_minimum_size = Vector2(280.0, 70.0)
		col.add_child(list)
		var btn := _button("Rejoindre l'équipe %d" % (t + 1), Network.request_team.bind(t), 280.0)
		col.add_child(btn)
		teams_row.add_child(col)
		_team_lists.append(list)
		_team_buttons.append(btn)

	_room_status = _label("")
	_room_box.add_child(_room_status)
	_room_message = _label("")
	_room_message.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	_room_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_room_box.add_child(_room_message)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	_launch_button = _button("Lancer la partie", Network.launch)
	buttons.add_child(_launch_button)
	buttons.add_child(_button("Quitter le salon", _on_leave_pressed))
	_room_box.add_child(buttons)

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# --- Écrans ---

func _show_connect() -> void:
	_connect_box.visible = true
	_room_box.visible = false

func _show_room() -> void:
	_connect_box.visible = false
	_room_box.visible = true
	_refresh_room()

func _refresh_room() -> void:
	if not _room_box.visible:
		return
	if Network.is_host():
		_host_ips.text = "Tu héberges. Donne une de ces IP aux autres joueurs :\n%s" % ", ".join(_local_ipv4s())
	else:
		_host_ips.text = "Connecté au salon de l'hôte."
	var my_team: int = Network.lobby.get(Network.my_peer_id(), {}).get("team", -1)
	for t in Network.TEAM_COUNT:
		for child in _team_lists[t].get_children():
			child.queue_free()
		var members := Network.team_members(t)
		for peer_id in members:
			var entry: Dictionary = Network.lobby[peer_id]
			var line := Label.new()
			var tags: Array[String] = []
			if peer_id == 1:
				tags.append("hôte")
			if peer_id == Network.my_peer_id():
				tags.append("toi")
			line.text = entry["name"] + ("  (%s)" % ", ".join(tags) if not tags.is_empty() else "")
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_team_lists[t].add_child(line)
		for i in range(members.size(), Network.MAX_PER_TEAM):
			var empty := Label.new()
			empty.text = "— libre —"
			empty.modulate = Color(1.0, 1.0, 1.0, 0.35)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_team_lists[t].add_child(empty)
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
