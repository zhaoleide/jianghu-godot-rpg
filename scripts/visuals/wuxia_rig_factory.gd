class_name WuxiaRigFactory
extends RefCounted

## Builds expressive stylized Korean-wuxia characters (hero + NPCs) and animated monsters.
## Always prefers AssetSlots.try_load_slot(...) first, discovering Skeleton3D + AnimationPlayer
## and attaching sculpted curved cloak, topknot ribbon, and right-hand WeaponSocket cleanly.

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
	if mat is ShaderMaterial:
		var dup: ShaderMaterial = mat.duplicate() as ShaderMaterial
		dup.next_pass = outline_mat
		mi.material_override = dup
	return mi


static func find_first_node(root_node: Node, type_name: String) -> Node:
	if root_node.get_class() == type_name:
		return root_node
	for child: Node in root_node.get_children():
		var hit: Node = find_first_node(child, type_name)
		if hit != null:
			return hit
	return null


static func find_mesh_by_substr(root_node: Node, needle: String) -> MeshInstance3D:
	if root_node is MeshInstance3D and needle.to_lower() in root_node.name.to_lower():
		return root_node as MeshInstance3D
	for child: Node in root_node.get_children():
		var hit: MeshInstance3D = find_mesh_by_substr(child, needle)
		if hit != null:
			return hit
	return null


static func find_bone_name(skel: Skeleton3D, keywords: Array[String], require_side: String = "") -> String:
	if skel == null:
		return ""
	var count: int = skel.get_bone_count()
	for kw: String in keywords:
		for i: int in range(count):
			var bname: String = skel.get_bone_name(i)
			var low: String = bname.to_lower()
			if kw in low:
				if require_side.is_empty():
					return bname
				if require_side == "r" and (low.ends_with(".r") or low.ends_with("_r") or "right" in low):
					return bname
	return ""


static func _attach_bone_prop(
	skel: Skeleton3D,
	bone_name: String,
	prop_node: Node3D,
	local_pos: Vector3,
	local_rot_deg: Vector3,
	prop_scale: Vector3
) -> Node3D:
	if skel == null or bone_name.is_empty():
		return null
	var ba: BoneAttachment3D = BoneAttachment3D.new()
	ba.name = "Attach_" + bone_name
	ba.bone_name = bone_name
	skel.add_child(ba)
	var pivot: Node3D = Node3D.new()
	pivot.position = local_pos
	pivot.rotation_degrees = local_rot_deg
	pivot.scale = prop_scale
	ba.add_child(pivot)
	if prop_node != null:
		pivot.add_child(prop_node)
	return pivot


static var _contact_shadow_tex: GradientTexture2D = null


static func configure_animation_loops(anim: AnimationPlayer, loop_keywords: Array[String]) -> void:
	if anim == null:
		return
	for raw_name: String in anim.get_animation_list():
		var a: Animation = anim.get_animation(raw_name)
		if a == null:
			continue
		var low: String = raw_name.to_lower()
		var is_oneshot: bool = (
			"attack" in low or "death" in low or "hit" in low or "combo" in low
			or "slash" in low or "dash" in low or "roll" in low or "cast" in low
			or "jump_start" in low or "kick" in low or "headbutt" in low
		)
		var should_loop: bool = false
		if not is_oneshot:
			for kw: String in loop_keywords:
				if kw in low:
					should_loop = true
					break
		a.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE


static func attach_contact_shadow(parent: Node3D, radius: float = 0.65, opacity: float = 0.44) -> MeshInstance3D:
	if _contact_shadow_tex == null:
		var g: Gradient = Gradient.new()
		g.colors = PackedColorArray([Color(0.03, 0.05, 0.08, 1.0), Color(0.03, 0.05, 0.08, 0.55), Color(0.0, 0.0, 0.0, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
		_contact_shadow_tex = GradientTexture2D.new()
		_contact_shadow_tex.gradient = g
		_contact_shadow_tex.fill = GradientTexture2D.FILL_RADIAL
		_contact_shadow_tex.fill_from = Vector2(0.5, 0.5)
		_contact_shadow_tex.fill_to = Vector2(0.5, 0.0)
		_contact_shadow_tex.width = 64
		_contact_shadow_tex.height = 64

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "ContactShadow"
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.albedo_texture = _contact_shadow_tex
	sm.albedo_color = Color(1.0, 1.0, 1.0, opacity)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sm.render_priority = -2
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, 0.035, 0.0)
	parent.add_child(mi)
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
		_style_anime_materials(custom)
		attach_contact_shadow(root, 0.62, 0.44)
		var skel: Skeleton3D = find_first_node(custom, "Skeleton3D") as Skeleton3D
		var anim: AnimationPlayer = find_first_node(custom, "AnimationPlayer") as AnimationPlayer
		configure_animation_loops(
			anim, ["idle", "jog", "sprint", "walk", "run", "sit", "talk", "ninjajump", "jump"]
		)
		var hand_bone: String = find_bone_name(skel, ["r_hand", "middlehand", "hand", "wrist"], "r")
		if hand_bone.is_empty() and skel != null and skel.find_bone("J_Bip_R_Hand") >= 0:
			hand_bone = "J_Bip_R_Hand"
		var chest_bone: String = find_bone_name(skel, ["upperchest", "chest", "torso", "spine"])
		var head_bone: String = find_bone_name(skel, ["head"])

		var bone_scale_comp: float = 1.0
		if skel != null and absf(custom.scale.x) > 0.0001:
			bone_scale_comp = 1.0 / (custom.scale.x * maxf(skel.scale.x, 0.01))

		# Real BoneAttachment3D gripping the weapon hilt directly inside J_Bip_R_Hand palm!
		var custom_sock: Node3D = null
		var weapon_is_bone_bound: bool = false
		if skel != null and not hand_bone.is_empty():
			custom_sock = _attach_bone_prop(
				skel,
				hand_bone,
				null,
				Vector3(0.082, -0.014, 0.008),
				Vector3(-90.0, 0.0, 0.0),
				Vector3.ONE * bone_scale_comp * 0.92
			)
			if custom_sock != null:
				custom_sock.name = "WeaponSocket"
				weapon_is_bone_bound = true
		if custom_sock == null:
			custom_sock = Node3D.new()
			custom_sock.name = "WeaponSocket"
			custom_sock.position = Vector3(-0.30, target_height * 0.50, 0.22)
			custom_sock.rotation_degrees = Vector3(44.0, -14.0, 20.0)
			root.add_child(custom_sock)

		var cloak_pivot: Node3D = null
		var cloak_mesh_node: MeshInstance3D = find_mesh_by_substr(custom, "WuxiaCloak")
		var cloak_trim_node: MeshInstance3D = find_mesh_by_substr(custom, "WuxiaCloakTrim")
		if has_cloak and cloak_mesh_node == null:
			var cloak_scene: Node3D = AssetSlots.try_load_slot("props/prop_wuxia_cloak", 0.94, 0)
			if cloak_scene != null:
				if skel != null and not chest_bone.is_empty():
					cloak_pivot = _attach_bone_prop(
						skel,
						chest_bone,
						cloak_scene,
						Vector3(0.0, 0.12, -0.11),
						Vector3(6.0, 0.0, 0.0),
						Vector3.ONE * bone_scale_comp
					)
				if cloak_pivot == null:
					cloak_pivot = Node3D.new()
					cloak_pivot.position = Vector3(0.0, target_height * 0.76, -0.10)
					cloak_pivot.rotation_degrees = Vector3(5.0, 0.0, 0.0)
					cloak_pivot.add_child(cloak_scene)
					root.add_child(cloak_pivot)
				cloak_pivot.name = "CloakPivot"
				cloak_mesh_node = find_mesh_by_substr(cloak_scene, "WuxiaCloak")
				cloak_trim_node = find_mesh_by_substr(cloak_scene, "WuxiaCloakTrim")
				_set_unique_cloak_mats(cloak_mesh_node, cloak_trim_node, cloak_color, trim_color)

		return {
			"root": root,
			"body_root": custom,
			"weapon_socket": custom_sock,
			"weapon_bone_bound": weapon_is_bone_bound,
			"cloak_pivot": cloak_pivot,
			"cloak_mesh": cloak_mesh_node,
			"cloak_trim": cloak_trim_node,
			"anim_player": anim,
			"skeleton": skel,
			"hand_bone": hand_bone,
			"chest_bone": chest_bone,
			"head_bone": head_bone,
			"bone_scale_comp": bone_scale_comp,
			"is_custom": true,
		}

	# Procedural fallback only if .glb files are missing
	return _build_procedural_humanoid(root, robe_color, trim_color, hair_color, has_cloak, cloak_color, target_height)


static func _set_unique_cloak_mats(
	cm: MeshInstance3D,
	ct: MeshInstance3D,
	cloak_color: Color,
	trim_color: Color
) -> void:
	if cm != null:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = cloak_color
		m.roughness = 0.56
		m.metallic = 0.08
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.material_override = m
	if ct != null:
		var tm: StandardMaterial3D = StandardMaterial3D.new()
		tm.albedo_color = trim_color
		tm.roughness = 0.28
		tm.metallic = 0.72
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ct.material_override = tm


static func _style_anime_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var surf_cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(surf_cnt):
			var mat: Material = mi.get_active_material(si)
			if not (mat is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = mat as StandardMaterial3D
			var mn: String = sm.resource_name.to_lower()
			var dup: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
			dup.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			if "wuxiagarmentgold" not in mn:
				dup.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				dup.roughness = 0.88 if "hair" not in mn else 0.72
			if "face_00_skin" in mn or "body_00_skin" in mn:
				dup.emission_enabled = true
				dup.emission = Color(1.0, 0.96, 0.92)
				dup.emission_texture = dup.albedo_texture
				dup.emission_energy_multiplier = 0.05 if "face" in mn else 0.03
			elif "eyewhite" in mn or "eyeiris" in mn or "eyehighlight" in mn:
				dup.emission_enabled = true
				dup.emission = Color(1.0, 1.0, 1.0)
				dup.emission_texture = dup.albedo_texture
				dup.emission_energy_multiplier = 0.16
			if "eyeiris" in mn:
				dup.render_priority = 1
			elif "eyehighlight" in mn or "eyeextra" in mn:
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				dup.cull_mode = BaseMaterial3D.CULL_DISABLED
				dup.render_priority = 2
			elif "faceeyeline" in mn or "faceeyelash" in mn or "facebrow" in mn:
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				dup.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
				dup.cull_mode = BaseMaterial3D.CULL_DISABLED
				dup.render_priority = 3
			mi.set_surface_override_material(si, dup)
	for ch: Node in node.get_children():
		_style_anime_materials(ch)


static func update_cloak_visual(rig: Dictionary, cloak_color: Color, trim_color: Color) -> void:
	var cm: MeshInstance3D = rig.get("cloak_mesh") as MeshInstance3D
	if cm != null:
		if cm.material_override is ShaderMaterial:
			(cm.material_override as ShaderMaterial).set_shader_parameter("albedo_color", cloak_color)
		elif cm.material_override is StandardMaterial3D:
			(cm.material_override as StandardMaterial3D).albedo_color = cloak_color
		else:
			var dup: StandardMaterial3D = StandardMaterial3D.new()
			dup.albedo_color = cloak_color
			dup.roughness = 0.56
			dup.cull_mode = BaseMaterial3D.CULL_DISABLED
			cm.material_override = dup
	var ct: MeshInstance3D = rig.get("cloak_trim") as MeshInstance3D
	if ct != null:
		if ct.material_override is ShaderMaterial:
			(ct.material_override as ShaderMaterial).set_shader_parameter("albedo_color", trim_color)
		elif ct.material_override is StandardMaterial3D:
			(ct.material_override as StandardMaterial3D).albedo_color = trim_color
		else:
			var tdup: StandardMaterial3D = StandardMaterial3D.new()
			tdup.albedo_color = trim_color
			tdup.roughness = 0.28
			tdup.metallic = 0.72
			tdup.cull_mode = BaseMaterial3D.CULL_DISABLED
			ct.material_override = tdup


static func update_armor_visual(rig: Dictionary, primary: Color, trim: Color, accent: Color) -> void:
	var body_root: Node = rig.get("body_root") as Node
	if body_root == null:
		return
	_apply_armor_palette_recursive(body_root, primary, trim, accent)


static func _apply_armor_palette_recursive(node: Node, primary: Color, trim: Color, accent: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var surf_cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(surf_cnt):
			var mat: Material = mi.get_active_material(si)
			if not (mat is StandardMaterial3D):
				continue
			var sm: StandardMaterial3D = mat as StandardMaterial3D
			var mn: String = sm.resource_name.to_lower()
			if "wuxiagarmentrobe" in mn:
				sm.albedo_color = primary
			elif "wuxiagarmentgold" in mn:
				sm.albedo_color = trim
				sm.metallic = 0.78
				sm.roughness = 0.28
			elif "wuxiagarmentaccent" in mn:
				sm.albedo_color = accent
			elif "tops_01_cloth" in mn or "bottoms_01_cloth" in mn or "shoes_01_cloth" in mn:
				sm.albedo_color = Color.WHITE.lerp(primary, 0.42)
	for ch: Node in node.get_children():
		_apply_armor_palette_recursive(ch, primary, trim, accent)


static func tint_weapon_visual(weapon_node: Node3D, tint_col: Color, rarity: String) -> void:
	if weapon_node == null:
		return
	var scale_mult: float = 1.14 if rarity == "legendary" else (1.07 if rarity == "epic" else 1.0)
	weapon_node.scale = Vector3.ONE * scale_mult
	_apply_weapon_tint_recursive(weapon_node, tint_col, rarity)


static func _apply_weapon_tint_recursive(node: Node, tint_col: Color, rarity: String) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var surf_cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(surf_cnt):
			var mat: Material = mi.get_active_material(si)
			if mat is StandardMaterial3D:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = dup.albedo_color.lerp(tint_col, 0.55)
				if rarity in ["epic", "legendary"]:
					dup.emission_enabled = true
					dup.emission = tint_col
					dup.emission_energy_multiplier = 0.35 if rarity == "legendary" else 0.18
				mi.set_surface_override_material(si, dup)
	for ch: Node in node.get_children():
		_apply_weapon_tint_recursive(ch, tint_col, rarity)


static func build_monster_rig(
	monster_id: String,
	slot_id: String,
	scale_val: float = 1.0,
	tint_hex: String = "",
	is_boss_mob: bool = false
) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "MonsterRig_" + monster_id

	var boss_flag: bool = is_boss_mob or monster_id == "bandit_boss"
	var target_h: float = (2.45 * clampf(scale_val / 1.55, 0.9, 1.25)) if boss_flag else (1.28 * scale_val)
	var custom: Node3D = AssetSlots.try_load_slot(slot_id, target_h, 1)
	if custom != null:
		root.add_child(custom)
		attach_contact_shadow(root, 1.15 if boss_flag else clampf(0.75 * scale_val, 0.55, 1.25), 0.48)
		if not tint_hex.is_empty():
			var tcol: Color = Color.from_string(tint_hex, Color.WHITE)
			_tint_monster_recursive(custom, tcol, boss_flag)
		var anim: AnimationPlayer = find_first_node(custom, "AnimationPlayer") as AnimationPlayer
		var skel: Skeleton3D = find_first_node(custom, "Skeleton3D") as Skeleton3D
		configure_animation_loops(anim, ["idle", "walk", "walking", "gallop", "run", "frog_jump", "eating"])
		if boss_flag:
			var axe: Node3D = AssetSlots.try_load_slot("props/prop_boss_axe", 1.55, 0)
			if axe != null:
				axe.position = Vector3(-0.66, 1.22, 0.26)
				axe.rotation_degrees = Vector3(36.0, -10.0, 22.0)
				root.add_child(axe)
			var cloak: Node3D = AssetSlots.try_load_slot("props/prop_wuxia_cloak", 1.38, 0)
			if cloak != null:
				cloak.position = Vector3(0.0, 1.76, -0.22)
				cloak.rotation_degrees = Vector3(10.0, 0.0, 0.0)
				root.add_child(cloak)
				var cm: MeshInstance3D = find_mesh_by_substr(cloak, "WuxiaCloak")
				var ct: MeshInstance3D = find_mesh_by_substr(cloak, "WuxiaCloakTrim")
				var c_col: Color = Color(0.16, 0.42, 0.78) if monster_id == "iron_bandit_king" else (
					Color(0.82, 0.14, 0.08) if monster_id == "flame_demon_lord" else Color(0.68, 0.09, 0.11)
				)
				_set_unique_cloak_mats(cm, ct, c_col, Color(0.95, 0.72, 0.22))
		return {
			"root": root,
			"body": custom,
			"anim_player": anim,
			"skeleton": skel,
			"is_custom": true,
		}

	var body: Node3D = Node3D.new()
	body.name = "MonsterBody"
	root.add_child(body)
	var fallback_sph: SphereMesh = SphereMesh.new()
	fallback_sph.radius = 0.5
	var fm: MeshInstance3D = _make_outlined_mesh(fallback_sph, _make_toon_mat(Color(0.24, 0.68, 0.36)))
	fm.position = Vector3(0.0, 0.5, 0.0)
	body.add_child(fm)
	body.scale = Vector3.ONE * scale_val
	return {"root": root, "body": body, "anim_player": null, "skeleton": null, "is_custom": false}


static func _tint_monster_recursive(node: Node, tint_col: Color, glow_boss: bool) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var surf_cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(surf_cnt):
			var mat: Material = mi.get_active_material(si)
			if mat is StandardMaterial3D:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.albedo_color = dup.albedo_color.lerp(tint_col, 0.62)
				if glow_boss:
					dup.emission_enabled = true
					dup.emission = tint_col
					dup.emission_energy_multiplier = 0.25
				mi.set_surface_override_material(si, dup)
	for ch: Node in node.get_children():
		_tint_monster_recursive(ch, tint_col, glow_boss)


static func _build_procedural_humanoid(
	root: Node3D,
	robe_color: Color,
	trim_color: Color,
	hair_color: Color,
	has_cloak: bool,
	cloak_color: Color,
	target_height: float
) -> Dictionary:
	var body_root: Node3D = Node3D.new()
	body_root.name = "BodyRoot"
	root.add_child(body_root)
	var skin_mat: ShaderMaterial = _make_toon_mat(Color(0.99, 0.87, 0.76))
	var robe_mat: ShaderMaterial = _make_toon_mat(robe_color)
	var trim_mat: ShaderMaterial = _make_toon_mat(trim_color)
	var hair_mat: ShaderMaterial = _make_toon_mat(hair_color)
	var torso: CapsuleMesh = CapsuleMesh.new()
	torso.radius = 0.22
	torso.height = 0.85
	var t_mi: MeshInstance3D = _make_outlined_mesh(torso, robe_mat)
	t_mi.position = Vector3(0.0, 0.78, 0.0)
	body_root.add_child(t_mi)
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.24
	var h_mi: MeshInstance3D = _make_outlined_mesh(head, skin_mat)
	h_mi.position = Vector3(0.0, 1.38, 0.0)
	body_root.add_child(h_mi)
	var cap: SphereMesh = SphereMesh.new()
	cap.radius = 0.25
	var c_mi: MeshInstance3D = _make_outlined_mesh(cap, hair_mat)
	c_mi.position = Vector3(0.0, 1.46, -0.02)
	body_root.add_child(c_mi)
	var cloak_pivot: Node3D = Node3D.new()
	cloak_pivot.position = Vector3(0.0, 1.05, -0.20)
	body_root.add_child(cloak_pivot)
	var cloak_mesh_node: MeshInstance3D = null
	if has_cloak:
		var c_box: BoxMesh = BoxMesh.new()
		c_box.size = Vector3(0.56, 0.84, 0.04)
		cloak_mesh_node = _make_outlined_mesh(c_box, _make_toon_mat(cloak_color))
		cloak_mesh_node.position = Vector3(0.0, -0.42, -0.04)
		cloak_pivot.add_child(cloak_mesh_node)
	var weapon_socket: Node3D = Node3D.new()
	weapon_socket.name = "WeaponSocket"
	weapon_socket.position = Vector3(0.38, 0.78, 0.14)
	body_root.add_child(weapon_socket)
	body_root.scale = Vector3.ONE * (target_height / 1.72)
	var _unused_trim: ShaderMaterial = trim_mat
	return {
		"root": root,
		"body_root": body_root,
		"weapon_socket": weapon_socket,
		"cloak_pivot": cloak_pivot,
		"cloak_mesh": cloak_mesh_node,
		"cloak_trim": null,
		"anim_player": null,
		"skeleton": null,
		"is_custom": false,
	}
