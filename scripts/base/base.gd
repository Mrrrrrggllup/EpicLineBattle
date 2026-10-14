extends Area2D

## Nexus d'une équipe (base). Visuel : château Stone Castle (ThePixelGame, cf.
## docs/ASSETS.md §4) — drapeau animé aux couleurs de l'équipe, s'abîme selon les PV
## restants, s'effondre à la destruction. PV affichés au-dessus.

const CASTLE_IDLE: Texture2D = preload("res://assets/third_party/stone_castle/48x80 Side Scroller TD Stone Castle.png")
const CASTLE_COLLAPSE: Texture2D = preload("res://assets/third_party/stone_castle/48x80 Side Scroller TD Stone Castle Destroyed.png")
const TEAM_FLAG_SHADER: Shader = preload("res://shaders/team_flag.gdshader")
const IDLE_FRAME := Vector2i(48, 80)       # 4 images (drapeau qui flotte)
const COLLAPSE_FRAME := Vector2i(64, 80)   # 7 images d'effondrement (+ 1 case vide)
const COLLAPSE_FRAMES: int = 7
const SPRITE_SCALE: float = 2.5
const SPRITE_OFFSET := Vector2(0.0, -70.0)  # le pied du château un peu sous le centre
## États de dégâts : en dessous de ces ratios de PV, image d'effondrement n°1 puis n°2
const DAMAGED_RATIO: float = 0.66
const CRITICAL_RATIO: float = 0.33

@export var team_id: int = 0  # posé par TeamLine après notre _ready

var _hp_label: Label
var _castle: AnimatedSprite2D
var _last_health: int = -1
var _destroyed: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_castle()
	# PV affichés au-dessus du château (lisibles aussi en regardant la ligne adverse)
	_hp_label = Label.new()
	_hp_label.position = Vector2(-60.0, SPRITE_OFFSET.y - IDLE_FRAME.y * SPRITE_SCALE * 0.5 - 26.0)
	_hp_label.size = Vector2(120.0, 24.0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 16)
	_hp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hp_label.add_theme_constant_override("outline_size", 4)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_label)
	EventBus.base_health_changed.connect(_on_base_health_changed)
	EventBus.base_destroyed.connect(_on_base_destroyed)
	_refresh.call_deferred()

# --- Château ---

func _build_castle() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	_add_strip(frames, &"idle", CASTLE_IDLE, IDLE_FRAME, 4, 6.0, true)
	_add_strip(frames, &"collapse", CASTLE_COLLAPSE, COLLAPSE_FRAME, COLLAPSE_FRAMES, 8.0, false)
	_castle = AnimatedSprite2D.new()
	_castle.sprite_frames = frames
	_castle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_castle.scale = Vector2.ONE * SPRITE_SCALE
	_castle.position = SPRITE_OFFSET
	var mat := ShaderMaterial.new()
	mat.shader = TEAM_FLAG_SHADER
	_castle.material = mat
	add_child(_castle)
	move_child(_castle, 0)  # derrière les PV
	_castle.play(&"idle")

func _add_strip(frames: SpriteFrames, anim: StringName, tex: Texture2D, size: Vector2i,
		count: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim)
	frames.set_animation_loop(anim, loop)
	frames.set_animation_speed(anim, fps)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * size.x, 0, size.x, size.y)
		frames.add_frame(anim, atlas)

## Après que TeamLine nous a donné notre équipe : couleur du drapeau + état initial.
func _refresh() -> void:
	(_castle.material as ShaderMaterial).set_shader_parameter("team_color", TeamState.color_of(team_id))
	var team := GameManager.team(team_id)
	_on_base_health_changed(team_id, team.base_health, team.base_max_health)

func _on_base_health_changed(tid: int, current: int, max_health: int) -> void:
	if tid != team_id:
		return
	_hp_label.text = "♥ %d / %d" % [current, max_health]
	var ratio := float(current) / maxf(1.0, max_health)
	_hp_label.add_theme_color_override("font_color",
		Color(1.0, 0.35, 0.3) if ratio <= 0.3 else Color(1.0, 1.0, 1.0))
	if _last_health >= 0 and current < _last_health:
		_hit_flash()
	_last_health = current
	_update_damage_state(ratio)

## Intact (drapeau animé), puis abîmé, puis critique : images 1 et 2 de l'effondrement.
func _update_damage_state(ratio: float) -> void:
	if _destroyed:
		return
	if ratio > DAMAGED_RATIO:
		if _castle.animation != &"idle":
			_castle.play(&"idle")
		return
	_castle.animation = &"collapse"
	_castle.stop()
	_castle.frame = 1 if ratio > CRITICAL_RATIO else 2

func _hit_flash() -> void:
	_castle.modulate = Color(1.8, 0.6, 0.6, 1.0)
	create_tween().tween_property(_castle, "modulate", Color.WHITE, 0.2)

## Base détruite : le château s'effondre entièrement (reste sur la dernière image).
func _on_base_destroyed(tid: int) -> void:
	if tid != team_id or _destroyed:
		return
	_destroyed = true
	_castle.play(&"collapse")
	_hp_label.visible = false

# --- Arrivées sur la base ---

func _on_body_entered(body: Node2D) -> void:
	# Effet de soin sur la base : visuel, chez TOUS les PC (la regen elle-même est hôte)
	if body.is_in_group("heroes_team_" + str(team_id)):
		body.set("near_base", true)
	# En ligne : seul l'hôte gère les arrivées sur la base (dégâts, regen) ; chez les
	# autres, les monstres répliqués disparaissent quand l'hôte les détruit.
	if not Network.is_simulation_authority():
		return
	# Regen sur la base : tout héros de l'équipe (plusieurs héros par ligne)
	if body.is_in_group("heroes_team_" + str(team_id)):
		body._on_base = true
		return
	if body.is_in_group("enemies") or body.is_in_group("player_units"):
		var sender = body.get("sender_player_id")
		if sender != null and sender >= 0:
			GameManager.player(sender).stats.record_base_damage(1)
		body.queue_free()
		GameManager.team(team_id).damage_base(1)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("heroes_team_" + str(team_id)):
		body.set("near_base", false)
	if not Network.is_simulation_authority():
		return
	if body.is_in_group("heroes_team_" + str(team_id)):
		body._on_base = false
