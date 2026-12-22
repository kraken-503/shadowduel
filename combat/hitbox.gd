class_name Hitbox
extends RefCounted

const FP := 16

# Compact 1D side-plane reach with vertical bands. Coordinates use the same
# 1/16px fixed-point unit as CombatSim so results do not depend on render FPS.
static func overlaps(attacker_x: int, attacker_y: int, defender_x: int, defender_y: int, facing: int, reach_px: int, strike_level: int) -> bool:
	var signed_distance := (defender_x - attacker_x) * facing
	if signed_distance < 0 or signed_distance > reach_px * FP:
		return false
	match strike_level:
		0: # low: grounded legs / sweep band
			return defender_y <= 48 * FP
		1: # mid: body-height band
			return defender_y <= 122 * FP
		2: # high: head / aerial band
			return defender_y <= 220 * FP
	return false
