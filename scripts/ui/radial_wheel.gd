class_name RadialWheel
extends CanvasLayer

## Roue d'envoi de monstres, à PAGES (MonsterRoster.PAGE_SIZE monstres par page).
## Joueur 0 (souris) : Tab ouvre/ferme (lane.gd) ; clic gauche sur un segment = 1 envoi,
## clic droit = max, la roue reste ouverte ; molette ou flèches ◀ ▶ = page ;
## clic hors de la roue ou Échap = fermer.
## Joueur 1 (manette) : LT maintenu ; L1 / R1 = page (l'ulti R1 est bloqué roue ouverte).

signal mouse_spawn_pressed(is_max: bool)

# Géométrie partagée avec radial_wheel_control.gd (dessin)
const RADIUS: float = 130.0
const INNER_RADIUS: float = 42.0
const ARROW_SIZE := Vector2(34.0, 28.0)
const ARROW_OFFSET_X: float = 100.0  # distance horizontale des flèches au centre
const ARROW_OFFSET_Y: float = RADIUS + 30.0

var player_id: int = 0
var _pages: Array = []      # Array de pages, chaque page = Array de RadialWheelEntry
var _page: int = 0
var _entries: Array = []    # page courante (lue par radial_wheel_control.gd)
var _selected: int = 0
var _last_aim: Vector2 = Vector2.RIGHT
## Didacticiel : entrée mise en valeur (contour doré pulsant), et page affichée à
## l'ouverture ; vide = aucune.
var highlight_id: StringName = &""

@onready var _wheel: Control = $WheelControl

func _ready() -> void:
	visible = false
	layer = 10

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if PlayerInput.uses_keyboard_mouse(player_id) and event is InputEventKey and event.pressed \
			and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if PlayerInput.uses_keyboard_mouse(player_id) and event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		if not event.pressed:
			return
		var pos := get_viewport().get_mouse_position()
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var arrows := get_page_arrow_rects()
				if has_multiple_pages() and arrows[0].has_point(pos):
					_change_page(-1)
				elif has_multiple_pages() and arrows[1].has_point(pos):
					_change_page(1)
				elif _is_on_ring(pos):
					mouse_spawn_pressed.emit(false)
				elif _center().distance_to(pos) > RADIUS + 40.0:
					close()  # clic en dehors de la roue
			MOUSE_BUTTON_RIGHT:
				if _is_on_ring(pos):
					mouse_spawn_pressed.emit(true)
			MOUSE_BUTTON_WHEEL_UP:
				_change_page(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_change_page(1)
	elif PlayerInput.uses_gamepad(player_id) and event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_change_page(-1)
			get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_change_page(1)
			get_viewport().set_input_as_handled()

func open(pages: Array) -> void:
	_pages = pages
	_page = clampi(_page, 0, maxi(_pages.size() - 1, 0))  # garde la dernière page vue
	if highlight_id != &"":
		for i in _pages.size():
			for entry: RadialWheelEntry in _pages[i]:
				if entry.monster_id == highlight_id:
					_page = i
	_show_page()
	_last_aim = Vector2.RIGHT
	visible = true

func close() -> void:
	visible = false

func get_selected() -> RadialWheelEntry:
	if _entries.is_empty():
		return null
	return _entries[_selected]

func get_page_label() -> String:
	return "Page %d/%d" % [_page + 1, maxi(_pages.size(), 1)]

func has_multiple_pages() -> bool:
	return _pages.size() > 1

func _center() -> Vector2:
	return get_viewport().get_visible_rect().size / 2.0

## La souris est-elle sur l'anneau des segments (hors trou central) ?
func _is_on_ring(pos: Vector2) -> bool:
	var d := _center().distance_to(pos)
	return d >= INNER_RADIUS - 4.0 and d <= RADIUS + 25.0

## [flèche page précédente, flèche page suivante], en coordonnées viewport.
func get_page_arrow_rects() -> Array[Rect2]:
	var c := _center()
	var left := Rect2(c + Vector2(-ARROW_OFFSET_X - ARROW_SIZE.x, ARROW_OFFSET_Y - ARROW_SIZE.y * 0.5), ARROW_SIZE)
	var right := Rect2(c + Vector2(ARROW_OFFSET_X, ARROW_OFFSET_Y - ARROW_SIZE.y * 0.5), ARROW_SIZE)
	var rects: Array[Rect2] = [left, right]
	return rects

func _change_page(step: int) -> void:
	if _pages.size() <= 1:
		return
	_page = posmod(_page + step, _pages.size())
	_show_page()

func _show_page() -> void:
	_entries = _pages[_page] if not _pages.is_empty() else []
	_selected = clampi(_selected, 0, maxi(_entries.size() - 1, 0))
	_wheel.queue_redraw()

func _process(_delta: float) -> void:
	if not visible or _entries.is_empty():
		return
	var center := get_viewport().get_visible_rect().size / 2.0
	var new_index := _selected
	if PlayerInput.uses_keyboard_mouse(player_id):
		var mouse := get_viewport().get_mouse_position()
		if _is_on_ring(mouse):
			new_index = _angle_to_index((mouse - center).angle())
	else:
		var aim := Input.get_vector("p2_aim_left", "p2_aim_right", "p2_aim_up", "p2_aim_down")
		if aim.length_squared() > 0.09:
			_last_aim = aim
		new_index = _angle_to_index(_last_aim.angle())
	_selected = new_index
	# Redessin continu : stock, recharge et or évoluent pendant que la roue est ouverte
	_wheel.queue_redraw()

## fposmod (flottants) et pas posmod (entiers en Godot 4) : avec posmod l'angle était
## tronqué au radian → frontières imprécises et dernier segment inatteignable.
func _angle_to_index(angle: float) -> int:
	var segment := TAU / _entries.size()
	return int(fposmod(angle + PI, TAU) / segment) % _entries.size()
