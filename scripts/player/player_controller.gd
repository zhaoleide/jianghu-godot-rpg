class_name PlayerController
extends CharacterBody3D

## Option-3 hybrid MMORPG controller: WASD + Left-click ground move + jump/Qinggong + Meditate + Rage Aura.
## Supports live 5-class weapon .glb hot-swap, +0..+10 WeaponGlowController, and 3 faction cloaks.

signal interacted_npc(npc_id: String)

var orbit_camera: OrbitCamera = null
var rig: Dictionary = {}
var weapon_glow: WeaponGlowController = WeaponGlowController.new()
var current_weapon_node: Node3D = null
var _rage_aura_ring: MeshInstance3D = null
var _qinggong_particles: CPUParticles3D = null

var _click_target: Vector3 = Vector3.ZERO
var _has_click_target: bool = false
var _anim_time: float = 0.0
var _attack_anim_timer: float = 0.0
var _facing_yaw: float = 0.0
var _gravity: float = 22.0


func _ready() -> void:
	name = "Player"
	add_child(weapon_glow)
	_setup_collision()
	_rebuild_visuals()
	_setup_auras()

	GameState.class_changed.connect(_on_class_changed)
	GameState.enhance_changed.connect(_on_enhance_changed)
	GameState.cloak_changed.connect(_on_cloak_changed)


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
	_equip_class_weapon()


func _setup_auras() -> void:
	# Pulsing crimson-gold Rage Burst aura ring underfoot
	_rage_aura_ring = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(3.4, 3.4)
	_rage_aura_ring.mesh = plane
	var r_mat: ShaderMaterial = ShaderMaterial.new()
	r_mat.shader = load("res://shaders/skill_rune_circle.gdshader") as Shader
	r_mat.set_shader_parameter("primary_color", Color(1.0, 0.25, 0.08))
	r_mat.set_shader_parameter("secondary_color", Color(1.0, 0.88, 0.25))
	r_mat.set_shader_parameter("pattern_mode", 0.0)
	r_mat.set_shader_parameter("progress", 0.5)
	r_mat.set_shader_parameter("intensity", 2.4)
	_rage_aura_ring.material_override = r_mat
	_rage_aura_ring.position = Vector3(0.0, 0.12, 0.0)
	_rage_aura_ring.visible = false
	add_child(_rage_aura_ring)

	# Qinggong wind sparkles when active
	_qinggong_particles = CPUParticles3D.new()
	_qinggong_particles.position = Vector3(0.0, 0.35, 0.0)
	_qinggong_particles.amount = 24
	_qinggong_particles.lifetime = 0.55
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
	q.size = Vector2(0.22, 0.22)
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.55, 0.95, 1.0, 0.55),
		Color(0.3, 0.85, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.width = 48
	gtex.height = 48
	var qm: StandardMaterial3D = StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.vertex_color_use_as_albedo = true
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_texture = gtex
	q.material = qm
	_qinggong_particles.mesh = q
	_qinggong_particles.emitting = false
	add_child(_qinggong_particles)


func _equip_class_weapon() -> void:
	var socket: Node3D = rig.get("weapon_socket") as Node3D
	if socket == null:
		return
	if current_weapon_node != null and is_instance_valid(current_weapon_node):
		weapon_glow.clear()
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

	# Keep player inside scenic valley bounds
	var clamped_x: float = clampf(global_position.x, -78.0, 78.0)
	var clamped_z: float = clampf(global_position.z, -27.5, 86.0)
	if clamped_x != global_position.x or clamped_z != global_position.z:
		global_position.x = clamped_x
		global_position.z = clamped_z

	# Ground clamp safety so player never falls through seams
	var floor_h: float = TerrainHeight.get_height(global_position.x, global_position.z)
	if global_position.y < floor_h - 0.05:
		global_position.y = floor_h
		velocity.y = 0.0

	if move_dir.length_squared() > 0.02:
		var desired_yaw: float = atan2(move_dir.x, move_dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, desired_yaw, clampf(delta * 12.0, 0.0, 1.0))

	_animate_rig(delta, move_dir.length())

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
	if bool(rig.get("is_custom", false)):
		return

	var body_root: Node3D = rig.get("body_root") as Node3D
	var arm_l: Node3D = rig.get("left_arm") as Node3D
	var arm_r: Node3D = rig.get("right_arm") as Node3D
	var leg_l: Node3D = rig.get("left_leg") as Node3D
	var leg_r: Node3D = rig.get("right_leg") as Node3D
	var cloak_p: Node3D = rig.get("cloak_pivot") as Node3D

	if GameState.meditating:
		if body_root != null:
			body_root.position.y = lerpf(body_root.position.y, -0.26 + sin(_anim_time * 3.0) * 0.04, delta * 8.0)
			body_root.rotation.x = lerpf(body_root.rotation.x, 0.0, delta * 8.0)
		if leg_l != null:
			leg_l.rotation.x = -1.25
		if leg_r != null:
			leg_r.rotation.x = -1.25
		if arm_l != null:
			arm_l.rotation.x = -0.55
		if arm_r != null:
			arm_r.rotation.x = -0.55
		return

	if body_root != null:
		var bob: float = absf(sin(_anim_time * (14.0 if GameState.qinggong_active else 9.5))) * 0.08 * move_amount
		body_root.position.y = bob + (0.02 * sin(_anim_time * 2.8) if move_amount < 0.05 else 0.0)
		var lean: float = (0.28 if GameState.qinggong_active else 0.09) * move_amount
		body_root.rotation.x = lerpf(body_root.rotation.x, lean, delta * 10.0)

	var stride: float = sin(_anim_time * (14.0 if GameState.qinggong_active else 9.5)) * 0.65 * move_amount
	if leg_l != null:
		leg_l.rotation.x = stride
	if leg_r != null:
		leg_r.rotation.x = -stride
	if arm_l != null:
		arm_l.rotation.x = -stride * 0.7
	if arm_r != null:
		if _attack_anim_timer > 0.0:
			var t: float = 1.0 - (_attack_anim_timer / 0.42)
			arm_r.rotation.x = lerpf(-2.1, 0.85, t)
			arm_r.rotation.z = sin(t * PI) * 0.65
		else:
			arm_r.rotation.x = lerpf(arm_r.rotation.x, stride * 0.45 - 0.18, delta * 10.0)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.0, delta * 10.0)
	if cloak_p != null:
		var flutter: float = 0.08 + move_amount * (0.68 if GameState.qinggong_active else 0.36)
		cloak_p.rotation.x = flutter + sin(_anim_time * 7.5) * 0.09


func _on_class_changed(_cid: String) -> void:
	_equip_class_weapon()


func _on_enhance_changed(lvl: int) -> void:
	weapon_glow.apply_level(lvl)


func _on_cloak_changed(_idx: int) -> void:
	var cloak: Dictionary = GameState.get_cloak_data()
	var c_col: Color = Color.from_string(str(cloak.get("color", "#1d6fa5")), Color.ROYAL_BLUE)
	var t_col: Color = Color.from_string(str(cloak.get("trim_color", "#f2c85b")), Color.GOLD)
	WuxiaRigFactory.update_cloak_visual(rig, c_col, t_col)
