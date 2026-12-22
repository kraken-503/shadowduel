extends Node2D

# Pixel-art fighter view selected by the weapon-driven archetype ID.
# Musashi, Hanzō and Nobunaga use weapon-bearing source cels; Miko uses hand sockets
# for paired Jitte, while Onmyoji is the dedicated unarmed model.

const ArchetypesScript = preload("res://combat/fighter_archetypes.gd")
const JOINT_COUNT := 16
const P_PELVIS := 0
const P_CHEST := 1
const P_NECK := 2
const P_HEAD := 3
const P_FRONT_SHOULDER := 4
const P_FRONT_ELBOW := 5
const P_FRONT_HAND := 6
const P_REAR_SHOULDER := 7
const P_REAR_ELBOW := 8
const P_REAR_HAND := 9
const P_FRONT_HIP := 10
const P_FRONT_KNEE := 11
const P_FRONT_ANKLE := 12
const P_REAR_HIP := 13
const P_REAR_KNEE := 14
const P_REAR_ANKLE := 15

const LIMB_STEPS := 8
const RIBBON_STEPS := 10
const DEFAULT_ATLAS_PIVOT := Vector2(96.0, 104.0)
const TARGET_VISIBLE_HEIGHT := 208.0

var player_index := 0
var simulation: CombatSim
var palette_accent := Color(0.68, 0.83, 0.86, 0.9)

var target_pose := PackedVector2Array()
var pose := PackedVector2Array()
var pose_initialized := false
var render_clock := 0.0

# Reused fallback geometry buffers. They are allocated once, never in _process.
var shape_buffer := PackedVector2Array()
var highlight_buffer := PackedVector2Array()

var body_mount: Node2D
var animated_sprite: AnimatedSprite2D
var sprite_asset_id := "onmyoji"
var sprite_asset_loaded := false
var sprite_frame_size := Vector2.ZERO
var atlas_pivot := DEFAULT_ATLAS_PIVOT
var sprite_base_scale := Vector2.ONE
var current_sprite_animation := ""
var current_loadout_style := -999

# Modular equipment nodes are used by Miko's dual-Jitte archetype only.
# Weapon-bearing samurai models keep their weapons inside the source animation cels.
var weapon_mount: Node2D
var weapon_sprite: Sprite2D
var offhand_mount: Node2D
var offhand_weapon_sprite: Sprite2D
var current_weapon_style := -999
var current_weapon_family := ""
var current_weapon_texture: Texture2D

func _ready() -> void:
	target_pose.resize(JOINT_COUNT)
	pose.resize(JOINT_COUNT)
	shape_buffer.resize((LIMB_STEPS + 1) * 2 + 1)
	highlight_buffer.resize(LIMB_STEPS + 1)

	# One shared transform is the only source of truth for body and equipment.
	# The character and weapon mounts all inherit the same pivot, scale and flip.
	body_mount = Node2D.new()
	body_mount.name = "CharacterSpriteTransform"
	body_mount.z_index = 2
	add_child(body_mount)

	weapon_mount = Node2D.new()
	weapon_mount.name = "PrimaryWeaponGrip"
	weapon_mount.z_index = -1
	weapon_mount.visible = false
	body_mount.add_child(weapon_mount)
	weapon_sprite = Sprite2D.new()
	weapon_sprite.name = "PrimaryWeaponArt"
	weapon_sprite.centered = false
	weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_mount.add_child(weapon_sprite)

	offhand_mount = Node2D.new()
	offhand_mount.name = "OffhandWeaponGrip"
	offhand_mount.z_index = -1
	offhand_mount.visible = false
	body_mount.add_child(offhand_mount)
	offhand_weapon_sprite = Sprite2D.new()
	offhand_weapon_sprite.name = "OffhandWeaponArt"
	offhand_weapon_sprite.centered = false
	offhand_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	offhand_mount.add_child(offhand_weapon_sprite)

	animated_sprite = AnimatedSprite2D.new()
	animated_sprite.name = "SengokuCharacterSprite"
	animated_sprite.centered = false
	animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	animated_sprite.visible = false
	animated_sprite.z_index = 0
	# Process before this parent so the parent samples the exact displayed frame.
	animated_sprite.process_priority = -1
	body_mount.add_child(animated_sprite)
	var loader: Node = get_node_or_null("/root/FighterAssets")
	if loader != null:
		loader.asset_ready.connect(_on_asset_ready)
		var cached_frames: SpriteFrames = loader.get_sprite_frames(sprite_asset_id)
		if cached_frames != null:
			_apply_sprite_asset(cached_frames, loader.get_frame_size(sprite_asset_id), loader.get_visual_height(sprite_asset_id))
	set_process(true)

func setup(sim: CombatSim, index: int) -> void:
	simulation = sim
	player_index = index
	current_loadout_style = -999
	_refresh_character_for_loadout(true)

func _refresh_character_for_loadout(force: bool = false) -> void:
	if simulation == null or player_index < 0 or player_index >= simulation.weapon.size():
		return
	var style: int = int(simulation.weapon[player_index])
	if not force and style == current_loadout_style:
		return
	current_loadout_style = style
	var next_asset_id: String = ArchetypesScript.get_hero_id(style)
	if next_asset_id.is_empty():
		next_asset_id = "onmyoji"
	var asset_changed: bool = next_asset_id != sprite_asset_id
	sprite_asset_id = next_asset_id
	match sprite_asset_id:
		"musashi": palette_accent = Color(0.78, 0.58, 0.38, 0.92)
		"hanzo": palette_accent = Color(0.42, 0.62, 0.82, 0.92)
		"miko": palette_accent = Color(0.91, 0.65, 0.43, 0.9)
		_: palette_accent = Color(0.66, 0.83, 0.91, 0.88)
	if not asset_changed and sprite_asset_loaded:
		_update_weapon_art(true)
		return
	sprite_asset_loaded = false
	current_sprite_animation = ""
	if animated_sprite != null:
		animated_sprite.stop()
		animated_sprite.visible = false
		var loader: Node = get_node_or_null("/root/FighterAssets")
		if loader != null:
			var frames: SpriteFrames = loader.get_sprite_frames(sprite_asset_id)
			if frames != null:
				_apply_sprite_asset(frames, loader.get_frame_size(sprite_asset_id), loader.get_visual_height(sprite_asset_id))

func sync_from_sim() -> void:
	if simulation == null:
		return
	var p: int = player_index
	position = Vector2(float(simulation.x[p]) / CombatSim.FP, 592.0 - float(simulation.height[p]) / CombatSim.FP)
	if not sprite_asset_loaded:
		_calculate_target_pose()
		if not pose_initialized:
			for i in JOINT_COUNT:
				pose[i] = target_pose[i]
			pose_initialized = true
	queue_redraw()

func _process(delta: float) -> void:
	if simulation == null:
		return
	render_clock += delta
	_refresh_character_for_loadout()
	if sprite_asset_loaded:
		_update_sprite_animation()
		_update_weapon_art()
		return
	if not pose_initialized:
		return
	# Exponential smoothing is frame-rate independent and only affects fallback visuals.
	var blend: float = 1.0 - exp(-delta * 42.0)
	for i in JOINT_COUNT:
		pose[i] = pose[i].lerp(target_pose[i], blend)
	queue_redraw()

func _on_asset_ready(asset_id: String, frames: SpriteFrames, frame_size: Vector2) -> void:
	if asset_id != sprite_asset_id:
		return
	var loader: Node = get_node_or_null("/root/FighterAssets")
	var visible_height := 76.0
	if loader != null:
		visible_height = loader.get_visual_height(sprite_asset_id)
	_apply_sprite_asset(frames, frame_size, visible_height)

func _apply_sprite_asset(frames: SpriteFrames, frame_size: Vector2, visible_height: float) -> void:
	if animated_sprite == null or frames == null or frame_size.x <= 0.0 or frame_size.y <= 0.0:
		return
	animated_sprite.sprite_frames = frames
	sprite_frame_size = frame_size
	# Each model uses its own atlas x pivot while sharing the y=104 ground line.
	# This keeps wider source action cels aligned without introducing per-animation
	# vertical popping when idle, attack, dash and block strips have different widths.
	var loader: Node = get_node_or_null("/root/FighterAssets")
	if loader != null:
		atlas_pivot = loader.get_atlas_pivot(sprite_asset_id)
	else:
		atlas_pivot = DEFAULT_ATLAS_PIVOT
	animated_sprite.offset = -atlas_pivot
	var safe_height := maxf(1.0, visible_height)
	sprite_base_scale = Vector2.ONE * (TARGET_VISIBLE_HEIGHT / safe_height)
	animated_sprite.scale = Vector2.ONE
	animated_sprite.flip_h = false
	var initial_facing := 1.0
	if simulation != null:
		initial_facing = 1.0 if simulation.facing[player_index] >= 0 else -1.0
	body_mount.scale = Vector2(sprite_base_scale.x * initial_facing, sprite_base_scale.y)
	animated_sprite.visible = true
	animated_sprite.modulate = Color.WHITE
	sprite_asset_loaded = true
	current_sprite_animation = ""
	_update_sprite_animation()
	_update_weapon_art(true)
	queue_redraw()

func _update_sprite_animation() -> void:
	if not sprite_asset_loaded or simulation == null or animated_sprite == null:
		return
	var p: int = player_index
	var bits: int = int(simulation.held_input[p])
	var attack: int = int(simulation.attack_kind[p])
	var stunned: bool = simulation.hitstun[p] > 0 or simulation.guard_break[p] > 0 or simulation.blockstun[p] > 0
	var moving: bool = (bits & (CombatSim.LEFT | CombatSim.RIGHT)) != 0
	var animation_name := "idle"
	if simulation.health[p] <= 0:
		animation_name = "death"
	elif stunned:
		animation_name = "hurt"
	elif (bits & CombatSim.BLOCK) != 0:
		animation_name = "block"
	elif attack != 0:
		animation_name = "cast" if attack == 3 or attack == 4 else "attack"
	elif simulation.dash_ticks[p] > 0:
		animation_name = "dash"
	elif simulation.height[p] > 0:
		animation_name = "fall" if simulation.velocity_y[p] < 0 else "jump"
	elif moving:
		animation_name = "walk"

	if not animated_sprite.sprite_frames.has_animation(animation_name):
		animation_name = "idle"
	var facing_sign := 1.0 if simulation.facing[p] >= 0 else -1.0
	# A shared body transform mirrors the sprite and both grip sockets together.
	# This avoids Sprite2D.flip_h's texture-local flip differing from mount space.
	body_mount.scale = Vector2(sprite_base_scale.x * facing_sign, sprite_base_scale.y)
	animated_sprite.speed_scale = 1.65 if animation_name == "dash" else 1.0

	if animation_name == "block":
		if current_sprite_animation != animation_name:
			animated_sprite.stop()
			animated_sprite.animation = animation_name
			current_sprite_animation = animation_name
		# The pack's second block frame is a one-shot impact flash. Keep frame 0
		# as the sustained guard stance; hit reactions are handled by the hurt row.
		animated_sprite.frame = 0
	elif animation_name == "attack" or animation_name == "cast":
		if current_sprite_animation != animation_name:
			animated_sprite.stop()
			animated_sprite.animation = animation_name
			current_sprite_animation = animation_name
		var startup: int = maxi(1, simulation._startup(p))
		var motion_ticks: int = maxi(1, startup + simulation._active(p))
		var frame_count: int = animated_sprite.sprite_frames.get_frame_count(animation_name)
		var progress: float = clampf(float(simulation.attack_frame[p]) / float(maxi(1, motion_ticks - 1)), 0.0, 1.0)
		animated_sprite.frame = clampi(roundi(progress * float(frame_count - 1)), 0, frame_count - 1)
	else:
		if current_sprite_animation != animation_name:
			current_sprite_animation = animation_name
			animated_sprite.play(animation_name)
		elif not animated_sprite.is_playing() and animation_name in ["idle", "walk", "dash"]:
			animated_sprite.play(animation_name)

func _update_weapon_art(force_refresh: bool = false) -> void:
	if simulation == null or not sprite_asset_loaded or weapon_mount == null:
		return
	var style: int = int(simulation.weapon[player_index])
	var fighter_assets: Node = get_node_or_null("/root/FighterAssets")
	if fighter_assets != null and fighter_assets.uses_embedded_weapon(sprite_asset_id):
		# Musashi's katana, Hanzō's polearm and Nobunaga's Nodachi are part of
		# their native animation cels. Never layer a second sprite over them.
		current_weapon_style = style
		current_weapon_family = ""
		current_weapon_texture = null
		weapon_sprite.texture = null
		offhand_weapon_sprite.texture = null
		weapon_mount.visible = false
		offhand_mount.visible = false
		return
	var assets: Node = get_node_or_null("/root/WeaponAssets")
	if assets == null:
		weapon_mount.visible = false
		offhand_mount.visible = false
		return
	if force_refresh or style != current_weapon_style:
		current_weapon_style = style
		current_weapon_texture = assets.get_texture_for_style(style)
		current_weapon_family = assets.get_family_for_style(style)
		if current_weapon_texture == null or style == CombatSim.UNARMED:
			weapon_mount.visible = false
			offhand_mount.visible = false
			weapon_sprite.texture = null
			offhand_weapon_sprite.texture = null
			return
		weapon_sprite.texture = current_weapon_texture
		offhand_weapon_sprite.texture = current_weapon_texture
		var grip: Vector2 = assets.get_grip_for_style(style)
		weapon_sprite.offset = -grip
		offhand_weapon_sprite.offset = -grip
		var native_width: float = maxf(1.0, float(current_weapon_texture.get_width()))
		var target_length: float = float(assets.get_target_length_for_style(style))
		var weapon_scale: float = target_length / native_width
		weapon_sprite.scale = Vector2.ONE * weapon_scale
		offhand_weapon_sprite.scale = Vector2.ONE * weapon_scale

	if current_weapon_texture == null or simulation.health[player_index] <= 0:
		weapon_mount.visible = false
		offhand_mount.visible = false
		return

	var loader: Node = get_node_or_null("/root/FighterAssets")
	if loader == null:
		return
	var anim_name: String = String(animated_sprite.animation)
	var frame_index: int = int(animated_sprite.frame)
	var socket: Dictionary = loader.get_weapon_socket(sprite_asset_id, anim_name, frame_index)
	if socket.is_empty():
		socket = loader.get_weapon_socket(sprite_asset_id, "default", 0)
	if socket.is_empty():
		weapon_mount.visible = false
		offhand_mount.visible = false
		return

	# The equipment mounts are children of body_mount, so there is no second
	# independently calculated scale/flip. Their origin is exactly the socket
	# in atlas-local coordinates; the shared parent handles facing and scaling.
	# Sprite2D.offset = -source grip pixel, placing the real handle grip at origin.
	var primary_socket: Array = socket.get("hand", [119.0, 61.0])
	var primary_angle: float = float(socket.get("angle", -0.25))
	weapon_mount.position = Vector2(
		float(primary_socket[0]) - atlas_pivot.x,
		float(primary_socket[1]) - atlas_pivot.y
	)
	weapon_mount.scale = Vector2.ONE
	weapon_mount.rotation = primary_angle
	weapon_mount.visible = true

	# Dual jitte use two independently anchored sprites; all other styles use
	# one primary weapon. The offhand grip is part of the per-frame socket data.
	var dual_jitte: bool = style == CombatSim.DUAL_SAI
	if dual_jitte:
		var secondary_socket: Array = socket.get("off_hand", [100.0, 70.0])
		var secondary_angle: float = float(socket.get("off_angle", 0.3))
		offhand_mount.position = Vector2(
			float(secondary_socket[0]) - atlas_pivot.x,
			float(secondary_socket[1]) - atlas_pivot.y
		)
		offhand_mount.scale = Vector2.ONE
		offhand_mount.rotation = secondary_angle
		offhand_mount.visible = true
	else:
		offhand_mount.visible = false

func _calculate_target_pose() -> void:
	var p: int = player_index
	var face: float = float(simulation.facing[p])
	var bits: int = int(simulation.held_input[p])
	var attack: int = int(simulation.attack_kind[p])
	var frame: int = int(simulation.attack_frame[p])
	var weapon_style: int = int(simulation.weapon[p])
	var crouch: float = 1.0 if (bits & CombatSim.DOWN) != 0 else 0.0
	var blocking: bool = (bits & CombatSim.BLOCK) != 0
	var stunned: bool = simulation.hitstun[p] > 0 or simulation.guard_break[p] > 0 or simulation.blockstun[p] > 0
	var dashing: bool = simulation.dash_ticks[p] > 0
	var jump: float = clampf(float(simulation.height[p]) / 1250.0, 0.0, 1.0)
	var left_held: bool = (bits & CombatSim.LEFT) != 0
	var right_held: bool = (bits & CombatSim.RIGHT) != 0
	var move_axis: float = float(int(right_held) - int(left_held))
	var relative_move: float = move_axis * face
	var walk_phase: float = sin(float(simulation.sim_tick) * 0.21 + float(p) * 1.7)
	var breath: float = sin(render_clock * 2.2 + float(p) * 1.3) * 1.3

	var startup: int = 1
	var active: int = 1
	var recovery: int = 1
	if attack != 0:
		startup = maxi(1, simulation._startup(p))
		active = maxi(1, simulation._active(p))
		recovery = maxi(1, simulation._recovery(p))
	var active_progress: float = 0.0
	var anticipation: float = 0.0
	var recoil: float = 0.0
	if attack != 0:
		if frame < startup:
			anticipation = 1.0 - _smooth01(float(frame) / float(startup))
		elif frame < startup + active:
			active_progress = _smooth01(float(frame - startup + 1) / float(active))
		else:
			recoil = _smooth01(float(frame - startup - active + 1) / float(recovery))
	var extension: float = active_progress * (1.0 - recoil)
	var moving: float = clampf(absf(relative_move), 0.0, 1.0)
	var body_lean: float = face * (move_axis * 3.0 + (18.0 if dashing else 0.0))
	body_lean += face * (6.0 * extension if attack != 0 else 0.0)
	body_lean -= face * (9.0 * anticipation if attack != 0 else 0.0)
	if stunned:
		body_lean -= face * 17.0
	if attack == 3 or attack == 4:
		body_lean += face * 5.0 * extension

	var pelvis_y: float = -55.0 - crouch * 13.0 + jump * 3.0
	var pelvis_x: float = body_lean * 0.38 + walk_phase * moving * 1.8
	var chest_y: float = -99.0 - jump * 2.0 + crouch * 11.0 + breath
	var chest_x: float = body_lean * 0.72
	if stunned:
		chest_y += 4.0
	if dashing:
		chest_y += 5.0

	# Core joints: pelvis, rib cage, neck and head. The wider shoulder line and
	# narrower waist create an athletic, tapered silhouette rather than a box.
	target_pose[P_PELVIS] = Vector2(pelvis_x, pelvis_y)
	target_pose[P_CHEST] = Vector2(chest_x, chest_y)
	target_pose[P_NECK] = Vector2(chest_x + face * 1.5, chest_y - 17.0)
	target_pose[P_HEAD] = target_pose[P_NECK] + Vector2(face * 2.0, -17.0)

	# Arms are posed as shoulder / elbow / wrist chains. Hands lead slightly,
	# elbows lag behind, producing readable extension and follow-through.
	var front_shoulder: Vector2 = target_pose[P_CHEST] + Vector2(face * 17.0, -9.0)
	var rear_shoulder: Vector2 = target_pose[P_CHEST] + Vector2(-face * 17.0, -8.0)
	var front_elbow: Vector2 = front_shoulder + Vector2(face * 9.0, 22.0)
	var front_hand: Vector2 = front_shoulder + Vector2(face * 23.0, 9.0)
	var rear_elbow: Vector2 = rear_shoulder + Vector2(-face * 7.0, 22.0)
	var rear_hand: Vector2 = rear_shoulder + Vector2(-face * 22.0, 20.0)

	if blocking:
		front_elbow = front_shoulder + Vector2(face * 8.0, -1.0)
		front_hand = front_shoulder + Vector2(face * 25.0, -17.0)
		rear_elbow = rear_shoulder + Vector2(-face * 2.0, 2.0)
		rear_hand = rear_shoulder + Vector2(face * 2.0, -18.0)
	elif attack == 1:
		var jab_reach: float = lerpf(-8.0, 51.0, extension) - anticipation * 8.0
		front_elbow = front_shoulder + Vector2(face * (15.0 + jab_reach * 0.43), 15.0 - extension * 5.0)
		front_hand = front_shoulder + Vector2(face * (29.0 + jab_reach), 18.0 - extension * 11.0)
		rear_hand = rear_shoulder + Vector2(-face * 13.0, 10.0)
	elif attack == 2 and weapon_style != CombatSim.UNARMED:
		var slash_reach: float = lerpf(-12.0, 37.0, extension) - anticipation * 8.0
		front_elbow = front_shoulder + Vector2(face * (23.0 + slash_reach * 0.45), 4.0 + extension * 7.0)
		front_hand = front_shoulder + Vector2(face * (32.0 + slash_reach), 34.0 - extension * 9.0)
		rear_elbow = rear_shoulder + Vector2(-face * 1.0, 25.0)
		rear_hand = rear_shoulder + Vector2(-face * 7.0, 31.0)
	elif (attack == 3 or attack == 4) and weapon_style != CombatSim.UNARMED:
		front_elbow = front_shoulder + Vector2(face * (25.0 + extension * 12.0), -6.0)
		front_hand = front_shoulder + Vector2(face * (46.0 + extension * 35.0), -25.0 + extension * 8.0)
		rear_elbow = rear_shoulder + Vector2(-face * 3.0, -3.0)
		rear_hand = rear_shoulder + Vector2(-face * 31.0, -24.0)
	elif attack != 0:
		front_elbow = front_shoulder + Vector2(face * 18.0, 17.0)
		front_hand = front_shoulder + Vector2(face * (28.0 + extension * 26.0), 24.0 - extension * 12.0)

	if stunned:
		front_elbow = front_shoulder + Vector2(face * 22.0, 25.0)
		front_hand = front_shoulder + Vector2(face * 34.0, 33.0)
		rear_elbow = rear_shoulder + Vector2(-face * 15.0, 29.0)
		rear_hand = rear_shoulder + Vector2(-face * 30.0, 43.0)

	target_pose[P_FRONT_SHOULDER] = front_shoulder
	target_pose[P_FRONT_ELBOW] = front_elbow
	target_pose[P_FRONT_HAND] = front_hand
	target_pose[P_REAR_SHOULDER] = rear_shoulder
	target_pose[P_REAR_ELBOW] = rear_elbow
	target_pose[P_REAR_HAND] = rear_hand

	# Legs use the same articulated chain. An unarmed heavy/special attack
	# chambers a real kick: hip rotation, knee lift, extension and retraction.
	var front_hip: Vector2 = target_pose[P_PELVIS] + Vector2(face * 10.0, 1.0)
	var rear_hip: Vector2 = target_pose[P_PELVIS] + Vector2(-face * 10.0, 1.0)
	var stride: float = walk_phase * moving * 11.0
	var front_knee: Vector2 = front_hip + Vector2(face * (17.0 + stride), 23.0 - jump * 10.0 + crouch * 2.0)
	var front_ankle: Vector2 = front_knee + Vector2(face * (7.0 + stride * 0.35), 29.0 - jump * 12.0)
	var rear_knee: Vector2 = rear_hip + Vector2(-face * (19.0 + stride), 25.0 - jump * 9.0 + crouch * 2.0)
	var rear_ankle: Vector2 = rear_knee + Vector2(-face * (11.0 + stride * 0.25), 27.0 - jump * 11.0)

	if dashing:
		front_knee = front_hip + Vector2(face * 34.0, 8.0)
		front_ankle = front_knee + Vector2(face * 27.0, 18.0)
		rear_knee = rear_hip + Vector2(-face * 28.0, 2.0)
		rear_ankle = rear_knee + Vector2(-face * 31.0, 19.0)

	var unarmed_kick: bool = attack >= 2 and weapon_style == CombatSim.UNARMED
	if unarmed_kick:
		var chamber: float = _smooth01(float(frame) / float(startup))
		var high_kick: bool = int(simulation.attack_height[p]) != 0
		var kick_knee: Vector2
		var kick_ankle: Vector2
		if high_kick:
			kick_knee = front_hip + Vector2(face * 36.0, -12.0 - 17.0 * chamber)
			kick_ankle = front_hip + Vector2(face * 31.0, -5.0 - 35.0 * chamber)
			kick_knee = kick_knee.lerp(front_hip + Vector2(face * 43.0, -49.0), extension)
			kick_ankle = kick_ankle.lerp(front_hip + Vector2(face * (75.0 + 13.0 * extension), -70.0), extension)
		else:
			kick_knee = front_hip + Vector2(face * 30.0, 3.0 - 8.0 * chamber)
			kick_ankle = front_hip + Vector2(face * 20.0, 30.0 - 7.0 * chamber)
			kick_knee = kick_knee.lerp(front_hip + Vector2(face * 42.0, 15.0), extension)
			kick_ankle = kick_ankle.lerp(front_hip + Vector2(face * 77.0, 25.0), extension)
		front_knee = front_knee.lerp(kick_knee, 1.0 - recoil)
		front_ankle = front_ankle.lerp(kick_ankle, 1.0 - recoil)
		rear_knee += Vector2(-face * 8.0, 0.0)
		rear_ankle += Vector2(-face * 8.0, 0.0)

	if stunned:
		front_knee = front_hip + Vector2(face * 21.0, 31.0)
		front_ankle = front_knee + Vector2(face * 14.0, 22.0)
		rear_knee = rear_hip + Vector2(-face * 25.0, 28.0)
		rear_ankle = rear_knee + Vector2(-face * 18.0, 22.0)

	target_pose[P_FRONT_HIP] = front_hip
	target_pose[P_FRONT_KNEE] = front_knee
	target_pose[P_FRONT_ANKLE] = front_ankle
	target_pose[P_REAR_HIP] = rear_hip
	target_pose[P_REAR_KNEE] = rear_knee
	target_pose[P_REAR_ANKLE] = rear_ankle

func _draw() -> void:
	if sprite_asset_loaded:
		return
	if simulation == null or not pose_initialized:
		return
	var p: int = player_index
	var face: float = float(simulation.facing[p])
	var attack: int = int(simulation.attack_kind[p])
	var frame: int = int(simulation.attack_frame[p])
	var startup: int = simulation._startup(p) if attack != 0 else 1
	var active: int = simulation._active(p) if attack != 0 else 1
	var body := Color(0.006, 0.009, 0.017, 1.0)
	var body_secondary := Color(0.018, 0.025, 0.038, 1.0)
	var rim := palette_accent
	var stunned: bool = simulation.hitstun[p] > 0 or simulation.guard_break[p] > 0
	if stunned:
		rim = Color(1.0, 0.57, 0.34, 0.94)
	elif simulation.invulnerable[p] > 0:
		rim = Color(0.56, 0.93, 0.96, 0.96)
	var front_hand: Vector2 = pose[P_FRONT_HAND]
	var front_elbow: Vector2 = pose[P_FRONT_ELBOW]
	var rear_hand: Vector2 = pose[P_REAR_HAND]
	var rear_elbow: Vector2 = pose[P_REAR_ELBOW]

	# Back layer: flowing scarf, trailing hair and rear-side limbs.
	_draw_scarf(rim, body, face, attack)
	_draw_ponytail(rim, body, face)
	_draw_leg(pose[P_REAR_HIP], pose[P_REAR_KNEE], pose[P_REAR_ANKLE], face, false, body, rim)
	_draw_arm(pose[P_REAR_SHOULDER], rear_elbow, rear_hand, face, false, body, body_secondary, rim)

	# Torso contour, belt and overlapping cloth panels.
	_draw_torso(body, body_secondary, rim, face)
	_draw_waist_sash(body, rim, face)

	# Forward side is drawn over the trunk for depth; weapon and hand sit last.
	_draw_leg(pose[P_FRONT_HIP], pose[P_FRONT_KNEE], pose[P_FRONT_ANKLE], face, true, body, rim)
	_draw_arm(pose[P_FRONT_SHOULDER], front_elbow, front_hand, face, true, body, body_secondary, rim)
	_draw_head(body, rim, face)
	_draw_fist(front_hand, face, rim, true)
	_draw_fist(rear_hand, -face, rim, false)

	# Hit arcs are presentation-only and occur inside the active animation window.
	if attack != 0 and frame >= startup and frame < startup + active:
		var strike_direction := Vector2(face, -0.16 if attack == 2 else 0.02)
		var slash_center: Vector2 = front_hand + strike_direction * 24.0
		var arc_radius: float = 53.0 if attack == 1 else 68.0
		draw_arc(slash_center, arc_radius, -0.84 if face > 0.0 else PI - 0.84, 0.66 if face > 0.0 else PI + 0.66, 22, Color(rim.r, rim.g, rim.b, 0.42), 2.4, true)

func _draw_torso(body: Color, secondary: Color, rim: Color, face: float) -> void:
	var rear_shoulder: Vector2 = pose[P_REAR_SHOULDER]
	var front_shoulder: Vector2 = pose[P_FRONT_SHOULDER]
	var rear_hip: Vector2 = pose[P_REAR_HIP]
	var front_hip: Vector2 = pose[P_FRONT_HIP]
	var neck: Vector2 = pose[P_NECK]
	shape_buffer.clear()
	_append_cubic(shape_buffer, rear_shoulder, rear_shoulder + Vector2(-face * 2.0, -13.0), neck + Vector2(-face * 9.0, -6.0), neck, 5)
	_append_cubic(shape_buffer, neck, neck + Vector2(face * 8.0, -5.0), front_shoulder + Vector2(face * 2.0, -12.0), front_shoulder, 5)
	_append_cubic(shape_buffer, front_shoulder, front_shoulder + Vector2(face * 13.0, 13.0), front_hip + Vector2(face * 14.0, -15.0), front_hip, 7)
	_append_cubic(shape_buffer, front_hip, front_hip + Vector2(face * 4.0, 8.0), rear_hip + Vector2(-face * 4.0, 8.0), rear_hip, 5)
	_append_cubic(shape_buffer, rear_hip, rear_hip + Vector2(-face * 16.0, -17.0), rear_shoulder + Vector2(-face * 14.0, 15.0), rear_shoulder, 7)
	if shape_buffer.size() > 2:
		shape_buffer.append(shape_buffer[0])
	draw_colored_polygon(shape_buffer, body)
	draw_polyline(shape_buffer, rim, 1.65, true)

	# Chest wrap: subtle curves break up the silhouette without reducing legibility.
	var chest: Vector2 = pose[P_CHEST]
	draw_line(chest + Vector2(-face * 15.0, -5.0), chest + Vector2(face * 15.0, 2.0), Color(0.12, 0.17, 0.21, 0.82), 2.0, true)
	draw_line(chest + Vector2(-face * 13.0, 2.0), chest + Vector2(face * 12.0, 9.0), Color(0.08, 0.12, 0.17, 0.88), 2.2, true)
	draw_arc(chest + Vector2(face * 7.0, 4.0), 10.0, 0.1, 2.65, 12, Color(rim.r, rim.g, rim.b, 0.42), 1.0, true)

func _draw_arm(shoulder: Vector2, elbow: Vector2, wrist: Vector2, face: float, front: bool, body: Color, secondary: Color, rim: Color) -> void:
	var upper_width: float = 12.0 if front else 11.0
	var fore_width: float = 9.6 if front else 8.8
	_draw_tapered_limb(shoulder, (shoulder + elbow) * 0.5 + Vector2(0.0, -2.0), elbow, upper_width, fore_width, body, rim)
	_draw_tapered_limb(elbow, (elbow + wrist) * 0.5 + Vector2(face * 2.0, 0.0), wrist, fore_width, 6.8, body, rim)
	# Forearm wrap / bracer, offset on the light-facing edge.
	var bracer_mid: Vector2 = elbow.lerp(wrist, 0.58)
	var bracer_normal: Vector2 = (wrist - elbow).normalized().orthogonal()
	draw_line(bracer_mid - bracer_normal * 5.0, bracer_mid + bracer_normal * 5.0, secondary, 3.0, true)
	draw_line(bracer_mid - bracer_normal * 4.0, bracer_mid + bracer_normal * 4.0, Color(rim.r, rim.g, rim.b, 0.36), 1.0, true)
	draw_circle(elbow, 5.2, body)
	draw_circle(elbow + Vector2(face * 1.1, -1.0), 2.0, secondary)

func _draw_leg(hip: Vector2, knee: Vector2, ankle: Vector2, face: float, front: bool, body: Color, rim: Color) -> void:
	var thigh_width: float = 14.0 if front else 12.5
	var shin_width: float = 10.0 if front else 9.2
	var thigh_control: Vector2 = (hip + knee) * 0.5 + Vector2(face * (3.0 if front else -2.0), 0.0)
	var shin_control: Vector2 = (knee + ankle) * 0.5 + Vector2(-face * 2.0, 1.0)
	_draw_tapered_limb(hip, thigh_control, knee, thigh_width, shin_width, body, rim)
	_draw_tapered_limb(knee, shin_control, ankle, shin_width, 6.5, body, rim)
	draw_circle(knee, 5.0, body)
	_draw_foot(ankle, face * (1.0 if front else -0.65), body, rim, front)

func _draw_tapered_limb(start: Vector2, control: Vector2, finish: Vector2, start_width: float, end_width: float, body: Color, rim: Color) -> void:
	shape_buffer.clear()
	highlight_buffer.clear()
	for i in LIMB_STEPS + 1:
		var t: float = float(i) / float(LIMB_STEPS)
		var center: Vector2 = _quadratic(start, control, finish, t)
		var tangent: Vector2 = _quadratic_tangent(start, control, finish, t).normalized()
		if tangent.length_squared() < 0.001:
			tangent = Vector2.RIGHT
		var normal: Vector2 = tangent.orthogonal()
		var taper: float = lerpf(start_width, end_width, _smooth01(t))
		shape_buffer.append(center + normal * taper)
		highlight_buffer.append(center + normal * taper * 0.58)
	for i in range(LIMB_STEPS, -1, -1):
		var t: float = float(i) / float(LIMB_STEPS)
		var center: Vector2 = _quadratic(start, control, finish, t)
		var tangent: Vector2 = _quadratic_tangent(start, control, finish, t).normalized()
		if tangent.length_squared() < 0.001:
			tangent = Vector2.RIGHT
		var normal: Vector2 = tangent.orthogonal()
		var taper: float = lerpf(start_width, end_width, _smooth01(t))
		shape_buffer.append(center - normal * taper)
	shape_buffer.append(shape_buffer[0])
	draw_colored_polygon(shape_buffer, body)
	draw_polyline(shape_buffer, rim, 1.2, true)
	draw_polyline(highlight_buffer, Color(rim.r, rim.g, rim.b, 0.29), 1.1, true)

func _draw_foot(ankle: Vector2, direction: float, body: Color, rim: Color, front: bool) -> void:
	var toe: float = direction
	shape_buffer.clear()
	shape_buffer.append(ankle + Vector2(-7.0, -5.0))
	shape_buffer.append(ankle + Vector2(3.0, -9.0))
	shape_buffer.append(ankle + Vector2(toe * 11.0, -6.0))
	shape_buffer.append(ankle + Vector2(toe * 19.0, -1.0))
	shape_buffer.append(ankle + Vector2(toe * 17.0, 4.0))
	shape_buffer.append(ankle + Vector2(-8.0, 4.0))
	shape_buffer.append(shape_buffer[0])
	draw_colored_polygon(shape_buffer, body)
	draw_polyline(shape_buffer, rim, 1.25, true)
	if front:
		draw_line(ankle + Vector2(-3.0, -2.0), ankle + Vector2(toe * 10.0, -1.0), Color(rim.r, rim.g, rim.b, 0.3), 1.0, true)

func _draw_head(body: Color, rim: Color, face: float) -> void:
	var head: Vector2 = pose[P_HEAD]
	# Skull, jaw and cheek are separate overlapping contours for a deliberate profile.
	draw_circle(head, 14.7, body)
	draw_circle(head + Vector2(face * 1.6, 7.0), 9.7, body)
	draw_arc(head + Vector2(-face * 1.0, 0.0), 15.1, -2.65, 1.18, 16, rim, 1.35, true)
	shape_buffer.clear()
	shape_buffer.append(head + Vector2(face * 4.0, 3.0))
	shape_buffer.append(head + Vector2(face * 13.0, 5.5))
	shape_buffer.append(head + Vector2(face * 8.0, 10.0))
	shape_buffer.append(head + Vector2(face * 1.0, 8.5))
	draw_colored_polygon(shape_buffer, body)

	# Head wrap and compact cloth mask keep the face readable as an ink silhouette.
	var band_a: Vector2 = head + Vector2(-face * 12.0, -7.0)
	var band_b: Vector2 = head + Vector2(face * 12.0, -5.0)
	draw_line(band_a, band_b, Color(rim.r, rim.g, rim.b, 0.56), 2.0, true)
	draw_line(head + Vector2(-face * 12.0, 1.0), head + Vector2(face * 12.0, 2.0), Color(0.03, 0.045, 0.06, 0.95), 4.0, true)
	draw_circle(head + Vector2(-face * 11.0, -2.0), 2.0, rim)

func _draw_fist(hand: Vector2, direction: float, rim: Color, front: bool) -> void:
	var radius: float = 6.9 if front else 6.2
	draw_circle(hand, radius, Color(0.007, 0.011, 0.019, 1.0))
	draw_arc(hand + Vector2(direction * 1.0, -0.6), radius, -1.9, 0.9, 10, rim, 1.0, true)
	for i in 3:
		var knuckle: Vector2 = hand + Vector2(direction * (3.0 + float(i) * 1.3), -3.0 + float(i) * 1.0)
		draw_circle(knuckle, 1.0, Color(rim.r, rim.g, rim.b, 0.34))

func _draw_scarf(rim: Color, body: Color, face: float, attack: int) -> void:
	var neck: Vector2 = pose[P_NECK]
	var wind: float = sin(render_clock * 5.1 + float(player_index) * 1.4) * 7.0
	var length: float = 56.0 + (13.0 if simulation.dash_ticks[player_index] > 0 else 0.0) + (8.0 if attack == 3 or attack == 4 else 0.0)
	var start: Vector2 = neck + Vector2(-face * 8.0, 1.0)
	var control_a: Vector2 = start + Vector2(-face * 22.0, -11.0 + wind * 0.22)
	var control_b: Vector2 = start + Vector2(-face * 42.0, 11.0 + wind)
	var finish: Vector2 = start + Vector2(-face * length, 17.0 + wind)
	_draw_ribbon(start, control_a, control_b, finish, 5.8, body, rim, 0.78)
	# A narrower secondary fold adds depth without a costly cloth simulation.
	_draw_ribbon(start + Vector2(0.0, 3.0), control_a + Vector2(0.0, 3.0), control_b + Vector2(0.0, 3.0), finish + Vector2(0.0, 1.5), 2.0, Color(0.025, 0.034, 0.05, 1.0), rim, 0.24)

func _draw_ponytail(rim: Color, body: Color, face: float) -> void:
	var head: Vector2 = pose[P_HEAD]
	var sway: float = sin(render_clock * 4.0 + float(player_index)) * 4.5
	var start: Vector2 = head + Vector2(-face * 8.0, -8.0)
	var control_a: Vector2 = start + Vector2(-face * 15.0, -11.0 + sway * 0.25)
	var control_b: Vector2 = start + Vector2(-face * 25.0, 8.0 + sway)
	var finish: Vector2 = start + Vector2(-face * 39.0, 9.0 + sway)
	_draw_ribbon(start, control_a, control_b, finish, 4.0, body, rim, 0.45)

func _draw_ribbon(start: Vector2, control_a: Vector2, control_b: Vector2, finish: Vector2, width: float, body: Color, rim: Color, rim_alpha: float) -> void:
	shape_buffer.clear()
	for i in RIBBON_STEPS + 1:
		var t: float = float(i) / float(RIBBON_STEPS)
		var center: Vector2 = _cubic(start, control_a, control_b, finish, t)
		var tangent: Vector2 = _cubic_tangent(start, control_a, control_b, finish, t).normalized()
		if tangent.length_squared() < 0.001:
			tangent = Vector2.LEFT
		var taper: float = lerpf(width, 0.7, _smooth01(t))
		shape_buffer.append(center + tangent.orthogonal() * taper)
	for i in range(RIBBON_STEPS, -1, -1):
		var t: float = float(i) / float(RIBBON_STEPS)
		var center: Vector2 = _cubic(start, control_a, control_b, finish, t)
		var tangent: Vector2 = _cubic_tangent(start, control_a, control_b, finish, t).normalized()
		if tangent.length_squared() < 0.001:
			tangent = Vector2.LEFT
		var taper: float = lerpf(width, 0.7, _smooth01(t))
		shape_buffer.append(center - tangent.orthogonal() * taper)
	shape_buffer.append(shape_buffer[0])
	draw_colored_polygon(shape_buffer, body)
	draw_polyline(shape_buffer, Color(rim.r, rim.g, rim.b, rim_alpha), 1.0, true)

func _draw_waist_sash(body: Color, rim: Color, face: float) -> void:
	var pelvis: Vector2 = pose[P_PELVIS]
	var left: Vector2 = pelvis + Vector2(-face * 15.0, -4.0)
	var right: Vector2 = pelvis + Vector2(face * 15.0, -4.0)
	draw_line(left, right, Color(0.025, 0.034, 0.05, 1.0), 7.0, true)
	draw_line(left + Vector2(0.0, -1.0), right + Vector2(0.0, -1.0), Color(rim.r, rim.g, rim.b, 0.48), 1.2, true)
	var knot: Vector2 = pelvis + Vector2(-face * 2.0, -6.0)
	draw_circle(knot, 3.1, body)
	draw_arc(knot, 3.0, 0.0, TAU, 12, rim, 0.9, true)

func _append_cubic(out: PackedVector2Array, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int) -> void:
	for i in steps + 1:
		if not out.is_empty() and i == 0:
			continue
		var t: float = float(i) / float(steps)
		out.append(_cubic(p0, p1, p2, p3, t))

func _cubic(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return p0 * (inv * inv * inv) + p1 * (3.0 * inv * inv * t) + p2 * (3.0 * inv * t * t) + p3 * (t * t * t)

func _cubic_tangent(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return (p1 - p0) * (3.0 * inv * inv) + (p2 - p1) * (6.0 * inv * t) + (p3 - p2) * (3.0 * t * t)

func _quadratic(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)

func _quadratic_tangent(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	return (p1 - p0) * (2.0 * (1.0 - t)) + (p2 - p1) * (2.0 * t)

func _smooth01(value: float) -> float:
	var t: float = clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
