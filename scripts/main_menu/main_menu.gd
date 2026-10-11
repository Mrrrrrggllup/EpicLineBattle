extends Control

const SETTINGS_PATH: String = "user://settings.cfg"
const MUSIC_BUS: int = 0

@onready var button_solo: Button = $ContentBox/ButtonSolo
@onready var button_survie: Button = $ContentBox/ButtonSurvie
@onready var button_split: Button = $ContentBox/ButtonSplit
@onready var button_multi: Button = $ContentBox/ButtonMulti
@onready var button_options: Button = $ContentBox/ButtonOptions
@onready var button_quit: Button = $ContentBox/ButtonQuit
@onready var options_overlay: Control = $OptionsOverlay
@onready var music_slider: HSlider = $OptionsOverlay/OptionsPanel/Margin/PanelVBox/MusicSlider
@onready var sfx_slider: HSlider = $OptionsOverlay/OptionsPanel/Margin/PanelVBox/SFXSlider
@onready var close_button: Button = $OptionsOverlay/OptionsPanel/Margin/PanelVBox/CloseButton
@onready var _options_vbox: VBoxContainer = $OptionsOverlay/OptionsPanel/Margin/PanelVBox

var _smartcast_checkbox: CheckBox

func _ready() -> void:
	_style_active_button(button_solo)
	_style_active_button(button_survie)
	_style_active_button(button_split)
	button_split.disabled = false
	_style_active_button(button_options)
	_style_active_button(button_quit)
	_style_active_button(button_multi)
	button_multi.disabled = false
	button_multi.pressed.connect(func() -> void: SceneManager.goto("lobby"))
	_style_active_button(close_button)
	# Retour au menu = fin de toute session réseau ; message éventuel (ex. hôte parti)
	if Network.is_online():
		Network.leave()
	if Network.pending_message != "":
		var msg := Label.new()
		msg.text = Network.pending_message
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
		button_solo.get_parent().add_child(msg)
		button_solo.get_parent().move_child(msg, button_solo.get_index())
		Network.pending_message = ""

	button_solo.pressed.connect(_on_solo_pressed)
	button_survie.pressed.connect(_on_survie_pressed)
	button_split.pressed.connect(_on_split_pressed)
	# Coop local (Phase 22) : 2 joueurs (clavier + manette) sur la MÊME ligne —
	# permet de tester le 2v2 (ligne partagée) sur un seul PC.
	var button_coop := Button.new()
	button_coop.text = "Coop local (2 joueurs)"
	button_coop.custom_minimum_size = button_split.custom_minimum_size
	_style_active_button(button_coop)
	button_split.get_parent().add_child(button_coop)
	button_split.get_parent().move_child(button_coop, button_split.get_index() + 1)
	button_coop.pressed.connect(func() -> void: SceneManager.goto("coop"))
	button_options.pressed.connect(_on_options_pressed)
	button_quit.pressed.connect(_on_quit_pressed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	close_button.pressed.connect(_on_close_pressed)

	_smartcast_checkbox = CheckBox.new()
	_smartcast_checkbox.text = "Smartcast (sorts de zone posés directement)"
	_smartcast_checkbox.button_pressed = GameSettings.smartcast
	_smartcast_checkbox.toggled.connect(_on_smartcast_toggled)
	_options_vbox.add_child(_smartcast_checkbox)
	_options_vbox.move_child(_smartcast_checkbox, close_button.get_index())

	_load_settings()

func _on_solo_pressed() -> void:
	SceneManager.goto("solo")

func _on_survie_pressed() -> void:
	SceneManager.goto("survival")

func _on_split_pressed() -> void:
	SceneManager.goto("splitscreen")

func _on_options_pressed() -> void:
	options_overlay.visible = true

func _on_close_pressed() -> void:
	_save_settings()
	options_overlay.visible = false

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_music_changed(value: float) -> void:
	var db: float = linear_to_db(value / 100.0) if value > 0.0 else -80.0
	AudioServer.set_bus_volume_db(MUSIC_BUS, db)

func _on_sfx_changed(_value: float) -> void:
	pass

func _on_smartcast_toggled(toggled_on: bool) -> void:
	GameSettings.save_smartcast(toggled_on)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var music_vol: float = cfg.get_value("audio", "music_volume", 80.0)
	var sfx_vol: float = cfg.get_value("audio", "sfx_volume", 100.0)
	music_slider.value = music_vol
	sfx_slider.value = sfx_vol
	_on_music_changed(music_vol)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_slider.value)
	cfg.set_value("audio", "sfx_volume", sfx_slider.value)
	cfg.save(SETTINGS_PATH)

func _style_active_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.102, 0.102, 0.18, 1)
	normal.border_color = Color(0.227, 0.227, 0.361, 1)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.145, 0.145, 0.271, 1)
	hover.border_color = Color(0.416, 0.416, 0.675, 1)
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(6)
	hover.content_margin_left = 12.0
	hover.content_margin_right = 12.0

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = Color(0.08, 0.08, 0.14, 1)
	pressed_sb.border_color = Color(0.416, 0.416, 0.675, 1)
	pressed_sb.set_border_width_all(1)
	pressed_sb.set_corner_radius_all(6)
	pressed_sb.content_margin_left = 12.0
	pressed_sb.content_margin_right = 12.0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", Color.WHITE)

func _style_disabled_button(btn: Button) -> void:
	var dis := StyleBoxFlat.new()
	dis.bg_color = Color(0.067, 0.067, 0.067, 1)
	dis.border_color = Color(0.15, 0.15, 0.15, 1)
	dis.set_border_width_all(1)
	dis.set_corner_radius_all(6)
	dis.content_margin_left = 12.0
	dis.content_margin_right = 12.0

	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_disabled_color", Color(0.267, 0.267, 0.267, 1))
