extends SceneTree

const SimScript = preload("res://combat/combat_sim.gd")
const FighterViewScript = preload("res://art_audio/fighter_view.gd")
const FighterAssetLoaderScript = preload("res://art_audio/fighter_asset_loader.gd")
const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

func _initialize() -> void:
	if root.get_node_or_null("FighterAssets") == null:
		var loader := FighterAssetLoaderScript.new()
		loader.name = "FighterAssets"
		root.add_child(loader)
	var simulation: CombatSim = SimScript.new() as CombatSim
	for index in 2:
		var fighter = FighterViewScript.new()
		fighter.setup(simulation, index)
		root.add_child(fighter)
		for style in ArchetypesScript.get_all_styles():
			simulation.set_weapon(index, style)
			fighter._refresh_character_for_loadout(true)
			var expected_hero := ArchetypesScript.get_hero_id(style)
			assert(fighter.sprite_asset_id == expected_hero, "Style %d did not select %s for fighter %d" % [style, expected_hero, index])
			assert(fighter.sprite_asset_loaded, "Character atlas did not load for %s" % expected_hero)
			assert(fighter.animated_sprite.sprite_frames.has_animation("idle"), "Missing idle animation for %s" % expected_hero)
			assert(fighter.weapon_mount != null and fighter.offhand_mount != null, "Weapon rig nodes were not initialized")
			assert(fighter.body_mount != null and fighter.animated_sprite.get_parent() == fighter.body_mount, "Character pivot transform is missing")
		fighter.queue_free()
	print("All five weapon selections correctly change the character model for both player slots.")
	quit(0)
