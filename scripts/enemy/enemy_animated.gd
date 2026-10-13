extends "res://scripts/enemy/enemy.gd"

@export var tex_idle: Texture2D
@export var tex_walk: Texture2D
@export var tex_attack: Texture2D
@export var tex_hurt: Texture2D
@export var tex_death: Texture2D

## Planche unique HAS (frames 16 px, une ligne par animation), posée AVANT add_child
## par TeamLine._build_unit : remplace les 5 textures ci-dessus (scène enemy_has.tscn).
var sheet: Texture2D = null
var sheet_scale: float = 3.0

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D

const FRAME_SIZE := 100
const SHEET_FRAME := 16
const ANIM_FPS: Dictionary = {
	&"idle": 8.0, &"walk": 10.0, &"attack": 12.0, &"hurt": 14.0, &"death": 8.0
}

var _is_attacking := false
var _is_dying := false
var _hurt_timer := 0.0
const HURT_LOCK := 0.25

func _ready() -> void:
	super()
	_setup_frames()
	_anim.animation_finished.connect(_on_anim_finished)
	_anim.play(&"idle")

func _setup_frames() -> void:
	if sheet:
		_setup_sheet()
		return
	var textures: Dictionary = {
		&"idle": tex_idle, &"walk": tex_walk, &"attack": tex_attack,
		&"hurt": tex_hurt, &"death": tex_death,
	}
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_name: StringName in textures:
		var tex: Texture2D = textures[anim_name]
		if tex == null:
			continue
		var count := tex.get_width() / FRAME_SIZE
		frames.add_animation(anim_name)
		frames.set_animation_loop(anim_name, anim_name == &"idle" or anim_name == &"walk")
		frames.set_animation_speed(anim_name, ANIM_FPS.get(anim_name, 8.0))
		for i in count:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
			frames.add_frame(anim_name, atlas)
	_anim.sprite_frames = frames

## Planche HAS : pixel art agrandi sans lissage ; barre de vie et icône de stun posées
## juste au-dessus du sprite (sa taille dépend de sheet_scale).
func _setup_sheet() -> void:
	_anim.sprite_frames = SheetFrames.build(sheet, SHEET_FRAME, SheetFrames.HAS_ROWS,
		ANIM_FPS, [&"idle", &"walk"])
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.scale *= sheet_scale  # garde un éventuel multiplicateur de variante déjà posé
	var top := _anim.position.y - SHEET_FRAME * _anim.scale.y * 0.5
	health_bar.position.y = top - 6.0
	_stun_label.position.y = top - 22.0

func _process(delta: float) -> void:
	super(delta)
	if velocity.x < -5.0:
		_anim.flip_h = true
	elif velocity.x > 5.0:
		_anim.flip_h = false
	if _is_dying or _is_attacking:
		return
	_hurt_timer -= delta
	if _hurt_timer > 0.0:
		return
	if velocity.length() > 10.0:
		_anim.play(&"walk")
	else:
		_anim.play(&"idle")

func take_damage(amount: float, attacker_player_id: int = -1) -> void:
	super(amount, attacker_player_id)
	if _is_dying:
		return
	if health <= 0.0:
		return
	_anim.play(&"hurt")
	_hurt_timer = HURT_LOCK

func _on_attack_timer_timeout() -> void:
	if status_manager.has_status(&"stun") or _is_dying:
		return
	if _get_attack_targets().is_empty():
		return
	net_attack_count += 1  # rejoue l'animation chez les autres PC (en ligne)
	_play_attack_visual()
	get_tree().create_timer(_attack_hit_delay()).timeout.connect(_apply_attack_damage)

func _play_attack_visual() -> void:
	if _is_dying:
		return
	_is_attacking = true
	_anim.play(&"attack")

# Hors hôte (en ligne) : animations rejouées d'après les PV reçus de l'hôte
func _on_net_hurt() -> void:
	if _is_dying:
		return
	_anim.play(&"hurt")
	_hurt_timer = HURT_LOCK

func _on_net_death() -> void:
	if _is_dying:
		return
	_is_dying = true
	health_bar.visible = false
	if _anim.sprite_frames and _anim.sprite_frames.has_animation(&"death"):
		_anim.play(&"death")

func _attack_hit_delay() -> float:
	if _anim.sprite_frames and _anim.sprite_frames.has_animation(&"attack"):
		var count := _anim.sprite_frames.get_frame_count(&"attack")
		return (count / ANIM_FPS.get(&"attack", 12.0)) * 0.5
	return 0.2

func _apply_attack_damage() -> void:
	if _is_dying or not is_instance_valid(self):
		return
	if status_manager.has_status(&"stun"):
		return
	var final_damage := _compute_attack_damage()
	for body in _get_attack_targets():
		body.take_damage(_damage_against(body, final_damage))

func _on_start_death_sequence() -> void:
	_is_dying = true
	set_physics_process(false)
	health_bar.visible = false
	if _anim.sprite_frames and _anim.sprite_frames.has_animation(&"death"):
		_anim.play(&"death")
		await _anim.animation_finished
	queue_free()

func _on_anim_finished() -> void:
	match _anim.animation:
		&"attack":
			_is_attacking = false
