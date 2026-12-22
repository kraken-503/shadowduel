extends SceneTree

const ArenaScript = preload("res://art_audio/arena_view.gd")
const EXPECTED_STAGES := 3
const EXPECTED_LAYERS := ["sky", "far", "mid", "near", "floor"]

func _initialize() -> void:
	var arena := Node2D.new()
	arena.set_script(ArenaScript)
	root.add_child(arena)

	assert(arena.get_child_count() == EXPECTED_STAGES, "Arena must create exactly three stage roots")
	for stage_index in range(EXPECTED_STAGES):
		var stage_root := arena.get_child(stage_index) as Node2D
		assert(stage_root != null, "Each stage root must be a Node2D")
		assert(stage_root.get_child_count() == EXPECTED_LAYERS.size(), "Each stage must have five sprite layers")
		for layer_index in range(EXPECTED_LAYERS.size()):
			var sprite := stage_root.get_child(layer_index) as Sprite2D
			assert(sprite != null, "Background layer must be a Sprite2D")
			assert(sprite.texture != null, "Background texture must load: stage %d / %s" % [stage_index, EXPECTED_LAYERS[layer_index]])
			assert(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Pixel art must use nearest filtering")
			assert(sprite.z_index < 0, "Background layers must remain behind the fighters")
			var expected_size := Vector2i(640, 68) if EXPECTED_LAYERS[layer_index] == "floor" else Vector2i(640, 360)
			assert(Vector2i(sprite.texture.get_width(), sprite.texture.get_height()) == expected_size, "Unexpected pixel texture dimensions")

	for stage_index in range(EXPECTED_STAGES):
		arena.call("set_stage", stage_index)
		for root_index in range(EXPECTED_STAGES):
			var visible_root := arena.get_child(root_index) as Node2D
			assert(visible_root.visible == (root_index == stage_index), "Only the selected stage should be visible")
		arena.call("set_parallax", 300.0)

	print("Pixel background smoke test passed: 3 stages × 5 nearest-filter layers, stage switching and parallax.")
	quit(0)
