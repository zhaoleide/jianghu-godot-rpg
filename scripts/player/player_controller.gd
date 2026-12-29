class_name PlayerController
extends CharacterBody3D

## Option-3 hybrid MMORPG controller: WASD + Left-click ground move + jump/Qinggong + Meditate + Rage Aura.
## Supports live 5-class sculpted weapon hot-swap, +0..+10 WeaponGlowController, WeaponTrail3D, and 3 cloaks.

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
var _clip_idle: String = ""
var _clip_run: String = ""
var _clip_attack: String = ""
var _clip_sit: String = ""
var _last_clip: String = ""

var _click_target: Vector3 = Vector3.ZERO
var _has_click_target: bool = false
var _anim_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _facing_yaw: float = 0.0
var _gravity: float = 22.0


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


func _resolve_anim_clips() -> void:
	_clip_idle = ""
	_clip_run = ""
	_clip_attack = ""
	_clip_sit = ""
	if _anim_player == null:
		return
	for raw_name: String in _anim_player.get_animation_list():
		var low: String = raw_name.to_lower()
		if _clip_idle.is_empty() and "idle" in low and "hit" not in low:
			_clip_idle = raw_name
		elif _clip_run.is_empty() and ("run" in low or "walk" in low):
			_clip_run = raw_name
		elif _clip_attack.is_empty() and ("attack" in low or "slash" in low or "sword" in low):
			_clip_attack = raw_name
		elif _clip_sit.is_empty() and ("sit" in low or "kneel" in low or "eat" in low):
			_clip_sit = raw_name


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
	fplane.size = Vector2(2.8, 2.8)
	_faction_aura_ring.mesh = fplane
	var fmat: ShaderMaterial = ShaderMaterial.new()
	fmat.shader = rune_shader
	fmat.set_shader_parameter("progress", 0.45)
	fmat.set_shader_parameter("intensity", 1.35)
	fmat.set_shader_parameter("spin_speed", 0.55)
	_faction_aura_ring.material_override = fmat
	_faction_aura_ring.position = Vector3(0.0, 0.08, 0.0)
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


func trigger_attack_animation(duration: float = 0.42) -> void:
	_attack_anim_timer = maxf(_attack_anim_timer, duration)
	if GameState.meditating:
		GameState.meditating = false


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
	elif _has_click_target:
		var delta_pos: Vector3 = _click_target - global_position
		delta_pos.y = 0.0
		if delta_pos.length() > 0.45:
			move_dir = delta_pos.normalized()
		else:
			_has_click_target = false

	var speed: float = 12.6 if GameState.qinggong_active else 7.8
	if _attack_anim_timer > 0.15:
		speed *= 0.45
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = 12.4 if GameState.qinggong_active else 8.8
		GameState.meditating = false

	move_and_slide()

	var bounds: Array = QuestSystem.get_map_data().get("walk_bounds", [-150.0, 150.0, -150.0, 150.0]) as Array
	var clamped_x: float = clampf(global_position.x, float(bounds[0]), float(bounds[1]))
	var clamped_z: float = clampf(global_position.z, float(bounds[2]), float(bounds[3]))
	if clamped_x != global_position.x or clamped_z != global_position.z:
		global_position.x = clamped_x
		global_position.z = clamped_z

	var floor_h: float = TerrainHeight.get_height(global_position.x, global_position.z)
	if global_position.y < floor_h - 0.05:
		global_position.y = floor_h
		velocity.y = 0.0

	if move_dir.length_squared() > 0.02:
		var desired_yaw: float = atan2(move_dir.x, move_dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, desired_yaw, clampf(delta * 12.0, 0.0, 1.0))

	_animate_rig(delta, move_dir.length())
	weapon_trail.emitting = _attack_anim_timer > 0.05

	if _rage_aura_ring != null:
		_rage_aura_ring.visible = GameState.rage_burst_timer > 0.0
		if _rage_aura_ring.visible:
			_rage_aura_ring.rotate_y(delta * 2.2)
	if _qinggong_particles != null:
		_qinggong_particles.emitting = GameState.qinggong_active and move_dir.length_squared() > 0.05


func _animate_rig(delta: float, move_amount: float) -> void:
	_anim_time += delta
	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)

	var root_node: Node3D = rig.get("root") as Node3D
	if root_node != null:
		root_node.rotation.y = _facing_yaw

	var cloak_p: Node3D = rig.get("cloak_pivot") as Node3D
	if cloak_p != null:
		var flutter: float = 0.10 + move_amount * (0.62 if GameState.qinggong_active else 0.34)
		cloak_p.rotation.x = flutter + sin(_anim_time * 7.2) * 0.08

	if _anim_player != null:
		var target_clip: String = _clip_idle
		var play_speed: float = 1.0
		if _attack_anim_timer > 0.0 and not _clip_attack.is_empty():
			target_clip = _clip_attack
			play_speed = 1.45
		elif GameState.meditating and not _clip_sit.is_empty():
			target_clip = _clip_sit
		elif move_amount > 0.05 and not _clip_run.is_empty():
			target_clip = _clip_run
			play_speed = 1.55 if GameState.qinggong_active else 1.05
		if not target_clip.is_empty() and target_clip != _last_clip:
			_anim_player.play(target_clip, 0.14, play_speed)
			_last_clip = target_clip

	if bool(rig.get("is_custom", false)):
		var body_node: Node3D = rig.get("body_root") as Node3D
		var ws: Node3D = rig.get("weapon_socket") as Node3D
		if body_node != null:
			var bob: float = absf(sin(_anim_time * (13.0 if GameState.qinggong_active else 9.0))) * 0.06 * move_amount
			body_node.position.y = bob + (0.015 * sin(_anim_time * 2.5) if move_amount < 0.05 else 0.0)
			body_node.rotation.x = lerpf(
				body_node.rotation.x, (0.20 if GameState.qinggong_active else 0.06) * move_amount, delta * 9.0
			)
		if ws != null:
			if _attack_anim_timer > 0.0:
				var t: float = 1.0 - (_attack_anim_timer / 0.42)
				ws.rotation_degrees = Vector3(lerpf(-65.0, 95.0, t), lerpf(-40.0, 50.0, t), 26.0)
			else:
				ws.rotation_degrees = ws.rotation_degrees.lerp(
					Vector3(42.0 + sin(_anim_time * 2.6) * 4.0, -14.0, 26.0), delta * 8.0
				)
		return


func _on_class_changed(_cid: String) -> void:
	_equip_class_weapon()


func _on_enhance_changed(lvl: int) -> void:
	weapon_glow.apply_level(lvl)


func _on_cloak_changed(_idx: int) -> void:
	var cloak: Dictionary = GameState.get_cloak_data()
	var c_col: Color = Color.from_string(str(cloak.get("color", "#1d6fa5")), Color.ROYAL_BLUE)
	var t_col: Color = Color.from_string(str(cloak.get("trim_color", "#f2c85b")), Color.GOLD)
	WuxiaRigFactory.update_cloak_visual(rig, c_col, t_col)
