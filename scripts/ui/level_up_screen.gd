extends CanvasLayer

signal spell_chosen(level: int, spell: SpellData)

var spell_book: SpellBook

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

func _ready() -> void:
	visible = false
	hide_button.pressed.connect(_on_hide_button_pressed)
	for i in cards.size():
		cards[i].pressed.connect(_on_card_pressed.bind(i))

func show_choices(level: int, choices: Array[SpellData]) -> void:
	current_level = level
	current_choices = choices
	title_label.text = "Ultime débloqué ! (Niveau %d)" % level if spell_book.is_ulti_level(level) else "Niveau %d !" % level
	for i in cards.size():
		if i < choices.size():
			cards[i].visible = true
			cards[i].text = _format_card_text(choices[i])
		else:
			cards[i].visible = false
	vbox.visible = true
	hide_button.text = "[ Masquer ]"
	visible = true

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
	visible = false
	spell_chosen.emit(current_level, spell)
