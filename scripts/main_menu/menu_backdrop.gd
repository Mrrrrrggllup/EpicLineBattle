extends Node2D

## Fond animé du menu principal : une ligne de jeu « vivante », purement visuelle (aucune
## logique de partie, aucun réseau). Décor de ligne, portail, Nexus aux couleurs de
## l'équipe ; des monstres HAS sortent du portail et marchent vers le Nexus, deux héros
## (Tank au contact, Distance en retrait) les arrêtent. Assombri + vignettage pour que le
## menu reste lisible.

const LANE_DECOR_SCRIPT: GDScript = preload("res://scripts/game/lane_decor.gd")
const SPAWN_PORTAL_SCRIPT: GDScript = preload("res://scripts/game/spawn_portal.gd")
const VIGNETTE_SHADER: Shader = preload("res://shaders/menu_vignette.gdshader")
const CASTLE_TEX: Texture2D = preload("res://assets/third_party/stone_castle/48x80 Side Scroller TD Stone Castle.png")
const TEAM_FLAG_SHADER: Shader = preload("res://shaders/team_flag.gdshader")

const SCREEN := Vector2(1280.0, 720.0)
const LANE := Rect2(0.0, 96.0, 1280.0, 528.0)
const SPAWN_X: float = 90.0
const BASE_X: float = 1190.0
const SPAWN_INTERVAL: float = 1.5
const MONSTER_HP: int = 3
const MONSTER_SCALE: float = 3.0
const HERO_SCALE: float = 4.0
const DIM := Color(0.62, 0.62, 0.68)  # assombrissement général
## Planches HAS des monstres qui défilent (neutres + quelques monstres envoyables)
const MONSTER_SHEETS: Array[String] = [
	"necropolis/skeleton/sprite_sheet_skeleton", "necropolis/zombie/sprite_sheet_zombie",
	"stronghold/goblin/sprite_sheet_goblin", "necropolis/spider/sprite_sheet_spider",
	"dark bastion/imp/sprite_sheet_imp", "stronghold/troll/sprite_sheet_troll",
	"stronghold/wolf rider/sprite_sheet_wolf_rider", "wizards/gremlin/sprite_sheet_gremlin",
]

var _mid_y: float
var _portal: Node2D
var _monsters: Array[Dictionary] = []  # {sprite, hp, speed, state}
var _heroes: Array[Dictionary] = []    # {sprite, range, cooldown, timer}
var _spawn_timer: float = 0.4
var _frames_cache: Dictionary = {}     # chemin -> SpriteFrames
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_mid_y = LANE.position.y + LANE.size.y * 0.5
	var decor: Node2D = LANE_DECOR_SCRIPT.new()
	decor.set("rect", LANE)
	decor.set("team_id", 0)
	decor.set("spawn_x", SPAWN_X)
	decor.set("base_x", BASE_X)
	add_child(decor)
	_portal = SPAWN_PORTAL_SCRIPT.new()
	_portal.position = Vector2(SPAWN_X, _mid_y)
	add_child(_portal)
	_build_castle()
	var tank: HeroArchetype = load("res://resources/heroes/hero_tank.tres")
	var ranged: HeroArchetype = load("res://resources/heroes/hero_ranged.tres")
	_add_hero(tank, Vector2(880.0, _mid_y + 6.0), 70.0, 0.85)
	_add_hero(ranged, Vector2(1010.0, _mid_y - 46.0), 260.0, 0.7)
	var dim := CanvasModulate.new()
	dim.color = DIM
	add_child(dim)
	var vignette := ColorRect.new()
	vignette.size = SCREEN
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	vignette.material = mat
	add_child(vignette)
	get_viewport().size_changed.connect(_fit_to_window)
	_fit_to_window()

## Couvre toute la fenêtre (plein écran, fenêtre redimensionnée) : la scène est pensée en
## 1280×720, agrandie pour remplir l'écran et recentrée (les bords en trop sont rognés).
func _fit_to_window() -> void:
	var vp := get_viewport_rect().size
	var s := maxf(vp.x / SCREEN.x, vp.y / SCREEN.y)
	scale = Vector2(s, s)
	position = (vp - SCREEN * s) * 0.5

func _process(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL * _rng.randf_range(0.7, 1.3)
		_spawn_monster()
	_update_monsters(delta)
	_update_heroes(delta)

# --- Construction ---

## loop_attack : les monstres frappent en boucle au contact ; les héros donnent un coup
## (animation unique) puis reviennent au repos.
func _frames(sheet_path: String, loop_attack: bool) -> SpriteFrames:
	var key := sheet_path + ("|loop" if loop_attack else "")
	if not _frames_cache.has(key):
		var looping: Array = [&"idle", &"walk"]
		if loop_attack:
			looping.append(&"attack")
		_frames_cache[key] = SheetFrames.build(load(sheet_path), 16, SheetFrames.HAS_ROWS,
			{&"idle": 6.0, &"walk": 8.0, &"attack": 12.0, &"hurt": 12.0, &"death": 9.0}, looping)
	return _frames_cache[key]

func _build_castle() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"idle")
	frames.set_animation_speed(&"idle", 6.0)
	for i in 4:  # drapeau qui flotte (4 images 48×80, cf. base.gd)
		var atlas := AtlasTexture.new()
		atlas.atlas = CASTLE_TEX
		atlas.region = Rect2(i * 48, 0, 48, 80)
		frames.add_frame(&"idle", atlas)
	var castle := AnimatedSprite2D.new()
	castle.sprite_frames = frames
	castle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	castle.scale = Vector2.ONE * 2.5
	castle.position = Vector2(BASE_X, _mid_y - 70.0)
	var mat := ShaderMaterial.new()
	mat.shader = TEAM_FLAG_SHADER
	mat.set_shader_parameter("team_color", TeamState.TEAM_COLORS[0])
	castle.material = mat
	add_child(castle)
	castle.play(&"idle")

func _add_hero(archetype: HeroArchetype, pos: Vector2, attack_range: float, cooldown: float) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _frames(archetype.sprite_sheet.resource_path, false)
	sprite.animation_finished.connect(func() -> void: sprite.play(&"idle"))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * HERO_SCALE
	sprite.position = pos
	sprite.flip_h = true  # face au portail
	sprite.z_index = int(pos.y)
	add_child(sprite)
	sprite.play(&"idle")
	_heroes.append({"sprite": sprite, "range": attack_range, "cooldown": cooldown,
		"timer": _rng.randf_range(0.0, cooldown)})

func _spawn_monster() -> void:
	var base: String = MONSTER_SHEETS[_rng.randi() % MONSTER_SHEETS.size()]
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _frames(WaveUpgrades.HAS_ROOT + base + "_0_16x16.png", true)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * MONSTER_SCALE
	sprite.position = Vector2(SPAWN_X + 20.0, _mid_y + _rng.randf_range(-56.0, 56.0))
	sprite.z_index = int(sprite.position.y)
	sprite.modulate.a = 0.0
	add_child(sprite)
	sprite.play(&"walk")
	create_tween().tween_property(sprite, "modulate:a", 1.0, 0.4)  # sort du portail
	_portal.call("pulse")
	_monsters.append({"sprite": sprite, "hp": MONSTER_HP, "speed": _rng.randf_range(45.0, 70.0),
		"state": &"walk"})

# --- Faux combat ---

func _update_monsters(delta: float) -> void:
	for m in _monsters.duplicate():
		var sprite: AnimatedSprite2D = m["sprite"]
		if m["state"] == &"dead":
			continue
		# Bloqué par un héros au contact : il l'attaque sur place
		var blocked := false
		for h in _heroes:
			var hs: AnimatedSprite2D = h["sprite"]
			if absf(hs.position.y - sprite.position.y) < 50.0 \
					and hs.position.x - sprite.position.x > 0.0 and hs.position.x - sprite.position.x < 52.0:
				blocked = true
		if blocked:
			if sprite.animation != &"attack":
				sprite.play(&"attack")
		else:
			if sprite.animation == &"attack":
				sprite.play(&"walk")
			sprite.position.x += m["speed"] * delta
		if sprite.position.x >= BASE_X - 40.0:  # atteint le Nexus : disparaît
			m["state"] = &"dead"
			_monsters.erase(m)
			var t := create_tween()
			t.tween_property(sprite, "modulate:a", 0.0, 0.4)
			t.tween_callback(sprite.queue_free)

func _update_heroes(delta: float) -> void:
	for h in _heroes:
		var hs: AnimatedSprite2D = h["sprite"]
		h["timer"] -= delta
		var target: Dictionary = {}
		var best := INF
		for m in _monsters:
			var d: float = (m["sprite"] as Node2D).position.distance_to(hs.position)
			if m["state"] != &"dead" and d <= h["range"] and d < best:
				best = d
				target = m
		if target.is_empty():
			continue  # retour au repos à la fin du coup (animation_finished)
		if h["timer"] <= 0.0:
			h["timer"] = h["cooldown"]
			hs.play(&"attack")
			hs.frame = 0
			_hit(target)

func _hit(m: Dictionary) -> void:
	var sprite: AnimatedSprite2D = m["sprite"]
	m["hp"] -= 1
	var flash := create_tween()
	flash.tween_property(sprite, "modulate", Color(1.6, 0.6, 0.6), 0.06)
	flash.tween_property(sprite, "modulate", Color.WHITE, 0.12)
	if m["hp"] > 0:
		return
	m["state"] = &"dead"
	_monsters.erase(m)
	sprite.play(&"death")
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_property(sprite, "modulate:a", 0.0, 0.4)
	t.tween_callback(sprite.queue_free)
