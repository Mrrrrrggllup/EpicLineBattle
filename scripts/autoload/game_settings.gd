extends Node

## Réglages du joueur (user://settings.cfg), partagés par le menu principal et le menu
## Échap en partie. Chaque enregistrement relit le fichier avant d'écrire : les autres
## sections (pseudo / IP du salon…) sont conservées.

const SETTINGS_PATH: String = "user://settings.cfg"
const VOLUME_BUS: int = 0  # Master (pas encore de bus musique / effets séparés)

var smartcast: bool = true
var music_volume: float = 80.0   # 0..100
var sfx_volume: float = 100.0    # 0..100 (pas encore de sons d'effets)
## Aides visuelles de l'auto-attaque (actives par défaut, désactivables si trop chargé)
var show_range_ring: bool = true
var show_target_marker: bool = true
var fullscreen: bool = false
## Didacticiel : cercle de portée et flèche de cible affichés quoi qu'il arrive (non enregistré)
var force_attack_feedback: bool = false
## Didacticiel terminé ou passé : plus proposé au premier lancement
var tutorial_done: bool = false

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		smartcast = cfg.get_value("input", "smartcast", true)
		music_volume = cfg.get_value("audio", "music_volume", 80.0)
		sfx_volume = cfg.get_value("audio", "sfx_volume", 100.0)
		show_range_ring = cfg.get_value("display", "show_range_ring", true)
		show_target_marker = cfg.get_value("display", "show_target_marker", true)
		fullscreen = cfg.get_value("display", "fullscreen", false)
		tutorial_done = cfg.get_value("tutorial", "done", false)
	apply_volume()
	if fullscreen:
		apply_fullscreen()
	_apply_cursor()

## Curseur du jeu : main pointeur brune (RPG Asset Pack 2, planche x1, 15×14 px)
## agrandie ×2 sans lissage ; point actif au bout de l'index.
const CURSOR_SHEET: Texture2D = preload("res://assets/third_party/rpg_asset_pack_2/Assets 2(Scale x1)-No-BG.png")
const CURSOR_REGION := Rect2i(157, 19, 15, 14)
const CURSOR_SCALE: int = 2
const CURSOR_HOTSPOT := Vector2(5.0, 1.0)

func _apply_cursor() -> void:
	var sheet := CURSOR_SHEET.get_image()
	if sheet == null:
		return
	if sheet.is_compressed():
		sheet.decompress()
	var img := sheet.get_region(CURSOR_REGION)
	img.resize(img.get_width() * CURSOR_SCALE, img.get_height() * CURSOR_SCALE, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(tex, shape, CURSOR_HOTSPOT)

func save_smartcast(value: bool) -> void:
	smartcast = value
	_save("input", "smartcast", value)

func set_show_range_ring(value: bool) -> void:
	show_range_ring = value
	_save("display", "show_range_ring", value)

func set_show_target_marker(value: bool) -> void:
	show_target_marker = value
	_save("display", "show_target_marker", value)

func set_tutorial_done(value: bool) -> void:
	tutorial_done = value
	_save("tutorial", "done", value)

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	apply_fullscreen()
	_save("display", "fullscreen", value)

func apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED)

func set_music_volume(value: float) -> void:
	music_volume = value
	apply_volume()
	_save("audio", "music_volume", value)

func set_sfx_volume(value: float) -> void:
	sfx_volume = value
	_save("audio", "sfx_volume", value)

func apply_volume() -> void:
	var db: float = linear_to_db(music_volume / 100.0) if music_volume > 0.0 else -80.0
	AudioServer.set_bus_volume_db(VOLUME_BUS, db)

func _save(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # garde les autres sections
	cfg.set_value(section, key, value)
	cfg.save(SETTINGS_PATH)
