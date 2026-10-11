extends Control

## Minimap à une rangée par ligne d'équipe (Phase 22) : ligne adverse en haut, la
## sienne en bas. Monstres de vague en rouge, monstres envoyés en vert, son héros en
## blanc, héros alliés en bleu, héros adverses en orange, rectangle de la caméra.

const ROW_SIZE: Vector2 = Vector2(280.0, 74.0)
const ROW_GAP: float = 6.0

var player_id: int = 0
var camera: Camera2D = null

func _draw() -> void:
	var my_team := GameManager.team_of(player_id).team_id
	var own: TeamLine = null
	var enemy: TeamLine = null
	for t in GameManager.active_teams():
		var line := get_tree().get_first_node_in_group("line_%d" % t.team_id) as TeamLine
		if line == null:
			continue
		if t.team_id == my_team:
			own = line
		else:
			enemy = line
	var rows: Array[TeamLine] = []
	if enemy:
		rows.append(enemy)
	if own:
		rows.append(own)
	# Aligné en bas : une seule rangée en solo, deux avec une équipe adverse
	var y := (2 - rows.size()) * (ROW_SIZE.y + ROW_GAP)
	for line in rows:
		_draw_row(line, Vector2(0.0, y), line == own)
		y += ROW_SIZE.y + ROW_GAP

func _draw_row(line: TeamLine, offset: Vector2, is_own: bool) -> void:
	var rect := Rect2(offset, ROW_SIZE)
	draw_rect(rect, Color(0.05, 0.05, 0.05, 0.85))
	draw_rect(rect, Color(0.55, 0.55, 0.55, 1.0) if is_own else Color(0.6, 0.3, 0.3, 1.0), false, 1.0)
	var lane_size := Vector2(LaneConstants.LANE_WIDTH, LaneConstants.LANE_HEIGHT)
	var to_mm := func(world_pos: Vector2) -> Vector2:
		return offset + (world_pos - line.origin) / lane_size * ROW_SIZE
	# Base + point d'apparition
	var base_mm: Vector2 = to_mm.call(line.base.global_position)
	draw_rect(Rect2(base_mm - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.9, 0.1, 1.0))
	var spawn_mm: Vector2 = to_mm.call(line.spawn_point.global_position)
	draw_line(spawn_mm - Vector2(0, 4), spawn_mm + Vector2(0, 4), Color(0.4, 0.4, 0.9, 0.6), 1.0)
	# Monstres
	for enemy in get_tree().get_nodes_in_group("line_enemies_%d" % line.team_id):
		if is_instance_valid(enemy):
			draw_rect(Rect2(to_mm.call(enemy.global_position) - Vector2(2, 2), Vector2(4, 4)), Color(0.9, 0.2, 0.2, 1.0))
	for unit in get_tree().get_nodes_in_group("line_units_%d" % line.team_id):
		if is_instance_valid(unit):
			draw_rect(Rect2(to_mm.call(unit.global_position) - Vector2(2, 2), Vector2(4, 4)), Color(0.2, 0.9, 0.5, 1.0))
	# Héros
	for hero in get_tree().get_nodes_in_group("heroes_team_%d" % line.team_id):
		if not is_instance_valid(hero) or hero.is_dead:
			continue
		var col := Color(1.0, 0.55, 0.15)  # adverse
		if hero.player_id == player_id:
			col = Color.WHITE
		elif is_own:
			col = Color(0.4, 0.7, 1.0)  # allié
		draw_rect(Rect2(to_mm.call(hero.global_position) - Vector2(3, 3), Vector2(6, 6)), col)
	# Rectangle de la caméra, si elle regarde cette ligne
	if camera and line.get_rect().grow(400.0).has_point(camera.get_screen_center_position()):
		var world_size := camera.get_viewport_rect().size / camera.zoom
		var world_tl := camera.get_screen_center_position() - world_size / 2.0
		var mm_tl: Vector2 = to_mm.call(world_tl)
		var mm_size := world_size / lane_size * ROW_SIZE
		var clipped := Rect2(mm_tl, mm_size).intersection(rect)
		if clipped.has_area():
			draw_rect(clipped, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)
