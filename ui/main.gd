extends Node2D

const ArenaScript = preload("res://art_audio/arena_view.gd")
const FighterScript = preload("res://art_audio/fighter_view.gd")
const VFXScript = preload("res://art_audio/vfx_pool.gd")
const TouchScript = preload("res://ui/touch_controls.gd")
const HUDScript = preload("res://ui/hud_overlay.gd")
const SimScript = preload("res://combat/combat_sim.gd")
const TickRingBufferScript = preload("res://net/tick_ring_buffer.gd")
const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")

const BUFFER_SIZE := 512
const INPUT_DELAY_TICKS := 3
const NET_INPUT_BYTES := 6
const NET_FRAME_BYTES := 12

enum GameMode { MENU, LOCAL, HOST_WAITING, HOST, CLIENT_WAITING, CLIENT, PAUSED }

var simulation: CombatSim
var input_buffer := InputBuffer.new()
var player_two_buffer := InputBuffer.new()
var arena
var fighter_one
var fighter_two
var vfx
var touch_controls
var hud
var game_ui: CanvasLayer
var home_panel: PanelContainer
var join_panel: PanelContainer
var lobby_panel: PanelContainer
var result_panel: PanelContainer
var pause_panel: PanelContainer
var discovered_list: VBoxContainer
var manual_ip: LineEdit
var lobby_status: Label
var lobby_ip: Label
var result_label: Label
var debug_button: Button
var pause_button: Button
var stage_option: OptionButton
var weapon_option: OptionButton
var opponent_weapon_option: OptionButton
var weapon_description: Label
var opponent_weapon_description: Label
var weapon_preview: TextureRect
var opponent_weapon_preview: TextureRect
var touch_opacity_slider: HSlider
var touch_scale_slider: HSlider
var multi_touch_toggle: CheckBox
var pause_multi_touch_toggle: CheckBox
var ambience_player: AudioStreamPlayer
var hit_player: AudioStreamPlayer
var clash_player: AudioStreamPlayer
var dash_player: AudioStreamPlayer
var round_announcement_player: AudioStreamPlayer
var fight_fallback_player: AudioStreamPlayer
var myinstants_round_streams: Array[AudioStream] = []
var fallback_round_streams: Array[AudioStream] = []
var fallback_fight_stream: AudioStream
var current_round_uses_myinstants_audio: bool = false
var last_announced_round: int = 0

var mode: int = GameMode.MENU
var selected_stage := 0
var selected_weapon := CombatSim.KATANA
var selected_opponent_weapon := CombatSim.NAGINATA
var network_active := false
var remote_peer_id := 0
var remote_weapon := CombatSim.NAGINATA
var resume_mode := GameMode.LOCAL
var awaiting_clock_ack := false
var paused := false
var debug_visible := false
var desync_detected := false
var capture_tick := 0
var host_sim_tick := 0
var client_sim_tick := 0
var ping_clock := 0.0
var ping_token := 0
var ping_ms := -1
var status_message := ""
var last_health := PackedInt32Array([1000, 1000])
var last_dash := PackedInt32Array([0, 0])

var local_ring
var remote_ring
var frame_ring
var input_packet := PackedByteArray()
var frame_packet := PackedByteArray()

func _ready() -> void:
	Engine.max_fps = 60
	simulation = SimScript.new()
	_init_buffers()
	_build_world()
	_build_ui()
	_connect_lan_signals()
	_load_audio()
	set_physics_process(true)

func _init_buffers() -> void:
	local_ring = TickRingBufferScript.new(BUFFER_SIZE)
	remote_ring = TickRingBufferScript.new(BUFFER_SIZE)
	frame_ring = TickRingBufferScript.new(BUFFER_SIZE)
	input_packet.resize(NET_INPUT_BYTES)
	frame_packet.resize(NET_FRAME_BYTES)
	_clear_network_buffers()

func _clear_network_buffers() -> void:
	local_ring.clear()
	remote_ring.clear()
	frame_ring.clear()
	capture_tick = 0
	host_sim_tick = INPUT_DELAY_TICKS
	client_sim_tick = INPUT_DELAY_TICKS
	input_buffer.reset()
	player_two_buffer.reset()
	desync_detected = false


func _build_world() -> void:
	arena = ArenaScript.new()
	add_child(arena)
	fighter_one = FighterScript.new()
	fighter_one.setup(simulation, 0)
	add_child(fighter_one)
	fighter_two = FighterScript.new()
	fighter_two.setup(simulation, 1)
	add_child(fighter_two)
	fighter_one.sync_from_sim()
	fighter_two.sync_from_sim()
	vfx = VFXScript.new()
	add_child(vfx)

func _build_ui() -> void:
	game_ui = CanvasLayer.new()
	add_child(game_ui)
	var full := Control.new()
	full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(full)

	hud = HUDScript.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.simulation = simulation
	hud.visible = false
	full.add_child(hud)

	touch_controls = TouchScript.new()
	touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_controls.set_active(false)
	full.add_child(touch_controls)

	debug_button = _overlay_button("DBG", Vector2(18, 110), Vector2(54, 27), _toggle_debug)
	pause_button = _overlay_button("PAUSE", Vector2(588, 674), Vector2(104, 30), _pause_game)
	debug_button.visible = false
	pause_button.visible = false
	full.add_child(debug_button)
	full.add_child(pause_button)

	home_panel = _make_panel(Vector2(540, 690))
	var home_scroll := ScrollContainer.new()
	home_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	home_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	home_panel.add_child(home_scroll)
	var home_box := VBoxContainer.new()
	home_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_box.add_theme_constant_override("separation", 9)
	home_scroll.add_child(home_box)
	var title := Label.new()
	title.text = "SHADOW / DUEL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84))
	home_box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "A martial arts duel in the quiet between strikes."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.69, 0.75, 0.78))
	home_box.add_child(subtitle)
	var fighter_art_credit := _small_label("PIXEL ARENAS, FIGHTERS & WEAPONS · SENGOKU PIXEL PACK · CC0 1.0")
	fighter_art_credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fighter_art_credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_box.add_child(fighter_art_credit)
	home_box.add_child(_small_label("FIVE DISTINCT FIGHTER ARCHETYPES · WEAPON DEFINES THE FIGHTER"))
	_add_divider(home_box)
	var stage_row := HBoxContainer.new()
	stage_row.add_child(_small_label("ARENA"))
	stage_option = OptionButton.new()
	stage_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_option.add_item("Moonlit Dojo")
	stage_option.add_item("Mist Bridge")
	stage_option.add_item("Lantern Temple")
	stage_option.item_selected.connect(_on_stage_selected)
	stage_row.add_child(stage_option)
	home_box.add_child(stage_row)
	var weapon_row := HBoxContainer.new()
	weapon_row.add_child(_small_label("YOUR FIGHTER"))
	weapon_preview = _make_weapon_preview(selected_weapon)
	weapon_row.add_child(weapon_preview)
	weapon_option = OptionButton.new()
	weapon_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for style in ArchetypesScript.get_all_styles():
		weapon_option.add_item(ArchetypesScript.get_menu_label(style), style)
	weapon_option.select(weapon_option.get_item_index(selected_weapon))
	weapon_option.item_selected.connect(_on_weapon_selected)
	weapon_row.add_child(weapon_option)
	home_box.add_child(weapon_row)
	weapon_description = _small_label(_weapon_description(selected_weapon))
	weapon_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_box.add_child(weapon_description)

	var opponent_weapon_row := HBoxContainer.new()
	opponent_weapon_row.add_child(_small_label("PRACTICE OPPONENT"))
	opponent_weapon_preview = _make_weapon_preview(selected_opponent_weapon)
	opponent_weapon_row.add_child(opponent_weapon_preview)
	opponent_weapon_option = OptionButton.new()
	opponent_weapon_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for style in ArchetypesScript.get_all_styles():
		opponent_weapon_option.add_item(ArchetypesScript.get_menu_label(style), style)
	opponent_weapon_option.select(opponent_weapon_option.get_item_index(selected_opponent_weapon))
	opponent_weapon_option.item_selected.connect(_on_opponent_weapon_selected)
	opponent_weapon_row.add_child(opponent_weapon_option)
	home_box.add_child(opponent_weapon_row)
	var loadout_note := _small_label("Your weapon selection also selects your fighter: character model, native animation set, weapon presentation and combat profile change together. Each LAN player chooses independently.")
	loadout_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_box.add_child(loadout_note)
	opponent_weapon_description = _small_label(_weapon_description(selected_opponent_weapon))
	opponent_weapon_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_box.add_child(opponent_weapon_description)
	_add_divider(home_box)
	home_box.add_child(_menu_button("LOCAL PRACTICE", _start_local_match, true))
	home_box.add_child(_menu_button("HOST A LAN ROOM", _host_lan))
	home_box.add_child(_menu_button("JOIN A LAN ROOM", _open_join_panel))
	var control_title := _small_label("TOUCH CONTROL SETTINGS")
	home_box.add_child(control_title)
	home_box.add_child(_small_label("BUTTON OPACITY"))
	touch_opacity_slider = HSlider.new()
	touch_opacity_slider.min_value = 0.18
	touch_opacity_slider.max_value = 0.9
	touch_opacity_slider.step = 0.04
	touch_opacity_slider.value = 0.58
	touch_opacity_slider.value_changed.connect(func(value: float): touch_controls.set_opacity(value))
	home_box.add_child(touch_opacity_slider)
	touch_scale_slider = HSlider.new()
	touch_scale_slider.min_value = 0.75
	touch_scale_slider.max_value = 1.3
	touch_scale_slider.step = 0.05
	touch_scale_slider.value = 1.0
	touch_scale_slider.value_changed.connect(func(value: float): touch_controls.set_button_scale(value))
	home_box.add_child(_small_label("BUTTON SIZE"))
	home_box.add_child(touch_scale_slider)
	multi_touch_toggle = CheckBox.new()
	multi_touch_toggle.text = "MULTI-TOUCH + COMBO INPUT"
	multi_touch_toggle.button_pressed = true
	multi_touch_toggle.add_theme_font_size_override("font_size", 12)
	multi_touch_toggle.toggled.connect(_set_multi_touch_option)
	home_box.add_child(multi_touch_toggle)
	var combo_help := _small_label("Hold movement + an attack together. Hold LIGHT + HEAVY together for a combo strike.")
	combo_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_box.add_child(combo_help)
	var help := Label.new()
	help.text = "KEYS  A / D move · W jump · S crouch · J light · K heavy · L guard · SPACE dash · U special · F3 debug"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size", 10)
	help.add_theme_color_override("font_color", Color(0.66, 0.72, 0.76))
	home_box.add_child(help)
	full.add_child(home_panel)

	join_panel = _make_panel(Vector2(520, 525))
	var join_box := _panel_box(join_panel)
	join_box.add_child(_heading("FIND A LOCAL OPPONENT"))
	join_box.add_child(_small_label("DISCOVERED ROOMS  ·  same Wi-Fi or hotspot"))
	discovered_list = VBoxContainer.new()
	discovered_list.custom_minimum_size.y = 130
	join_box.add_child(discovered_list)
	_add_divider(join_box)
	join_box.add_child(_small_label("MANUAL HOST IP"))
	manual_ip = LineEdit.new()
	manual_ip.placeholder_text = "e.g. 192.168.1.24"
	join_box.add_child(manual_ip)
	join_box.add_child(_menu_button("CONNECT TO IP", _join_manual, true))
	join_box.add_child(_menu_button("BACK", _back_to_home))
	join_panel.visible = false
	full.add_child(join_panel)

	lobby_panel = _make_panel(Vector2(500, 345))
	var lobby_box := _panel_box(lobby_panel)
	lobby_box.add_child(_heading("LOCAL NETWORK ROOM"))
	lobby_status = Label.new()
	lobby_status.text = "Preparing room…"
	lobby_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby_status.add_theme_color_override("font_color", Color(0.82, 0.86, 0.88))
	lobby_box.add_child(lobby_status)
	lobby_ip = Label.new()
	lobby_ip.text = ""
	lobby_ip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_ip.add_theme_font_size_override("font_size", 17)
	lobby_ip.add_theme_color_override("font_color", Color(0.94, 0.73, 0.46))
	lobby_box.add_child(lobby_ip)
	var room_note := Label.new()
	room_note.text = "Both devices must be on the same Wi-Fi or connected to the same phone hotspot. If discovery is blocked, enter the host IP on the joining device."
	room_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_note.add_theme_font_size_override("font_size", 11)
	room_note.add_theme_color_override("font_color", Color(0.64, 0.71, 0.76))
	lobby_box.add_child(room_note)
	lobby_box.add_child(_menu_button("CANCEL ROOM", _back_to_home))
	lobby_panel.visible = false
	full.add_child(lobby_panel)

	result_panel = _make_panel(Vector2(400, 220))
	var result_box := _panel_box(result_panel)
	result_label = _heading("DUEL COMPLETE")
	result_box.add_child(result_label)
	result_box.add_child(_menu_button("REMATCH", _request_rematch, true))
	result_box.add_child(_menu_button("MAIN MENU", _back_to_home))
	result_panel.visible = false
	full.add_child(result_panel)

	pause_panel = _make_panel(Vector2(390, 245))
	var pause_box := _panel_box(pause_panel)
	pause_box.add_child(_heading("PAUSED"))
	pause_multi_touch_toggle = CheckBox.new()
	pause_multi_touch_toggle.text = "MULTI-TOUCH + COMBO INPUT"
	pause_multi_touch_toggle.button_pressed = true
	pause_multi_touch_toggle.add_theme_font_size_override("font_size", 12)
	pause_multi_touch_toggle.toggled.connect(_set_multi_touch_option)
	pause_box.add_child(pause_multi_touch_toggle)
	pause_box.add_child(_menu_button("RESUME", _resume_game, true))
	pause_box.add_child(_menu_button("MAIN MENU", _back_to_home))
	pause_panel.visible = false
	full.add_child(pause_panel)

	_update_discovered_rooms(LanSession.get_rooms())

func _make_panel(min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	panel.size = min_size
	panel.position = (Vector2(1280, 720) - min_size) * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.03, 0.047, 0.94)
	style.border_color = Color(0.58, 0.64, 0.68, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _panel_box(panel: PanelContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box

func _overlay_button(value: String, at: Vector2, button_size: Vector2, callback: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.position = at
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_color_override("font_color", Color(0.92, 0.92, 0.89))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.06, 0.76)
	style.border_color = Color(0.78, 0.83, 0.84, 0.45)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.pressed.connect(callback)
	return button

func _heading(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84))
	return label

func _small_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.72, 0.77, 0.8))
	return label

func _menu_button(value: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(0, 39)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.37, 0.22, 0.16, 0.94) if primary else Color(0.08, 0.12, 0.16, 0.98)
	normal.border_color = Color(0.82, 0.62, 0.4, 0.5) if primary else Color(0.57, 0.65, 0.7, 0.35)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.47, 0.29, 0.2, 1.0) if primary else Color(0.12, 0.18, 0.23, 1.0)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(callback)
	return button

func _add_divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.65, 0.72, 0.76, 0.17)
	parent.add_child(line)

func _connect_lan_signals() -> void:
	LanSession.rooms_changed.connect(_update_discovered_rooms)
	LanSession.status_changed.connect(_on_lan_status)
	LanSession.remote_connected.connect(_on_remote_connected)
	LanSession.remote_disconnected.connect(_on_remote_disconnected)
	LanSession.client_connected.connect(_on_client_connected)
	LanSession.connection_failed.connect(_on_connection_failed)
	LanSession.input_packet_received.connect(_on_remote_input_packet)
	LanSession.frame_packet_received.connect(_on_frame_packet)

func _load_audio() -> void:
	ambience_player = AudioStreamPlayer.new()
	var ambience_stream := load("res://assets/audio/ambience.ogg") as AudioStreamOggVorbis
	if ambience_stream != null:
		ambience_stream.loop = true
	ambience_player.stream = ambience_stream
	ambience_player.volume_db = -17.0
	ambience_player.bus = "Master"
	add_child(ambience_player)
	if ambience_player.stream != null:
		ambience_player.play()
	hit_player = _make_audio_player("res://assets/audio/hit.ogg", -5.0)
	clash_player = _make_audio_player("", -8.0)
	var myinstants_clash_path := "res://assets/audio/myinstants/weapon_clash.mp3"
	var clash_stream: AudioStream = null
	if ResourceLoader.exists(myinstants_clash_path):
		clash_stream = load(myinstants_clash_path) as AudioStream
	if clash_stream == null and ResourceLoader.exists("res://assets/audio/weapon_clash_fallback.ogg"):
		clash_stream = load("res://assets/audio/weapon_clash_fallback.ogg") as AudioStream
	clash_player.stream = clash_stream
	dash_player = _make_audio_player("res://assets/audio/dash.ogg", -12.0)
	# MyInstants round-start MP3s are optional local assets. Download them manually
	# from the links in assets/audio/myinstants/README.md and place them there.
	# The existing OGG announcer clips remain as an offline fallback until then.
	myinstants_round_streams.clear()
	fallback_round_streams.clear()
	for round_index in range(1, 4):
		var myinstants_path := "res://assets/audio/myinstants/round_%d.mp3" % round_index
		var myinstants_stream: AudioStream = null
		if ResourceLoader.exists(myinstants_path):
			myinstants_stream = load(myinstants_path) as AudioStream
		myinstants_round_streams.append(myinstants_stream)
		var fallback_path := "res://assets/audio/round_%d.ogg" % round_index
		var fallback_stream: AudioStream = null
		if ResourceLoader.exists(fallback_path):
			fallback_stream = load(fallback_path) as AudioStream
		fallback_round_streams.append(fallback_stream)
	fallback_fight_stream = null
	if ResourceLoader.exists("res://assets/audio/fight.ogg"):
		fallback_fight_stream = load("res://assets/audio/fight.ogg") as AudioStream
	round_announcement_player = _make_audio_player("", -1.0)
	fight_fallback_player = _make_audio_player("", -0.8)
	fight_fallback_player.stream = fallback_fight_stream

func _make_audio_player(path: String, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	if not path.is_empty() and ResourceLoader.exists(path):
		player.stream = load(path) as AudioStream
	player.volume_db = volume
	add_child(player)
	return player

func _play_round_announcement(round_num: int) -> void:
	if round_announcement_player == null:
		return
	var stream_index: int = clampi(round_num - 1, 0, 2)
	var selected_stream: AudioStream = myinstants_round_streams[stream_index] if stream_index < myinstants_round_streams.size() else null
	current_round_uses_myinstants_audio = selected_stream != null
	if selected_stream == null and stream_index < fallback_round_streams.size():
		selected_stream = fallback_round_streams[stream_index]
	if selected_stream == null:
		return
	round_announcement_player.stop()
	round_announcement_player.stream = selected_stream
	round_announcement_player.play()

func _play_fight_announcement() -> void:
	# MyInstants round-start clips already contain the FIGHT/gong cue.
	# Play the old standalone fallback only when the MyInstants file is absent.
	if current_round_uses_myinstants_audio:
		return
	if fight_fallback_player != null and fight_fallback_player.stream != null:
		fight_fallback_player.stop()
		fight_fallback_player.play()

func _on_stage_selected(index: int) -> void:
	selected_stage = clampi(index, 0, 2)
	if arena != null:
		arena.set_stage(selected_stage)

func _on_weapon_selected(index: int) -> void:
	if weapon_option == null or index < 0 or index >= weapon_option.item_count:
		return
	selected_weapon = clampi(weapon_option.get_item_id(index), CombatSim.KATANA, CombatSim.NODACHI)
	if weapon_description != null:
		weapon_description.text = _weapon_description(selected_weapon)
	_update_weapon_preview(weapon_preview, selected_weapon)
	if simulation != null and mode == GameMode.MENU:
		simulation.set_weapon(0, selected_weapon)

func _on_opponent_weapon_selected(index: int) -> void:
	if opponent_weapon_option == null or index < 0 or index >= opponent_weapon_option.item_count:
		return
	selected_opponent_weapon = clampi(opponent_weapon_option.get_item_id(index), CombatSim.KATANA, CombatSim.NODACHI)
	if opponent_weapon_description != null:
		opponent_weapon_description.text = _weapon_description(selected_opponent_weapon)
	_update_weapon_preview(opponent_weapon_preview, selected_opponent_weapon)
	if simulation != null and mode == GameMode.MENU:
		simulation.set_weapon(1, selected_opponent_weapon)

func _make_weapon_preview(style: int) -> TextureRect:
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(76.0, 52.0)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.texture = FighterAssets.get_preview_texture_for_style(style)
	return preview

func _update_weapon_preview(preview: TextureRect, style: int) -> void:
	if preview != null:
		preview.texture = FighterAssets.get_preview_texture_for_style(style)

func _weapon_description(style: int) -> String:
	return ArchetypesScript.get_description(style)

func _start_local_match() -> void:
	LanSession.leave_network(false)
	resume_mode = GameMode.LOCAL
	mode = GameMode.LOCAL
	remote_peer_id = 0
	network_active = false
	paused = false
	simulation.reset_match()
	last_announced_round = 0
	simulation.set_weapon(0, selected_weapon)
	simulation.set_weapon(1, selected_opponent_weapon)
	_clear_network_buffers()
	last_health = PackedInt32Array([1000, 1000])
	last_dash = PackedInt32Array([0, 0])
	arena.set_stage(selected_stage)
	_show_game()

func _host_lan() -> void:
	var err := LanSession.start_host("Moonlit Dojo")
	if err != OK:
		_on_lan_status(LanSession.status_text())
		return
	mode = GameMode.HOST_WAITING
	lobby_status.text = "Room created. Waiting for one opponent…"
	lobby_ip.text = "HOST IP  %s  ·  UDP %d" % [LanSession.get_local_ipv4(), LanSession.get_game_port()]
	_show_only(lobby_panel)

func _open_join_panel() -> void:
	_update_discovered_rooms(LanSession.get_rooms())
	_show_only(join_panel)

func _join_manual() -> void:
	var err := LanSession.join_host(manual_ip.text)
	if err != OK:
		return
	mode = GameMode.CLIENT_WAITING
	lobby_status.text = "Connecting to host…"
	lobby_ip.text = manual_ip.text.strip_edges()
	_show_only(lobby_panel)

func _join_room(ip: String) -> void:
	manual_ip.text = ip
	_join_manual()

func _on_client_connected() -> void:
	mode = GameMode.CLIENT_WAITING
	lobby_status.text = "Connected. Waiting for the host to start the duel…"
	lobby_ip.text = "HOST  %s" % manual_ip.text.strip_edges()
	_show_only(lobby_panel)

func _on_remote_connected(peer_id: int) -> void:
	if mode != GameMode.HOST_WAITING:
		return
	remote_peer_id = peer_id
	simulation.reset_match()
	last_announced_round = 0
	simulation.set_weapon(0, selected_weapon)
	arena.set_stage(selected_stage)
	_clear_network_buffers()
	lobby_status.text = "Opponent connected. Sending match setup…"
	if multiplayer.multiplayer_peer != null:
		rpc_id(remote_peer_id, "client_prepare_match", selected_stage, selected_weapon)

@rpc("authority", "call_remote", "reliable")
func client_prepare_match(stage: int, host_weapon: int) -> void:
	selected_stage = clampi(stage, 0, 2)
	arena.set_stage(selected_stage)
	simulation.reset_match()
	last_announced_round = 0
	simulation.set_weapon(0, host_weapon)
	simulation.set_weapon(1, selected_weapon)
	mode = GameMode.CLIENT_WAITING
	_clear_network_buffers()
	lobby_status.text = "Match settings received. Joining the arena…"
	rpc_id(1, "client_ready", selected_weapon)

@rpc("any_peer", "call_remote", "reliable")
func client_ready(client_weapon: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != remote_peer_id:
		return
	remote_weapon = clampi(client_weapon, CombatSim.KATANA, CombatSim.NODACHI)
	simulation.set_weapon(1, client_weapon)
	_clear_network_buffers()
	awaiting_clock_ack = true
	if is_inside_tree():
		rpc_id(remote_peer_id, "client_start_clock")

@rpc("authority", "call_remote", "reliable")
func client_start_clock() -> void:
	_clear_network_buffers()
	mode = GameMode.CLIENT_WAITING
	network_active = false
	paused = false
	last_health = PackedInt32Array([1000, 1000])
	_show_game()
	rpc_id(1, "client_clock_ack")

@rpc("any_peer", "call_remote", "reliable")
func client_clock_ack() -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != remote_peer_id:
		return
	awaiting_clock_ack = false
	network_active = true
	mode = GameMode.HOST
	paused = false
	last_health = PackedInt32Array([1000, 1000])
	_show_game()
	rpc_id(remote_peer_id, "client_clock_go")

@rpc("authority", "call_remote", "reliable")
func client_clock_go() -> void:
	mode = GameMode.CLIENT
	network_active = true

func _on_remote_input_packet(peer_id: int, packet: PackedByteArray) -> void:
	if peer_id != remote_peer_id or packet.size() != NET_INPUT_BYTES:
		return
	var tick := int(packet.decode_u32(0))
	if tick < host_sim_tick or tick > host_sim_tick + BUFFER_SIZE - 2:
		return
	remote_ring.put(tick, int(packet.decode_u16(4)))

func _on_frame_packet(packet: PackedByteArray) -> void:
	if packet.size() != NET_FRAME_BYTES:
		return
	var tick := int(packet.decode_u32(0))
	if tick < client_sim_tick or tick > client_sim_tick + BUFFER_SIZE - 2:
		return
	frame_ring.put(tick, int(packet.decode_u16(4)), int(packet.decode_u16(6)), int(packet.decode_u32(8)))

func _physics_process(_delta: float) -> void:
	if paused:
		return
	match mode:
		GameMode.LOCAL:
			_step_local()
		GameMode.HOST:
			if network_active and not simulation.finished:
				_capture_host_input()
				_advance_host_frames()
		GameMode.CLIENT:
			if network_active and not simulation.finished:
				_capture_client_input()
				_advance_client_frames()
	if mode == GameMode.LOCAL or mode == GameMode.HOST or mode == GameMode.CLIENT:
		fighter_one.sync_from_sim()
		fighter_two.sync_from_sim()
		var shake_offset := Vector2.ZERO
		if simulation.camera_shake_ticks > 0:
			var magnitude := 3.2 if simulation.camera_shake_ticks > 3 else 1.4
			shake_offset = Vector2(sin(float(simulation.sim_tick) * 1.7), cos(float(simulation.sim_tick) * 1.31)) * magnitude
		arena.position = shake_offset
		fighter_one.position += shake_offset
		fighter_two.position += shake_offset
		vfx.position = shake_offset
		arena.set_parallax((float(simulation.x[0] + simulation.x[1]) / (2.0 * CombatSim.FP)) - 640.0)
		if simulation.finished:
			_show_result()

func _step_local() -> void:
	var input_one := input_buffer.sample(_read_local_input())
	var input_two := player_two_buffer.sample(_make_cpu_input())
	_step_simulation(input_one, input_two)

func _capture_host_input() -> void:
	var target_tick := capture_tick + INPUT_DELAY_TICKS
	var bits := input_buffer.sample(_read_local_input())
	local_ring.put(target_tick, bits)
	capture_tick += 1

func _capture_client_input() -> void:
	var target_tick := capture_tick + INPUT_DELAY_TICKS
	var bits := input_buffer.sample(_read_local_input())
	input_packet.encode_u32(0, target_tick)
	input_packet.encode_u16(4, bits)
	LanSession.send_input_packet(input_packet)
	capture_tick += 1

func _advance_host_frames() -> void:
	while true:
		if not local_ring.has_tick(host_sim_tick) or not remote_ring.has_tick(host_sim_tick):
			break
		var bits_a: int = local_ring.read_a(host_sim_tick)
		var bits_b: int = remote_ring.read_a(host_sim_tick)
		_step_simulation(bits_a, bits_b)
		frame_packet.encode_u32(0, host_sim_tick)
		frame_packet.encode_u16(4, bits_a)
		frame_packet.encode_u16(6, bits_b)
		frame_packet.encode_u32(8, simulation.checksum())
		LanSession.send_frame_packet(remote_peer_id, frame_packet)
		local_ring.clear_tick(host_sim_tick)
		remote_ring.clear_tick(host_sim_tick)
		host_sim_tick += 1
		if simulation.finished:
			break

func _advance_client_frames() -> void:
	while true:
		if not frame_ring.has_tick(client_sim_tick):
			break
		_step_simulation(frame_ring.read_a(client_sim_tick), frame_ring.read_b(client_sim_tick))
		if simulation.checksum() != frame_ring.read_c(client_sim_tick):
			desync_detected = true
			hud.desync = true
		frame_ring.clear_tick(client_sim_tick)
		client_sim_tick += 1
		if simulation.finished:
			break

func _step_simulation(bits_a: int, bits_b: int) -> void:
	var old_hp_a := simulation.health[0]
	var old_hp_b := simulation.health[1]
	var old_dash_a := simulation.dash_ticks[0]
	var old_dash_b := simulation.dash_ticks[1]
	var old_hitstop := simulation.hitstop_ticks
	var old_round_intro := simulation.round_intro_ticks
	var old_intermission := simulation.intermission_ticks
	simulation.step(bits_a, bits_b)

	var round_started := (old_round_intro == SimScript.ROUND_INTRO_TICKS and simulation.round_intro_ticks == SimScript.ROUND_INTRO_TICKS - 1) or (old_intermission == 1 and simulation.round_intro_ticks == SimScript.ROUND_INTRO_TICKS)
	if round_started and simulation.round_number != last_announced_round:
		last_announced_round = simulation.round_number
		_play_round_announcement(simulation.round_number)
	if old_round_intro > 0 and simulation.round_intro_ticks == 0:
		_play_fight_announcement()
	if simulation.health[0] < old_hp_a:
		var impact := Vector2(float(simulation.x[0]) / CombatSim.FP, 592.0 - float(simulation.height[0]) / CombatSim.FP - 78.0)
		vfx.burst(impact, simulation.attack_kind[1] != 1)
		if hit_player != null and not hit_player.playing:
			hit_player.play()
	elif simulation.health[1] < old_hp_b:
		var impact_b := Vector2(float(simulation.x[1]) / CombatSim.FP, 592.0 - float(simulation.height[1]) / CombatSim.FP - 78.0)
		vfx.burst(impact_b, simulation.attack_kind[0] != 1)
		if hit_player != null and not hit_player.playing:
			hit_player.play()
	if simulation.hitstop_ticks > old_hitstop and (old_hp_a == simulation.health[0] and old_hp_b == simulation.health[1]):
		var clash_point := Vector2((float(simulation.x[0] + simulation.x[1]) / (2.0 * CombatSim.FP)), 494.0)
		vfx.burst(clash_point, false, true)
		if clash_player != null and clash_player.stream != null and not clash_player.playing:
			clash_player.play()
	if simulation.dash_ticks[0] > old_dash_a or simulation.dash_ticks[1] > old_dash_b:
		if simulation.dash_ticks[0] > old_dash_a:
			vfx.dust(Vector2(float(simulation.x[0]) / CombatSim.FP, 592.0))
		else:
			vfx.dust(Vector2(float(simulation.x[1]) / CombatSim.FP, 592.0))
		if dash_player != null and not dash_player.playing:
			dash_player.play()
	last_health[0] = simulation.health[0]
	last_health[1] = simulation.health[1]
	last_dash[0] = simulation.dash_ticks[0]
	last_dash[1] = simulation.dash_ticks[1]

func _read_local_input() -> int:
	var bits: int = touch_controls.get_bits() if touch_controls != null else 0
	if Input.is_key_pressed(KEY_A): bits |= CombatSim.LEFT
	if Input.is_key_pressed(KEY_D): bits |= CombatSim.RIGHT
	if Input.is_key_pressed(KEY_W): bits |= CombatSim.JUMP
	if Input.is_key_pressed(KEY_S): bits |= CombatSim.DOWN
	if Input.is_key_pressed(KEY_J): bits |= CombatSim.LIGHT
	if Input.is_key_pressed(KEY_K): bits |= CombatSim.HEAVY
	if Input.is_key_pressed(KEY_L): bits |= CombatSim.BLOCK
	if Input.is_key_pressed(KEY_SPACE): bits |= CombatSim.DASH
	if Input.is_key_pressed(KEY_U): bits |= CombatSim.SPECIAL
	return bits

func _make_cpu_input() -> int:
	var distance := absi(simulation.x[1] - simulation.x[0]) / CombatSim.FP
	var tick := simulation.sim_tick
	if distance > 112:
		return CombatSim.LEFT if simulation.x[1] > simulation.x[0] else CombatSim.RIGHT
	if tick % 137 < 6:
		return CombatSim.BLOCK
	if tick % 91 < 5:
		return CombatSim.HEAVY
	if tick % 59 < 4:
		return CombatSim.LIGHT
	if tick % 191 < 5:
		return CombatSim.DASH
	return 0

func _set_multi_touch_option(enabled: bool) -> void:
	if touch_controls != null:
		touch_controls.set_multi_touch_enabled(enabled)
	if multi_touch_toggle != null and multi_touch_toggle.button_pressed != enabled:
		multi_touch_toggle.set_pressed_no_signal(enabled)
	if pause_multi_touch_toggle != null and pause_multi_touch_toggle.button_pressed != enabled:
		pause_multi_touch_toggle.set_pressed_no_signal(enabled)

func _show_game() -> void:
	home_panel.visible = false
	join_panel.visible = false
	lobby_panel.visible = false
	result_panel.visible = false
	pause_panel.visible = false
	hud.visible = true
	hud.simulation = simulation
	hud.debug_visible = debug_visible
	hud.ping_ms = ping_ms
	hud.desync = desync_detected
	debug_button.visible = true
	pause_button.visible = true
	hud.net_label = "LOCAL PRACTICE" if mode == GameMode.LOCAL else ("LAN HOST" if mode == GameMode.HOST else "LAN CLIENT")
	touch_controls.set_active(true)
	paused = false

func _show_only(panel: PanelContainer) -> void:
	home_panel.visible = false
	join_panel.visible = false
	lobby_panel.visible = false
	result_panel.visible = false
	pause_panel.visible = false
	hud.visible = false
	touch_controls.set_active(false)
	debug_button.visible = false
	pause_button.visible = false
	panel.visible = true

func _show_result() -> void:
	if result_panel.visible:
		return
	if simulation.winner < 0:
		result_label.text = "DRAW"
	else:
		result_label.text = "PLAYER 01 WINS" if simulation.winner == 0 else "PLAYER 02 WINS"
	result_panel.visible = true
	touch_controls.set_active(false)

func _request_rematch() -> void:
	if mode == GameMode.CLIENT:
		rpc_id(1, "request_network_rematch", selected_weapon)
		result_panel.visible = false
		return
	if mode == GameMode.HOST:
		_reset_network_match()
		return
	if mode == GameMode.LOCAL:
		resume_mode = GameMode.LOCAL
		simulation.reset_match()
		last_announced_round = 0
		simulation.set_weapon(0, selected_weapon)
		simulation.set_weapon(1, selected_opponent_weapon)
		_clear_network_buffers()
		last_health = PackedInt32Array([1000, 1000])
		result_panel.visible = false
		_show_game()

@rpc("any_peer", "call_remote", "reliable")
func request_network_rematch(client_weapon: int) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != remote_peer_id:
		return
	remote_weapon = clampi(client_weapon, CombatSim.KATANA, CombatSim.NODACHI)
	_reset_network_match()

func _reset_network_match() -> void:
	simulation.reset_match()
	last_announced_round = 0
	simulation.set_weapon(0, selected_weapon)
	simulation.set_weapon(1, remote_weapon)
	_clear_network_buffers()
	network_active = true
	mode = GameMode.HOST
	result_panel.visible = false
	last_health = PackedInt32Array([1000, 1000])
	rpc_id(remote_peer_id, "client_reset_match", selected_stage, selected_weapon, remote_weapon)
	_show_game()

@rpc("authority", "call_remote", "reliable")
func client_reset_match(stage: int, host_weapon: int, client_weapon: int) -> void:
	selected_stage = stage
	arena.set_stage(stage)
	simulation.reset_match()
	last_announced_round = 0
	simulation.set_weapon(0, host_weapon)
	simulation.set_weapon(1, client_weapon)
	_clear_network_buffers()
	network_active = true
	mode = GameMode.CLIENT
	last_health = PackedInt32Array([1000, 1000])
	result_panel.visible = false
	_show_game()

func _back_to_home() -> void:
	mode = GameMode.MENU
	debug_button.visible = false
	pause_button.visible = false
	LanSession.leave_network(false)
	network_active = false
	remote_peer_id = 0
	awaiting_clock_ack = false
	resume_mode = GameMode.LOCAL
	paused = false
	_clear_network_buffers()
	touch_controls.set_active(false)
	hud.visible = false
	result_panel.visible = false
	pause_panel.visible = false
	lobby_panel.visible = false
	join_panel.visible = false
	home_panel.visible = true

func _toggle_debug() -> void:
	debug_visible = not debug_visible
	if hud != null:
		hud.debug_visible = debug_visible

func _pause_game() -> void:
	if simulation.finished or mode == GameMode.MENU or mode == GameMode.PAUSED:
		return
	if mode == GameMode.CLIENT:
		rpc_id(1, "request_pause_change", true)
		return
	if mode == GameMode.HOST:
		resume_mode = GameMode.HOST
		_set_pause_state(true)
		rpc_id(remote_peer_id, "apply_pause_state", true)
		return
	resume_mode = GameMode.LOCAL
	_set_pause_state(true)

func _set_pause_state(value: bool) -> void:
	paused = value
	mode = GameMode.PAUSED if value else resume_mode
	pause_panel.visible = value
	touch_controls.set_active(not value)

@rpc("any_peer", "call_remote", "reliable")
func request_pause_change(value: bool) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != remote_peer_id:
		return
	resume_mode = GameMode.HOST
	_set_pause_state(value)
	rpc_id(remote_peer_id, "apply_pause_state", value)

@rpc("authority", "call_remote", "reliable")
func apply_pause_state(value: bool) -> void:
	resume_mode = GameMode.CLIENT
	_set_pause_state(value)

func _resume_game() -> void:
	if resume_mode == GameMode.CLIENT:
		rpc_id(1, "request_pause_change", false)
		return
	if resume_mode == GameMode.HOST:
		_set_pause_state(false)
		rpc_id(remote_peer_id, "apply_pause_state", false)
		return
	_set_pause_state(false)

func _on_lan_status(message: String) -> void:
	status_message = message
	if lobby_status != null:
		lobby_status.text = message

func _on_remote_disconnected(_peer_id: int) -> void:
	if mode == GameMode.HOST or mode == GameMode.CLIENT or mode == GameMode.HOST_WAITING or mode == GameMode.CLIENT_WAITING or resume_mode == GameMode.HOST or resume_mode == GameMode.CLIENT:
		_back_to_home()

func _on_connection_failed() -> void:
	lobby_status.text = LanSession.status_text()
	mode = GameMode.MENU

func _update_discovered_rooms(rooms: Array) -> void:
	if discovered_list == null:
		return
	for child in discovered_list.get_children():
		child.queue_free()
	if rooms.is_empty():
		var empty := Label.new()
		empty.text = "No rooms found yet. Host a room on the other device, then refresh or enter its IP below."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.y = 56
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.76))
		discovered_list.add_child(empty)
		return
	for room in rooms:
		var label := "%s   ·   %s" % [str(room.get("name", "LAN Room")), str(room.get("ip", ""))]
		discovered_list.add_child(_menu_button(label, _join_room.bind(str(room.get("ip", "")))))

func _ping_network(delta: float) -> void:
	if mode != GameMode.HOST and mode != GameMode.CLIENT:
		return
	ping_clock += delta
	if ping_clock < 1.0:
		return
	ping_clock = 0.0
	ping_token = Time.get_ticks_msec()
	if mode == GameMode.CLIENT:
		rpc_id(1, "network_ping", ping_token)
	elif remote_peer_id > 0:
		rpc_id(remote_peer_id, "network_ping", ping_token)

@rpc("any_peer", "call_remote", "unreliable")
func network_ping(token: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender > 0:
		rpc_id(sender, "network_pong", token)

@rpc("any_peer", "call_remote", "unreliable")
func network_pong(token: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == GameMode.HOST and sender != remote_peer_id:
		return
	ping_ms = maxi(0, Time.get_ticks_msec() - token)
	if hud != null:
		hud.ping_ms = ping_ms

func _process(delta: float) -> void:
	_ping_network(delta)
	if hud != null:
		hud.ping_ms = ping_ms
		hud.debug_visible = debug_visible
		hud.desync = desync_detected
	if Input.is_action_just_pressed("ui_cancel"):
		if mode == GameMode.LOCAL or mode == GameMode.HOST or mode == GameMode.CLIENT:
			_pause_game()
		elif mode == GameMode.PAUSED:
			_resume_game()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		debug_visible = not debug_visible
		if hud != null:
			hud.debug_visible = debug_visible

func _exit_tree() -> void:
	if LanSession != null:
		LanSession.leave_network(true)
