extends Node

## Effets visuels vus par TOUS les PC (Phase 23 B3b) — autoload "NetFx".
## La simulation (dégâts, soins, statuts) ne tourne que chez l'hôte ; ces fonctions
## dessinent l'effet localement et, chez l'hôte en ligne, le rejouent chez les autres
## (RPC). Hors ligne : simple appel local, rien ne change.
##
## `parent` = nœud où ajouter l'effet, en pratique une TeamLine (même chemin sur tous
## les PC : /root/Match/World/LineN). Les positions sont des positions monde.

const NOVA_SCRIPT: GDScript = preload("res://scripts/fx/retribution_explosion.gd")
const ZONE_SCENE: PackedScene = preload("res://scenes/spells/zone.tscn")

## Vrai si cet appel doit être rejoué chez les autres PC.
func _broadcast() -> bool:
	return Network.is_online() and Network.is_simulation_authority()

# --- Onde circulaire (explosions, soins, impacts…) ---

func nova(parent: Node, pos: Vector2, radius: float, color: Color, duration: float = 0.25) -> void:
	spawn_nova(parent, pos, radius, color, duration)
	if _broadcast():
		_rpc_nova.rpc(parent.get_path(), pos, radius, color, duration)

## Onde locale uniquement (ex. signal "emplacement interdit" vu par le seul joueur).
func spawn_nova(parent: Node, pos: Vector2, radius: float, color: Color, duration: float = 0.25) -> void:
	var fx: Node2D = NOVA_SCRIPT.new()
	fx.set("radius", radius)
	fx.set("color", color)
	parent.add_child(fx)
	fx.global_position = pos
	var tween := fx.create_tween()
	tween.tween_property(fx, "_progress", 1.0, duration)
	tween.tween_callback(fx.queue_free)

@rpc("authority", "unreliable")
func _rpc_nova(parent_path: NodePath, pos: Vector2, radius: float, color: Color, duration: float) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		spawn_nova(parent, pos, radius, color, duration)

# --- Effet animé (planche de sprites, SpriteFx) ---

## Joué une fois à une position monde (impacts, explosions, sorts).
func sprite(parent: Node, id: StringName, pos: Vector2, scale: float = SpriteFx.DEFAULT_SCALE,
		rotation: float = 0.0) -> void:
	SpriteFx.play(parent, id, pos, scale, rotation)
	if _broadcast():
		_rpc_sprite.rpc(parent.get_path(), id, pos, scale, rotation)

@rpc("authority", "unreliable")
func _rpc_sprite(parent_path: NodePath, id: StringName, pos: Vector2, scale: float, rotation: float) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		SpriteFx.play(parent, id, pos, scale, rotation)

## Joué une fois, attaché à un nœud (buff sur un héros qui se déplace).
func sprite_on(node: Node, id: StringName, offset: Vector2 = Vector2.ZERO,
		scale: float = SpriteFx.DEFAULT_SCALE) -> void:
	SpriteFx.play_on(node, id, offset, scale)
	if _broadcast():
		_rpc_sprite_on.rpc(node.get_path(), id, offset, scale)

@rpc("authority", "unreliable")
func _rpc_sprite_on(node_path: NodePath, id: StringName, offset: Vector2, scale: float) -> void:
	var node := get_node_or_null(node_path)
	if node:
		SpriteFx.play_on(node, id, offset, scale)

# --- Trait qui s'estompe (Drain de Vie, tirs de tour) ---

func line(parent: Node, from: Vector2, to: Vector2, color: Color, width: float, fade: float) -> void:
	_spawn_line(parent, from, to, color, width, fade)
	if _broadcast():
		_rpc_line.rpc(parent.get_path(), from, to, color, width, fade)

func _spawn_line(parent: Node, from: Vector2, to: Vector2, color: Color, width: float, fade: float) -> void:
	var l := Line2D.new()
	l.width = width
	l.default_color = color
	l.add_point(from)
	l.add_point(to)
	parent.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "modulate:a", 0.0, fade)
	t.tween_callback(l.queue_free)

@rpc("authority", "unreliable")
func _rpc_line(parent_path: NodePath, from: Vector2, to: Vector2, color: Color, width: float, fade: float) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		_spawn_line(parent, from, to, color, width, fade)

# --- Projectile cosmétique (auto-attaque à distance) : de `from` à `to` en `duration` ---

func projectile(parent: Node, from: Vector2, to: Vector2, color: Color, duration: float,
		radius: float = 3.5) -> void:
	_spawn_projectile(parent, from, to, color, duration, radius)
	if _broadcast():
		_rpc_projectile.rpc(parent.get_path(), from, to, color, duration, radius)

func _spawn_projectile(parent: Node, from: Vector2, to: Vector2, color: Color, duration: float,
		radius: float = 3.5) -> void:
	var p := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 8:
		points.append(Vector2.from_angle(TAU * i / 8.0) * radius)
	p.polygon = points
	p.color = color
	p.position = from
	parent.add_child(p)
	var t := p.create_tween()
	t.tween_property(p, "position", to, duration)
	t.tween_callback(p.queue_free)

@rpc("authority", "unreliable")
func _rpc_projectile(parent_path: NodePath, from: Vector2, to: Vector2, color: Color, duration: float,
		radius: float) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		_spawn_projectile(parent, from, to, color, duration, radius)

# --- Éclair en chaîne ---

func chain(parent: Node, positions: PackedVector2Array, rank: int = 1) -> void:
	ChainLightning.spawn_visual(parent, positions, rank)
	if _broadcast():
		_rpc_chain.rpc(parent.get_path(), positions, rank)

@rpc("authority", "unreliable")
func _rpc_chain(parent_path: NodePath, positions: PackedVector2Array, rank: int) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		ChainLightning.spawn_visual(parent, positions, rank)

# --- Flash de couleur sur un nœud (héros, monstre) ---

func flash(node: CanvasItem, color: Color, duration: float) -> void:
	_flash(node, color, duration)
	if _broadcast():
		_rpc_flash.rpc(node.get_path(), color, duration)

func _flash(node: CanvasItem, color: Color, duration: float) -> void:
	node.modulate = color
	var tween := node.create_tween()
	tween.tween_property(node, "modulate", Color.WHITE, duration)

@rpc("authority", "unreliable")
func _rpc_flash(node_path: NodePath, color: Color, duration: float) -> void:
	var node := get_node_or_null(node_path) as CanvasItem
	if node:
		_flash(node, color, duration)

# --- Zones au sol (copie visuelle, sans effet, chez les autres PC) ---

## À appeler chez l'hôte juste après avoir posé une vraie zone (ZoneFactory).
## Durée de vie déterministe : la copie disparaît d'elle-même au même moment.
func zone(z: Zone) -> void:
	if _broadcast():
		_rpc_zone.rpc(z.get_parent().get_path(), z.mode, z.global_position, z.radius,
			z.duration, z.cast_time, z.tick_interval, z.zone_color, z.fx_kind)

@rpc("authority", "reliable")
func _rpc_zone(parent_path: NodePath, mode: int, pos: Vector2, radius: float, duration: float,
		cast_time: float, tick_interval: float, color: Color, fx_kind: StringName) -> void:
	var parent := get_node_or_null(parent_path)
	if parent == null:
		return
	var z: Zone = ZONE_SCENE.instantiate()
	z.mode = mode as Zone.Mode
	z.radius = radius
	z.duration = duration
	z.cast_time = cast_time
	z.tick_interval = tick_interval
	z.zone_color = color
	z.fx_kind = fx_kind
	z.global_position = pos
	parent.add_child(z)  # pas de on_tick : purement visuel

# --- Muraille (ulti Fortify) : posée à l'identique chez tous ---

## radius = distance devant la base (mur droit sur toute la hauteur de la ligne).
func wall(parent: Node, pos: Vector2, radius: float, duration: float) -> void:
	_spawn_wall(parent, pos, radius, duration)
	if _broadcast():
		_rpc_wall.rpc(parent.get_path(), pos, radius, duration)

func _spawn_wall(parent: Node, pos: Vector2, radius: float, duration: float) -> void:
	var w := Wall.new()
	w.radius = radius
	w.duration = duration
	w.global_position = pos
	parent.add_child(w)

@rpc("authority", "reliable")
func _rpc_wall(parent_path: NodePath, pos: Vector2, radius: float, duration: float) -> void:
	var parent := get_node_or_null(parent_path)
	if parent:
		_spawn_wall(parent, pos, radius, duration)
