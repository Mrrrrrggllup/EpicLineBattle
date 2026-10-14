extends CanvasLayer

## Panneau "Ordinateur" du mode Survie (or et income de l'IA), en bas à gauche.
## Créé par Match quand MatchConfig.ai_opponent est vrai.

var _ai_gold_label: Label

func setup(ai: Node) -> void:
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 8.0
	panel.offset_top = -86.0
	panel.offset_right = 320.0
	panel.offset_bottom = -8.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Même style que les blocs du HUD (MenuTheme.hud_panel)
	MenuTheme.apply(panel)
	panel.add_theme_stylebox_override("panel", MenuTheme.hud_panel())
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Ordinateur"
	title.add_theme_font_override("font", MenuTheme.title_font())
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
	vbox.add_child(title)

	_ai_gold_label = Label.new()
	_ai_gold_label.add_theme_font_size_override("font_size", 12)
	_ai_gold_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	vbox.add_child(_ai_gold_label)

	_update_ai_label(ai)
	ai.state_changed.connect(_update_ai_label.bind(ai))

## Or, épargne (pour ses prochaines améliorations) et paliers de l'ordinateur.
func _update_ai_label(ai: Node) -> void:
	if not is_instance_valid(_ai_gold_label):
		return
	var text := "Or : %d  (+%d/20s)" % [ai.gold, ai.get_income_per_tick()]
	if ai.savings > 0:
		text += "  ·  Épargne : %d" % ai.savings
	text += "\nMonstres T%d  ·  Vagues %s" % [ai.monster_tier, ai.get_wave_description()]
	_ai_gold_label.text = text
