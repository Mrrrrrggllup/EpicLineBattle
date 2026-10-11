extends CanvasLayer

signal families_confirmed(families: Array[StringName])

const REQUIRED_FAMILY_COUNT: int = 3

@onready var confirm_button: Button = $VBoxContainer/ConfirmButton
@onready var family_buttons: Dictionary = {
	&"DPS": $VBoxContainer/CardsContainer/DPSButton,
	&"Tank": $VBoxContainer/CardsContainer/TankButton,
	&"Heal": $VBoxContainer/CardsContainer/HealButton,
	&"Assist": $VBoxContainer/CardsContainer/AssistButton,
	&"Fortify": $VBoxContainer/CardsContainer/FortifyButton,
}

var player_id: int = 0:
	set(v):
		player_id = v
		if PlayerInput.uses_gamepad(v) and is_node_ready():
			_setup_gamepad_nav()

var selected_families: Array[StringName] = []
var _gamepad_idx: int = 0
var _gamepad_btns: Array = []

func _ready() -> void:
	for family in family_buttons:
		family_buttons[family].pressed.connect(_on_family_pressed.bind(family))
	confirm_button.pressed.connect(_on_confirm_pressed)
	confirm_button.disabled = true

func _setup_gamepad_nav() -> void:
	_gamepad_btns.clear()
	for btn in family_buttons.values():
		_gamepad_btns.append(btn)
	_gamepad_btns.append(confirm_button)
	_gamepad_idx = 0
	_update_highlight()

func _update_highlight() -> void:
	for i in _gamepad_btns.size():
		var btn: Button = _gamepad_btns[i]
		if i == _gamepad_idx:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		else:
			btn.remove_theme_color_override("font_color")

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id) or _gamepad_btns.is_empty():
		return
	if event.is_action_pressed("ui_left"):
		_gamepad_idx = (_gamepad_idx - 1 + _gamepad_btns.size()) % _gamepad_btns.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_gamepad_idx = (_gamepad_idx + 1) % _gamepad_btns.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		var btn: Button = _gamepad_btns[_gamepad_idx]
		if btn == confirm_button:
			if not confirm_button.disabled:
				_on_confirm_pressed()
		else:
			btn.button_pressed = not btn.button_pressed
			_on_family_pressed(_get_family_for_btn(btn))
		get_viewport().set_input_as_handled()

func _get_family_for_btn(target: Button) -> StringName:
	for family in family_buttons:
		if family_buttons[family] == target:
			return family
	return &""

func _on_family_pressed(family: StringName) -> void:
	var button: Button = family_buttons[family]
	if button.button_pressed:
		if selected_families.size() >= REQUIRED_FAMILY_COUNT:
			button.button_pressed = false
		else:
			selected_families.append(family)
	else:
		selected_families.erase(family)
	confirm_button.disabled = selected_families.size() != REQUIRED_FAMILY_COUNT

func _on_confirm_pressed() -> void:
	families_confirmed.emit(selected_families)
