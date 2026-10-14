extends Control

# Géométrie définie dans radial_wheel.gd (partagée avec la détection des clics)
const RADIUS: float = RadialWheel.RADIUS
const INNER_RADIUS: float = RadialWheel.INNER_RADIUS
const ARC_POINTS: int = 24
const ICON_SIZE: float = 32.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # icônes pixel art nettes

func _draw() -> void:
	var wheel: RadialWheel = get_parent()
	var entries: Array = wheel._entries
	if entries.is_empty():
		return
	var font := ThemeDB.fallback_font
	var center := size / 2.0
	var n := entries.size()
	var segment := TAU / n
	for i in n:
		var entry: RadialWheelEntry = entries[i]
		var is_selected: bool = i == wheel._selected
		var start_angle := -PI + i * segment
		var end_angle := start_angle + segment
		var sendable := entry.can_send()
		var alpha := 1.0 if is_selected else 0.55
		var base_col := entry.color if sendable else entry.color.darkened(0.6)
		var col := Color(base_col, alpha)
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
		if entry.monster_id == wheel.highlight_id:
			_draw_highlight(center, start_angle, end_angle)
		var unlocked := entry.is_unlocked()
		# Recharge du stock : arc extérieur qui se remplit
		var ps := GameManager.player(entry.player_id)
		var stock := entry.get_stock()
		if unlocked and stock < MonsterRoster.get_max_stock(entry.monster_id):
			var p := ps.get_stock_progress(entry.monster_id)
			draw_arc(center, RADIUS + 6.0, start_angle, start_angle + (end_angle - start_angle) * p,
				ARC_POINTS, Color(1.0, 1.0, 1.0, 0.7), 3.0)
		# Nom + stock (ou palier requis si verrouillé)
		var label_angle := start_angle + segment * 0.5
		var label_pos := center + Vector2.from_angle(label_angle) * (RADIUS + INNER_RADIUS) * 0.5
		var text_col := Color.WHITE if sendable else Color(1.0, 1.0, 1.0, 0.5)
		if entry.icon:
			# Icône au milieu du segment, nom + stock juste en dessous
			draw_texture_rect(entry.icon, Rect2(label_pos - Vector2(ICON_SIZE * 0.5, ICON_SIZE * 0.5 + 12.0),
				Vector2(ICON_SIZE, ICON_SIZE)), false, Color.WHITE if sendable else Color(0.6, 0.6, 0.6, 0.6))
			label_pos += Vector2(0.0, 18.0)
		draw_string(font, label_pos - Vector2(30, 6), entry.label,
			HORIZONTAL_ALIGNMENT_CENTER, 60, 13, text_col)
		var sub := "%d/%d" % [stock, MonsterRoster.get_max_stock(entry.monster_id)] if unlocked \
			else "Palier T%d" % MonsterRoster.get_unlock_tier(entry.monster_id)
		draw_string(font, label_pos - Vector2(30, -10), sub,
			HORIZONTAL_ALIGNMENT_CENTER, 60, 11, text_col)
	# Centre : coût de l'entrée sélectionnée (rouge si or insuffisant)
	var sel: RadialWheelEntry = entries[wheel._selected]
	var cost := sel.get_cost()
	var affordable := GameManager.player(sel.player_id).gold >= cost
	draw_circle(center, INNER_RADIUS - 4.0, Color(0.08, 0.08, 0.08, 0.9))
	if sel.is_unlocked():
		draw_string(font, center - Vector2(20, 4), "%dg" % cost, HORIZONTAL_ALIGNMENT_CENTER, 40, 15,
			Color.WHITE if affordable else Color(1.0, 0.45, 0.45))
	else:
		draw_string(font, center - Vector2(20, 4), "T%d" % MonsterRoster.get_unlock_tier(sel.monster_id),
			HORIZONTAL_ALIGNMENT_CENTER, 40, 15, Color(0.7, 0.7, 0.7))
	# Pagination sous la roue : ◀ Page N/M ▶ (flèches cliquables, cf. radial_wheel.gd)
	if wheel.has_multiple_pages():
		var arrows: Array[Rect2] = wheel.get_page_arrow_rects()
		var mouse := get_viewport().get_mouse_position()
		for i in arrows.size():
			var r: Rect2 = arrows[i]
			var hovered: bool = PlayerInput.uses_keyboard_mouse(wheel.player_id) and r.has_point(mouse)
			draw_rect(r, Color(1.0, 1.0, 1.0, 0.35 if hovered else 0.15))
			draw_rect(r, Color(1.0, 1.0, 1.0, 0.6), false, 1.0)
			# Triangle (pas de glyphe : la police par défaut n'a pas forcément ◀ ▶)
			var c := r.get_center()
			var dir := -1.0 if i == 0 else 1.0
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(7.0 * dir, 0.0), c + Vector2(-5.0 * dir, -7.0), c + Vector2(-5.0 * dir, 7.0),
			]), Color.WHITE)
		var hint := "L1 / R1" if PlayerInput.uses_gamepad(wheel.player_id) else "molette / flèches"
		draw_string(font, center + Vector2(-90, RADIUS + 36.0), "%s  (%s)" % [wheel.get_page_label(), hint],
			HORIZONTAL_ALIGNMENT_CENTER, 180, 13)

## Didacticiel : contour doré pulsant autour du segment à choisir.
func _draw_highlight(center: Vector2, start_angle: float, end_angle: float) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var gold := Color(1.0, 0.8, 0.25, 0.6 + 0.4 * pulse)
	var outer := RADIUS + 10.0 + 3.0 * pulse
	var inner := INNER_RADIUS - 6.0
	draw_arc(center, outer, start_angle, end_angle, ARC_POINTS, gold, 5.0)
	draw_arc(center, inner, start_angle, end_angle, ARC_POINTS, gold, 4.0)
	for a in [start_angle, end_angle]:
		draw_line(center + Vector2.from_angle(a) * inner, center + Vector2.from_angle(a) * outer, gold, 4.0)
