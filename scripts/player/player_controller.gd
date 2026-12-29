class_name PlayerController
extends CharacterBody3D

## Grounded full-body MMORPG controller driven by 17 CC0 retargeted humanoid mocap clips:
## - True BoneAttachment3D right-hand weapon grip & chest-mounted flowing cloak
## - Speed-matched Jog/Sprint locomotion (zero floating bob, zero ice-skating)
## - Combat stance (Sword_Idle), 3-hit combos (Combo_A/B/C), Dash_Strike, Heavy_Combo, Cast_Spell
## - Action lunge/leap impulses, Dodge Roll, and Hitstop freeze-frame support

signal interacted_npc(npc_id: String)

var orbit_camera: OrbitCamera = null
var rig: Dictionary = {}
var weapon_glow: WeaponGlowController = WeaponGlowController.new()
var weapon_trail: WeaponTrail3D = WeaponTrail3D.new()
var current_weapon_node: Node3D = null
var _rage_aura_ring: MeshInstance3D = null
var _faction_aura_ring: MeshInstance3D = null
var _qinggong_particles: CPUParticles3D = null
var _anim_player: AnimationPlayer = null
var _clips: Dictionary = {}
var _last_clip: String = ""

var _click_target: Vector3 = Vector3.ZERO
var _has_click_target: bool = false
var _anim_time: float = 0.0
var _action_timer: float = 0.0
var _action_clip: String = ""
var _action_speed: float = 1.2
var _action_trail: bool = false
var _action_lunge_vel: Vector3 = Vector3.ZERO
var _combat_stance_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _jump_takeoff_timer: float = 0.0
var _facing_yaw: float = 0.0
var _gravity: float = 24.0


func _ready() -> void:
	name = "Player"
	add_child(weapon_glow)
	add_child(weapon_trail)
	_setup_collision()
	_rebuild_visuals()
	_setup_auras()

	GameState.class_changed.connect(_on_class_changed)
	GameState.enhance_changed.connect(_on_enhance_changed)
	GameState.cloak_changed.connect(_on_cloak_changed)
	GameState.faction_changed.connect(func(_f: String) -> void: _refresh_faction_aura())
	GameState.job_changed.connect(func(_j: int) -> void: _refresh_faction_aura())
	InventorySystem.equipment_changed.connect(_refresh_equipment_visuals)
	_refresh_equipment_visuals()


func _setup_collision() -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.65
	cs.shape = cap
	cs.position = Vector3(0.0, 0.85, 0.0)
	add_child(cs)


func _rebuild_visuals() -> void:
	var cloak: Dictionary = GameState.get_cloak_data()
	var cloak_col: Color = Color.from_string(str(cloak.get("color", "#1d6fa5")), Color.ROYAL_BLUE)
	var trim_col: Color = Color.from_string(str(cloak.get("trim_color", "#f2c85b")), Color.GOLD)
	rig = WuxiaRigFactory.build_humanoid_rig(
		"player/hero",
		Color(0.14, 0.42, 0.78),
		trim_col,
		Color(0.15, 0.14, 0.17),
		true,
		cloak_col,
		1.72
	)
	var root_node: Node3D = rig["root"] as Node3D
	add_child(root_node)
	_anim_player = rig.get("anim_player") as AnimationPlayer
	_resolve_anim_clips()
	_equip_class_weapon()
	_play_clip(_get_clip("sword_idle", "idle"), 1.0, 0.0)


func _resolve_anim_clips() -> void:
	_clips.clear()
	if _anim_player == null:
		return
	var all_names: PackedStringArray = _anim_player.get_animation_list()
	for raw_name: String in all_names:
		var low: String = raw_name.to_lower()
		_clips[low] = raw_name
	# Canonical aliases
	var alias_rules: Dictionary = {
		"idle": ["idle"],
		"sword_idle": ["sword_idle", "idle"],
		"jog": ["jog", "run", "walk"],
		"sprint": ["sprint", "jog", "run"],
		"jump_start": ["jump_start", "jump"],
		"jump_loop": ["jump", "jump_loop", "ninjajump"],
		"ninjajump": ["ninjajump", "jump", "jump_loop"],
		"sit": ["sit"],
		"roll": ["roll", "dash_strike"],
		"combo_a": ["combo_a", "slash"],
		"combo_b": ["combo_b", "slash"],
		"combo_c": ["combo_c", "heavy_combo", "slash"],
		"slash": ["slash", "combo_a"],
		"dash_strike": ["dash_strike", "slash"],
		"heavy_combo": ["heavy_combo", "combo_c", "slash"],
		"cast_spell": ["cast_spell", "slash"],
		"hit_react": ["hit_react"],
	}
	for key: Variant in alias_rules.keys():
		var k_str: String = str(key)
		for cand: Variant in alias_rules[key] as Array:
			var c_str: String = str(cand)
			if _clips.has(c_str):
				_clips[k_str] = _clips[c_str]
				break


func _get_clip(alias: String, fallback: String = "idle") -> String:
	if _clips.has(alias):
		return str(_clips[alias])
	if _clips.has(fallback):
		return str(_clips[fallback])
	return ""


func _play_clip(clip_name: String, speed_scale: float = 1.0, blend: float = 0.12, force_restart: bool = false) -> void:
	if _anim_player == null or clip_name.is_empty():
		return
	if force_restart or clip_name != _last_clip or not _anim_player.is_playing():
		_anim_player.play(clip_name, blend, speed_scale)
		if force_restart:
			_anim_player.seek(0.0, true)
		_last_clip = clip_name
	else:
		_anim_player.speed_scale = speed_scale


func _setup_auras() -> void:
	_rage_aura_ring = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(4.2, 4.2)
	_rage_aura_ring.mesh = plane
	var rune_shader: Shader = load("res://shaders/vfx_rune_tex.gdshader") as Shader
	var r_mat: ShaderMaterial = ShaderMaterial.new()
	r_mat.shader = rune_shader
	var btex: Texture2D = load("res://assets/textures/vfx/vfx_bagua_array.png") as Texture2D
	if btex != null:
		r_mat.set_shader_parameter("rune_tex", btex)
		r_mat.set_shader_parameter("use_rune_tex", true)
	r_mat.set_shader_parameter("primary_color", Color(1.0, 0.25, 0.06))
	r_mat.set_shader_parameter("secondary_color", Color(1.0, 0.88, 0.22))
	r_mat.set_shader_parameter("progress", 0.45)
	r_mat.set_shader_parameter("intensity", 2.4)
	_rage_aura_ring.material_override = r_mat
	_rage_aura_ring.position = Vector3(0.0, 0.12, 0.0)
	_rage_aura_ring.visible = false
	add_child(_rage_aura_ring)

	_qinggong_particles = CPUParticles3D.new()
	_qinggong_particles.position = Vector3(0.0, 0.35, 0.0)
	_qinggong_particles.amount = 24
	_qinggong_particles.lifetime = 0.50
	_qinggong_particles.local_coords = false
	_qinggong_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_qinggong_particles.emission_ring_radius = 0.55
	_qinggong_particles.emission_ring_inner_radius = 0.3
	_qinggong_particles.emission_ring_height = 0.2
	_qinggong_particles.direction = Vector3(0.0, 1.0, 0.0)
	_qinggong_particles.gravity = Vector3(0.0, 1.8, 0.0)
	_qinggong_particles.initial_velocity_min = 0.6
	_qinggong_particles.initial_velocity_max = 1.6
	_qinggong_particles.color = Color(0.65, 0.96, 1.0)
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	var stex: Texture2D = load("res://assets/textures/vfx/vfx_spark_streak.png") as Texture2D
	var qm: StandardMaterial3D = StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if stex != null:
		qm.albedo_texture = stex
	q.material = qm
	_qinggong_particles.mesh = q
	_qinggong_particles.emitting = false
	add_child(_qinggong_particles)

	_faction_aura_ring = MeshInstance3D.new()
	var fplane: PlaneMesh = PlaneMesh.new()
	fplane.size = Vector2(2.4, 2.4)
	_faction_aura_ring.mesh = fplane
	var fmat: ShaderMaterial = ShaderMaterial.new()
	fmat.shader = rune_shader
	fmat.set_shader_parameter("progress", 0.45)
	fmat.set_shader_parameter("intensity", 0.55)
	fmat.set_shader_parameter("spin_speed", 0.55)
	_faction_aura_ring.material_override = fmat
	_faction_aura_ring.position = Vector3(0.0, 0.06, 0.0)
	_faction_aura_ring.visible = false
	add_child(_faction_aura_ring)
	_refresh_faction_aura()


func _refresh_faction_aura() -> void:
	if _faction_aura_ring == null:
		return
	var active: bool = GameState.job_tier >= 2 and (GameState.faction == "righteous" or GameState.faction == "evil")
	_faction_aura_ring.visible = active
	if not active:
		return
	var fmat: ShaderMaterial = _faction_aura_ring.material_override as ShaderMaterial
	if fmat == null:
		return
	var is_evil: bool = GameState.faction == "evil"
	var tpath: String = (
		"res://assets/textures/vfx/vfx_bagua_array.png" if is_evil else "res://assets/textures/vfx/vfx_lotus_array.png"
	)
	var tex: Texture2D = load(tpath) as Texture2D
	if tex != null:
		fmat.set_shader_parameter("rune_tex", tex)
		fmat.set_shader_parameter("use_rune_tex", true)
	fmat.set_shader_parameter(
		"primary_color", Color(0.95, 0.14, 0.34) if is_evil else Color(0.28, 0.94, 1.0)
	)
	fmat.set_shader_parameter(
		"secondary_color", Color(0.68, 0.22, 1.0) if is_evil else Color(1.0, 0.88, 0.34)
	)


func _equip_class_weapon() -> void:
	var socket: Node3D = rig.get("weapon_socket") as Node3D
	if socket == null:
		return
	if current_weapon_node != null and is_instance_valid(current_weapon_node):
		weapon_glow.clear()
		weapon_trail.clear_trail()
		current_weapon_node.queue_free()
		current_weapon_node = null

	var c: Dictionary = GameState.get_class_data()
	var slot_id: String = str(c.get("weapon_slot", "weapons/weapon_sword"))
	var w_node: Node3D = AssetSlots.try_load_slot(slot_id, -1.0, 0)
	if w_node == null:
		return
	current_weapon_node = w_node
	socket.add_child(w_node)
	weapon_glow.attach_to_weapon(w_node)
	weapon_glow.apply_level(GameState.enhance_level)
	weapon_trail.attach_to_weapon(w_node)
	var c1: Color = Color.from_string(str(c.get("primary_color", "#38d8ff")), Color.CYAN)
	var c2: Color = Color.from_string(str(c.get("secondary_color", "#ffffff")), Color.WHITE)
	weapon_trail.set_colors(c1, c2)
	_refresh_equipment_visuals()


func _refresh_equipment_visuals() -> void:
	var arm: Dictionary = InventorySystem.get_armor_visual_info()
	WuxiaRigFactory.update_armor_visual(
		rig,
		Color.from_string(str(arm.get("primary", "#386894")), Color.STEEL_BLUE),
		Color.from_string(str(arm.get("trim", "#d8be7c")), Color.GOLD),
		Color.from_string(str(arm.get("accent", "#9e3c3c")), Color.CRIMSON)
	)
	var wp: Dictionary = InventorySystem.get_weapon_visual_info()
	if current_weapon_node != null and is_instance_valid(current_weapon_node):
		WuxiaRigFactory.tint_weapon_visual(
			current_weapon_node,
			Color.from_string(str(wp.get("tint", "#cfe6f5")), Color.WHITE),
			str(wp.get("rarity", "common"))
		)
	weapon_glow.apply_level(int(wp.get("enhance", GameState.enhance_level)))


func set_click_move_destination(dest: Vector3) -> void:
	_click_target = dest
	_has_click_target = true
	if GameState.meditating:
		GameState.meditating = false


func trigger_attack_animation(duration: float = 0.45) -> void:
	play_combat_action("combo_a", duration, 1.35, 3.2, 0.0, true)


func play_combat_action(
	clip_alias: String,
	duration: float = 0.55,
	speed_scale: float = 1.25,
	lunge_speed: float = 0.0,
	leap_vel: float = 0.0,
	trail_on: bool = true
) -> void:
	if GameState.meditating:
		GameState.meditating = false
	_has_click_target = false
	_action_clip = _get_clip(clip_alias, "slash")
	_action_timer = maxf(0.18, duration)
	_action_speed = speed_scale
	_action_trail = trail_on
	_combat_stance_timer = 6.5
	if lunge_speed > 0.05:
		_action_lunge_vel = get_facing_forward() * lunge_speed
	else:
		_action_lunge_vel = Vector3.ZERO
	if leap_vel > 0.1 and is_on_floor():
		velocity.y = leap_vel
	_play_clip(_action_clip, _action_speed, 0.07, true)


func trigger_dodge_roll() -> void:
	if _action_timer > 0.25:
		return
	play_combat_action("roll", 0.58, 1.45, 11.5, 0.0, false)
	GameState.add_log("身法闪避！", "#8ef2ff")


func apply_hitstop(duration: float = 0.055) -> void:
	_hitstop_timer = maxf(_hitstop_timer, duration)


func play_hit_react() -> void:
	if _action_timer > 0.05:
		return
	play_combat_action("hit_react", 0.28, 1.15, 0.0, 0.0, false)


func face_toward_world_pos(world_pos: Vector3) -> void:
	var d: Vector3 = world_pos - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		_facing_yaw = atan2(d.x, d.z)
		var root_node: Node3D = rig.get("root") as Node3D
		if root_node != null:
			root_node.rotation.y = _facing_yaw


func get_facing_forward() -> Vector3:
	return Vector3(sin(_facing_yaw), 0.0, cos(_facing_yaw)).normalized()


func toggle_qinggong() -> bool:
	GameState.qinggong_active = not GameState.qinggong_active
	if GameState.qinggong_active:
		GameState.meditating = false
		GameState.add_log("运起【草上飞】轻功：疾奔速度与跳跃大幅提升！", "#7ef2ff")
	else:
		GameState.add_log("收起轻功。", "#b8cdd4")
	GameState.stats_changed.emit()
	return GameState.qinggong_active


func toggle_meditate() -> bool:
	GameState.meditating = not GameState.meditating
	if GameState.meditating:
		_has_click_target = false
		GameState.qinggong_active = false
		GameState.add_log("盘膝打坐运功中：气血内力急速回复。", "#8cffbe")
	else:
		GameState.add_log("起身结束运功。", "#b8cdd4")
	GameState.stats_changed.emit()
	return GameState.meditating


func _physics_process(delta: float) -> void:
	# Hitstop micro-freeze for crisp martial-arts impact weight
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		if _anim_player != null:
			_anim_player.speed_scale = 0.04
		return

	if _combat_stance_timer > 0.0:
		_combat_stance_timer = maxf(0.0, _combat_stance_timer - delta)
	if _jump_takeoff_timer > 0.0:
		_jump_takeoff_timer = maxf(0.0, _jump_takeoff_timer - delta)

	var move_dir: Vector3 = Vector3.ZERO
	var input_vec: Vector2 = Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_forward", "move_back")
	)

	if input_vec.length_squared() > 0.01:
		_has_click_target = false
		if GameState.meditating:
			GameState.meditating = false
		var cam_yaw: float = deg_to_rad(orbit_camera.yaw_deg if orbit_camera != null else 180.0)
		var cam_fwd: Vector3 = Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))
		var cam_right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		move_dir = (cam_right * input_vec.x - cam_fwd * input_vec.y).normalized()
	elif _has_click_target and _action_timer <= 0.05:
		var delta_pos: Vector3 = _click_target - global_position
		delta_pos.y = 0.0
		if delta_pos.length() > 0.45:
			move_dir = delta_pos.normalized()
		else:
			_has_click_target = false

	# Action lunge velocity smoothly decays with friction so dashes feel grounded & weighty
	if _action_timer > 0.0:
		_action_timer = maxf(0.0, _action_timer - delta)
		_action_lunge_vel = _action_lunge_vel.lerp(Vector3.ZERO, clampf(delta * 7.5, 0.0, 1.0))
		velocity.x = _action_lunge_vel.x + move_dir.x * 1.8
		velocity.z = _action_lunge_vel.z + move_dir.z * 1.8
	else:
		_action_lunge_vel = Vector3.ZERO
		var max_speed: float = 11.4 if GameState.qinggong_active else 6.8
		var target_vx: float = move_dir.x * max_speed
		var target_vz: float = move_dir.z * max_speed
		var accel: float = 16.0 if move_dir.length_squared() > 0.01 else 14.0
		velocity.x = lerpf(velocity.x, target_vx, clampf(delta * accel, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, target_vz, clampf(delta * accel, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump") and _action_timer <= 0.05:
		velocity.y = 12.2 if GameState.qinggong_active else 8.8
		_jump_takeoff_timer = 0.24
		GameState.meditating = false

	move_and_slide()

	var bounds: Array = QuestSystem.get_map_data().get("walk_bounds", [-150.0, 150.0, -150.0, 150.0]) as Array
	var clamped_x: float = clampf(global_position.x, float(bounds[0]), float(bounds[1]))
	var clamped_z: float = clampf(global_position.z, float(bounds[2]), float(bounds[3]))
	if clamped_x != global_position.x or clamped_z != global_position.z:
		global_position.x = clamped_x
		global_position.z = clamped_z

	var floor_h: float = TerrainHeight.get_height(global_position.x, global_position.z)
	if global_position.y < floor_h - 0.02:
		global_position.y = floor_h
		velocity.y = 0.0

	if move_dir.length_squared() > 0.02 and _action_timer <= 0.05:
		var desired_yaw: float = atan2(move_dir.x, move_dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, desired_yaw, clampf(delta * 13.0, 0.0, 1.0))

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var grounded: bool = is_on_floor() or (global_position.y <= floor_h + 0.14 and velocity.y <= 0.1)
	_animate_rig(delta, horiz_speed, grounded)
	weapon_trail.emitting = _action_timer > 0.04 and _action_trail

	if _rage_aura_ring != null:
		_rage_aura_ring.visible = GameState.rage_burst_timer > 0.0
		if _rage_aura_ring.visible:
			_rage_aura_ring.rotate_y(delta * 2.2)
	if _qinggong_particles != null:
		_qinggong_particles.emitting = GameState.qinggong_active and (horiz_speed > 1.2 or not grounded)


func _animate_rig(delta: float, horiz_speed: float, grounded: bool) -> void:
	_anim_time += delta
	var root_node: Node3D = rig.get("root") as Node3D
	if root_node != null:
		root_node.rotation.y = _facing_yaw

	# Keep cloak fluttering naturally behind chest bone
	var cloak_p: Node3D = rig.get("cloak_pivot") as Node3D
	if cloak_p != null:
		var spd_norm: float = clampf(horiz_speed / 8.0, 0.0, 1.4)
		var flutter: float = 0.08 + spd_norm * (0.48 if GameState.qinggong_active else 0.28)
		cloak_p.rotation.x = lerpf(cloak_p.rotation.x, flutter + sin(_anim_time * 6.8) * 0.06, clampf(delta * 10.0, 0.0, 1.0))

	# Full-body mocap state machine (zero fake Y bobbing — real knees, ankles, hips & arms!)
	if _anim_player != null:
		if _action_timer > 0.0 and not _action_clip.is_empty():
			_play_clip(_action_clip, _action_speed, 0.08, false)
		elif not grounded:
			if _jump_takeoff_timer > 0.0:
				_play_clip(_get_clip("jump_start"), 1.35, 0.08)
			elif GameState.qinggong_active:
				_play_clip(_get_clip("ninjajump", "jump_loop"), 1.15, 0.12)
			else:
				_play_clip(_get_clip("jump_loop"), 1.0, 0.12)
		elif GameState.meditating:
			_play_clip(_get_clip("sit", "idle"), 1.0, 0.18)
		elif horiz_speed > 0.55:
			if GameState.qinggong_active or horiz_speed > 8.2:
				var sp_scale: float = clampf(horiz_speed / 7.2, 0.95, 1.65)
				_play_clip(_get_clip("sprint", "jog"), sp_scale, 0.12)
			else:
				var jg_scale: float = clampf(horiz_speed / 5.2, 0.78, 1.48)
				_play_clip(_get_clip("jog"), jg_scale, 0.12)
		else:
			var in_combat: bool = _combat_stance_timer > 0.0 or GameState.current_target != null
			var idle_clip: String = _get_clip("sword_idle" if in_combat else "idle", "idle")
			_play_clip(idle_clip, 1.0, 0.18)


func _on_class_changed(_cid: String) -> void:
	_equip_class_weapon()


func _on_enhance_changed(lvl: int) -> void:
	weapon_glow.apply_level(lvl)


func _on_cloak_changed(_idx: int) -> void:
	var cloak: Dictionary = GameState.get_cloak_data()
	var c_col: Color = Color.from_string(str(cloak.get("color", "#1d6fa5")), Color.ROYAL_BLUE)
	var t_col: Color = Color.from_string(str(cloak.get("trim_color", "#f2c85b")), Color.GOLD)
	WuxiaRigFactory.update_cloak_visual(rig, c_col, t_col)
