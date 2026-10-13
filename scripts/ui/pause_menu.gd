class_name PauseMenu
extends CanvasLayer

## Menu Échap (clavier) / Start (manette) en partie, construit en code par Match :
## Reprendre, Options (smartcast, volume), Quitter la partie (avec confirmation).
## Hors ligne : met le jeu en pause. En ligne : pas de pause, la partie continue.
## Échap annule d'abord un placement de sort en cours (le héros s'en charge).

## Héros locaux (pour ne pas voler l'Échap d'un placement de sort en cours)
var heroes: Array = []

var _main_box: VBoxContainer
var _options_box: VBoxContainer
var _confirm_box: VBoxContainer
var _confirm_label: Label
var _resume_button: Button
var _was_paused: bool = false
var _match_over: bool = false

func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	EventBus.match_ended.connect(func(_winning_team_id: int) -> void:
		_match_over = true
		if visible:
			close()
	)

func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		pressed = true
	elif event is InputEventJoypadButton and event.pressed \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
		pressed = true
	if not pressed:
		return
	if visible:
		if _main_box.visible:
			close()
		else:
			_show_box(_main_box)  # Échap dans un sous-menu : retour au menu
	elif not _match_over and not _placement_pending():
		open()
	else:
		return
	get_viewport().set_input_as_handled()

func _placement_pending() -> bool:
	for hero in heroes:
		if is_instance_valid(hero) and hero.get("_pending_zone_slot") != null \
				and hero._pending_zone_slot >= 0:
			return true
	return false

func open() -> void:
	_was_paused = get_tree().paused
	if not Network.is_online():
		get_tree().paused = true
	visible = true
	_show_box(_main_box)

func close() -> void:
	visible = false
	if not Network.is_online():
		get_tree().paused = _was_paused

# --- Construction ---

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)  # bloque aussi les clics vers le jeu
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.06, 0.1, 0.96)
	style.border_color = Color(0.45, 0.45, 0.55, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(20.0)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var holder := VBoxContainer.new()
	panel.add_child(holder)

	_main_box = _box(holder, "Pause" if not Network.is_online() else "Menu")
	_resume_button = _button(_main_box, "Reprendre", close)
	_button(_main_box, "Options", func() -> void: _show_box(_options_box))
	_button(_main_box, "Quitter la partie", _ask_quit)

	_options_box = _box(holder, "Options")
	var smartcast := CheckBox.new()
	smartcast.text = "Smartcast (sorts de zone posés directement)"
	smartcast.button_pressed = GameSettings.smartcast
	smartcast.toggled.connect(GameSettings.save_smartcast)
	_options_box.add_child(smartcast)
	var volume_label := Label.new()
	volume_label.text = "Volume"
	_options_box.add_child(volume_label)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 100.0
	volume.step = 1.0
	volume.custom_minimum_size = Vector2(320.0, 24.0)
	volume.set_value_no_signal(GameSettings.music_volume)
	volume.value_changed.connect(GameSettings.set_music_volume)
	_options_box.add_child(volume)
	var remap_hint := Label.new()
	remap_hint.text = "(Remappage des touches : prévu plus tard)"
	remap_hint.modulate = Color(1.0, 1.0, 1.0, 0.5)
	_options_box.add_child(remap_hint)
	_button(_options_box, "Retour", func() -> void: _show_box(_main_box))

	_confirm_box = _box(holder, "Quitter la partie ?")
	_confirm_label = Label.new()
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.custom_minimum_size = Vector2(380.0, 0.0)
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_box.add_child(_confirm_label)
	_button(_confirm_box, "Quitter", _quit_match)
	_button(_confirm_box, "Annuler", func() -> void: _show_box(_main_box))

func _box(parent: Control, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	parent.add_child(box)
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	box.add_child(l)
	return box

func _button(parent: Control, text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(280.0, 40.0)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _show_box(box: VBoxContainer) -> void:
	for b in [_main_box, _options_box, _confirm_box]:
		b.visible = b == box
	# Focus sur le premier bouton : navigation à la manette (croix / A)
	for child in box.get_children():
		if child is BaseButton:
			(child as BaseButton).grab_focus()
			break

# --- Quitter ---

func _ask_quit() -> void:
	if not Network.is_online():
		_confirm_label.text = "La partie en cours sera perdue."
	elif Network.is_host():
		_confirm_label.text = "Tu héberges : quitter arrête la partie pour tout le monde."
	else:
		_confirm_label.text = "Ta place reste réservée 60 s : tu pourras revenir avec " \
			+ "Multijoueur → Rejoindre, avec le même pseudo."
	_show_box(_confirm_box)

func _quit_match() -> void:
	if Network.is_online():
		Network.leave()
	GameManager.reset()
	get_tree().paused = false
	SceneManager.goto("main_menu")
