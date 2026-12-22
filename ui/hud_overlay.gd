extends Control

const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")
const MAX_ROUNDS := 3

var simulation: CombatSim
var debug_visible := false
var ping_ms := -1
var net_label := "LOCAL PRACTICE"
var desync := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if simulation == null:
		return
	var size := get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var white := Color(0.92, 0.94, 0.95, 0.96)
	var muted := Color(0.72, 0.77, 0.81, 0.86)
	var p1x := 38.0
	var p2x := size.x - 38.0 - 432.0
	var fighter_one_name := ArchetypesScript.get_character_name(int(simulation.weapon[0])).to_upper()
	var fighter_two_name := ArchetypesScript.get_character_name(int(simulation.weapon[1])).to_upper()
	_draw_player_bar(p1x, 30.0, 432.0, simulation.health[0], simulation.stamina[0], "%s · PLAYER 01" % fighter_one_name, false)
	_draw_player_bar(p2x, 30.0, 432.0, simulation.health[1], simulation.stamina[1], "%s · PLAYER 02" % fighter_two_name, true)
	var center_x := size.x * 0.5
	draw_string(font, Vector2(center_x - 42, 46), "%02d" % simulation.timer_seconds(), HORIZONTAL_ALIGNMENT_CENTER, 84, 33, white)
	draw_string(font, Vector2(center_x - 72, 68), "ROUND %d / %d" % [mini(simulation.round_number, MAX_ROUNDS), MAX_ROUNDS], HORIZONTAL_ALIGNMENT_CENTER, 144, 12, muted)
	for p in 2:
		for round_index in MAX_ROUNDS:
			var cx := p1x + 4.0 + round_index * 17.0 if p == 0 else p2x + 4.0 + round_index * 17.0
			if simulation.rounds_won[p] > round_index:
				draw_circle(Vector2(cx, 88), 4.5, Color(0.96, 0.66, 0.34, 0.98))
			else:
				draw_arc(Vector2(cx, 88), 4.5, 0, TAU, 20, Color(0.83, 0.86, 0.89, 0.4), 1.1, true)
	if debug_visible:
		_draw_debug(font, white, muted)
	if desync:
		draw_string(font, Vector2(center_x - 100, 112), "DESYNC DETECTED", HORIZONTAL_ALIGNMENT_CENTER, 200, 15, Color(1.0, 0.43, 0.34, 1.0))

	if simulation.finished:
		var winner_text := "DRAW" if simulation.winner < 0 else ("PLAYER 01 WINS" if simulation.winner == 0 else "PLAYER 02 WINS")
		draw_rect(Rect2(center_x - 240, 236, 480, 154), Color(0.012, 0.018, 0.028, 0.86))
		draw_rect(Rect2(center_x - 240, 236, 480, 3), Color(0.91, 0.63, 0.34, 0.98))
		_draw_outlined_text(font, winner_text, Vector2(center_x - 215, 302), 430.0, 33, Color(0.98, 0.91, 0.76, 1.0))
		var rounds_played := simulation.round_number
		var result_detail := "%d ROUNDS PLAYED · %d–%d" % [rounds_played, simulation.rounds_won[0], simulation.rounds_won[1]]
		draw_string(font, Vector2(center_x - 215, 338), result_detail, HORIZONTAL_ALIGNMENT_CENTER, 430, 13, muted)
	elif simulation.round_intro_ticks > 0:
		_draw_round_intro(font, size)
	elif simulation.fight_banner_ticks > 0:
		_draw_fight_banner(font, size)
	elif simulation.intermission_ticks > 0:
		var round_result := "ROUND %d · DRAW" % (simulation.round_number - 1)
		if simulation.last_round_winner == 0:
			round_result = "PLAYER 01 TAKES ROUND %d" % (simulation.round_number - 1)
		elif simulation.last_round_winner == 1:
			round_result = "PLAYER 02 TAKES ROUND %d" % (simulation.round_number - 1)
		draw_rect(Rect2(center_x - 250, 250, 500, 104), Color(0.012, 0.018, 0.028, 0.78))
		draw_rect(Rect2(center_x - 250, 250, 500, 2), Color(0.82, 0.58, 0.34, 0.88))
		_draw_outlined_text(font, round_result, Vector2(center_x - 235, 301), 470.0, 23, Color(0.96, 0.85, 0.68, 1.0))
		draw_string(font, Vector2(center_x - 230, 329), "NEXT ROUND IN %d" % ceili(float(simulation.intermission_ticks) / 60.0), HORIZONTAL_ALIGNMENT_CENTER, 460, 12, muted)

	_draw_combo_callouts(font, size)
	if not net_label.is_empty():
		draw_string(font, Vector2(18, size.y - 16), net_label, HORIZONTAL_ALIGNMENT_LEFT, 250, 11, Color(0.8, 0.84, 0.87, 0.52))

func _draw_round_intro(font: Font, size: Vector2) -> void:
	var center_x := size.x * 0.5
	var panel := Rect2(center_x - 230.0, 238.0, 460.0, 126.0)
	draw_rect(panel, Color(0.012, 0.018, 0.028, 0.78))
	draw_rect(Rect2(panel.position.x, panel.position.y, panel.size.x, 3.0), Color(0.91, 0.63, 0.34, 0.96))
	_draw_outlined_text(font, "ROUND %d" % simulation.round_number, Vector2(center_x - 210.0, 309.0), 420.0, 39, Color(0.97, 0.91, 0.79, 1.0))
	draw_string(font, Vector2(center_x - 210.0, 339.0), "THREE-ROUND DUEL", HORIZONTAL_ALIGNMENT_CENTER, 420.0, 12, Color(0.78, 0.82, 0.84, 0.9))

func _draw_fight_banner(font: Font, size: Vector2) -> void:
	var center_x := size.x * 0.5
	var alpha := clampf(float(simulation.fight_banner_ticks) / 14.0, 0.0, 1.0)
	var panel := Rect2(center_x - 230.0, 238.0, 460.0, 126.0)
	draw_rect(panel, Color(0.012, 0.018, 0.028, 0.78 * alpha))
	draw_rect(Rect2(panel.position.x, panel.position.y, panel.size.x, 3.0), Color(1.0, 0.58, 0.24, 0.96 * alpha))
	_draw_outlined_text(font, "FIGHT!", Vector2(center_x - 210.0, 309.0), 420.0, 52, Color(1.0, 0.70, 0.34, alpha))
	draw_string(font, Vector2(center_x - 210.0, 339.0), "MAKE YOUR MOVE", HORIZONTAL_ALIGNMENT_CENTER, 420.0, 12, Color(0.9, 0.87, 0.82, 0.9 * alpha))

func _draw_combo_callouts(font: Font, size: Vector2) -> void:
	for p in 2:
		var is_special := simulation.special_combo_ticks[p] > 0
		var has_chain := simulation.combo_banner_ticks[p] > 0 and simulation.combo_hits[p] >= 2
		if not is_special and not has_chain:
			continue
		var remaining := simulation.special_combo_ticks[p] if is_special else simulation.combo_banner_ticks[p]
		var alpha := clampf(float(remaining) / 18.0, 0.0, 1.0)
		var pulse := 1.0 + sin(float(simulation.sim_tick) * 0.31) * 0.035
		var center_x := size.x * (0.245 if p == 0 else 0.755)
		var top := 322.0 + (sin(float(simulation.sim_tick) * 0.22) * 3.0)
		var panel := Rect2(center_x - 139.0, top - 47.0, 278.0, 91.0)
		draw_rect(panel, Color(0.008, 0.012, 0.021, 0.70 * alpha))
		var accent := Color(1.0, 0.49, 0.22, alpha) if is_special else (Color(1.0, 0.73, 0.34, alpha) if simulation.combo_hits[p] < 4 else Color(1.0, 0.42, 0.28, alpha))
		draw_rect(Rect2(panel.position.x, panel.position.y, 4.0, panel.size.y), accent)
		var title: String = "SPECIAL COMBO!"
		var title_size: int = int(23.0 * pulse)
		if not is_special:
			title = "%d HIT COMBO" % simulation.combo_hits[p]
			title_size = int(26.0 * pulse)
		_draw_outlined_text(font, title, Vector2(center_x - 130.0, top + 4.0), 260.0, title_size, accent)
		var subline := "POWER TECHNIQUE" if is_special else "CHAIN CONTINUES"
		draw_string(font, Vector2(center_x - 130.0, top + 27.0), subline, HORIZONTAL_ALIGNMENT_CENTER, 260.0, 11, Color(0.91, 0.91, 0.88, 0.82 * alpha))

func _draw_outlined_text(font: Font, value: String, position: Vector2, width: float, font_size: int, color: Color) -> void:
	var outline := Color(0.008, 0.012, 0.02, color.a)
	draw_string(font, position + Vector2(-2.0, 0.0), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, position + Vector2(2.0, 0.0), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, position + Vector2(0.0, -2.0), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, position + Vector2(0.0, 2.0), value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, outline)
	draw_string(font, position, value, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)

func _draw_player_bar(x: float, y: float, width: float, hp: int, guard: int, label: String, reverse: bool) -> void:
	var font := ThemeDB.fallback_font
	var white := Color(0.93, 0.94, 0.92, 0.94)
	draw_string(font, Vector2(x, y - 9), label, HORIZONTAL_ALIGNMENT_LEFT, width, 12, white)
	var health_rect := Rect2(x, y, width, 15)
	draw_rect(health_rect, Color(0.025, 0.034, 0.049, 0.86))
	var health_width := width * clampf(float(hp) / 1000.0, 0.0, 1.0)
	var health_fill := Rect2(x + (width - health_width if reverse else 0), y, health_width, 15)
	draw_rect(health_fill, Color(0.66, 0.25, 0.22, 0.97))
	draw_rect(health_rect, Color(0.88, 0.9, 0.91, 0.52), false, 1.0)
	var guard_rect := Rect2(x, y + 20, width, 5)
	draw_rect(guard_rect, Color(0.025, 0.034, 0.049, 0.82))
	var guard_width := width * clampf(float(guard) / 1000.0, 0.0, 1.0)
	draw_rect(Rect2(x + (width - guard_width if reverse else 0), y + 20, guard_width, 5), Color(0.78, 0.58, 0.32, 0.92))

func _draw_debug(font: Font, white: Color, muted: Color) -> void:
	var label := "FPS  %02d\nPING %s\nTICK %d" % [Engine.get_frames_per_second(), ("%d ms" % ping_ms if ping_ms >= 0 else "--"), simulation.sim_tick]
	draw_rect(Rect2(18, 118, 135, 68), Color(0.015, 0.022, 0.034, 0.7))
	var lines := label.split("\n")
	for i in lines.size():
		draw_string(font, Vector2(29, 139 + i * 19), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 115, 12, white if i == 0 else muted)
