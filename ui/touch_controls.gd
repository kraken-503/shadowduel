extends Control

const LEFT := CombatSim.LEFT
const RIGHT := CombatSim.RIGHT
const JUMP := CombatSim.JUMP
const LIGHT := CombatSim.LIGHT
const HEAVY := CombatSim.HEAVY
const BLOCK := CombatSim.BLOCK
const DASH := CombatSim.DASH
const SPECIAL := CombatSim.SPECIAL
const DOWN := CombatSim.DOWN
const TOUCH_SLOTS := 16

var active := true
var multi_touch_enabled := true
var opacity := 0.58
var button_scale := 1.0
var _touch_positions := PackedVector2Array()
var _touch_active := PackedByteArray()
var _triangle_points := PackedVector2Array()
var _last_bits: int = 0

func _ready() -> void:
	# Ignore GUI mouse picking, but continue receiving raw screen-touch events
	# through _input so every finger is tracked independently.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_positions.resize(TOUCH_SLOTS)
	_touch_active.resize(TOUCH_SLOTS)
	_triangle_points.resize(3)
	set_process_input(true)
	queue_redraw()

func set_active(value: bool) -> void:
	active = value
	if not active:
		_touch_active.fill(0)
		_last_bits = 0
	queue_redraw()

func set_multi_touch_enabled(value: bool) -> void:
	multi_touch_enabled = value
	if not multi_touch_enabled:
		# Retain the first active contact only while single-touch mode is selected.
		var kept := -1
		for i in TOUCH_SLOTS:
			if _touch_active[i] != 0:
				if kept < 0:
					kept = i
				else:
					_touch_active[i] = 0
	_last_bits = get_bits()
	queue_redraw()

func set_opacity(value: float) -> void:
	opacity = clampf(value, 0.18, 0.9)
	queue_redraw()

func set_button_scale(value: float) -> void:
	button_scale = clampf(value, 0.75, 1.3)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index >= 0 and touch.index < TOUCH_SLOTS:
			if touch.pressed:
				if multi_touch_enabled or _first_active_touch() < 0 or _touch_active[touch.index] != 0:
					_touch_active[touch.index] = 1
					_touch_positions[touch.index] = touch.position
			else:
				_touch_active[touch.index] = 0
			_update_touch_state()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index >= 0 and drag.index < TOUCH_SLOTS and _touch_active[drag.index] != 0:
			_touch_positions[drag.index] = drag.position
			_update_touch_state()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_touch_active.fill(0)
		_last_bits = 0
		queue_redraw()

func _first_active_touch() -> int:
	for i in TOUCH_SLOTS:
		if _touch_active[i] != 0:
			return i
	return -1

func _update_touch_state() -> void:
	_last_bits = get_bits()
	queue_redraw()

func get_bits() -> int:
	if not active:
		_last_bits = 0
		return 0
	var result: int = 0
	var size := get_viewport_rect().size
	for i in TOUCH_SLOTS:
		if _touch_active[i] == 0:
			continue
		result |= _bits_for_contact(_touch_positions[i], size)
		if not multi_touch_enabled:
			break
	_last_bits = result
	return result

func _bits_for_contact(point: Vector2, size: Vector2) -> int:
	# One contact contributes one control zone. Contributions from separate
	# touch indices are OR-combined by get_bits(), enabling true multi-touch.
	var joystick := Vector2(size.x * 0.145, size.y * 0.805)
	if point.x < size.x * 0.43 and point.y > size.y * 0.47:
		var delta := point - joystick
		var result: int = 0
		if delta.x < -24.0 * button_scale:
			result |= LEFT
		elif delta.x > 24.0 * button_scale:
			result |= RIGHT
		if delta.y < -28.0 * button_scale:
			result |= JUMP
		elif delta.y > 34.0 * button_scale:
			result |= DOWN
		return result

	if point.distance_to(_button_center("block", size)) <= 40.0 * button_scale:
		return BLOCK
	if point.distance_to(_button_center("light", size)) <= 45.0 * button_scale:
		return LIGHT
	if point.distance_to(_button_center("heavy", size)) <= 45.0 * button_scale:
		return HEAVY
	if point.distance_to(_button_center("dash", size)) <= 38.0 * button_scale:
		return DASH
	if point.distance_to(_button_center("special", size)) <= 38.0 * button_scale:
		return SPECIAL
	return 0

func _button_center(which: String, size: Vector2) -> Vector2:
	match which:
		"block": return Vector2(size.x * 0.765, size.y * 0.655)
		"light": return Vector2(size.x * 0.855, size.y * 0.805)
		"heavy": return Vector2(size.x * 0.955, size.y * 0.805)
		"dash": return Vector2(size.x * 0.755, size.y * 0.855)
		"special": return Vector2(size.x * 0.955, size.y * 0.625)
	return Vector2.ZERO

func _draw() -> void:
	if not active:
		return
	var size := get_viewport_rect().size
	var alpha := opacity
	var joystick := Vector2(size.x * 0.145, size.y * 0.805)
	var radius := 106.0 * button_scale
	draw_circle(joystick, radius, Color(0.055, 0.075, 0.09, alpha * 0.34))
	draw_arc(joystick, radius, 0.0, TAU, 64, Color(0.82, 0.86, 0.9, alpha * 0.78), 2.2, true)
	draw_circle(joystick, radius * 0.48, Color(0.72, 0.78, 0.82, alpha * 0.19))
	draw_arc(joystick, radius * 0.48, 0.0, TAU, 48, Color(0.94, 0.96, 0.98, alpha * 0.5), 1.4, true)
	_draw_triangle(joystick + Vector2(0, -radius + 20), Vector2.UP, alpha)
	_draw_triangle(joystick + Vector2(0, radius - 20), Vector2.DOWN, alpha)
	_draw_triangle(joystick + Vector2(-radius + 20, 0), Vector2.LEFT, alpha)
	_draw_triangle(joystick + Vector2(radius - 20, 0), Vector2.RIGHT, alpha)
	_draw_button("GUARD", _button_center("block", size), 39.0 * button_scale, alpha, false, (_last_bits & BLOCK) != 0)
	_draw_button("LIGHT", _button_center("light", size), 44.0 * button_scale, alpha, false, (_last_bits & LIGHT) != 0)
	_draw_button("HEAVY", _button_center("heavy", size), 44.0 * button_scale, alpha, true, (_last_bits & HEAVY) != 0)
	_draw_button("DASH", _button_center("dash", size), 37.0 * button_scale, alpha, false, (_last_bits & DASH) != 0)
	_draw_button("KI", _button_center("special", size), 37.0 * button_scale, alpha, true, (_last_bits & SPECIAL) != 0)

func _draw_button(label: String, center: Vector2, radius: float, alpha: float, accent: bool, pressed: bool) -> void:
	var fill := Color(0.18, 0.22, 0.25, alpha * 0.72) if pressed else Color(0.08, 0.105, 0.13, alpha * 0.4)
	var edge := Color(1.0, 0.91, 0.68, alpha) if accent or pressed else Color(0.82, 0.87, 0.92, alpha * 0.72)
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 48, edge, 2.4 if pressed else 2.0, true)
	var font := ThemeDB.fallback_font
	var font_size := 12 if label.length() > 4 else 15
	draw_string(font, center + Vector2(-radius * 0.46, 5), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 0.92, font_size, Color(0.99, 0.98, 0.94, alpha))

func _draw_triangle(center: Vector2, direction: Vector2, alpha: float) -> void:
	var side := Vector2(-direction.y, direction.x) * 8.0
	var tip := center + direction * 8.0
	var base := center - direction * 4.0
	_triangle_points[0] = tip
	_triangle_points[1] = base + side
	_triangle_points[2] = base - side
	draw_colored_polygon(_triangle_points, Color(0.92, 0.94, 0.96, alpha * 0.68))
