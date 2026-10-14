class_name ZoneFactory
extends RefCounted

const ZONE_SCENE: PackedScene = preload("res://scenes/spells/zone.tscn")

static func spawn_persistent_zone(
	parent: Node, position: Vector2, radius: float, duration: float,
	tick_interval: float, target_groups: Array[StringName],
	caster_player_id: int, zone_color: Color, fx_kind: StringName, on_tick: Callable
) -> void:
	var zone: Zone = ZONE_SCENE.instantiate()
	zone.mode = Zone.Mode.PERSISTENT
	zone.radius = radius
	zone.duration = duration
	zone.tick_interval = tick_interval
	zone.target_groups = target_groups
	zone.caster_player_id = caster_player_id
	zone.zone_color = zone_color
	zone.fx_kind = fx_kind
	zone.on_tick = on_tick
	zone.global_position = position
	parent.add_child(zone)
	NetFx.zone(zone)  # copie visuelle chez les autres PC (en ligne)

static func spawn_telegraphed_zone(
	parent: Node, position: Vector2, radius: float, cast_time: float,
	target_groups: Array[StringName], caster_player_id: int, on_tick: Callable
) -> void:
	var zone: Zone = ZONE_SCENE.instantiate()
	zone.mode = Zone.Mode.TELEGRAPHED
	zone.radius = radius
	zone.cast_time = cast_time
	zone.target_groups = target_groups
	zone.caster_player_id = caster_player_id
	zone.on_tick = on_tick
	zone.global_position = position
	parent.add_child(zone)
	NetFx.zone(zone)  # copie visuelle chez les autres PC (en ligne)
