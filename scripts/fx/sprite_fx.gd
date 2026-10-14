class_name SpriteFx
extends RefCounted

## Effets visuels animés (planches de sprites, docs/ASSETS.md § Effets) :
## - Super Pixel Effects Gigapack (Will Tice / unTied Games, attribution) — 15 images/s ;
## - VFX Free Pack (CodeManu, domaine public) — 30 images/s ;
## - Shader Cylinder 64x96 (ligne cyan, 20 images/s) — givre, sphère de protection,
##   colonne de lumière, cristal du Rayon Ardent (recoloré en feu par shader).
## Seules les planches retenues sont copiées, sous des noms courts, dans
## assets/third_party/{super_pixel_effects,codemanu_vfx,shader_cylinder}/.
## Les pixels des effets sont plus fins que nos sprites (×3) : variantes « small »
## affichées ×2 par défaut. Ces fonctions dessinent en LOCAL ; pour un effet vu par tous
## les PC, passer par NetFx.sprite / NetFx.sprite_on.

const ROOT: String = "res://assets/third_party/"
const DEFAULT_SCALE: float = 2.0
const Z_INDEX: int = 10  # au-dessus des unités et du décor

## id -> [planche, taille d'une image, nombre d'images, images/s]
const LIBRARY: Dictionary = {
	&"impact_hit": ["super_pixel_effects/impact_hit.png", Vector2i(48, 48), 7, 15.0],
	&"impact_slash": ["super_pixel_effects/impact_slash.png", Vector2i(70, 25), 7, 15.0],
	&"impact_frost": ["super_pixel_effects/impact_frost.png", Vector2i(48, 48), 10, 15.0],
	&"explosion": ["super_pixel_effects/explosion.png", Vector2i(48, 48), 9, 15.0],
	&"explosion_big": ["super_pixel_effects/explosion_big.png", Vector2i(96, 96), 15, 15.0],
	&"explosion_shell": ["super_pixel_effects/explosion_shell.png", Vector2i(32, 32), 11, 15.0],
	&"fire_a": ["super_pixel_effects/fire_a.png", Vector2i(40, 64), 5, 15.0],
	&"fire_b": ["super_pixel_effects/fire_b.png", Vector2i(40, 64), 5, 15.0],
	&"lightning_burst": ["super_pixel_effects/lightning_burst.png", Vector2i(32, 32), 9, 15.0],
	&"lightning_strike": ["super_pixel_effects/lightning_strike.png", Vector2i(64, 64), 7, 15.0],
	&"heal": ["super_pixel_effects/heal.png", Vector2i(64, 64), 16, 15.0],
	&"defense_up": ["super_pixel_effects/defense_up.png", Vector2i(64, 64), 18, 15.0],
	&"attack_up": ["super_pixel_effects/attack_up.png", Vector2i(64, 64), 18, 15.0],
	&"haste": ["super_pixel_effects/haste.png", Vector2i(64, 64), 29, 15.0],
	&"absorb": ["super_pixel_effects/absorb.png", Vector2i(64, 64), 31, 15.0],
	&"stun_stars": ["super_pixel_effects/stun_stars.png", Vector2i(48, 48), 24, 15.0],
	&"frost_sparkle": ["super_pixel_effects/frost_sparkle.png", Vector2i(32, 32), 14, 15.0],
	&"coins": ["super_pixel_effects/coins.png", Vector2i(64, 64), 31, 15.0],
	&"hearts": ["super_pixel_effects/hearts.png", Vector2i(64, 64), 23, 15.0],
	&"light_burst": ["super_pixel_effects/light_burst.png", Vector2i(128, 72), 9, 15.0],
	&"warp": ["super_pixel_effects/warp.png", Vector2i(48, 48), 10, 15.0],
	&"alert": ["super_pixel_effects/alert.png", Vector2i(40, 40), 14, 15.0],
	&"smoke": ["super_pixel_effects/smoke.png", Vector2i(32, 32), 10, 15.0],
	&"skull_smoke": ["super_pixel_effects/skull_smoke.png", Vector2i(32, 32), 12, 15.0],
	&"shield_electric": ["codemanu_vfx/shield_electric.png", Vector2i(265, 265), 30, 30.0],
	&"fireball_core": ["codemanu_vfx/fireball_core.png", Vector2i(173, 193), 30, 30.0],
	# Shader Cylinder 64x96 (1re ligne, numéros d'image effacés, 20 images/s) ; 5e valeur
	# = palette imposée par le shader color_ramp (le pack fait tourner ses couleurs)
	&"ray_crystal": ["shader_cylinder/ray_crystal.png", Vector2i(64, 96), 40, 20.0, &"fire"],
	&"light_column": ["shader_cylinder/light_column.png", Vector2i(64, 96), 40, 45.0, &"holy"],
	&"ice_burst_a": ["shader_cylinder/ice_burst_a.png", Vector2i(64, 96), 40, 20.0, &"ice"],
	&"ice_burst_b": ["shader_cylinder/ice_burst_b.png", Vector2i(64, 96), 40, 20.0, &"ice"],
	&"ice_burst_c": ["shader_cylinder/ice_burst_c.png", Vector2i(64, 96), 40, 20.0, &"ice"],
	&"ward_sphere": ["shader_cylinder/ward_sphere.png", Vector2i(64, 96), 48, 20.0, &"holy"],
}

static var _frames_cache: Dictionary = {}
## Opacité par défaut de certains effets (trop couvrants à 100 %)
const ALPHA: Dictionary = {&"light_column": 0.35}
## Effets « au sol » (givre) : dessinés sous les unités — calque « GroundFx » de la ligne
## quand il existe — comme les flammes du Puits de feu.
const GROUND: Array[StringName] = [&"frost_sparkle", &"impact_frost"]

const COLOR_RAMP_SHADER: Shader = preload("res://shaders/color_ramp.gdshader")
## Palettes du shader color_ramp : [sombre, moyen, clair, cœur]
const RAMPS: Dictionary = {
	&"fire": [Color(0.55, 0.07, 0.02), Color(0.95, 0.3, 0.04), Color(1.0, 0.55, 0.1), Color(1.0, 0.86, 0.42)],
	&"ice": [Color(0.08, 0.2, 0.5), Color(0.25, 0.58, 0.95), Color(0.62, 0.9, 1.0), Color(0.96, 1.0, 1.0)],
	&"holy": [Color(0.55, 0.36, 0.06), Color(0.95, 0.72, 0.22), Color(1.0, 0.92, 0.58), Color(1.0, 1.0, 0.94)],
}
static var _ramp_materials: Dictionary = {}

static func ramp_material(ramp: StringName) -> ShaderMaterial:
	if not _ramp_materials.has(ramp):
		var m := ShaderMaterial.new()
		m.shader = COLOR_RAMP_SHADER
		var colors: Array = RAMPS[ramp]
		m.set_shader_parameter("dark", colors[0])
		m.set_shader_parameter("mid", colors[1])
		m.set_shader_parameter("light", colors[2])
		m.set_shader_parameter("core", colors[3])
		_ramp_materials[ramp] = m
	return _ramp_materials[ramp]

## Socles sous les personnages (Foozle « Character underlay », 18×7) : bleu = équipe 1,
## rouge = équipe 2 et monstres (toujours hostiles à la ligne qu'ils parcourent).
const UNDERLAY_FRIENDLY: Texture2D = preload("res://assets/third_party/foozle_ui/Character underlay/Character underlay Friendly.png")
const UNDERLAY_ENEMY: Texture2D = preload("res://assets/third_party/foozle_ui/Character underlay/Character underlay Enemy.png")

static func make_underlay(blue: bool, scale: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = UNDERLAY_FRIENDLY if blue else UNDERLAY_ENEMY
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2.ONE * scale
	# Dessiné sous le personnage : à placer en premier enfant (move_child(…, 0)) ; pas de
	# z_index négatif, il passerait sous les tuiles du décor
	s.modulate.a = 0.85
	return s

## Animation d'un effet (planche en grille, de gauche à droite puis de haut en bas).
## crop_top < 1 : ne garde que le haut de chaque image (ex. pointes des flammes).
static func frames(id: StringName, looping: bool, crop_top: float = 1.0) -> SpriteFrames:
	var key := "%s|%s|%s" % [id, looping, crop_top]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var data: Array = LIBRARY[id]
	var tex: Texture2D = load(ROOT + data[0])
	var size: Vector2i = data[1]
	var columns := maxi(tex.get_width() / size.x, 1)
	var sf := SpriteFrames.new()
	sf.set_animation_loop(&"default", looping)
	sf.set_animation_speed(&"default", data[3])
	for i in int(data[2]):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2((i % columns) * size.x, (i / columns) * size.y, size.x,
			roundf(size.y * crop_top))
		sf.add_frame(&"default", atlas)
	_frames_cache[key] = sf
	return sf

static func _make(id: StringName, looping: bool, scale: float, crop_top: float = 1.0) -> AnimatedSprite2D:
	var ground := GROUND.has(id)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(id, looping, crop_top)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.scale = Vector2.ONE * scale
	s.z_index = 0 if ground else Z_INDEX
	var data: Array = LIBRARY[id]
	if data.size() > 4:
		s.material = ramp_material(data[4])
	s.modulate.a = ALPHA.get(id, 1.0)
	return s

## Effet joué une fois à une position monde, puis supprimé.
static func play(parent: Node, id: StringName, pos: Vector2, scale: float = DEFAULT_SCALE,
		rotation: float = 0.0) -> AnimatedSprite2D:
	if parent == null or not LIBRARY.has(id):
		return null
	var s := _make(id, false, scale)
	s.rotation = rotation
	if GROUND.has(id) and parent.has_node(^"GroundFx"):
		parent = parent.get_node(^"GroundFx")
	parent.add_child(s)
	s.global_position = pos
	s.animation_finished.connect(s.queue_free)
	s.play()
	return s

## Effet joué une fois, attaché à un nœud (suit un héros qui bouge), puis supprimé.
static func play_on(node: Node, id: StringName, offset: Vector2 = Vector2.ZERO,
		scale: float = DEFAULT_SCALE) -> AnimatedSprite2D:
	if node == null or not LIBRARY.has(id):
		return null
	var s := _make(id, false, scale)
	s.position = offset
	node.add_child(s)
	s.animation_finished.connect(s.queue_free)
	s.play()
	return s

## Effet en boucle (statut, zone) : c'est à l'appelant de le supprimer / cacher.
static func make_loop(id: StringName, scale: float = DEFAULT_SCALE, crop_top: float = 1.0) -> AnimatedSprite2D:
	var s := _make(id, true, scale, crop_top)
	s.play()
	return s
