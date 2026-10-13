extends CanvasLayer

signal spell_chosen(level: int, spell: SpellData)

var spell_book: SpellBook
var player_id: int = 0

@onready var title_label: Label = $VBoxContainer/TitleLabel
@onready var vbox: VBoxContainer = $VBoxContainer
@onready var overlay: ColorRect = $Overlay
@onready var hide_button: Button = $HideButton
@onready var cards: Array[Button] = [
	$VBoxContainer/CardsContainer/Card1,
	$VBoxContainer/CardsContainer/Card2,
	$VBoxContainer/CardsContainer/Card3,
	$VBoxContainer/CardsContainer/Card4,
]

var current_level: int = 0
var current_choices: Array[SpellData] = []
var _gamepad_idx: int = 0
var _gamepad_cards: Array = []

func _ready() -> void:
	visible = false
	hide_button.pressed.connect(_on_hide_button_pressed)
	for i in cards.size():
		cards[i].pressed.connect(_on_card_pressed.bind(i))

func show_choices(level: int, choices: Array[SpellData]) -> void:
	current_level = level
	current_choices = choices
	title_label.text = "Ultime débloqué ! (Niveau %d)" % level if spell_book.is_ulti_level(level) else "Niveau %d !" % level
	var visible_cards: Array[Button] = []
	for i in cards.size():
		if i < choices.size():
			cards[i].visible = true
			cards[i].text = _format_card_text(choices[i])
			# Icône du sort au-dessus du texte (rien si elle n'existe pas encore)
			cards[i].icon = SpellLibrary.get_icon(choices[i])
			cards[i].icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cards[i].vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			cards[i].expand_icon = false
			visible_cards.append(cards[i])
		else:
			cards[i].visible = false
	vbox.visible = true
	hide_button.text = "[ Masquer ]"
	visible = true
	_gamepad_cards.clear()
	if PlayerInput.uses_gamepad(player_id) and not visible_cards.is_empty():
		for card in visible_cards:
			_gamepad_cards.append(card)
		_gamepad_idx = 0
		_update_highlight()

func _update_highlight() -> void:
	for i in _gamepad_cards.size():
		var btn: Button = _gamepad_cards[i]
		if i == _gamepad_idx:
			btn.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
		else:
			btn.remove_theme_color_override("font_color")

func _unhandled_input(event: InputEvent) -> void:
	if not PlayerInput.uses_gamepad(player_id) or not visible or _gamepad_cards.is_empty():
		return
	if event.is_action_pressed("ui_left"):
		_gamepad_idx = (_gamepad_idx - 1 + _gamepad_cards.size()) % _gamepad_cards.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_gamepad_idx = (_gamepad_idx + 1) % _gamepad_cards.size()
		_update_highlight()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("p2_spell_1"):
		_on_card_pressed(_gamepad_idx)
		get_viewport().set_input_as_handled()

func _format_card_text(spell: SpellData) -> String:
	var equipped := _find_equipped(spell.id)
	if equipped != null:
		return "%s (Rang %d -> %d)\n%s" % [equipped.name, equipped.level, equipped.level + 1, SpellLibrary.format_description(equipped, equipped.level + 1)]
	return "%s\n%s" % [spell.name, SpellLibrary.format_description(spell)]

func _find_equipped(id: StringName) -> SpellData:
	for spell in spell_book.active_spells:
		if spell != null and spell.id == id:
			return spell
	if spell_book.ulti_spell != null and spell_book.ulti_spell.id == id:
		return spell_book.ulti_spell
	return null

func _on_hide_button_pressed() -> void:
	vbox.visible = not vbox.visible
	overlay.visible = vbox.visible
	hide_button.text = "[ Choix ]" if not vbox.visible else "[ Masquer ]"

func _on_card_pressed(index: int) -> void:
	var spell := current_choices[index]
	_gamepad_cards.clear()
	visible = false
	spell_chosen.emit(current_level, spell)
