extends Node

const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

## Loads the bundled Sengoku Pixel Pack character atlases.
## All source files are local project assets: no HTTP downloads or runtime imports.

signal asset_ready(asset_id: String, frames: SpriteFrames, frame_size: Vector2)

const FRAME_SIZE := Vector2(192.0, 112.0)
const MANIFEST_PATH := "res://assets/sengoku/atlas_manifest.json"

var _sprite_frames: Dictionary = {}
var _visual_heights: Dictionary = {}
var _frame_sizes: Dictionary = {}
var _atlas_pivots: Dictionary = {}
var _display_names: Dictionary = {}
var _weapon_embedded: Dictionary = {}
var _manifest: Dictionary = {}

func _ready() -> void:
	_load_manifest()

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_error("Sengoku character manifest is missing: %s" % MANIFEST_PATH)
		return
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open Sengoku character manifest.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Sengoku character manifest is invalid JSON.")
		return
	_manifest = parsed
	var heroes_value: Variant = _manifest.get("heroes", {})
	if typeof(heroes_value) != TYPE_DICTIONARY:
		push_error("Sengoku character manifest has no heroes dictionary.")
		return
	var heroes: Dictionary = heroes_value
	for hero_key in heroes.keys():
		var hero_data_value: Variant = heroes[hero_key]
		if typeof(hero_data_value) == TYPE_DICTIONARY:
			var hero_data: Dictionary = hero_data_value
			_load_hero(String(hero_key), hero_data)

func _load_hero(hero_id: String, hero_data: Dictionary) -> void:
	var atlas_path := String(hero_data.get("atlas_path", ""))
	var atlas_texture := load(atlas_path) as Texture2D
	if atlas_texture == null:
		push_error("Unable to load local Sengoku atlas for %s: %s" % [hero_id, atlas_path])
		return
	var frame_width := int(hero_data.get("frame_width", int(FRAME_SIZE.x)))
	var frame_height := int(hero_data.get("frame_height", int(FRAME_SIZE.y)))
	var columns := int(hero_data.get("atlas_columns", 8))
	if frame_width <= 0 or frame_height <= 0 or columns <= 0:
		push_error("Invalid atlas dimensions for %s." % hero_id)
		return

	var animations_value: Variant = hero_data.get("animations", {})
	if typeof(animations_value) != TYPE_DICTIONARY:
		push_error("No animation metadata found for %s." % hero_id)
		return
	var animations: Dictionary = animations_value
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	for animation_key in animations.keys():
		var animation_name := String(animation_key)
		var animation_data_value: Variant = animations[animation_key]
		if typeof(animation_data_value) != TYPE_DICTIONARY:
			continue
		var animation_data: Dictionary = animation_data_value
		var start_index := int(animation_data.get("start", 0))
		var frame_count := int(animation_data.get("frames", 0))
		if frame_count <= 0:
			continue
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, float(animation_data.get("fps", 8)))
		frames.set_animation_loop_mode(
			animation_name,
			SpriteFrames.LOOP_LINEAR if bool(animation_data.get("loop", false)) else SpriteFrames.LOOP_NONE
		)
		for frame_index in frame_count:
			var atlas_index := start_index + frame_index
			var atlas_region := AtlasTexture.new()
			atlas_region.atlas = atlas_texture
			atlas_region.filter_clip = true
			atlas_region.region = Rect2(
				float((atlas_index % columns) * frame_width),
				float(int(atlas_index / columns) * frame_height),
				float(frame_width),
				float(frame_height)
			)
			frames.add_frame(animation_name, atlas_region)

	_sprite_frames[hero_id] = frames
	_frame_sizes[hero_id] = Vector2(float(frame_width), float(frame_height))
	_atlas_pivots[hero_id] = Vector2(float(hero_data.get("pivot_x", 96.0)), float(hero_data.get("ground_y", 104.0)))
	_visual_heights[hero_id] = float(hero_data.get("visual_height", 76.0))
	_display_names[hero_id] = String(hero_data.get("display_name", hero_id.capitalize()))
	_weapon_embedded[hero_id] = bool(hero_data.get("weapon_embedded", false))
	asset_ready.emit(hero_id, frames, Vector2(float(frame_width), float(frame_height)))

func get_sprite_frames(hero_id: String) -> SpriteFrames:
	return _sprite_frames.get(hero_id) as SpriteFrames

func get_frame_size(hero_id: String) -> Vector2:
	if _frame_sizes.has(hero_id):
		var size_value: Vector2 = _frame_sizes[hero_id]
		return size_value
	return Vector2.ZERO

func get_atlas_pivot(hero_id: String) -> Vector2:
	if _atlas_pivots.has(hero_id):
		var pivot_value: Vector2 = _atlas_pivots[hero_id]
		return pivot_value
	return Vector2(96.0, 104.0)

func get_visual_height(hero_id: String) -> float:
	return float(_visual_heights.get(hero_id, 0.0))

func get_display_name(hero_id: String) -> String:
	return String(_display_names.get(hero_id, hero_id.capitalize()))

func has_hero(hero_id: String) -> bool:
	return _sprite_frames.has(hero_id)

func get_weapon_socket(hero_id: String, animation_name: String, frame_index: int) -> Dictionary:
	var heroes_value: Variant = _manifest.get("heroes", {})
	if typeof(heroes_value) != TYPE_DICTIONARY:
		return {}
	var heroes: Dictionary = heroes_value
	var hero_value: Variant = heroes.get(hero_id, {})
	if typeof(hero_value) != TYPE_DICTIONARY:
		return {}
	var hero_data: Dictionary = hero_value
	var sockets_value: Variant = hero_data.get("weapon_sockets", {})
	if typeof(sockets_value) != TYPE_DICTIONARY:
		return {}
	var sockets: Dictionary = sockets_value
	var track_value: Variant = sockets.get(animation_name, sockets.get("default", []))
	if typeof(track_value) != TYPE_ARRAY:
		return {}
	var track: Array = track_value
	if track.is_empty():
		return {}
	var safe_index: int = clampi(frame_index, 0, track.size() - 1)
	var socket_value: Variant = track[safe_index]
	if typeof(socket_value) != TYPE_DICTIONARY:
		return {}
	return socket_value


func get_hero_for_style(style: int) -> String:
	return ArchetypesScript.get_hero_id(style)

func get_preview_texture_for_style(style: int) -> Texture2D:
	var hero_id := get_hero_for_style(style)
	var frames := get_sprite_frames(hero_id)
	if frames == null or not frames.has_animation("idle") or frames.get_frame_count("idle") <= 0:
		return null
	return frames.get_frame_texture("idle", 0)

func uses_embedded_weapon(hero_id: String) -> bool:
	return bool(_weapon_embedded.get(hero_id, false))

func get_archetype_name_for_style(style: int) -> String:
	return String(ArchetypesScript.get_definition(style).get("character_name", get_display_name(get_hero_for_style(style))))

func get_archetype_description(style: int) -> String:
	return ArchetypesScript.get_description(style)

func get_loaded_hero_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for key in _sprite_frames.keys():
		ids.append(String(key))
	ids.sort()
	return ids

func get_asset_status_text() -> String:
	return "Sengoku fighter archetypes: %d/5 local models ready" % mini(_sprite_frames.size(), 5)
