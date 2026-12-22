class_name CombatSim
extends RefCounted

# Deterministic, integer/fixed-point combat simulation. Positions and velocities
# are in 1/16th of a logical pixel; the renderer is deliberately kept separate.
const FrameDataScript = preload("res://combat/frame_data.gd")
const HitboxScript = preload("res://combat/hitbox.gd")

const FP := 16
const WORLD_LEFT := 70 * FP
const WORLD_RIGHT := 1210 * FP
const GROUND_Y := 594

const LEFT := 1
const RIGHT := 2
const JUMP := 4
const LIGHT := 8
const HEAVY := 16
const BLOCK := 32
const DASH := 64
const SPECIAL := 128
const DOWN := 256
const COMBO_LINK_TICKS := 8
const MAX_ROUNDS := 3
const ROUND_INTRO_TICKS := 150 # 2.5 seconds at 60 Hz
const FIGHT_BANNER_TICKS := 42 # keep the FIGHT! splash visible for 0.7 seconds after controls unlock
const ROUND_INTERMISSION_TICKS := 75
const COMBO_TIMEOUT_TICKS := 120 # 2 seconds between landed hits
const COMBO_BANNER_TICKS := 78

const KATANA := 0
const NAGINATA := 1
const DUAL_SAI := 2
const UNARMED := 3
const NODACHI := 4

var x := PackedInt32Array()
var height := PackedInt32Array()
var velocity_y := PackedInt32Array()
var knockback := PackedInt32Array()
var health := PackedInt32Array()
var stamina := PackedInt32Array()
var facing := PackedInt32Array()
var weapon := PackedInt32Array()
var attack_kind := PackedInt32Array()
var attack_frame := PackedInt32Array()
var attack_height := PackedInt32Array()
var attack_variant := PackedInt32Array()
var attack_landed := PackedByteArray()
var hitstun := PackedInt32Array()
var blockstun := PackedInt32Array()
var guard_break := PackedInt32Array()
var block_age := PackedInt32Array()
var dash_ticks := PackedInt32Array()
var invulnerable := PackedInt32Array()
var held_input := PackedInt32Array()
var previous_input := PackedInt32Array()
var rounds_won := PackedInt32Array()
var match_health_total := PackedInt32Array()
var combo_hits := PackedInt32Array()
var combo_timer := PackedInt32Array()
var combo_banner_ticks := PackedInt32Array()
var special_combo_ticks := PackedInt32Array()

var timer_ticks: int = 60 * 60
var round_number: int = 1
var intermission_ticks: int = 0
var round_intro_ticks: int = ROUND_INTRO_TICKS
var fight_banner_ticks: int = 0
var last_round_winner: int = -1
var hitstop_ticks: int = 0
var camera_shake_ticks: int = 0
var finished: bool = false
var winner: int = -1
var sim_tick: int = 0

func _init() -> void:
	reset_match()

func reset_match() -> void:
	x = PackedInt32Array([390 * FP, 890 * FP])
	height = PackedInt32Array([0, 0])
	velocity_y = PackedInt32Array([0, 0])
	knockback = PackedInt32Array([0, 0])
	health = PackedInt32Array([1000, 1000])
	stamina = PackedInt32Array([1000, 1000])
	facing = PackedInt32Array([1, -1])
	weapon = PackedInt32Array([KATANA, NAGINATA])
	attack_kind = PackedInt32Array([0, 0])
	attack_frame = PackedInt32Array([0, 0])
	attack_height = PackedInt32Array([1, 1])
	attack_variant = PackedInt32Array([0, 0])
	attack_landed = PackedByteArray([0, 0])
	hitstun = PackedInt32Array([0, 0])
	blockstun = PackedInt32Array([0, 0])
	guard_break = PackedInt32Array([0, 0])
	block_age = PackedInt32Array([999, 999])
	dash_ticks = PackedInt32Array([0, 0])
	invulnerable = PackedInt32Array([0, 0])
	held_input = PackedInt32Array([0, 0])
	previous_input = PackedInt32Array([0, 0])
	rounds_won = PackedInt32Array([0, 0])
	match_health_total = PackedInt32Array([0, 0])
	combo_hits = PackedInt32Array([0, 0])
	combo_timer = PackedInt32Array([0, 0])
	combo_banner_ticks = PackedInt32Array([0, 0])
	special_combo_ticks = PackedInt32Array([0, 0])
	timer_ticks = 60 * 60
	round_number = 1
	intermission_ticks = 0
	round_intro_ticks = ROUND_INTRO_TICKS
	fight_banner_ticks = 0
	last_round_winner = -1
	hitstop_ticks = 0
	camera_shake_ticks = 0
	finished = false
	winner = -1
	sim_tick = 0

func set_weapon(player: int, style: int) -> void:
	if player >= 0 and player < 2:
		weapon[player] = clampi(style, KATANA, NODACHI)

func step(input_a: int, input_b: int) -> void:
	if finished:
		return
	sim_tick += 1
	if camera_shake_ticks > 0:
		camera_shake_ticks -= 1
	if hitstop_ticks > 0:
		hitstop_ticks -= 1
		return
	if round_intro_ticks > 0:
		round_intro_ticks -= 1
		if round_intro_ticks == 0:
			fight_banner_ticks = FIGHT_BANNER_TICKS
		return
	if intermission_ticks > 0:
		intermission_ticks -= 1
		if intermission_ticks == 0 and not finished:
			_reset_round_state()
		return

	_advance_combo_timers()
	if fight_banner_ticks > 0:
		fight_banner_ticks -= 1
	_update_player(0, input_a)
	_update_player(1, input_b)
	_update_attacks(0, 1)
	_update_attacks(1, 0)
	_update_positions()

	if timer_ticks > 0:
		timer_ticks -= 1
	if health[0] <= 0 or health[1] <= 0 or timer_ticks <= 0:
		_finish_round()

func _advance_combo_timers() -> void:
	for p in 2:
		if combo_timer[p] > 0:
			combo_timer[p] -= 1
			if combo_timer[p] == 0:
				combo_hits[p] = 0
		if combo_banner_ticks[p] > 0:
			combo_banner_ticks[p] -= 1
		if special_combo_ticks[p] > 0:
			special_combo_ticks[p] -= 1

func _register_combo_hit(attacker: int, defender: int) -> void:
	if combo_timer[attacker] > 0:
		combo_hits[attacker] += 1
	else:
		combo_hits[attacker] = 1
	combo_timer[attacker] = COMBO_TIMEOUT_TICKS
	if combo_hits[attacker] >= 2:
		combo_banner_ticks[attacker] = COMBO_BANNER_TICKS
	if attack_kind[attacker] == 4:
		special_combo_ticks[attacker] = COMBO_BANNER_TICKS
	# Taking a clean hit interrupts the defender's active combo chain.
	combo_hits[defender] = 0
	combo_timer[defender] = 0
	combo_banner_ticks[defender] = 0
	special_combo_ticks[defender] = 0

func _update_player(p: int, bits: int) -> void:
	held_input[p] = bits
	var previous_bits := previous_input[p]
	var was_blocking := (previous_bits & BLOCK) != 0
	var blocking := (bits & BLOCK) != 0
	if blocking and not was_blocking:
		block_age[p] = 0
	elif blocking:
		block_age[p] += 1
	else:
		block_age[p] = 999

	if hitstun[p] > 0:
		hitstun[p] -= 1
		knockback[p] = int(float(knockback[p] * 82) / 100.0)
		previous_input[p] = bits
		return
	if guard_break[p] > 0:
		guard_break[p] -= 1
		previous_input[p] = bits
		return
	if blockstun[p] > 0:
		blockstun[p] -= 1
		previous_input[p] = bits
		return

	if invulnerable[p] > 0:
		invulnerable[p] -= 1
	if dash_ticks[p] > 0:
		dash_ticks[p] -= 1
		x[p] += facing[p] * 78
		stamina[p] = maxi(0, stamina[p] - 1)
	elif attack_kind[p] == 0 and not blocking:
		var direction := 0
		if (bits & LEFT) != 0:
			direction -= 1
		if (bits & RIGHT) != 0:
			direction += 1
		var move_speed := 56
		if height[p] > 0:
			move_speed = 42
		if (bits & DOWN) != 0:
			move_speed = 34
		x[p] += direction * move_speed
		if direction != 0:
			knockback[p] = 0
		if (bits & DASH) != 0 and (previous_bits & DASH) == 0 and stamina[p] >= 70:
			dash_ticks[p] = 7
			invulnerable[p] = 4
			stamina[p] -= 70
		if (bits & JUMP) != 0 and (previous_bits & JUMP) == 0 and height[p] == 0:
			velocity_y[p] = 226
			stamina[p] = maxi(0, stamina[p] - 10)
		if (bits & SPECIAL) != 0 and stamina[p] >= 280:
			_start_attack(p, 3, bits)
		elif (bits & LIGHT) != 0 and (bits & HEAVY) != 0:
			# Press LIGHT + HEAVY together (or within the input-buffer window)
			# to perform a stronger combo strike. Both bits travel in the same
			# existing 16-bit input field, so the LAN protocol remains unchanged.
			if stamina[p] >= _attack_cost(4):
				_start_attack(p, 4, bits)
			elif stamina[p] >= _attack_cost(2):
				_start_attack(p, 2, bits)
			else:
				_start_attack(p, 1, bits)
		elif (bits & HEAVY) != 0:
			_start_attack(p, 2, bits)
		elif (bits & LIGHT) != 0:
			_start_attack(p, 1, bits)
	elif attack_kind[p] != 0:
		if not _try_upgrade_to_combo(p, bits):
			attack_frame[p] += 1
			if attack_frame[p] >= _attack_total_frames(p):
				attack_kind[p] = 0
				attack_frame[p] = 0
				attack_landed[p] = 0

	if blocking:
		stamina[p] = maxi(0, stamina[p] - 3)
	else:
		stamina[p] = mini(1000, stamina[p] + 2)
	previous_input[p] = bits

func _start_attack(p: int, kind: int, bits: int) -> void:
	if attack_kind[p] != 0 or stamina[p] < _attack_cost(kind):
		return
	attack_kind[p] = kind
	attack_frame[p] = 0
	attack_landed[p] = 0
	_set_attack_pose_metadata(p, bits)
	stamina[p] -= _attack_cost(kind)

func _try_upgrade_to_combo(p: int, bits: int) -> bool:
	if attack_kind[p] != 1 and attack_kind[p] != 2:
		return false
	if attack_frame[p] > COMBO_LINK_TICKS or attack_landed[p] != 0:
		return false
	var attack_chord := bits & (LIGHT | HEAVY)
	if attack_chord != (LIGHT | HEAVY):
		return false
	var extra_cost: int = _attack_cost(4) - _attack_cost(attack_kind[p])
	if stamina[p] < extra_cost:
		return false
	stamina[p] -= extra_cost
	attack_kind[p] = 4
	attack_frame[p] = 0
	attack_landed[p] = 0
	_set_attack_pose_metadata(p, bits)
	return true

func _set_attack_pose_metadata(p: int, bits: int) -> void:
	if (bits & DOWN) != 0:
		attack_height[p] = 0 # low
	elif (bits & JUMP) != 0 or height[p] > 0:
		attack_height[p] = 2 # high
	else:
		attack_height[p] = 1 # mid
	var toward := ((facing[p] > 0 and (bits & RIGHT) != 0) or (facing[p] < 0 and (bits & LEFT) != 0))
	var away := ((facing[p] > 0 and (bits & LEFT) != 0) or (facing[p] < 0 and (bits & RIGHT) != 0))
	attack_variant[p] = 1 if toward else (2 if away else 0)

func _attack_cost(kind: int) -> int:
	return FrameDataScript.stamina_cost(kind)

func _startup(p: int) -> int:
	return FrameDataScript.startup(weapon[p], attack_kind[p])

func _active(p: int) -> int:
	return FrameDataScript.active(attack_kind[p])

func _recovery(p: int) -> int:
	return FrameDataScript.recovery(weapon[p], attack_kind[p])

func _attack_total_frames(p: int) -> int:
	return _startup(p) + _active(p) + _recovery(p)

func _attack_reach(p: int) -> int:
	var base := FrameDataScript.reach(weapon[p], attack_kind[p])
	if attack_variant[p] == 1:
		return base + 14
	if attack_variant[p] == 2:
		return maxi(30, base - 8)
	return base

func _attack_damage(p: int) -> int:
	var base := FrameDataScript.damage(weapon[p], attack_kind[p])
	if attack_variant[p] == 2 and attack_kind[p] == 2:
		return base + 8
	if attack_variant[p] == 1 and attack_kind[p] == 1:
		return base + 4
	return base

func _update_attacks(attacker: int, defender: int) -> void:
	if attack_kind[attacker] == 0 or attack_landed[attacker] != 0:
		return
	var frame := attack_frame[attacker]
	if frame < _startup(attacker) or frame >= _startup(attacker) + _active(attacker):
		return
	if invulnerable[defender] > 0:
		return
	if not HitboxScript.overlaps(x[attacker], height[attacker], x[defender], height[defender], facing[attacker], _attack_reach(attacker), attack_height[attacker]):
		return
	attack_landed[attacker] = 1
	var damage := _attack_damage(attacker)
	var blocking := (held_input[defender] & BLOCK) != 0 and facing[defender] == (1 if x[attacker] > x[defender] else -1)
	if blocking and attack_height[attacker] == 0 and (held_input[defender] & DOWN) == 0:
		blocking = false
	if blocking:
		combo_hits[attacker] = 0
		combo_timer[attacker] = 0
		combo_banner_ticks[attacker] = 0
		special_combo_ticks[attacker] = 0
		if block_age[defender] <= 3 and stamina[defender] > 100:
			stamina[defender] = mini(1000, stamina[defender] + 55)
			hitstun[attacker] = maxi(hitstun[attacker], 13)
			knockback[attacker] = -facing[defender] * 88
			camera_shake_ticks = maxi(camera_shake_ticks, 3)
		else:
			var chip := maxi(3, int(float(damage * 16) / 100.0))
			health[defender] = maxi(0, health[defender] - chip)
			stamina[defender] = maxi(0, stamina[defender] - int(float(damage * 135) / 100.0))
			blockstun[defender] = maxi(blockstun[defender], 5)
			if stamina[defender] == 0:
				guard_break[defender] = 34
				blockstun[defender] = 0
			hitstop_ticks = maxi(hitstop_ticks, 2 if attack_kind[attacker] == 1 else 3)
	else:
		health[defender] = maxi(0, health[defender] - damage)
		hitstun[defender] = maxi(hitstun[defender], 14 if attack_kind[attacker] == 1 else (22 if attack_kind[attacker] == 2 else 26))
		knockback[defender] = facing[attacker] * (82 if attack_kind[attacker] == 1 else (136 if attack_kind[attacker] == 2 else 168))
		height[defender] = maxi(height[defender], 16 * FP if attack_kind[attacker] != 1 else 0)
		hitstop_ticks = maxi(hitstop_ticks, 2 if attack_kind[attacker] == 1 else (4 if attack_kind[attacker] == 2 else 4))
		camera_shake_ticks = maxi(camera_shake_ticks, 8 if attack_kind[attacker] != 1 else 4)
		_register_combo_hit(attacker, defender)

func _update_positions() -> void:
	for p in 2:
		if hitstun[p] > 0 and knockback[p] != 0:
			x[p] += knockback[p]
			knockback[p] = int(float(knockback[p] * 82) / 100.0)
		if height[p] > 0 or velocity_y[p] != 0:
			height[p] += velocity_y[p]
			velocity_y[p] -= 11
			if height[p] <= 0:
				height[p] = 0
				velocity_y[p] = 0
		x[p] = clampi(x[p], WORLD_LEFT, WORLD_RIGHT)
	if x[0] <= x[1]:
		facing[0] = 1
		facing[1] = -1
	else:
		facing[0] = -1
		facing[1] = 1

func _finish_round() -> void:
	last_round_winner = -1
	if health[0] > health[1]:
		rounds_won[0] += 1
		last_round_winner = 0
	elif health[1] > health[0]:
		rounds_won[1] += 1
		last_round_winner = 1
	# A round timeout with equal health is recorded as a draw, not awarded
	# arbitrarily. Aggregate remaining health resolves a tied three-round match.
	match_health_total[0] += health[0]
	match_health_total[1] += health[1]

	# Best-of-three: the first fighter to two round wins takes the match.
	# Round three is only needed when neither fighter has reached two wins.
	if rounds_won[0] >= 2:
		winner = 0
		finished = true
	elif rounds_won[1] >= 2:
		winner = 1
		finished = true
	elif round_number >= MAX_ROUNDS:
		if rounds_won[0] > rounds_won[1]:
			winner = 0
		elif rounds_won[1] > rounds_won[0]:
			winner = 1
		elif match_health_total[0] > match_health_total[1]:
			winner = 0
		elif match_health_total[1] > match_health_total[0]:
			winner = 1
		else:
			winner = -1
		finished = true
	else:
		intermission_ticks = ROUND_INTERMISSION_TICKS
		round_number += 1

func _reset_round_state() -> void:
	x[0] = 390 * FP
	x[1] = 890 * FP
	facing[0] = 1
	facing[1] = -1
	height[0] = 0
	height[1] = 0
	velocity_y[0] = 0
	velocity_y[1] = 0
	knockback[0] = 0
	knockback[1] = 0
	health[0] = 1000
	health[1] = 1000
	stamina[0] = 1000
	stamina[1] = 1000
	attack_kind[0] = 0
	attack_kind[1] = 0
	attack_frame[0] = 0
	attack_frame[1] = 0
	attack_height[0] = 1
	attack_height[1] = 1
	attack_variant[0] = 0
	attack_variant[1] = 0
	attack_landed[0] = 0
	attack_landed[1] = 0
	hitstun[0] = 0
	hitstun[1] = 0
	blockstun[0] = 0
	blockstun[1] = 0
	guard_break[0] = 0
	guard_break[1] = 0
	block_age[0] = 999
	block_age[1] = 999
	dash_ticks[0] = 0
	dash_ticks[1] = 0
	invulnerable[0] = 0
	invulnerable[1] = 0
	held_input[0] = 0
	held_input[1] = 0
	previous_input[0] = 0
	previous_input[1] = 0
	timer_ticks = 60 * 60
	hitstop_ticks = 0
	camera_shake_ticks = 0
	round_intro_ticks = ROUND_INTRO_TICKS
	fight_banner_ticks = 0
	for p in 2:
		combo_hits[p] = 0
		combo_timer[p] = 0
		combo_banner_ticks[p] = 0
		special_combo_ticks[p] = 0

func checksum() -> int:
	var h := 146959810
	for p in 2:
		h = int((h ^ x[p]) * 16777619) & 0x7fffffff
		h = int((h ^ height[p]) * 16777619) & 0x7fffffff
		h = int((h ^ velocity_y[p]) * 16777619) & 0x7fffffff
		h = int((h ^ knockback[p]) * 16777619) & 0x7fffffff
		h = int((h ^ health[p]) * 16777619) & 0x7fffffff
		h = int((h ^ stamina[p]) * 16777619) & 0x7fffffff
		h = int((h ^ facing[p]) * 16777619) & 0x7fffffff
		h = int((h ^ weapon[p]) * 16777619) & 0x7fffffff
		h = int((h ^ attack_kind[p]) * 16777619) & 0x7fffffff
		h = int((h ^ attack_frame[p]) * 16777619) & 0x7fffffff
		h = int((h ^ attack_height[p]) * 16777619) & 0x7fffffff
		h = int((h ^ attack_variant[p]) * 16777619) & 0x7fffffff
		h = int((h ^ int(attack_landed[p])) * 16777619) & 0x7fffffff
		h = int((h ^ hitstun[p]) * 16777619) & 0x7fffffff
		h = int((h ^ blockstun[p]) * 16777619) & 0x7fffffff
		h = int((h ^ guard_break[p]) * 16777619) & 0x7fffffff
		h = int((h ^ block_age[p]) * 16777619) & 0x7fffffff
		h = int((h ^ dash_ticks[p]) * 16777619) & 0x7fffffff
		h = int((h ^ invulnerable[p]) * 16777619) & 0x7fffffff
		h = int((h ^ held_input[p]) * 16777619) & 0x7fffffff
		h = int((h ^ previous_input[p]) * 16777619) & 0x7fffffff
		h = int((h ^ rounds_won[p]) * 16777619) & 0x7fffffff
		h = int((h ^ match_health_total[p]) * 16777619) & 0x7fffffff
		h = int((h ^ combo_hits[p]) * 16777619) & 0x7fffffff
		h = int((h ^ combo_timer[p]) * 16777619) & 0x7fffffff
		h = int((h ^ combo_banner_ticks[p]) * 16777619) & 0x7fffffff
		h = int((h ^ special_combo_ticks[p]) * 16777619) & 0x7fffffff
	h = int((h ^ timer_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ round_number) * 16777619) & 0x7fffffff
	h = int((h ^ intermission_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ round_intro_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ fight_banner_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ last_round_winner) * 16777619) & 0x7fffffff
	h = int((h ^ hitstop_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ camera_shake_ticks) * 16777619) & 0x7fffffff
	h = int((h ^ sim_tick) * 16777619) & 0x7fffffff
	h = int((h ^ int(finished)) * 16777619) & 0x7fffffff
	h = int((h ^ winner) * 16777619) & 0x7fffffff
	return h

func timer_seconds() -> int:
	return ceili(float(timer_ticks) / 60.0)

func is_round_over() -> bool:
	return finished or intermission_ticks > 0
