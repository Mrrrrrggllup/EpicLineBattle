extends Node2D

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D

var _hero: Node = null
var _hero_visual: ColorRect = null
var _is_attacking := false
var _hurt_timer := 0.0
var _last_flip := false

const HURT_LOCK := 0.3
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
## Contour à la couleur de l'équipe : 4 silhouettes décalées d'1 texel derrière le sprite
var _outlines: Array[AnimatedSprite2D] = []
const ANIM_FPS: Dictionary = {
	&"idle": 8.0, &"run": 10.0, &"attack": 12.0, &"hurt": 14.0, &"death": 8.0
}

func _ready() -> void:
	_hero = get_parent()
	_hero_visual = _hero.get_node("Visual") as ColorRect
	_anim.animation_finished.connect(_on_anim_finished)
	_hero.archetype_loaded.connect(_on_archetype_loaded)
	if _hero.archetype != null:
		_on_archetype_loaded(_hero.archetype)
	_hero.hero_attacked.connect(_on_hero_attacked)
	_hero.hero_took_damage.connect(_on_hero_took_damage)

func _on_archetype_loaded(arch: HeroArchetype) -> void:
	if arch == null:
		return
	if arch.sprite_sheet:
		_load_sheet(arch)
		return
	var textures: Dictionary = {
		&"idle":   arch.sprite_idle,
		&"run":    arch.sprite_run,
		&"attack": arch.sprite_attack,
		&"hurt":   arch.sprite_hurt,
		&"death":  arch.sprite_death,
	}
	var fw: int = arch.sprite_frame_width if arch.sprite_frame_width > 0 else 96
	var fh: int = arch.sprite_frame_height if arch.sprite_frame_height > 0 else 96

	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_name: StringName in textures:
		var tex: Texture2D = textures[anim_name]
		if tex == null:
			continue
		var count := tex.get_width() / fw
		frames.add_animation(anim_name)
		frames.set_animation_loop(anim_name, anim_name == &"idle" or anim_name == &"run")
		frames.set_animation_speed(anim_name, ANIM_FPS.get(anim_name, 8.0))
		for i in count:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * fw, 0, fw, fh)
			frames.add_frame(anim_name, atlas)
	_anim.sprite_frames = frames
	var s := arch.sprite_scale if arch.sprite_scale > 0.0 else 1.0
	_anim.scale = Vector2(s, s)
	_anim.play(&"idle")

## Planche HAS : lignes idle / marche / attaque / blessure / mort (la marche s'appelle
## "run" côté héros). Pixel art agrandi sans lissage.
func _load_sheet(arch: HeroArchetype) -> void:
	var rows: Array = [&"idle", &"run", &"attack", &"hurt", &"death"]
	_anim.sprite_frames = SheetFrames.build(arch.sprite_sheet, arch.sprite_sheet_frame, rows,
		ANIM_FPS, [&"idle", &"run"])
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var s := arch.sprite_scale if arch.sprite_scale > 0.0 else 1.0
	_anim.scale = Vector2(s, s)
	_anim.play(&"idle")

## Contour du héros (couleur de l'équipe), posé par Hero une fois son équipe connue.
func set_outline(color: Color) -> void:
	for o in _outlines:
		o.queue_free()
	_outlines.clear()
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("outline_color", color)
	for offset in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]:
		var o := AnimatedSprite2D.new()
		o.material = mat
		o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		o.set_meta(&"offset", offset)
		add_child(o)
		move_child(o, 0)  # derrière le sprite du héros
		_outlines.append(o)
	_sync_outline()

## Les silhouettes suivent l'animation, l'image, le sens et la taille du sprite.
func _sync_outline() -> void:
	for o in _outlines:
		if o.sprite_frames != _anim.sprite_frames:
			o.sprite_frames = _anim.sprite_frames
		o.scale = _anim.scale
		o.position = _anim.position + (o.get_meta(&"offset") as Vector2) * absf(_anim.scale.x)
		o.flip_h = _anim.flip_h
		o.visible = _anim.visible
		if _anim.sprite_frames and o.animation != _anim.animation:
			o.animation = _anim.animation
		o.frame = _anim.frame

func _process(delta: float) -> void:
	if _hero == null:
		return
	_sync_outline()  # état de l'image précédente : décalage invisible
	if _hero_visual:
		# flash (modulate) × teinte de statut (self_modulate), cf. hero._update_status_visuals
		_anim.modulate = _hero_visual.modulate * _hero_visual.self_modulate

	if bool(_hero.get("is_dead")):
		_anim.visible = false
		return
	_anim.visible = true

	var vel: Vector2 = _hero.velocity
	if vel.x < -5.0:
		_last_flip = true
	elif vel.x > 5.0:
		_last_flip = false
	_anim.flip_h = _last_flip

	if _is_attacking:
		return
	_hurt_timer -= delta
	if _hurt_timer > 0.0:
		return
	if vel.length() > 10.0:
		_anim.play(&"run")
	else:
		_anim.play(&"idle")

func _on_hero_attacked() -> void:
	if _anim.sprite_frames == null or not _anim.sprite_frames.has_animation(&"attack"):
		return
	_is_attacking = true
	_anim.play(&"attack")

func _on_hero_took_damage() -> void:
	if _is_attacking:
		return
	if _anim.sprite_frames == null or not _anim.sprite_frames.has_animation(&"hurt"):
		return
	_anim.play(&"hurt")
	_hurt_timer = HURT_LOCK

func _on_anim_finished() -> void:
	match _anim.animation:
		&"attack":
			_is_attacking = false
