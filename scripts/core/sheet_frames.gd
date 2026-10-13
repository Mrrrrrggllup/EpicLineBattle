class_name SheetFrames
extends RefCounted

## Animations depuis une PLANCHE unique (format HAS Creature Pack, cf. docs/ASSETS.md) :
## frames carrées de `frame_size` px, une ligne par animation, les frames de gauche à
## droite. Les cases vides (transparentes) en fin de ligne sont ignorées.

## Ordre des lignes des planches HAS : idle, marche, attaque, blessure, mort.
const HAS_ROWS: Array[StringName] = [&"idle", &"walk", &"attack", &"hurt", &"death"]

## rows : nom de l'animation de chaque ligne (dans l'ordre) ; fps : {nom: images/s} ;
## looping : animations qui bouclent.
static func build(sheet: Texture2D, frame_size: int, rows: Array, fps: Dictionary,
		looping: Array) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var image := sheet.get_image()
	var columns := sheet.get_width() / frame_size
	for row in rows.size():
		if (row + 1) * frame_size > sheet.get_height():
			break
		var anim_name: StringName = rows[row]
		frames.add_animation(anim_name)
		frames.set_animation_loop(anim_name, anim_name in looping)
		frames.set_animation_speed(anim_name, fps.get(anim_name, 8.0))
		for col in columns:
			var region := Rect2i(col * frame_size, row * frame_size, frame_size, frame_size)
			if image and image.get_region(region).is_invisible():
				continue
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = region
			frames.add_frame(anim_name, atlas)
	return frames
