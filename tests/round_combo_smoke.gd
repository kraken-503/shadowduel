extends SceneTree

const SimScript = preload("res://combat/combat_sim.gd")

func _initialize() -> void:
	_test_best_of_three_match()
	_test_match_draw_tiebreak()
	_test_combo_tracking()
	print("Round / announcer / combo state smoke tests passed.")
	quit(0)

func _finish_round_for(simulation: CombatSim, winner: int) -> void:
	if winner == 0:
		simulation.health[0] = 800
		simulation.health[1] = 0
	elif winner == 1:
		simulation.health[0] = 0
		simulation.health[1] = 800
	else:
		simulation.health[0] = 500
		simulation.health[1] = 500
		simulation.timer_ticks = 1
	simulation.step(0, 0)

func _advance_to_next_round(simulation: CombatSim) -> void:
	while simulation.intermission_ticks > 0:
		simulation.step(0, 0)
	assert(simulation.round_intro_ticks == SimScript.ROUND_INTRO_TICKS, "Next round must enter the synchronized intro countdown")
	assert(simulation.facing[0] == 1 and simulation.facing[1] == -1, "Fighters must face one another at the start of each round")
	assert(simulation.camera_shake_ticks == 0, "Camera shake must be cleared between rounds")
	while simulation.round_intro_ticks > 0:
		simulation.step(0, 0)

func _test_best_of_three_match() -> void:
	var simulation: CombatSim = SimScript.new()
	assert(simulation.round_number == 1, "A new match must start at round one")
	assert(simulation.round_intro_ticks == SimScript.ROUND_INTRO_TICKS, "Round one must begin with an announcer intro")
	var initial_x: int = simulation.x[0]
	simulation.step(SimScript.RIGHT | SimScript.LIGHT, 0)
	assert(simulation.x[0] == initial_x, "Players must not move before the FIGHT callout completes")
	while simulation.round_intro_ticks > 0:
		simulation.step(0, 0)
	assert(simulation.fight_banner_ticks == SimScript.FIGHT_BANNER_TICKS, "FIGHT banner must appear at the exact point gameplay unlocks")

	simulation.facing[0] = -1
	simulation.facing[1] = 1
	simulation.camera_shake_ticks = 7
	_finish_round_for(simulation, 0)
	assert(simulation.round_number == 2 and not simulation.finished, "Winning round one must lead to round two")
	assert(simulation.rounds_won[0] == 1, "Round one score must be recorded")
	_advance_to_next_round(simulation)

	_finish_round_for(simulation, 0)
	assert(simulation.finished, "A second consecutive round win must end the best-of-three match")
	assert(simulation.round_number == 2, "A 2-0 result must not start an unnecessary third round")
	assert(simulation.winner == 0, "The first player to two round wins must win the match")
	var final_tick: int = simulation.sim_tick
	simulation.step(0, 0)
	assert(simulation.sim_tick == final_tick, "A finished match must remain frozen until rematch")

	var decider: CombatSim = SimScript.new()
	while decider.round_intro_ticks > 0:
		decider.step(0, 0)
	_finish_round_for(decider, 0)
	_advance_to_next_round(decider)
	_finish_round_for(decider, 1)
	assert(not decider.finished and decider.round_number == 3, "A 1-1 score after two rounds must enter the deciding third round")
	_advance_to_next_round(decider)
	_finish_round_for(decider, 1)
	assert(decider.finished and decider.winner == 1, "The third round must decide a tied 1-1 match")

func _test_match_draw_tiebreak() -> void:
	var simulation: CombatSim = SimScript.new()
	while simulation.round_intro_ticks > 0:
		simulation.step(0, 0)
	for round_index in SimScript.MAX_ROUNDS:
		_finish_round_for(simulation, -1)
		if round_index < SimScript.MAX_ROUNDS - 1:
			_advance_to_next_round(simulation)
	assert(simulation.finished and simulation.winner == -1, "An exactly tied three-round decider must report a draw")

func _test_combo_tracking() -> void:
	var simulation: CombatSim = SimScript.new()
	simulation.round_intro_ticks = 0
	simulation.x[0] = 400 * SimScript.FP
	simulation.x[1] = 450 * SimScript.FP
	simulation.facing[0] = 1
	simulation.facing[1] = -1
	simulation.attack_kind[0] = 1
	simulation.attack_frame[0] = simulation._startup(0)
	simulation.attack_landed[0] = 0
	simulation._update_attacks(0, 1)
	assert(simulation.combo_hits[0] == 1, "First clean hit must start a combo chain")

	simulation.attack_kind[0] = 1
	simulation.attack_frame[0] = simulation._startup(0)
	simulation.attack_landed[0] = 0
	simulation._update_attacks(0, 1)
	assert(simulation.combo_hits[0] == 2, "Second clean hit within the combo window must extend the chain")
	assert(simulation.combo_banner_ticks[0] > 0, "Two-hit chains must trigger the on-screen combo banner")

	simulation.attack_kind[0] = 4
	simulation.attack_frame[0] = simulation._startup(0)
	simulation.attack_landed[0] = 0
	simulation._update_attacks(0, 1)
	assert(simulation.special_combo_ticks[0] > 0, "The simultaneous Light + Heavy move must trigger its special-combo callout")
