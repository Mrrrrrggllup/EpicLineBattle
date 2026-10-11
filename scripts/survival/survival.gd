extends CanvasLayer

## Panneau "Ordinateur" du mode Survie (or et income de l'IA), en bas à gauche.
## Créé par Match quand MatchConfig.ai_opponent est vrai.

var _ai_gold_label: Label

func setup(ai: Node) -> void:
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 8.0
	panel.offset_top = -70.0
	panel.offset_right = 260.0
	panel.offset_bottom = -8.0
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "Ordinateur"
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
	vbox.add_child(title)

	_ai_gold_label = Label.new()
	_ai_gold_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_ai_gold_label)

	_update_ai_label(ai.gold, ai.get_income_per_tick())
	ai.state_changed.connect(func(g: int, ipt: int) -> void: _update_ai_label(g, ipt))

func _update_ai_label(gold: int, income_per_tick: int) -> void:
	if is_instance_valid(_ai_gold_label):
		_ai_gold_label.text = "Or : %d  (+%d/20s)" % [gold, income_per_tick]
