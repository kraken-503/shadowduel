extends SceneTree

const SimScript = preload("res://combat/combat_sim.gd")
const FighterViewScript = preload("res://art_audio/fighter_view.gd")
const FighterAssetLoaderScript = preload("res://art_audio/fighter_asset_loader.gd")
const WeaponAssetLoaderScript = preload("res://art_audio/weapon_asset_loader.gd")
const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

const ATLAS_PIVOT := Vector2(96.0, 104.0)
const ANIMATIONS := ["idle", "walk", "attack", "block", "cast", "dash", "jump", "fall", "hurt", "death"]

func _initialize() -> void:
	if root.get_node_or_null("FighterAssets") == null:
		var fighter_loader := FighterAssetLoaderScript.new()
		fighter_loader.name = "FighterAssets"
		root.add_child(fighter_loader)
	if root.get_node_or_null("WeaponAssets") == null:
		var weapon_loader := WeaponAssetLoaderScript.new()
		weapon_loader.name = "WeaponAssets"
		root.add_child(weapon_loader)
	var fighter_assets: Node = root.get_node("FighterAssets")
	var weapon_assets: Node = root.get_node("WeaponAssets")
	var sim: CombatSim = SimScript.new() as CombatSim

	for player_index in range(2):
		var fighter = FighterViewScript.new()
		fighter.setup(sim, player_index)
		root.add_child(fighter)
		assert(fighter.sprite_asset_loaded, "Initial archetype did not load before match presentation")
		assert(fighter.body_mount != null and fighter.animated_sprite.get_parent() == fighter.body_mount, "Shared character pivot is missing")
		assert(fighter.weapon_mount != null and fighter.offhand_mount != null, "Weapon grip nodes were not initialized")

		for facing in [1, -1]:
			sim.facing[player_index] = facing
			for style in ArchetypesScript.get_all_styles():
				sim.set_weapon(player_index, style)
				fighter._refresh_character_for_loadout(true)
				fighter._update_sprite_animation()
				fighter._update_weapon_art(true)
				var hero_id := ArchetypesScript.get_hero_id(style)
				assert(fighter.sprite_asset_id == hero_id, "Selected style is showing the wrong character model")
				assert(fighter.sprite_asset_loaded, "Selected character spriteframes were not loaded")
				assert(fighter.animated_sprite.sprite_frames.has_animation("attack"), "Selected fighter lacks its attack animation")
				assert(fighter.animated_sprite.sprite_frames.get_frame_count("idle") > 0, "Selected fighter idle frames are empty")

				if style in [SimScript.KATANA, SimScript.NAGINATA, SimScript.NODACHI]:
					assert(fighter_assets.uses_embedded_weapon(hero_id), "Native-weapon archetype lost its embedded weapon declaration")
					assert(not fighter.weapon_mount.visible and not fighter.offhand_mount.visible, "A second overlay weapon must not be drawn over native weapon animation art")
					assert(fighter.weapon_sprite.texture == null and fighter.offhand_weapon_sprite.texture == null, "Native-weapon archetype retained overlay textures")
				elif style == SimScript.UNARMED:
					assert(not fighter.weapon_mount.visible and not fighter.offhand_mount.visible, "Unarmed archetype must hide all weapon sprites")
					assert(fighter.weapon_sprite.texture == null and fighter.offhand_weapon_sprite.texture == null, "Unarmed archetype retained weapon textures")
				else:
					assert(hero_id == "miko", "Dual Jitte must select the Miko archetype")
					var expected_texture: Texture2D = weapon_assets.get_texture_for_style(style)
					assert(expected_texture != null, "Dual Jitte texture is missing")
					assert(fighter.weapon_mount.visible and fighter.offhand_mount.visible, "Both Jitte should be equipped on Miko")
					assert(fighter.weapon_sprite.texture == expected_texture and fighter.offhand_weapon_sprite.texture == expected_texture, "Both Jitte sprites must use the selected texture")
					var grip: Vector2 = weapon_assets.get_grip_for_style(style)
					assert(grip != Vector2.ZERO and fighter.weapon_sprite.offset == -grip, "Jitte source grip point is not aligned")

					for animation_name in ANIMATIONS:
						var frame_count: int = fighter.animated_sprite.sprite_frames.get_frame_count(animation_name)
						for frame_index in frame_count:
							fighter.animated_sprite.animation = animation_name
							fighter.animated_sprite.frame = frame_index
							fighter._update_weapon_art(true)
							var socket: Dictionary = fighter_assets.get_weapon_socket(hero_id, animation_name, frame_index)
							assert(not socket.is_empty(), "Missing Miko hand socket for %s frame %d" % [animation_name, frame_index])
							var hand: Array = socket.get("hand", [])
							var hand_local := Vector2(float(hand[0]), float(hand[1])) - ATLAS_PIVOT
							var expected_world: Vector2 = fighter.body_mount.to_global(hand_local)
							var actual_world: Vector2 = fighter.weapon_mount.to_global(Vector2.ZERO)
							assert(actual_world.distance_to(expected_world) < 0.01, "Primary Jitte grip drifted from Miko's hand socket")
							var off_hand: Array = socket.get("off_hand", [])
							var off_local := Vector2(float(off_hand[0]), float(off_hand[1])) - ATLAS_PIVOT
							var expected_off_world: Vector2 = fighter.body_mount.to_global(off_local)
							var actual_off_world: Vector2 = fighter.offhand_mount.to_global(Vector2.ZERO)
							assert(actual_off_world.distance_to(expected_off_world) < 0.01, "Offhand Jitte grip drifted from Miko's offhand socket")

		fighter.queue_free()
	print("All five weapon-to-fighter swaps, embedded weapon cels, unarmed state and dual-Jitte sockets passed visual-rig checks.")
	quit(0)
