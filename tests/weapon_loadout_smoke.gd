extends SceneTree

const SimScript = preload("res://combat/combat_sim.gd")
const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

func _initialize() -> void:
	var options := OptionButton.new()
	var style_order: Array[int] = ArchetypesScript.get_all_styles()
	for style in style_order:
		options.add_item(ArchetypesScript.get_menu_label(style), style)

	for index in options.item_count:
		options.select(index)
		assert(options.get_selected_id() == style_order[index], "Fighter selector ID mismatch at menu index %d" % index)

	var sim = SimScript.new()
	sim.attack_kind[0] = 1
	var expected_reach := [78, 112, 63, 52, 94]
	var expected_startup := [5, 6, 4, 4, 7]
	for style in 5:
		sim.set_weapon(0, style)
		assert(sim.weapon[0] == style, "Simulation did not accept weapon style %d" % style)
		assert(sim._attack_reach(0) == expected_reach[style], "Unexpected weapon reach for style %d" % style)
		assert(sim._startup(0) == expected_startup[style], "Unexpected startup for style %d" % style)

	sim.attack_kind[0] = 2
	sim.set_weapon(0, SimScript.NODACHI)
	assert(sim._attack_reach(0) == 118, "Nodachi heavy attack reach is incorrect")
	assert(sim._startup(0) == 16, "Nodachi heavy startup is incorrect")
	assert(sim._attack_damage(0) == 146, "Nodachi heavy damage is incorrect")
	sim.set_weapon(0, 99)
	assert(sim.weapon[0] == SimScript.NODACHI, "Out-of-range archetype IDs must clamp to the highest supported style")
	sim.set_weapon(0, -1)
	assert(sim.weapon[0] == SimScript.KATANA, "Negative archetype IDs must clamp to the first supported style")
	print("Five weapon-driven fighter profiles passed loadout checks.")
	quit(0)
