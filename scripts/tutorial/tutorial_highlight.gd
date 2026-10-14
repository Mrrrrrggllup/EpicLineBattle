extends Control

## Didacticiel : met en valeur un élément de l'écran — reste de l'écran assombri, cadre
## doré clignotant et grosse flèche qui le désigne depuis l'extérieur (sous l'élément
## s'il est en haut de l'écran, au-dessus sinon).

var target: Rect2 = Rect2():
	set(v):
		target = v
		queue_redraw()

const COLOR := Color(1.0, 0.8, 0.25)
const OUTLINE := Color(0.25, 0.12, 0.02)
const DIM := Color(0.0, 0.0, 0.0, 0.4)
const HEAD_W: float = 26.0  # demi-largeur de la pointe
const HEAD_H: float = 30.0
const SHAFT_W: float = 10.0  # demi-largeur du corps
const SHAFT_H: float = 26.0
const GAP: float = 10.0  # entre le cadre et la pointe

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not target.has_area():
		return
	var t := Time.get_ticks_msec() * 0.001
	var pulse := 0.55 + 0.45 * sin(t * 6.0)
	var r := target.grow(6.0)
	_draw_dim(r)
	draw_rect(r.grow(2.0 * pulse), Color(COLOR, 0.45 + 0.55 * pulse), false, 4.0)
	# Flèche dirigée vers la cible : posée sous elle (pointe en haut) si elle est en haut
	# de l'écran, au-dessus (pointe en bas) sinon
	var below := r.get_center().y < size.y * 0.5
	var dir := 1.0 if below else -1.0  # sens pointe → queue
	var bob := 7.0 * (0.5 + 0.5 * sin(t * 5.0))
	var x := clampf(r.get_center().x, HEAD_W + 8.0, size.x - HEAD_W - 8.0)
	var tip := Vector2(x, (r.end.y if below else r.position.y) + dir * (GAP + bob))
	var neck := tip.y + dir * HEAD_H
	var tail := neck + dir * SHAFT_H
	var pts := PackedVector2Array([
		tip,
		Vector2(x + HEAD_W, neck), Vector2(x + SHAFT_W, neck),
		Vector2(x + SHAFT_W, tail), Vector2(x - SHAFT_W, tail),
		Vector2(x - SHAFT_W, neck), Vector2(x - HEAD_W, neck),
	])
	# Ombre portée, corps, contour sombre
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(3.0, 4.0))
	draw_colored_polygon(shadow, Color(0.0, 0.0, 0.0, 0.45))
	draw_colored_polygon(pts, COLOR)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, OUTLINE, 4.0)
	# Reflet clair sur le corps
	draw_line(Vector2(x - SHAFT_W * 0.4, neck + dir * 4.0), Vector2(x - SHAFT_W * 0.4, tail - dir * 4.0),
		Color(1.0, 0.95, 0.75), 3.0)

## Assombrit tout l'écran sauf la cible (4 bandes autour du rectangle).
func _draw_dim(r: Rect2) -> void:
	var full := Rect2(Vector2.ZERO, size)
	r = r.intersection(full)
	draw_rect(Rect2(0.0, 0.0, size.x, r.position.y), DIM)
	draw_rect(Rect2(0.0, r.end.y, size.x, size.y - r.end.y), DIM)
	draw_rect(Rect2(0.0, r.position.y, r.position.x, r.size.y), DIM)
	draw_rect(Rect2(r.end.x, r.position.y, size.x - r.end.x, r.size.y), DIM)
