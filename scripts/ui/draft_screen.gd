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

var selected_families: Array[StringName] = []

func _ready() -> void:
	for family in family_buttons:
		family_buttons[family].pressed.connect(_on_family_pressed.bind(family))
	confirm_button.pressed.connect(_on_confirm_pressed)
	confirm_button.disabled = true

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
