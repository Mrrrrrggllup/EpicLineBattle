extends Control

const RADIUS: float = 120.0
const INNER_RADIUS: float = 40.0
const ARC_POINTS: int = 24

func _draw() -> void:
	var wheel: Node = get_parent()
	var entries: Array = wheel._entries
	if entries.is_empty():
		return
	var center := size / 2.0
	var n := entries.size()
	var segment := TAU / n
	for i in n:
		var entry: RadialWheelEntry = entries[i]
		var is_selected: bool = i == wheel._selected
		var start_angle := -PI + i * segment
		var end_angle := start_angle + segment
		var alpha := 1.0 if is_selected else 0.55
		var col := Color(entry.color.r, entry.color.g, entry.color.b, alpha)
		var points: PackedVector2Array = []
		points.append(center + Vector2.from_angle(start_angle) * INNER_RADIUS)
		for j in ARC_POINTS + 1:
			var a := start_angle + (end_angle - start_angle) * j / ARC_POINTS
			points.append(center + Vector2.from_angle(a) * RADIUS)
		points.append(center + Vector2.from_angle(end_angle) * INNER_RADIUS)
		draw_colored_polygon(points, col)
		if is_selected:
			draw_arc(center, RADIUS + 2.0, start_angle, end_angle, ARC_POINTS, Color.WHITE, 2.0)
			draw_arc(center, INNER_RADIUS - 2.0, start_angle, end_angle, ARC_POINTS, Color.WHITE, 2.0)
		var label_angle := start_angle + segment * 0.5
		var label_r := (RADIUS + INNER_RADIUS) * 0.5
		var label_pos := center + Vector2.from_angle(label_angle) * label_r
		draw_string(ThemeDB.fallback_font, label_pos - Vector2(20, 8), entry.label,
			HORIZONTAL_ALIGNMENT_CENTER, 40, 13)
	# Centre : coût de l'entrée sélectionnée
	var sel: RadialWheelEntry = entries[wheel._selected]
	draw_circle(center, INNER_RADIUS - 4.0, Color(0.08, 0.08, 0.08, 0.9))
	draw_string(ThemeDB.fallback_font, center - Vector2(16, 6),
		"%dg" % sel.cost, HORIZONTAL_ALIGNMENT_CENTER, 32, 14)
