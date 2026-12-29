class_name WuxiaRigFactory
extends RefCounted

## Builds expressive 5-head-tall light-Q Korean-wuxia characters (hero + NPCs)
## and stylized monster rigs with articulated limb pivots and WeaponSocket.
## Always prefers AssetSlots.try_load_slot(...) first for zero-code .glb hot-swap!

const TOON_SHADER_PATH: String = "res://shaders/wuxia_toon.gdshader"
const OUTLINE_SHADER_PATH: String = "res://shaders/toon_outline.gdshader"


static func _make_toon_mat(
	col: Color,
	rim_col: Color = Color(0.95, 0.96, 0.85),
	rim_str: float = 0.22,
	rough: float = 0.68,
	metallic: float = 0.0
) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(TOON_SHADER_PATH) as Shader
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("rim_strength", rim_str)
	mat.set_shader_parameter("roughness_val", rough)
	mat.set_shader_parameter("metallic_val", metallic)
	return mat


static func _make_outlined_mesh(mesh: Mesh, mat: Material, outline_width: float = 0.011) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	var outline_mat: ShaderMaterial = ShaderMaterial.new()
	outline_mat.shader = load(OUTLINE_SHADER_PATH) as Shader
	outline_mat.set_shader_parameter("outline_width", outline_width)
	outline_mat.set_shader_parameter("outline_color", Color(0.18, 0.13, 0.14, 1.0))
	# Attach next_pass safely on a duplicated base material when ShaderMaterial
	if mat is ShaderMaterial:
		var dup: ShaderMaterial = mat.duplicate() as ShaderMaterial
		dup.next_pass = outline_mat
		mi.material_override = dup
	return mi


static func build_humanoid_rig(
	slot_id: String,
	robe_color: Color,
	trim_color: Color,
	hair_color: Color,
	has_cloak: bool = true,
	cloak_color: Color = Color(0.12, 0.44, 0.65),
	target_height: float = 1.72
) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "HumanoidRig"

	var custom: Node3D = AssetSlots.try_load_slot(slot_id, target_height, 1)
	if custom != null:
		root.add_child(custom)
		var custom_sock: Node3D = Node3D.new()
		custom_sock.name = "WeaponSocket"
		custom_sock.position = Vector3(0.42, target_height * 0.56, 0.16)
		root.add_child(custom_sock)
		return {
			"root": root,
			"body_root": custom,
			"weapon_socket": custom_sock,
			"is_custom": true,
		}

	var body_root: Node3D = Node3D.new()
	body_root.name = "BodyRoot"
	root.add_child(body_root)

	var skin_mat: ShaderMaterial = _make_toon_mat(Color(0.99, 0.87, 0.76), Color(1.0, 0.92, 0.85), 0.18, 0.65)
	var robe_mat: ShaderMaterial = _make_toon_mat(robe_color, Color(0.85, 0.95, 1.0), 0.25, 0.62)
	var trim_mat: ShaderMaterial = _make_toon_mat(trim_color, Color(1.0, 0.96, 0.78), 0.32, 0.38, 0.42)
	var white_mat: ShaderMaterial = _make_toon_mat(Color(0.96, 0.95, 0.92), Color(0.95, 0.98, 1.0), 0.16, 0.72)
	var hair_mat: ShaderMaterial = _make_toon_mat(hair_color, Color(0.92, 0.95, 1.0), 0.24, 0.48)
	var boot_mat: ShaderMaterial = _make_toon_mat(Color(0.36, 0.22, 0.15), Color(0.85, 0.78, 0.72), 0.12, 0.76)
	var eye_mat: ShaderMaterial = _make_toon_mat(Color(0.11, 0.11, 0.15), Color.WHITE, 0.45, 0.18)
	var blush_mat: ShaderMaterial = _make_toon_mat(Color(0.98, 0.62, 0.62), Color.WHITE, 0.05, 0.8)
	var ribbon_mat: ShaderMaterial = _make_toon_mat(Color(0.88, 0.19, 0.20), Color(1.0, 0.7, 0.6), 0.25, 0.55)

	# 5-head-tall light-Q proportions (~1.72m tall)
	var leg_l: Node3D = Node3D.new()
	leg_l.name = "LeftLeg"
	leg_l.position = Vector3(-0.14, 0.52, 0.0)
	var leg_r: Node3D = Node3D.new()
	leg_r.name = "RightLeg"
	leg_r.position = Vector3(0.14, 0.52, 0.0)
	for lp: Node3D in [leg_l, leg_r]:
		var pant: CapsuleMesh = CapsuleMesh.new()
		pant.radius = 0.095
		pant.height = 0.42
		var p_mi: MeshInstance3D = _make_outlined_mesh(pant, white_mat)
		p_mi.position = Vector3(0.0, -0.15, 0.0)
		lp.add_child(p_mi)
		var boot: BoxMesh = BoxMesh.new()
		boot.size = Vector3(0.16, 0.22, 0.23)
		var b_mi: MeshInstance3D = _make_outlined_mesh(boot, boot_mat)
		b_mi.position = Vector3(0.0, -0.40, 0.04)
		lp.add_child(b_mi)
		body_root.add_child(lp)

	# Tunic torso + martial skirt panels
	var torso_mesh: CylinderMesh = CylinderMesh.new()
	torso_mesh.top_radius = 0.24
	torso_mesh.bottom_radius = 0.21
	torso_mesh.height = 0.52
	var torso: MeshInstance3D = _make_outlined_mesh(torso_mesh, robe_mat)
	torso.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(torso)

	# Skirt flaring tunic hem
	var skirt_mesh: CylinderMesh = CylinderMesh.new()
	skirt_mesh.top_radius = 0.22
	skirt_mesh.bottom_radius = 0.31
	skirt_mesh.height = 0.34
	var skirt: MeshInstance3D = _make_outlined_mesh(skirt_mesh, robe_mat)
	skirt.position = Vector3(0.0, 0.49, 0.0)
	body_root.add_child(skirt)

	# Sash belt & gold buckle
	var sash_mesh: CylinderMesh = CylinderMesh.new()
	sash_mesh.top_radius = 0.235
	sash_mesh.bottom_radius = 0.235
	sash_mesh.height = 0.11
	var sash: MeshInstance3D = _make_outlined_mesh(sash_mesh, trim_mat)
	sash.position = Vector3(0.0, 0.65, 0.0)
	body_root.add_child(sash)

	var collar_mesh: CylinderMesh = CylinderMesh.new()
	collar_mesh.top_radius = 0.17
	collar_mesh.bottom_radius = 0.22
	collar_mesh.height = 0.09
	var collar: MeshInstance3D = _make_outlined_mesh(collar_mesh, white_mat)
	collar.position = Vector3(0.0, 1.04, 0.02)
	body_root.add_child(collar)

	# Dynamic swappable faction cloak behind shoulders
	var cloak_pivot: Node3D = Node3D.new()
	cloak_pivot.name = "CloakPivot"
	cloak_pivot.position = Vector3(0.0, 1.02, -0.18)
	body_root.add_child(cloak_pivot)
	var cloak_mesh_node: MeshInstance3D = null
	var cloak_trim_node: MeshInstance3D = null
	if has_cloak:
		var c_box: BoxMesh = BoxMesh.new()
		c_box.size = Vector3(0.62, 0.86, 0.05)
		var c_mat: ShaderMaterial = _make_toon_mat(cloak_color, Color(1.0, 0.94, 0.8), 0.24, 0.58)
		cloak_mesh_node = _make_outlined_mesh(c_box, c_mat, 0.008)
		cloak_mesh_node.position = Vector3(0.0, -0.42, -0.06)
		cloak_mesh_node.rotation_degrees = Vector3(14.0, 0.0, 0.0)
		cloak_pivot.add_child(cloak_mesh_node)
		var ct_box: BoxMesh = BoxMesh.new()
		ct_box.size = Vector3(0.64, 0.11, 0.07)
		cloak_trim_node = _make_outlined_mesh(ct_box, trim_mat, 0.006)
		cloak_trim_node.position = Vector3(0.0, -0.82, -0.16)
		cloak_trim_node.rotation_degrees = Vector3(14.0, 0.0, 0.0)
		cloak_pivot.add_child(cloak_trim_node)

	# Cute 5-head-tall expressive head
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "Head"
	head_pivot.position = Vector3(0.0, 1.32, 0.0)
	body_root.add_child(head_pivot)

	var head_sphere: SphereMesh = SphereMesh.new()
	head_sphere.radius = 0.265
	head_sphere.height = 0.50
	var head_mi: MeshInstance3D = _make_outlined_mesh(head_sphere, skin_mat, 0.010)
	head_pivot.add_child(head_mi)

	# Cheerful hair cap + front bangs + flowing ponytail with crimson ribbon
	var hair_cap: SphereMesh = SphereMesh.new()
	hair_cap.radius = 0.285
	hair_cap.height = 0.44
	var hc_mi: MeshInstance3D = _make_outlined_mesh(hair_cap, hair_mat, 0.010)
	hc_mi.position = Vector3(0.0, 0.08, -0.03)
	head_pivot.add_child(hc_mi)

	var topknot: CylinderMesh = CylinderMesh.new()
	topknot.top_radius = 0.055
	topknot.bottom_radius = 0.105
	topknot.height = 0.24
	var tk_mi: MeshInstance3D = _make_outlined_mesh(topknot, hair_mat, 0.009)
	tk_mi.position = Vector3(0.0, 0.24, -0.18)
	tk_mi.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
	head_pivot.add_child(tk_mi)

	var rib_band: CylinderMesh = CylinderMesh.new()
	rib_band.top_radius = 0.115
	rib_band.bottom_radius = 0.115
	rib_band.height = 0.06
	var rb_mi: MeshInstance3D = _make_outlined_mesh(rib_band, ribbon_mat, 0.006)
	rb_mi.position = Vector3(0.0, 0.20, -0.16)
	rb_mi.rotation_degrees = Vector3(-38.0, 0.0, 0.0)
	head_pivot.add_child(rb_mi)

	for sx: float in [-1.0, 1.0]:
		var eye: SphereMesh = SphereMesh.new()
		eye.radius = 0.044
		eye.height = 0.095
		var eye_mi: MeshInstance3D = MeshInstance3D.new()
		eye_mi.mesh = eye
		eye_mi.material_override = eye_mat
		eye_mi.position = Vector3(sx * 0.095, -0.02, 0.235)
		head_pivot.add_child(eye_mi)

		var cheek: SphereMesh = SphereMesh.new()
		cheek.radius = 0.032
		cheek.height = 0.036
		var ck_mi: MeshInstance3D = MeshInstance3D.new()
		ck_mi.mesh = cheek
		ck_mi.material_override = blush_mat
		ck_mi.position = Vector3(sx * 0.145, -0.075, 0.215)
		head_pivot.add_child(ck_mi)

	# Arms + Right Hand WeaponSocket
	var arm_l: Node3D = Node3D.new()
	arm_l.name = "LeftArm"
	arm_l.position = Vector3(-0.30, 0.99, 0.0)
	var arm_r: Node3D = Node3D.new()
	arm_r.name = "RightArm"
	arm_r.position = Vector3(0.30, 0.99, 0.0)

	for idx: int in range(2):
		var ap: Node3D = arm_l if idx == 0 else arm_r
		var sleeve: CapsuleMesh = CapsuleMesh.new()
		sleeve.radius = 0.078
		sleeve.height = 0.36
		var s_mi: MeshInstance3D = _make_outlined_mesh(sleeve, robe_mat)
		s_mi.position = Vector3(0.0, -0.15, 0.0)
		ap.add_child(s_mi)
		var hand: SphereMesh = SphereMesh.new()
		hand.radius = 0.068
		hand.height = 0.13
		var h_mi: MeshInstance3D = _make_outlined_mesh(hand, skin_mat, 0.008)
		h_mi.position = Vector3(0.0, -0.35, 0.0)
		ap.add_child(h_mi)
		body_root.add_child(ap)

	var weapon_socket: Node3D = Node3D.new()
	weapon_socket.name = "WeaponSocket"
	weapon_socket.position = Vector3(0.06, -0.34, 0.10)
	weapon_socket.rotation_degrees = Vector3(40.0, 18.0, -34.0)
	weapon_socket.scale = Vector3.ONE * 1.18
	arm_r.add_child(weapon_socket)

	if absf(target_height - 1.72) > 0.05:
		body_root.scale = Vector3.ONE * (target_height / 1.72)

	return {
		"root": root,
		"body_root": body_root,
		"left_arm": arm_l,
		"right_arm": arm_r,
		"left_leg": leg_l,
		"right_leg": leg_r,
		"cloak_pivot": cloak_pivot,
		"cloak_mesh": cloak_mesh_node,
		"cloak_trim": cloak_trim_node,
		"weapon_socket": weapon_socket,
		"is_custom": false,
	}


static func update_cloak_visual(rig: Dictionary, cloak_color: Color, trim_color: Color) -> void:
	var cm: MeshInstance3D = rig.get("cloak_mesh") as MeshInstance3D
	if cm != null and cm.material_override is ShaderMaterial:
		(cm.material_override as ShaderMaterial).set_shader_parameter("albedo_color", cloak_color)
	var ct: MeshInstance3D = rig.get("cloak_trim") as MeshInstance3D
	if ct != null and ct.material_override is ShaderMaterial:
		(ct.material_override as ShaderMaterial).set_shader_parameter("albedo_color", trim_color)


static func build_monster_rig(monster_id: String, slot_id: String, scale_val: float = 1.0) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "MonsterRig_" + monster_id

	var target_h: float = 1.25 * scale_val
	if monster_id == "bandit_boss":
		target_h = 2.35
	var custom: Node3D = AssetSlots.try_load_slot(slot_id, target_h, 1)
	if custom != null:
		root.add_child(custom)
		return {"root": root, "body": custom, "is_custom": true}

	var body: Node3D = Node3D.new()
	body.name = "MonsterBody"
	root.add_child(body)

	match monster_id:
		"frog":
			_populate_frog(body)
		"boar":
			_populate_boar(body)
		"wolf":
			_populate_wolf(body)
		"bandit_boss":
			_populate_bandit_boss(body)
		_:
			_populate_frog(body)

	body.scale = Vector3.ONE * scale_val
	return {"root": root, "body": body, "is_custom": false}


static func _populate_frog(parent: Node3D) -> void:
	var jade: ShaderMaterial = _make_toon_mat(Color(0.20, 0.72, 0.36), Color(0.75, 1.0, 0.7), 0.25, 0.55)
	var belly: ShaderMaterial = _make_toon_mat(Color(0.95, 0.90, 0.62), Color.WHITE, 0.14, 0.72)
	var eye_gold: ShaderMaterial = _make_toon_mat(Color(1.0, 0.85, 0.22), Color.WHITE, 0.35, 0.25)
	var pupil: ShaderMaterial = _make_toon_mat(Color(0.12, 0.1, 0.12), Color.WHITE, 0.2, 0.2)

	var torso: SphereMesh = SphereMesh.new()
	torso.radius = 0.48
	torso.height = 0.86
	var t_mi: MeshInstance3D = _make_outlined_mesh(torso, jade, 0.014)
	t_mi.position = Vector3(0.0, 0.58, 0.0)
	parent.add_child(t_mi)

	var bel: SphereMesh = SphereMesh.new()
	bel.radius = 0.37
	bel.height = 0.62
	var b_mi: MeshInstance3D = _make_outlined_mesh(bel, belly, 0.006)
	b_mi.position = Vector3(0.0, 0.48, 0.20)
	parent.add_child(b_mi)

	for sx: float in [-1.0, 1.0]:
		var arm: CapsuleMesh = CapsuleMesh.new()
		arm.radius = 0.17
		arm.height = 0.68
		var a_mi: MeshInstance3D = _make_outlined_mesh(arm, jade, 0.012)
		a_mi.position = Vector3(sx * 0.52, 0.46, 0.15)
		a_mi.rotation_degrees = Vector3(24.0, 0.0, sx * -22.0)
		parent.add_child(a_mi)

		var leg: BoxMesh = BoxMesh.new()
		leg.size = Vector3(0.28, 0.16, 0.38)
		var l_mi: MeshInstance3D = _make_outlined_mesh(leg, jade, 0.010)
		l_mi.position = Vector3(sx * 0.34, 0.09, 0.04)
		parent.add_child(l_mi)

		var e_sph: SphereMesh = SphereMesh.new()
		e_sph.radius = 0.13
		e_sph.height = 0.26
		var e_mi: MeshInstance3D = _make_outlined_mesh(e_sph, eye_gold, 0.008)
		e_mi.position = Vector3(sx * 0.24, 0.96, 0.26)
		parent.add_child(e_mi)

		var p_sph: SphereMesh = SphereMesh.new()
		p_sph.radius = 0.055
		p_sph.height = 0.11
		var p_mi: MeshInstance3D = MeshInstance3D.new()
		p_mi.mesh = p_sph
		p_mi.material_override = pupil
		p_mi.position = Vector3(sx * 0.24, 0.96, 0.37)
		parent.add_child(p_mi)


static func _populate_boar(parent: Node3D) -> void:
	var fur: ShaderMaterial = _make_toon_mat(Color(0.58, 0.33, 0.18), Color(1.0, 0.88, 0.72), 0.18, 0.82)
	var mane: ShaderMaterial = _make_toon_mat(Color(0.32, 0.17, 0.10), Color(0.9, 0.75, 0.65), 0.16, 0.85)
	var tusk: ShaderMaterial = _make_toon_mat(Color(0.96, 0.93, 0.82), Color.WHITE, 0.3, 0.35)
	var eye_red: ShaderMaterial = _make_toon_mat(Color(0.95, 0.26, 0.18), Color.WHITE, 0.4, 0.25)

	var body: CapsuleMesh = CapsuleMesh.new()
	body.radius = 0.42
	body.height = 1.24
	var b_mi: MeshInstance3D = _make_outlined_mesh(body, fur, 0.014)
	b_mi.position = Vector3(0.0, 0.62, 0.0)
	b_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	parent.add_child(b_mi)

	var crest: BoxMesh = BoxMesh.new()
	crest.size = Vector3(0.18, 0.22, 0.95)
	var c_mi: MeshInstance3D = _make_outlined_mesh(crest, mane, 0.010)
	c_mi.position = Vector3(0.0, 1.04, 0.02)
	parent.add_child(c_mi)

	var snout: CylinderMesh = CylinderMesh.new()
	snout.top_radius = 0.16
	snout.bottom_radius = 0.20
	snout.height = 0.26
	var s_mi: MeshInstance3D = _make_outlined_mesh(snout, mane, 0.010)
	s_mi.position = Vector3(0.0, 0.54, 0.72)
	s_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	parent.add_child(s_mi)

	for sx: float in [-1.0, 1.0]:
		var t_mesh: CylinderMesh = CylinderMesh.new()
		t_mesh.top_radius = 0.012
		t_mesh.bottom_radius = 0.06
		t_mesh.height = 0.34
		var t_mi: MeshInstance3D = _make_outlined_mesh(t_mesh, tusk, 0.006)
		t_mi.position = Vector3(sx * 0.20, 0.58, 0.78)
		t_mi.rotation_degrees = Vector3(45.0, 0.0, sx * -20.0)
		parent.add_child(t_mi)

		var eye_m: SphereMesh = SphereMesh.new()
		eye_m.radius = 0.045
		var e_mi: MeshInstance3D = MeshInstance3D.new()
		e_mi.mesh = eye_m
		e_mi.material_override = eye_red
		e_mi.position = Vector3(sx * 0.24, 0.76, 0.56)
		parent.add_child(e_mi)

		for sz: float in [-0.34, 0.32]:
			var leg: CylinderMesh = CylinderMesh.new()
			leg.top_radius = 0.10
			leg.bottom_radius = 0.08
			leg.height = 0.42
			var l_mi: MeshInstance3D = _make_outlined_mesh(leg, mane, 0.010)
			l_mi.position = Vector3(sx * 0.26, 0.21, sz)
			parent.add_child(l_mi)


static func _populate_wolf(parent: Node3D) -> void:
	var fur: ShaderMaterial = _make_toon_mat(Color(0.56, 0.62, 0.70), Color(0.88, 0.94, 1.0), 0.28, 0.74)
	var chest: ShaderMaterial = _make_toon_mat(Color(0.90, 0.91, 0.88), Color.WHITE, 0.2, 0.76)
	var eye_amber: ShaderMaterial = _make_toon_mat(Color(1.0, 0.72, 0.16), Color.WHITE, 0.45, 0.2)

	var body: CapsuleMesh = CapsuleMesh.new()
	body.radius = 0.30
	body.height = 1.25
	var b_mi: MeshInstance3D = _make_outlined_mesh(body, fur, 0.013)
	b_mi.position = Vector3(0.0, 0.68, 0.0)
	b_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	parent.add_child(b_mi)

	var ruff: SphereMesh = SphereMesh.new()
	ruff.radius = 0.34
	ruff.height = 0.56
	var r_mi: MeshInstance3D = _make_outlined_mesh(ruff, chest, 0.012)
	r_mi.position = Vector3(0.0, 0.74, 0.42)
	parent.add_child(r_mi)

	var head: BoxMesh = BoxMesh.new()
	head.size = Vector3(0.36, 0.32, 0.44)
	var h_mi: MeshInstance3D = _make_outlined_mesh(head, fur, 0.012)
	h_mi.position = Vector3(0.0, 0.92, 0.66)
	parent.add_child(h_mi)

	var snout: BoxMesh = BoxMesh.new()
	snout.size = Vector3(0.18, 0.16, 0.28)
	var sn_mi: MeshInstance3D = _make_outlined_mesh(snout, chest, 0.008)
	sn_mi.position = Vector3(0.0, 0.86, 0.92)
	parent.add_child(sn_mi)

	var tail: CapsuleMesh = CapsuleMesh.new()
	tail.radius = 0.11
	tail.height = 0.58
	var tl_mi: MeshInstance3D = _make_outlined_mesh(tail, fur, 0.010)
	tl_mi.position = Vector3(0.0, 0.86, -0.78)
	tl_mi.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
	parent.add_child(tl_mi)

	for sx: float in [-1.0, 1.0]:
		var ear: CylinderMesh = CylinderMesh.new()
		ear.top_radius = 0.01
		ear.bottom_radius = 0.08
		ear.height = 0.24
		var e_mi: MeshInstance3D = _make_outlined_mesh(ear, fur, 0.008)
		e_mi.position = Vector3(sx * 0.13, 1.15, 0.60)
		parent.add_child(e_mi)

		var eye_m: SphereMesh = SphereMesh.new()
		eye_m.radius = 0.036
		var em_mi: MeshInstance3D = MeshInstance3D.new()
		em_mi.mesh = eye_m
		em_mi.material_override = eye_amber
		em_mi.position = Vector3(sx * 0.11, 0.96, 0.88)
		parent.add_child(em_mi)

		for sz: float in [-0.42, 0.36]:
			var leg: CylinderMesh = CylinderMesh.new()
			leg.top_radius = 0.075
			leg.bottom_radius = 0.06
			leg.height = 0.56
			var l_mi: MeshInstance3D = _make_outlined_mesh(leg, fur, 0.009)
			l_mi.position = Vector3(sx * 0.19, 0.28, sz)
			parent.add_child(l_mi)


static func _populate_bandit_boss(parent: Node3D) -> void:
	var rig_dict: Dictionary = build_humanoid_rig(
		"",
		Color(0.24, 0.14, 0.22),
		Color(0.95, 0.68, 0.20),
		Color(0.18, 0.15, 0.14),
		true,
		Color(0.75, 0.12, 0.14),
		1.65
	)
	var inner: Node3D = rig_dict["root"] as Node3D
	parent.add_child(inner)
	# Give boss an intimidating red-steel double battle axe!
	var ws: Node3D = rig_dict.get("weapon_socket") as Node3D
	if ws != null:
		var axe_mat: ShaderMaterial = _make_toon_mat(Color(0.85, 0.22, 0.18), Color(1.0, 0.8, 0.35), 0.45, 0.28, 0.65)
		var shaft_mat: ShaderMaterial = _make_toon_mat(Color(0.30, 0.18, 0.12), Color.WHITE, 0.15, 0.72)
		var shaft: CylinderMesh = CylinderMesh.new()
		shaft.top_radius = 0.04
		shaft.bottom_radius = 0.04
		shaft.height = 1.65
		var s_mi: MeshInstance3D = _make_outlined_mesh(shaft, shaft_mat, 0.009)
		s_mi.position = Vector3(0.0, 0.65, 0.0)
		ws.add_child(s_mi)
		var head: BoxMesh = BoxMesh.new()
		head.size = Vector3(0.76, 0.44, 0.08)
		var h_mi: MeshInstance3D = _make_outlined_mesh(head, axe_mat, 0.012)
		h_mi.position = Vector3(0.0, 1.32, 0.0)
		ws.add_child(h_mi)
