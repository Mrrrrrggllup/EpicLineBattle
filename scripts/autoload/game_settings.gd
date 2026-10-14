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

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		smartcast = cfg.get_value("input", "smartcast", true)
		music_volume = cfg.get_value("audio", "music_volume", 80.0)
		sfx_volume = cfg.get_value("audio", "sfx_volume", 100.0)
		show_range_ring = cfg.get_value("display", "show_range_ring", true)
		show_target_marker = cfg.get_value("display", "show_target_marker", true)
		fullscreen = cfg.get_value("display", "fullscreen", false)
	apply_volume()
	if fullscreen:
		apply_fullscreen()

func save_smartcast(value: bool) -> void:
	smartcast = value
	_save("input", "smartcast", value)

func set_show_range_ring(value: bool) -> void:
	show_range_ring = value
	_save("display", "show_range_ring", value)

func set_show_target_marker(value: bool) -> void:
	show_target_marker = value
	_save("display", "show_target_marker", value)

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
