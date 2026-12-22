extends SceneTree

const WeaponAssetLoaderScript = preload("res://art_audio/weapon_asset_loader.gd")

func _initialize() -> void:
	var loader := WeaponAssetLoaderScript.new()
	root.add_child(loader)
	for family in ["uchigatana", "naginata", "nodachi", "jitte"]:
		for stage in range(4):
			var family_texture: Texture2D = loader.get_texture(family, stage)
			assert(family_texture != null, "Missing %s evolution-stage asset %d" % [family, stage])
	for style in [0, 1, 2, 4]:
		var texture: Texture2D = loader.get_texture_for_style(style)
		assert(texture != null, "Missing local weapon preview for style %d" % style)
		assert(texture.get_width() > 0 and texture.get_height() > 0, "Invalid weapon texture")
		assert(loader.get_grip_for_style(style) != Vector2.ZERO, "Missing weapon grip metadata")
		assert(loader.get_target_length_for_style(style) > 0.0, "Missing weapon target-length metadata")
	assert(loader.get_texture_for_style(3) == null, "Unarmed should not display weapon art")
	assert(loader.get_family_for_style(4) == "nodachi", "Nodachi style is not mapped to Nodachi art")
	print("Sengoku weapon asset smoke test passed.")
	quit(0)
