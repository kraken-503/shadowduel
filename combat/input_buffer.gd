class_name InputBuffer
extends RefCounted

# Nine simulation ticks = 150 ms at 60 Hz. Movement/guard remain held;
# attack/dash/special edges are latched briefly to tolerate touch latency.
const BUFFER_TICKS := 9
const EDGE_BITS := [8, 16, 64, 128, 4]
var ttl := PackedInt32Array()
var previous: int = 0

func _init() -> void:
	ttl.resize(5)
	for i in 5:
		ttl[i] = 0

func sample(raw: int) -> int:
	for i in 5:
		var bit: int = EDGE_BITS[i]
		if (raw & bit) != 0 and (previous & bit) == 0:
			ttl[i] = BUFFER_TICKS
		elif ttl[i] > 0:
			ttl[i] -= 1
	var edge_mask := 0
	for i in 5:
		edge_mask |= EDGE_BITS[i]
	var result := raw & ~edge_mask
	for i in 5:
		if ttl[i] > 0:
			result |= EDGE_BITS[i]
	previous = raw
	return result

func reset() -> void:
	previous = 0
	for i in 5:
		ttl[i] = 0
