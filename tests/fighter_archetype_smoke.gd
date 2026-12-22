extends SceneTree

const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")
const FighterAssetLoaderScript = preload("res://art_audio/fighter_asset_loader.gd")
const SimScript = preload("res://combat/combat_sim.gd")

func _initialize() -> void:
	var loader := FighterAssetLoaderScript.new()
	root.add_child(loader)
	assert(SimScript.KATANA == ArchetypesScript.KATANA and SimScript.NAGINATA == ArchetypesScript.NAGINATA and SimScript.DUAL_SAI == ArchetypesScript.DUAL_JITTE and SimScript.UNARMED == ArchetypesScript.UNARMED and SimScript.NODACHI == ArchetypesScript.NODACHI, "Simulation and archetype style IDs must remain identical")
	var seen_heroes := {}
	for style in ArchetypesScript.get_all_styles():
		var definition: Dictionary = ArchetypesScript.get_definition(style)
		var hero_id: String = String(definition.get("hero_id", ""))
		assert(not hero_id.is_empty(), "Archetype has no character asset ID")
		assert(not seen_heroes.has(hero_id), "Two weapon styles are incorrectly assigned to the same fighter model")
		seen_heroes[hero_id] = true
		assert(loader.has_hero(hero_id), "Fighter model %s did not load" % hero_id)
		assert(loader.get_preview_texture_for_style(style) != null, "Missing character select portrait for %s" % hero_id)
		assert(ArchetypesScript.get_description(style).length() > 20, "Archetype description is missing")
	assert(seen_heroes.size() == 5, "Every weapon selection must produce a distinct fighter model")
	assert(ArchetypesScript.uses_embedded_weapon(ArchetypesScript.KATANA), "Musashi must use native katana animation cels")
	assert(ArchetypesScript.uses_embedded_weapon(ArchetypesScript.NAGINATA), "Hanzō must use native polearm animation cels")
	assert(ArchetypesScript.uses_embedded_weapon(ArchetypesScript.NODACHI), "Nobunaga must use native Nodachi animation cels")
	assert(not ArchetypesScript.uses_embedded_weapon(ArchetypesScript.DUAL_JITTE), "Miko must use modular paired Jitte sprites")
	assert(not ArchetypesScript.uses_embedded_weapon(ArchetypesScript.UNARMED), "Onmyoji must remain unarmed")
	print("Five one-to-one weapon-to-fighter archetypes passed selection validation.")
	quit(0)
