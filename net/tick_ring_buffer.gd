class_name TickRingBuffer
extends RefCounted

# Reusable fixed-size tick slots. Capacity must be a power of two so indexing
# is a bit-mask rather than a modulo operation.
var capacity: int
var mask: int
var tags := PackedInt32Array()
var value_a := PackedInt32Array()
var value_b := PackedInt32Array()
var value_c := PackedInt32Array()

func _init(slot_count: int = 512) -> void:
	capacity = maxi(8, slot_count)
	if (capacity & (capacity - 1)) != 0:
		capacity = 512
	mask = capacity - 1
	tags.resize(capacity)
	value_a.resize(capacity)
	value_b.resize(capacity)
	value_c.resize(capacity)
	clear()

func clear() -> void:
	tags.fill(-1)
	value_a.fill(0)
	value_b.fill(0)
	value_c.fill(0)

func put(tick: int, a: int, b: int = 0, c: int = 0) -> void:
	var slot := tick & mask
	tags[slot] = tick
	value_a[slot] = a
	value_b[slot] = b
	value_c[slot] = c

func has_tick(tick: int) -> bool:
	return tags[tick & mask] == tick

func read_a(tick: int) -> int:
	var slot := tick & mask
	return value_a[slot] if tags[slot] == tick else 0

func read_b(tick: int) -> int:
	var slot := tick & mask
	return value_b[slot] if tags[slot] == tick else 0

func read_c(tick: int) -> int:
	var slot := tick & mask
	return value_c[slot] if tags[slot] == tick else 0

func clear_tick(tick: int) -> void:
	var slot := tick & mask
	if tags[slot] == tick:
		tags[slot] = -1
