extends SceneTree

const FighterAssetLoaderScript = preload("res://art_audio/fighter_asset_loader.gd")
const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

func _initialize() -> void:
	var loader := FighterAssetLoaderScript.new()
	root.add_child(loader)
	for hero_id in ["musashi", "hanzo", "nobunaga", "miko", "onmyoji"]:
		var frames: SpriteFrames = loader.get_sprite_frames(hero_id)
		assert(frames != null, "Missing local SpriteFrames for %s" % hero_id)
		assert(loader.get_visual_height(hero_id) > 0.0, "Invalid visible height for %s" % hero_id)
		var frame_size: Vector2 = loader.get_frame_size(hero_id)
		assert(frame_size.x > 0.0 and frame_size.y == 112.0, "Unexpected normalized frame size for %s" % hero_id)
		assert(loader.get_atlas_pivot(hero_id).y == 104.0, "Unexpected ground pivot for %s" % hero_id)
		for animation_name in ["idle", "walk", "attack", "block", "cast", "dash", "jump", "fall", "hurt", "death"]:
			assert(frames.has_animation(animation_name), "Missing %s animation for %s" % [animation_name, hero_id])
			assert(frames.get_frame_count(animation_name) > 0, "Empty animation %s for %s" % [animation_name, hero_id])
		if hero_id in ["miko", "onmyoji"]:
			for animation_name in ["idle", "walk", "attack", "block", "cast", "dash", "jump", "fall", "hurt", "death"]:
				var socket: Dictionary = loader.get_weapon_socket(hero_id, animation_name, 0)
				assert(not socket.is_empty(), "Missing modular weapon socket for %s/%s" % [hero_id, animation_name])
				assert(socket.has("hand") and socket.has("angle"), "Incomplete primary socket for %s/%s" % [hero_id, animation_name])
				assert(socket.has("off_hand") and socket.has("off_angle"), "Incomplete offhand socket for %s/%s" % [hero_id, animation_name])
		else:
			assert(loader.uses_embedded_weapon(hero_id), "%s must declare its integrated source weapon" % hero_id)
	for style in ArchetypesScript.get_all_styles():
		var hero_id := ArchetypesScript.get_hero_id(style)
		assert(loader.has_hero(hero_id), "Archetype %d resolves to an unloaded hero: %s" % [style, hero_id])
		assert(loader.get_preview_texture_for_style(style) != null, "Archetype %d has no character preview" % style)
	assert(loader.get_frame_size("nobunaga") == Vector2(224.0, 112.0), "Nobunaga atlas must use its wide native animation canvas")
	assert(loader.get_atlas_pivot("nobunaga") == Vector2(112.0, 104.0), "Nobunaga atlas pivot is incorrect")
	print("Five distinct Sengoku fighter archetypes and animation sets passed asset validation.")
	quit(0)
