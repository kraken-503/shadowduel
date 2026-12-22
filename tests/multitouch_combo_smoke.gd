extends SceneTree

const TouchScript = preload("res://ui/touch_controls.gd")
const BufferScript = preload("res://combat/input_buffer.gd")
const SimScript = preload("res://combat/combat_sim.gd")

func _initialize() -> void:
	var controls = TouchScript.new()
	root.add_child(controls)
	controls.set_active(true)
	var viewport_size: Vector2 = controls.get_viewport_rect().size
	assert(viewport_size.x > 0.0 and viewport_size.y > 0.0, "Test viewport must have a valid size")

	# Two separate fingers must be able to hold LIGHT and HEAVY at once.
	_send_touch(controls, 0, true, controls._button_center("light", viewport_size))
	_send_touch(controls, 1, true, controls._button_center("heavy", viewport_size))
	var chord_bits: int = controls.get_bits()
	assert((chord_bits & CombatSim.LIGHT) != 0, "LIGHT touch was lost")
	assert((chord_bits & CombatSim.HEAVY) != 0, "HEAVY touch was lost")

	# The normal 150 ms edge buffer must preserve both independently pressed keys.
	var input_buffer = BufferScript.new()
	var buffered_bits: int = input_buffer.sample(chord_bits)
	assert((buffered_bits & (CombatSim.LIGHT | CombatSim.HEAVY)) == (CombatSim.LIGHT | CombatSim.HEAVY), "Buffered chord did not preserve both actions")

	# The combat simulation converts the LIGHT + HEAVY chord into combo attack 4.
	var sim = SimScript.new()
	sim.step(buffered_bits, 0)
	assert(sim.attack_kind[0] == 4, "LIGHT + HEAVY did not trigger combo attack")

	# Sequential taps within the input-buffer/link window must upgrade the first strike.
	var sequential_buffer = BufferScript.new()
	var sequential_sim = SimScript.new()
	sequential_sim.step(sequential_buffer.sample(CombatSim.LIGHT), 0)
	assert(sequential_sim.attack_kind[0] == 1, "Initial LIGHT tap did not start a light strike")
	sequential_sim.step(sequential_buffer.sample(CombatSim.HEAVY), 0)
	assert(sequential_sim.attack_kind[0] == 4, "HEAVY did not link into the buffered LIGHT combo")

	# A movement contact and an attack contact must be aggregated together.
	_send_touch(controls, 0, false, Vector2.ZERO)
	_send_touch(controls, 1, false, Vector2.ZERO)
	var joystick_center := Vector2(viewport_size.x * 0.145, viewport_size.y * 0.805)
	_send_touch(controls, 2, true, joystick_center + Vector2(70.0, 0.0))
	_send_touch(controls, 3, true, controls._button_center("heavy", viewport_size))
	var move_attack_bits: int = controls.get_bits()
	assert((move_attack_bits & CombatSim.RIGHT) != 0, "Joystick direction was lost when attacking")
	assert((move_attack_bits & CombatSim.HEAVY) != 0, "Attack was lost while moving")

	# The setting can intentionally return to one active touch contact.
	controls.set_multi_touch_enabled(false)
	var single_bits: int = controls.get_bits()
	assert((single_bits & CombatSim.RIGHT) != 0 or (single_bits & CombatSim.HEAVY) != 0, "Single-touch mode lost its first contact")
	assert(not ((single_bits & CombatSim.RIGHT) != 0 and (single_bits & CombatSim.HEAVY) != 0), "Single-touch mode aggregated multiple contacts")

	# Keyboard/controller-style bitmasks still support directional + jump + heavy.
	var directional_sim = SimScript.new()
	directional_sim.step(CombatSim.RIGHT | CombatSim.JUMP | CombatSim.HEAVY, 0)
	assert(directional_sim.attack_kind[0] == 2, "Directional heavy attack did not start")
	assert(directional_sim.attack_height[0] == 2, "Jump + heavy did not produce a high strike")
	assert(directional_sim.attack_variant[0] == 1, "Forward + heavy did not produce a forward variant")

	print("Multi-touch and combo smoke test passed")
	quit(0)

func _send_touch(controls: Control, index: int, pressed: bool, position: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = position
	controls._input(event)
