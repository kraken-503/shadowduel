extends Node2D

## Pixel-art arena assembled from five low-resolution texture layers per stage.
## All stage textures are bundled locally and use nearest-neighbour filtering.
const STAGE_COUNT := 3
const LAYER_NAMES := ["sky", "far", "mid", "near", "floor"]
const LAYER_FAR := 1
const LAYER_MID := 2
const LAYER_NEAR := 3
const FLOOR_TOP := 584.0
const PIXEL_SCALE := Vector2(2.0, 2.0)
const MAX_PARALLAX := 24.0

var stage_index: int = 0
var parallax_offset: float = 0.0
var stage_roots: Array[Node2D] = []
var stage_sprite_groups: Array = []

var _active_far: Sprite2D
var _active_mid: Sprite2D
var _active_near: Sprite2D


func _ready() -> void:
	_build_pixel_stages()
	set_stage(0)
	set_parallax(0.0)


func _build_pixel_stages() -> void:
	for stage_number in range(STAGE_COUNT):
		var stage_root := Node2D.new()
		stage_root.name = "PixelStage%d" % stage_number
		stage_root.visible = stage_number == stage_index
		add_child(stage_root)
		stage_roots.append(stage_root)

		var sprites: Array[Sprite2D] = []
		for layer_index in range(LAYER_NAMES.size()):
			var layer_name: String = LAYER_NAMES[layer_index]
			var asset_path := "res://assets/backgrounds/pixel/stage_%d_%s.png" % [stage_number, layer_name]
			var sprite := Sprite2D.new()
			sprite.name = "%sLayer" % layer_name.capitalize()
			sprite.texture = load(asset_path) as Texture2D
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.scale = PIXEL_SCALE
			sprite.position = Vector2(0.0, FLOOR_TOP if layer_name == "floor" else 0.0)
			sprite.z_index = layer_index - 10
			if sprite.texture == null:
				push_error("Missing pixel-art arena texture: %s" % asset_path)
			stage_root.add_child(sprite)
			sprites.append(sprite)
		stage_sprite_groups.append(sprites)


func set_stage(index: int) -> void:
	stage_index = clampi(index, 0, STAGE_COUNT - 1)
	for stage_number in range(stage_roots.size()):
		stage_roots[stage_number].visible = stage_number == stage_index

	_active_far = null
	_active_mid = null
	_active_near = null
	if stage_index >= 0 and stage_index < stage_sprite_groups.size():
		var sprites: Array = stage_sprite_groups[stage_index]
		if sprites.size() > LAYER_NEAR:
			_active_far = sprites[LAYER_FAR] as Sprite2D
			_active_mid = sprites[LAYER_MID] as Sprite2D
			_active_near = sprites[LAYER_NEAR] as Sprite2D
	set_parallax(0.0)


func set_parallax(focus_x: float) -> void:
	# The stage has no camera-dependent simulation state. Only the decorative
	# texture layers shift; background motion never affects fighter positions,
	# hitboxes, fixed-tick state or LAN checksums.
	parallax_offset = clampf(focus_x * 0.035, -MAX_PARALLAX, MAX_PARALLAX)
	if _active_far != null:
		_active_far.position.x = -parallax_offset * 0.06
	if _active_mid != null:
		_active_mid.position.x = -parallax_offset * 0.18
	if _active_near != null:
		_active_near.position.x = -parallax_offset
