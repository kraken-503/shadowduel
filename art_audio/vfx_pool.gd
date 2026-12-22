extends Node2D

const CAPACITY := 48
var active := PackedByteArray()
var positions := PackedVector2Array()
var velocities := PackedVector2Array()
var life := PackedFloat32Array()
var max_life := PackedFloat32Array()
var sizes := PackedFloat32Array()
var tints: Array[Color] = []
var cursor := 0
var elapsed := 0.0

func _ready() -> void:
	active.resize(CAPACITY)
	positions.resize(CAPACITY)
	velocities.resize(CAPACITY)
	life.resize(CAPACITY)
	max_life.resize(CAPACITY)
	sizes.resize(CAPACITY)
	for i in CAPACITY:
		tints.append(Color(0.9, 0.78, 0.57, 1.0))

func burst(center: Vector2, heavy: bool = false, blocked: bool = false) -> void:
	var count := 14 if heavy else 8
	if blocked:
		count = 10
	for n in count:
		var slot := cursor
		cursor = (cursor + 1) % CAPACITY
		var seed := float((slot * 37 + int(elapsed * 1000.0) * 13 + n * 17) % 101)
		var angle := seed * 0.0622 + float(n) * 0.81
		var speed := 90.0 + float((slot * 19 + n * 23) % 125)
		active[slot] = 1
		positions[slot] = center
		velocities[slot] = Vector2(cos(angle), sin(angle)) * speed
		life[slot] = 0.18 + float((slot + n) % 5) * 0.035
		max_life[slot] = life[slot]
		sizes[slot] = 1.8 + float((slot + n) % 4) * 0.7
		if blocked:
			tints[slot] = Color(0.62, 0.84, 0.91, 1.0)
		elif heavy:
			tints[slot] = Color(1.0, 0.72, 0.42, 1.0)
		else:
			tints[slot] = Color(0.88, 0.9, 0.86, 1.0)
	queue_redraw()

func dust(center: Vector2) -> void:
	for n in 5:
		var slot := cursor
		cursor = (cursor + 1) % CAPACITY
		active[slot] = 1
		positions[slot] = center
		velocities[slot] = Vector2(float(n - 2) * 34.0, -38.0 - float(n % 2) * 22.0)
		life[slot] = 0.25
		max_life[slot] = 0.25
		sizes[slot] = 4.0 + float(n % 3) * 2.0
		tints[slot] = Color(0.55, 0.58, 0.6, 0.65)
	queue_redraw()

func _physics_process(delta: float) -> void:
	elapsed += delta
	var changed := false
	for i in CAPACITY:
		if active[i] == 0:
			continue
		changed = true
		life[i] -= delta
		if life[i] <= 0.0:
			active[i] = 0
			continue
		velocities[i].y += 120.0 * delta
		positions[i] += velocities[i] * delta
		velocities[i] *= 0.985
	if changed:
		queue_redraw()

func _draw() -> void:
	for i in CAPACITY:
		if active[i] == 0:
			continue
		var alpha := clampf(life[i] / maxf(0.001, max_life[i]), 0.0, 1.0)
		var color := tints[i]
		color.a *= alpha
		draw_circle(positions[i], sizes[i] * alpha, color)
		if sizes[i] > 3.0:
			draw_line(positions[i], positions[i] - velocities[i] * 0.025, color, 1.5, true)
