extends SceneTree

const SimScript = preload("res://combat/combat_sim.gd")

func _initialize() -> void:
	var first = SimScript.new()
	var second = SimScript.new()
	first.set_weapon(0, 0)
	first.set_weapon(1, 1)
	second.set_weapon(0, 0)
	second.set_weapon(1, 1)
	for tick in 3600:
		var a := 0
		var b := 0
		if tick % 170 < 45:
			a |= 2
		if tick % 170 == 50:
			a |= 8
		if tick % 170 == 62:
			a |= 16
		if tick % 210 < 48:
			b |= 1
		if tick % 210 == 58:
			b |= 32
		if tick % 210 == 78:
			b |= 8
		first.step(a, b)
		second.step(a, b)
		assert(first.checksum() == second.checksum(), "Deterministic simulation checksum mismatch at tick %d" % tick)
	print("Combat smoke test passed; final checksum=%d" % first.checksum())
	quit(0)
