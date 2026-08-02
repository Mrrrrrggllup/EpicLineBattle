extends Control

const MINIMAP_SIZE: Vector2 = Vector2(280.0, 80.0)

var player_id: int = 0

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, MINIMAP_SIZE), Color(0.05, 0.05, 0.05, 0.85))
	draw_rect(Rect2(Vector2.ZERO, MINIMAP_SIZE), Color(0.4, 0.4, 0.4, 1.0), false, 1.0)

	var base_mm := _to_mm(Vector2(LaneConstants.LANE_WIDTH - LaneConstants.LANE_MARGIN_BOTTOM, LaneConstants.LANE_HEIGHT / 2.0))
	draw_rect(Rect2(base_mm - Vector2(4, 4), Vector2(8, 8)), Color(1.0, 0.9, 0.1, 1.0))

	var spawn_mm := _to_mm(Vector2(LaneConstants.LANE_MARGIN_TOP, LaneConstants.LANE_HEIGHT / 2.0))
	draw_line(spawn_mm - Vector2(0, 4), spawn_mm + Vector2(0, 4), Color(0.4, 0.4, 0.9, 0.6), 1.0)

	for enemy in get_tree().get_nodes_in_group("lane_enemies_" + str(player_id)):
		if is_instance_valid(enemy):
			draw_rect(Rect2(_to_mm(enemy.global_position) - Vector2(2, 2), Vector2(4, 4)), Color(0.9, 0.2, 0.2, 1.0))

	for unit in get_tree().get_nodes_in_group("lane_units_" + str(player_id)):
		if is_instance_valid(unit):
			draw_rect(Rect2(_to_mm(unit.global_position) - Vector2(2, 2), Vector2(4, 4)), Color(0.2, 0.9, 0.5, 1.0))

	var hero := get_tree().get_first_node_in_group("hero_" + str(player_id))
	if hero and is_instance_valid(hero):
		var hp := _to_mm(hero.global_position)
		draw_rect(Rect2(hp - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 1.0, 1.0, 1.0))
		if hero.has_node("Camera2D"):
			var cam: Camera2D = hero.get_node("Camera2D")
			var vp_rect := cam.get_viewport().get_visible_rect()
			var world_size := vp_rect.size / cam.zoom
			var world_tl := cam.get_screen_center_position() - world_size / 2.0
			var mm_tl := _to_mm(world_tl)
			var mm_size := world_size * Vector2(MINIMAP_SIZE.x / LaneConstants.LANE_WIDTH, MINIMAP_SIZE.y / LaneConstants.LANE_HEIGHT)
			var clipped := Rect2(mm_tl, mm_size).intersection(Rect2(Vector2.ZERO, MINIMAP_SIZE))
			if clipped.has_area():
				draw_rect(clipped, Color(1.0, 1.0, 1.0, 0.15), false, 1.0)

func _to_mm(world_pos: Vector2) -> Vector2:
	return Vector2(world_pos.x / LaneConstants.LANE_WIDTH, world_pos.y / LaneConstants.LANE_HEIGHT) * MINIMAP_SIZE
