extends CanvasLayer

signal hero_chosen(archetype: HeroArchetype)

var player_id: int = 0:
	set(v):
		player_id = v
		if PlayerInput.uses_gamepad(v) and is_node_ready():
			_setup_gamepad_nav()

var _selected_archetype: HeroArchetype = null
var _gamepad_idx: int = 0
var _card_buttons: Array[Button] = []
var _archetypes: Array[HeroArchetype] = []

@onready var cards_hbox: HBoxContainer = $Overlay/Panel/Margin/VBox/CardsHBox
@onready var confirm_button: Button = $Overlay/Panel/Margin/VBox/ConfirmButton

func _ready() -> void:
	for archetype in HeroLibrary.get_all():
		_add_card(archetype)
	confirm_button.pressed.connect(_on_confirm_pressed)
	if PlayerInput.uses_gamepad(player_id):
		_setup_gamepad_nav()

func _add_card(archetype: HeroArchetype) -> void:
	var idx := _archetypes.size()
	_archetypes.append(archetype)

	var card := PanelContainer.new()
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var name_lbl := Label.new()
	name_lbl.text = archetype.name
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = archetype.description
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(150, 0)
	vbox.add_child(desc_lbl)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	vbox.add_child(grid)
	_add_stat_row(grid, "PV", "%.0f" % archetype.base_health)
	_add_stat_row(grid, "Armure", "%d%%" % int(archetype.base_armor * 100))
	_add_stat_row(grid, "ATK", "%.1f" % archetype.base_attack_damage)
	_add_stat_row(grid, "Portée", "%.0f" % archetype.base_attack_range)
	_add_stat_row(grid, "Vitesse", "%.0f" % archetype.base_move_speed)

	var btn := Button.new()
	btn.text = "Choisir"
	btn.pressed.connect(_on_card_pressed.bind(idx))
	vbox.add_child(btn)

	cards_hbox.add_child(card)
	_card_buttons.append(btn)

func _add_stat_row(grid: GridContainer, label_text: String, value_text: String) -> void:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	grid.add_child(lbl)
	var val := Label.new()
	val.text = value_text
	grid.add_child(val)

func _on_card_pressed(idx: int) -> void:
	_selected_archetype = _archetypes[idx]
	for i in _card_buttons.size():
		if i == idx:
			_card_buttons[i].add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		else:
			_card_buttons[i].remove_theme_color_override("font_color")
	confirm_button.disabled = false

func _on_confirm_pressed() -> void:
	if _selected_archetype:
		hero_chosen.emit(_selected_archetype)

func _setup_gamepad_nav() -> void:
	_gamepad_idx = 0
	_update_highlight()

func _update_highlight() -> void:
	for i in _card_buttons.size():
		if i == _gamepad_idx:
			_card_buttons[i].add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		else:
			_card_buttons[i].remove_theme_color_override("font_color")

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id):
		return
	if event.is_action_pressed("ui_left"):
		_gamepad_idx = (_gamepad_idx - 1 + _card_buttons.size()) % _card_buttons.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_gamepad_idx = (_gamepad_idx + 1) % _card_buttons.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		_selected_archetype = _archetypes[_gamepad_idx]
		hero_chosen.emit(_selected_archetype)
		get_viewport().set_input_as_handled()
