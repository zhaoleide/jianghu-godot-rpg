class_name WorldBuilder
extends Node3D

## Builds sunlit Xuanbo Town plaza, UV-mapped .glb buildings, South Gate Paifang,
## rolling emerald hills, 4 grinding zones, stylized trees/grass, and 4 interactive NPCs.

const TERRAIN_SHADER_PATH: String = "res://shaders/grass_terrain.gdshader"
const TOON_SHADER_PATH: String = "res://shaders/wuxia_toon.gdshader"
const OUTLINE_SHADER_PATH: String = "res://shaders/toon_outline.gdshader"
const FLAGSTONE_TEX_PATH: String = "res://assets/textures/tex_flagstone_xuanbo.png"

var npc_nodes: Dictionary = {}
var main_hall_node: Node3D = null
var paifang_node: Node3D = null
var smith_node: Node3D = null
var inn_node: Node3D = null


func build_world() -> void:
	_setup_sky_and_sun()
	_build_terrain_mesh()
	_build_xuanbo_town()
	_build_town_walls()
	_build_nature_props()
	_build_zone_signposts()
	_spawn_npcs()


func _setup_sky_and_sun() -> void:
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.42, 0.84)
	sky_mat.sky_horizon_color = Color(0.60, 0.82, 0.96)
	sky_mat.ground_bottom_color = Color(0.24, 0.48, 0.24)
	sky_mat.ground_horizon_color = Color(0.56, 0.76, 0.68)
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 0.08

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.80, 0.92)
	env.fog_density = 0.0020
	env.fog_sky_affect = 0.14

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 0.96
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	add_child(sun)


func _build_terrain_mesh() -> void:
	var half_size: float = 110.0
	var subdiv: int = 88
	var step: float = (half_size * 2.0) / float(subdiv)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iz: int in range(subdiv):
		for ix: int in range(subdiv):
			var x0: float = -half_size + float(ix) * step
			var z0: float = -half_size + float(iz) * step
			var x1: float = x0 + step
			var z1: float = z0 + step

			var p00: Vector3 = Vector3(x0, TerrainHeight.get_height(x0, z0), z0)
			var p10: Vector3 = Vector3(x1, TerrainHeight.get_height(x1, z0), z0)
			var p11: Vector3 = Vector3(x1, TerrainHeight.get_height(x1, z1), z1)
			var p01: Vector3 = Vector3(x0, TerrainHeight.get_height(x0, z1), z1)

			var n00: Vector3 = TerrainHeight.get_normal(x0, z0)
			var n10: Vector3 = TerrainHeight.get_normal(x1, z0)
			var n11: Vector3 = TerrainHeight.get_normal(x1, z1)
			var n01: Vector3 = TerrainHeight.get_normal(x0, z1)

			var u0: float = float(ix) / float(subdiv)
			var u1: float = float(ix + 1) / float(subdiv)
			var v0: float = float(iz) / float(subdiv)
			var v1: float = float(iz + 1) / float(subdiv)

			st.set_normal(n00)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n10)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_normal(n11)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_normal(n00)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n11)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_normal(n01)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	var mesh: ArrayMesh = st.commit()
	var terrain_mi: MeshInstance3D = MeshInstance3D.new()
	terrain_mi.name = "TerrainMesh"
	terrain_mi.mesh = mesh

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(TERRAIN_SHADER_PATH) as Shader
	var grass_tex: Texture2D = load("res://assets/textures/tex_grass_handpainted.png") as Texture2D
	var stone_tex: Texture2D = load(FLAGSTONE_TEX_PATH) as Texture2D
	var grass_nrm: Texture2D = load("res://assets/textures/tex_grass_handpainted_normal.png") as Texture2D
	if grass_tex != null and stone_tex != null and grass_nrm != null:
		mat.set_shader_parameter("grass_tex", grass_tex)
		mat.set_shader_parameter("flagstone_tex", stone_tex)
		mat.set_shader_parameter("grass_normal", grass_nrm)
		mat.set_shader_parameter("use_textures", true)
	terrain_mi.material_override = mat

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainBody"
	body.add_child(terrain_mi)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


func _place_glb(
	slot_id: String,
	pos: Vector3,
	yaw: float,
	height: float,
	collider_size: Vector3 = Vector3.ZERO
) -> Node3D:
	var node: Node3D = AssetSlots.try_load_slot(slot_id, height, 1)
	if node == null:
		node = Node3D.new()
	node.position = Vector3(pos.x, TerrainHeight.get_height(pos.x, pos.z), pos.z)
	node.rotation.y = yaw
	add_child(node)
	if collider_size != Vector3.ZERO:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = node.position + Vector3(0.0, collider_size.y * 0.5, 0.0)
		sb.rotation.y = yaw
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = collider_size
		cs.shape = box
		sb.add_child(cs)
		add_child(sb)
	return node


func _build_xuanbo_town() -> void:
	main_hall_node = _place_glb(
		"architecture/xuanbo_main_hall", Vector3(0.0, 0.0, -21.0), 0.0, 11.5, Vector3(14.5, 6.0, 9.5)
	)
	paifang_node = _place_glb("architecture/xuanbo_paifang", Vector3(0.0, 0.0, 29.0), 0.0, 8.0, Vector3.ZERO)
	# Add side column colliders ONLY on Paifang so player walks freely under the grand archway!
	for sx: float in [-4.5, 4.5]:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = Vector3(sx, 2.5, 29.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.2, 5.0, 1.4)
		cs.shape = box
		sb.add_child(cs)
		add_child(sb)

	smith_node = _place_glb("architecture/xuanbo_smith", Vector3(19.8, 0.0, 2.5), -1.42, 6.2, Vector3(8.0, 4.5, 5.6))
	inn_node = _place_glb("architecture/xuanbo_inn", Vector3(-19.8, 0.0, 2.5), 1.42, 8.8, Vector3(9.4, 5.5, 6.8))

	# Warm glowing forge light beside Daojianxiao blacksmith
	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(17.5, 2.2, 1.8)
	forge_light.light_color = Color(1.0, 0.58, 0.22)
	forge_light.light_energy = 1.25
	forge_light.omni_range = 8.5
	add_child(forge_light)

	# Symmetrical lantern posts along main avenue leading from Main Hall to South Gate
	var lantern_pts: Array[Vector3] = [
		Vector3(-6.2, 0.0, -9.5), Vector3(6.2, 0.0, -9.5),
		Vector3(-6.2, 0.0, 4.5), Vector3(6.2, 0.0, 4.5),
		Vector3(-6.2, 0.0, 18.0), Vector3(6.2, 0.0, 18.0),
		Vector3(-6.8, 0.0, 33.5), Vector3(6.8, 0.0, 33.5),
	]
	for idx: int in range(lantern_pts.size()):
		var pt: Vector3 = lantern_pts[idx]
		var yaw: float = 0.0 if pt.x < 0.0 else PI
		_place_glb("architecture/xuanbo_lantern_post", pt, yaw, 3.8)
		var l: OmniLight3D = OmniLight3D.new()
		l.position = pt + Vector3(0.75 if pt.x < 0.0 else -0.75, 2.8, 0.0)
		l.light_color = Color(1.0, 0.52, 0.24)
		l.light_energy = 0.72
		l.omni_range = 6.0
		add_child(l)

	# Xuanbo faction banners framing the plaza and bandit camp
	var banner_pts: Array[Vector3] = [
		Vector3(-10.5, 0.0, -14.5), Vector3(10.5, 0.0, -14.5),
		Vector3(-7.6, 0.0, 26.8), Vector3(7.6, 0.0, 26.8),
		Vector3(12.0, 0.0, 68.0), Vector3(22.5, 0.0, 68.0),
	]
	for pt: Vector3 in banner_pts:
		_place_glb("architecture/xuanbo_banner", pt, 0.0 if pt.x < 0.0 else PI, 4.6)

	# Landmark floating plaque labels above town buildings
	_add_sign_label(Vector3(0.0, 12.6, -18.5), "泫勃派门主大殿", Color(1.0, 0.90, 0.45), 42)
	_add_sign_label(Vector3(0.0, 9.2, 29.0), "泫勃派南门", Color(1.0, 0.92, 0.55), 38)
	_add_sign_label(Vector3(19.5, 7.2, 2.5), "刀剑笑 · 神兵强化", Color(1.0, 0.68, 0.35), 34)
	_add_sign_label(Vector3(-19.5, 9.8, 2.5), "金香玉客栈", Color(1.0, 0.80, 0.86), 34)

	# Central courtyard inlaid stone compass ring (preserves carved flagstones inside!)
	var emblem: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 4.35
	torus.outer_radius = 4.78
	torus.rings = 32
	torus.ring_segments = 12
	emblem.mesh = torus
	var e_mat: ShaderMaterial = ShaderMaterial.new()
	e_mat.shader = load(TOON_SHADER_PATH) as Shader
	e_mat.set_shader_parameter("albedo_color", Color(0.82, 0.64, 0.30))
	e_mat.set_shader_parameter("metallic_val", 0.35)
	e_mat.set_shader_parameter("rim_strength", 0.22)
	emblem.material_override = e_mat
	emblem.position = Vector3(0.0, 0.03, 2.0)
	emblem.scale = Vector3(1.0, 0.35, 1.0)
	add_child(emblem)


func _build_town_walls() -> void:
	var stone_mat: ShaderMaterial = ShaderMaterial.new()
	stone_mat.shader = load(TOON_SHADER_PATH) as Shader
	var stone_tex: Texture2D = load(FLAGSTONE_TEX_PATH) as Texture2D
	if stone_tex != null:
		stone_mat.set_shader_parameter("albedo_tex", stone_tex)
		stone_mat.set_shader_parameter("use_albedo_tex", true)
		stone_mat.set_shader_parameter("uv_scale", Vector2(4.0, 1.0))
	stone_mat.set_shader_parameter("albedo_color", Color(0.84, 0.78, 0.68))

	var roof_mat: ShaderMaterial = ShaderMaterial.new()
	roof_mat.shader = load(TOON_SHADER_PATH) as Shader
	var roof_tex: Texture2D = load("res://assets/textures/tex_roof_tile_cyan.png") as Texture2D
	if roof_tex != null:
		roof_mat.set_shader_parameter("albedo_tex", roof_tex)
		roof_mat.set_shader_parameter("use_albedo_tex", true)
		roof_mat.set_shader_parameter("uv_scale", Vector2(6.0, 1.0))

	# North, West, East perimeter walls + split South wall framing Paifang
	var segments: Array[Dictionary] = [
		{"pos": Vector3(0.0, 1.6, -29.2), "size": Vector3(59.0, 3.2, 1.4)},
		{"pos": Vector3(-29.2, 1.6, 0.0), "size": Vector3(1.4, 3.2, 59.0)},
		{"pos": Vector3(29.2, 1.6, 0.0), "size": Vector3(1.4, 3.2, 59.0)},
		{"pos": Vector3(-17.8, 1.6, 29.0), "size": Vector3(23.2, 3.2, 1.4)},
		{"pos": Vector3(17.8, 1.6, 29.0), "size": Vector3(23.2, 3.2, 1.4)},
	]
	for seg: Dictionary in segments:
		var p: Vector3 = seg["pos"] as Vector3
		var sz: Vector3 = seg["size"] as Vector3
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = p
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = stone_mat
		sb.add_child(mi)

		var cap: MeshInstance3D = MeshInstance3D.new()
		var cm: BoxMesh = BoxMesh.new()
		cm.size = Vector3(sz.x + 0.55, 0.42, sz.z + 0.55)
		cap.mesh = cm
		cap.position = Vector3(0.0, sz.y * 0.5 + 0.21, 0.0)
		cap.material_override = roof_mat
		sb.add_child(cap)

		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.add_child(cs)
		add_child(sb)


func _build_nature_props() -> void:
	var tree_trunk_mat: ShaderMaterial = _simple_toon(Color(0.42, 0.25, 0.14), 0.80)
	var green_mats: Array[ShaderMaterial] = [
		_simple_toon(Color(0.20, 0.58, 0.24), 0.76, 0.04),
		_simple_toon(Color(0.28, 0.66, 0.24), 0.76, 0.05),
		_simple_toon(Color(0.95, 0.58, 0.70), 0.72, 0.06),
	]
	var rock_mat: ShaderMaterial = _simple_toon(Color(0.50, 0.52, 0.48), 0.88)
	var grass_mat: ShaderMaterial = _simple_toon(Color(0.24, 0.64, 0.22), 0.78, 0.12)

	# Scenic trees inside plaza corners + surrounding hills
	var tree_coords: Array[Vector2] = [
		Vector2(-24.0, -22.0), Vector2(24.0, -22.0), Vector2(-24.5, 22.0), Vector2(24.5, 22.0),
		Vector2(-12.5, -24.5), Vector2(12.5, -24.5),
		Vector2(-26.0, 38.0), Vector2(-6.0, 36.0), Vector2(26.0, 40.0), Vector2(6.0, 37.5),
		Vector2(-28.0, 56.0), Vector2(-24.0, 72.0), Vector2(29.0, 58.0), Vector2(30.0, 76.0),
		Vector2(-3.0, 58.0), Vector2(4.0, 72.0), Vector2(-36.0, 44.0), Vector2(36.0, 48.0),
		Vector2(-38.0, 12.0), Vector2(38.0, 14.0), Vector2(-38.0, -14.0), Vector2(38.0, -12.0),
	]
	for idx: int in range(tree_coords.size()):
		var c: Vector2 = tree_coords[idx]
		var y: float = TerrainHeight.get_height(c.x, c.y)
		var tree: Node3D = Node3D.new()
		tree.position = Vector3(c.x, y, c.y)
		var sc: float = 0.88 + fmod(float(idx) * 0.27, 0.45)
		tree.scale = Vector3.ONE * sc
		var is_peach: bool = (idx % 4 == 0)

		var trunk: MeshInstance3D = MeshInstance3D.new()
		var tm: CylinderMesh = CylinderMesh.new()
		tm.top_radius = 0.20
		tm.bottom_radius = 0.32
		tm.height = 2.6
		trunk.mesh = tm
		trunk.position = Vector3(0.0, 1.3, 0.0)
		trunk.material_override = tree_trunk_mat
		tree.add_child(trunk)

		var leaf_mat: ShaderMaterial = green_mats[2] if is_peach else green_mats[idx % 2]
		var crown_offsets: Array[Vector3] = [
			Vector3(0.0, 3.1, 0.0), Vector3(0.85, 2.75, 0.35), Vector3(-0.78, 2.85, -0.35), Vector3(0.0, 4.15, 0.0)
		]
		var crown_radii: Array[float] = [1.55, 1.15, 1.12, 1.05]
		for k: int in range(crown_offsets.size()):
			var foliage: MeshInstance3D = MeshInstance3D.new()
			var sm: SphereMesh = SphereMesh.new()
			sm.radius = crown_radii[k]
			sm.height = crown_radii[k] * 1.55
			sm.radial_segments = 10
			sm.rings = 6
			foliage.mesh = sm
			foliage.position = crown_offsets[k]
			foliage.material_override = leaf_mat
			tree.add_child(foliage)
		add_child(tree)

	# Stylized meadow rocks
	var rock_coords: Array[Vector2] = [
		Vector2(-19.0, 42.0), Vector2(21.0, 44.0), Vector2(-22.0, 62.0),
		Vector2(25.0, 65.0), Vector2(-6.0, 76.0), Vector2(18.0, 82.0),
	]
	for idx: int in range(rock_coords.size()):
		var c: Vector2 = rock_coords[idx]
		var rock: MeshInstance3D = MeshInstance3D.new()
		var sp: SphereMesh = SphereMesh.new()
		sp.radius = 0.85 + float(idx % 3) * 0.35
		sp.height = 1.15
		sp.radial_segments = 7
		sp.rings = 4
		rock.mesh = sp
		rock.position = Vector3(c.x, TerrainHeight.get_height(c.x, c.y) + 0.32, c.y)
		rock.scale = Vector3(1.25, 0.72, 1.0)
		rock.material_override = rock_mat
		add_child(rock)

	# Natural crossed grass blade clusters across South Gate hills
	for i: int in range(64):
		var gx: float = sin(float(i) * 12.9898) * 32.0
		var gz: float = 36.0 + fmod(absf(cos(float(i) * 78.233)) * 48.0, 46.0)
		if absf(gx - sin((gz - 28.0) * 0.08) * 1.6) < 3.4:
			continue
		var gy: float = TerrainHeight.get_height(gx, gz)
		for b_idx: int in range(3):
			var blade: MeshInstance3D = MeshInstance3D.new()
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(0.08, 0.56 + float(b_idx % 2) * 0.16, 0.03)
			blade.mesh = bm
			blade.position = Vector3(gx + float(b_idx - 1) * 0.12, gy + 0.25, gz + (0.08 if b_idx == 1 else -0.05))
			blade.rotation_degrees = Vector3(float(b_idx - 1) * 14.0, float(i * 37 + b_idx * 55), float(1 - b_idx) * 12.0)
			blade.material_override = grass_mat
			blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(blade)


func _build_zone_signposts() -> void:
	var post_mat: ShaderMaterial = _simple_toon(Color(0.44, 0.26, 0.14), 0.80)
	var board_mat: ShaderMaterial = _simple_toon(Color(0.70, 0.50, 0.26), 0.78)
	for item: Dictionary in GameState.zone_signs:
		var arr: Array = item.get("pos", [0.0, 40.0]) as Array
		var px: float = float(arr[0])
		var pz: float = float(arr[1])
		var py: float = TerrainHeight.get_height(px, pz)
		var g: Node3D = Node3D.new()
		g.position = Vector3(px, py, pz)
		var post: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(0.16, 2.0, 0.16)
		post.mesh = pm
		post.position = Vector3(0.0, 1.0, 0.0)
		post.material_override = post_mat
		g.add_child(post)

		var board: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(2.5, 0.74, 0.12)
		board.mesh = bm
		board.position = Vector3(0.0, 1.85, 0.0)
		board.material_override = board_mat
		g.add_child(board)

		var lbl: Label3D = Label3D.new()
		lbl.text = str(item.get("text", ""))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 34
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.14, 0.07, 0.03, 0.95)
		lbl.modulate = Color(1.0, 0.94, 0.62)
		lbl.position = Vector3(0.0, 2.68, 0.0)
		g.add_child(lbl)
		add_child(g)


func _spawn_npcs() -> void:
	for npc: Dictionary in GameState.npcs_data:
		var nid: String = str(npc.get("id", ""))
		var p_arr: Array = npc.get("pos", [0.0, 0.0]) as Array
		var px: float = float(p_arr[0])
		var pz: float = float(p_arr[1])
		var robe: Color = Color.from_string(str(npc.get("robe_color", "#1d5f78")), Color.TEAL)
		var trim: Color = Color.from_string(str(npc.get("trim_color", "#f2c64d")), Color.GOLD)
		var hair: Color = Color.from_string(str(npc.get("hair_color", "#2b2420")), Color.BLACK)
		var rig: Dictionary = WuxiaRigFactory.build_humanoid_rig(
			str(npc.get("slot", "")), robe, trim, hair, nid == "xuanbo_master", robe.darkened(0.2), 1.76
		)
		var node: Node3D = rig["root"] as Node3D
		node.name = "NPC_" + nid
		node.position = Vector3(px, TerrainHeight.get_height(px, pz), pz)
		node.rotation.y = float(npc.get("yaw", 0.0))
		node.set_meta("npc_id", nid)
		add_child(node)

		var npc_body: StaticBody3D = StaticBody3D.new()
		npc_body.name = "ClickBody"
		npc_body.set_meta("npc_id", nid)
		var npc_cs: CollisionShape3D = CollisionShape3D.new()
		var npc_cap: CapsuleShape3D = CapsuleShape3D.new()
		npc_cap.radius = 0.7
		npc_cap.height = 1.85
		npc_cs.shape = npc_cap
		npc_cs.position = Vector3(0.0, 0.925, 0.0)
		npc_body.add_child(npc_cs)
		node.add_child(npc_body)

		# Subtle golden interactive halo underfoot
		var ring: MeshInstance3D = MeshInstance3D.new()
		var rm: CylinderMesh = CylinderMesh.new()
		rm.top_radius = 1.05
		rm.bottom_radius = 1.15
		rm.height = 0.04
		ring.mesh = rm
		var rmat: StandardMaterial3D = StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		rmat.albedo_color = Color(1.0, 0.85, 0.25, 0.45)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rmat
		ring.position = Vector3(0.0, 0.04, 0.0)
		node.add_child(ring)

		var name_lbl: Label3D = Label3D.new()
		name_lbl.text = "%s\n[%s]" % [str(npc.get("name", "")), str(npc.get("role", ""))]
		name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_lbl.font_size = 34
		name_lbl.outline_size = 8
		name_lbl.outline_modulate = Color(0.14, 0.08, 0.04, 0.95)
		name_lbl.modulate = Color(1.0, 0.92, 0.48)
		name_lbl.position = Vector3(0.0, 2.55, 0.0)
		node.add_child(name_lbl)

		npc_nodes[nid] = node


func _add_sign_label(pos: Vector3, text: String, col: Color, size: int) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = size
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.15, 0.07, 0.04, 0.92)
	lbl.modulate = col
	lbl.position = pos
	add_child(lbl)


func _simple_toon(col: Color, rough: float = 0.72, sway: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(TOON_SHADER_PATH) as Shader
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("roughness_val", rough)
	m.set_shader_parameter("wind_sway", sway)
	return m
