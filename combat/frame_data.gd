class_name FrameData
extends RefCounted

const KATANA := 0
const NAGINATA := 1
const DUAL_SAI := 2
const UNARMED := 3
const NODACHI := 4

# Tick-based frame data at 60 Hz. Startup excludes the first neutral/ready tick.
# Weapon trade-offs are explicit: naginata has the longest reach, nodachi has
# heavy impact and slow recovery, dual jitte are quick at close range, and
# unarmed strikes trade reach for speed.
# Attack kind 4 is the Light + Heavy combo link.
static func startup(weapon: int, attack: int) -> int:
	match attack:
		1:
			return 4 if weapon == DUAL_SAI or weapon == UNARMED else (7 if weapon == NODACHI else (6 if weapon == NAGINATA else 5))
		2:
			return 10 if weapon == DUAL_SAI or weapon == UNARMED else (16 if weapon == NODACHI else (14 if weapon == NAGINATA else 12))
		3:
			return 17 if weapon == NODACHI else (15 if weapon == NAGINATA else (12 if weapon == DUAL_SAI else 14))
		4:
			return 9 if weapon == DUAL_SAI or weapon == UNARMED else (14 if weapon == NODACHI else (12 if weapon == NAGINATA else 10))
	return 0

static func active(attack: int) -> int:
	match attack:
		1: return 3
		2: return 4
		3: return 5
		4: return 5
	return 0

static func recovery(weapon: int, attack: int) -> int:
	match attack:
		1: return 10 if weapon == DUAL_SAI or weapon == UNARMED else (17 if weapon == NODACHI else (15 if weapon == NAGINATA else 12))
		2: return 21 if weapon == DUAL_SAI or weapon == UNARMED else (35 if weapon == NODACHI else (28 if weapon == NAGINATA else 24))
		3: return 26 if weapon == DUAL_SAI else (38 if weapon == NODACHI else (34 if weapon == NAGINATA else 30))
		4: return 25 if weapon == DUAL_SAI or weapon == UNARMED else (38 if weapon == NODACHI else (31 if weapon == NAGINATA else 28))
	return 0

static func reach(weapon: int, attack: int) -> int:
	match weapon:
		KATANA:
			return 78 if attack == 1 else (92 if attack == 2 else (106 if attack == 4 else 112))
		NAGINATA:
			return 112 if attack == 1 else (136 if attack == 2 else (148 if attack == 4 else 158))
		DUAL_SAI:
			return 63 if attack == 1 else (72 if attack == 2 else (82 if attack == 4 else 86))
		UNARMED:
			return 52 if attack == 1 else (60 if attack == 2 else (68 if attack == 4 else 72))
		NODACHI:
			return 94 if attack == 1 else (118 if attack == 2 else (132 if attack == 4 else 142))
	return 78

static func damage(weapon: int, attack: int) -> int:
	match attack:
		1:
			return 52 if weapon == UNARMED else (82 if weapon == NODACHI else (64 if weapon == NAGINATA else (58 if weapon == DUAL_SAI else 70)))
		2:
			return 108 if weapon == UNARMED else (146 if weapon == NODACHI else (126 if weapon == NAGINATA else (96 if weapon == DUAL_SAI else 118)))
		3:
			return 165 if weapon == NODACHI else (138 if weapon == NAGINATA else (120 if weapon == DUAL_SAI else (128 if weapon == UNARMED else 148)))
		4:
			return 170 if weapon == NODACHI else (152 if weapon == NAGINATA else (132 if weapon == DUAL_SAI else (124 if weapon == UNARMED else 140)))
	return 0

static func stamina_cost(attack: int) -> int:
	match attack:
		1: return 35
		2: return 100
		3: return 280
		4: return 190
	return 0
