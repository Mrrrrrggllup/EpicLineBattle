extends "res://scripts/enemy/enemy.gd"

@export var tex_idle: Texture2D
@export var tex_walk: Texture2D
@export var tex_attack: Texture2D
@export var tex_hurt: Texture2D
@export var tex_death: Texture2D

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D

const FRAME_SIZE := 100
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
	var has_target := false
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("hero"):
			has_target = true
			break
	if not has_target:
		return
	_is_attacking = true
	_anim.play(&"attack")
	get_tree().create_timer(_attack_hit_delay()).timeout.connect(_apply_attack_damage)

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
	var final_damage := attack_damage
	if status_manager.has_status(&"attack_debuff"):
		final_damage *= (1.0 - status_manager.get_status_value(&"attack_debuff"))
	for body in attack_area.get_overlapping_bodies():
		if body.is_in_group("hero"):
			body.take_damage(final_damage)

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
