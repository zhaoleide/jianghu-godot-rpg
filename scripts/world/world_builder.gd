class_name WorldBuilder
extends Node3D

## Builds 3 switchable Phase 3C regions:
## 1. xuanbo: 4x expanded Xuanbo Town (376m x 376m) with 4 open gates, eastern creek + arched bridge,
##    Peach Blossom courtyard, 4 cardinal hunting zones, and Teleport Portals.
## 2. liuzheng: Righteous Bamboo Mountain Fortress (Lv.28-55) with jade-emerald atmosphere.
## 3. sanxie: Evil Red-Maple Sunset Canyon Fortress (Lv.28-55) with warm dusk-crimson atmosphere.

const TERRAIN_SHADER_PATH: String = "res://shaders/grass_terrain.gdshader"
const FOLIAGE_SHADER_PATH: String = "res://shaders/foliage_wind.gdshader"
const RUNE_SHADER_PATH: String = "res://shaders/vfx_rune_tex.gdshader"
const LOTUS_TEX_PATH: String = "res://assets/textures/vfx/vfx_lotus_array.png"
const FLAGSTONE_TEX_PATH: String = "res://assets/textures/tex_flagstone_xuanbo.png"
const HDRI_SKY_PATH: String = "res://assets/textures/sky_xuanbo_puresky_1k.hdr"

var current_map_id: String = "xuanbo"
var npc_nodes: Dictionary = {}
var portal_nodes: Array[Node3D] = []
var main_hall_node: Node3D = null
var paifang_node: Node3D = null
var smith_node: Node3D = null
var inn_node: Node3D = null
var _portal_rings: Array[MeshInstance3D] = []


func _process(delta: float) -> void:
	for ring: MeshInstance3D in _portal_rings:
		if is_instance_valid(ring):
			ring.rotate_y(delta * 1.4)


func build_world(map_id: String = "xuanbo") -> void:
	current_map_id = map_id
	TerrainHeight.current_map_id = map_id
	npc_nodes.clear()
	portal_nodes.clear()
	_portal_rings.clear()
	main_hall_node = null
	paifang_node = null
	smith_node = null
	inn_node = null
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()

	var map_data: Dictionary = QuestSystem.get_map_data(map_id)
	_setup_sky_and_sun(map_data)
	_build_terrain_mesh(map_data)
	_build_town_landmarks(map_data)
	_build_town_walls()
	_build_courtyard_props(map_data)
	if bool(map_data.get("has_river", false)):
		_build_river_and_bridge()
	_build_portals(map_data)
	_build_nature_props(map_data)
	_build_multimesh_meadow(map_data)
	_build_ambient_petals(map_data)
	_build_zone_signposts(map_data)
	_spawn_npcs(map_data)


func _setup_sky_and_sun(map_data: Dictionary) -> void:
	var is_forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	var sky: Sky = Sky.new()
	if current_map_id == "sanxie":
		var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.28, 0.12, 0.24)
		sky_mat.sky_horizon_color = Color(0.95, 0.48, 0.30)
		sky_mat.ground_bottom_color = Color(0.22, 0.10, 0.08)
		sky_mat.ground_horizon_color = Color(0.78, 0.36, 0.24)
		sky_mat.sun_angle_max = 35.0
		sky.sky_material = sky_mat
	else:
		var hdri_tex: Texture2D = load(HDRI_SKY_PATH) as Texture2D if ResourceLoader.exists(HDRI_SKY_PATH) else null
		if hdri_tex != null:
			var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
			pano.panorama = hdri_tex
			pano.energy_multiplier = 0.84 if current_map_id == "liuzheng" else (0.80 if is_forward else 0.70)
			sky.sky_material = pano
		else:
			var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.14, 0.44, 0.86)
			sky_mat.sky_horizon_color = Color(0.62, 0.84, 0.96)
			sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42 if current_map_id == "sanxie" else (0.36 if is_forward else 0.28)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES if is_forward else Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.88 if is_forward else 0.82
	env.tonemap_white = 4.6

	if is_forward:
		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_intensity = 0.56
		env.glow_strength = 0.88
		env.glow_bloom = 0.10
		env.glow_hdr_threshold = 1.15
		env.glow_hdr_scale = 1.85
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		env.ssao_intensity = 1.35
		env.ssao_power = 1.5

	env.fog_enabled = true
	env.fog_light_color = Color.from_string(str(map_data.get("fog_color", "#add6f5")), Color(0.68, 0.84, 0.96))
	env.fog_density = 0.0014
	env.fog_aerial_perspective = 0.38 if is_forward else 0.0
	env.fog_sky_affect = 0.18

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color.from_string(str(map_data.get("sun_color", "#fff0d1")), Color(1.0, 0.94, 0.82))
	var base_e: float = float(map_data.get("sun_energy", 1.18))
	sun.light_energy = base_e if is_forward else base_e * 0.82
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 140.0
	sun.rotation_degrees = Vector3(-26.0, -48.0, 0.0) if current_map_id == "sanxie" else Vector3(-40.0, -34.0, 0.0)
	add_child(sun)


func _build_terrain_mesh(map_data: Dictionary) -> void:
	var half_size: float = 188.0 if current_map_id == "xuanbo" else 168.0
	var subdiv: int = 112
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
	var gt_hex: String = str(map_data.get("ground_tint", "#ffffff"))
	var base_gt: Color = Color(0.76, 0.90, 0.68) * Color.from_string(gt_hex, Color.WHITE)
	if current_map_id == "sanxie":
		base_gt = Color(0.86, 0.56, 0.36)
	elif current_map_id == "liuzheng":
		base_gt = Color(0.56, 0.92, 0.68)
	mat.set_shader_parameter("grass_tint", base_gt)
	mat.set_shader_parameter("town_radius", 29.5 if current_map_id == "xuanbo" else 26.8)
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


func _build_town_landmarks(_map_data: Dictionary) -> void:
	main_hall_node = _place_glb(
		"architecture/xuanbo_main_hall", Vector3(0.0, 0.0, -20.5), 0.0, 11.8, Vector3(14.8, 6.2, 9.8)
	)
	# All 4 cardinal Paifang gateways (South, East, West, North)
	paifang_node = _place_glb("architecture/xuanbo_paifang", Vector3(0.0, 0.0, 29.0), 0.0, 8.4, Vector3.ZERO)
	_place_glb("architecture/xuanbo_paifang", Vector3(29.0, 0.0, 0.0), PI * 0.5, 7.6, Vector3.ZERO)
	_place_glb("architecture/xuanbo_paifang", Vector3(-29.0, 0.0, 0.0), -PI * 0.5, 7.6, Vector3.ZERO)
	_place_glb("architecture/xuanbo_paifang", Vector3(0.0, 0.0, -29.2), PI, 7.6, Vector3.ZERO)

	for sx: float in [-4.5, 4.5]:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = Vector3(sx, 2.5, 29.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.2, 5.0, 1.4)
		cs.shape = box
		sb.add_child(cs)
		add_child(sb)

	smith_node = _place_glb("architecture/xuanbo_smith", Vector3(19.2, 0.0, 9.5), -1.42, 6.4, Vector3(8.4, 4.5, 5.8))
	inn_node = _place_glb("architecture/xuanbo_inn", Vector3(-19.2, 0.0, 9.5), 1.42, 9.2, Vector3(9.6, 5.5, 7.0))

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(16.8, 2.4, 8.5)
	forge_light.light_color = Color(1.0, 0.44, 0.16) if current_map_id == "sanxie" else Color(1.0, 0.56, 0.18)
	forge_light.light_energy = 2.1
	forge_light.omni_range = 10.5
	add_child(forge_light)

	var lantern_pts: Array[Vector3] = [
		Vector3(-6.2, 0.0, -9.5), Vector3(6.2, 0.0, -9.5),
		Vector3(-6.2, 0.0, 4.5), Vector3(6.2, 0.0, 4.5),
		Vector3(-6.2, 0.0, 18.0), Vector3(6.2, 0.0, 18.0),
		Vector3(-6.8, 0.0, 33.5), Vector3(6.8, 0.0, 33.5),
		Vector3(33.5, 0.0, -5.2), Vector3(33.5, 0.0, 5.2),
		Vector3(-33.5, 0.0, -5.2), Vector3(-33.5, 0.0, 5.2),
	]
	var l_col: Color = Color(1.0, 0.28, 0.24) if current_map_id == "sanxie" else (
		Color(0.55, 0.96, 1.0) if current_map_id == "liuzheng" else Color(1.0, 0.52, 0.22)
	)
	for pt: Vector3 in lantern_pts:
		var yaw: float = 0.0 if pt.x < 0.0 else PI
		_place_glb("architecture/xuanbo_lantern_post", pt, yaw, 3.8)
		var l: OmniLight3D = OmniLight3D.new()
		l.position = pt + Vector3(0.75 if pt.x < 0.0 else -0.75, 2.8, 0.0)
		l.light_color = l_col
		l.light_energy = 0.95
		l.omni_range = 7.0
		add_child(l)

	var banner_pts: Array[Vector3] = [
		Vector3(-10.5, 0.0, -14.5), Vector3(10.5, 0.0, -14.5),
		Vector3(-7.6, 0.0, 26.8), Vector3(7.6, 0.0, 26.8),
	]
	for pt: Vector3 in banner_pts:
		_place_glb("architecture/xuanbo_banner", pt, 0.0 if pt.x < 0.0 else PI, 4.8)

	var hall_title: String = "泫勃派门主大殿"
	var gate_title: String = "泫勃派南门"
	var hall_col: Color = Color(1.0, 0.90, 0.45)
	if current_map_id == "liuzheng":
		hall_title = "柳正关 · 正派总舵大殿"
		gate_title = "柳正关南门（正派）"
		hall_col = Color(0.55, 0.98, 1.0)
	elif current_map_id == "sanxie":
		hall_title = "三邪关 · 邪派魔尊大殿"
		gate_title = "三邪关南门（邪派）"
		hall_col = Color(1.0, 0.42, 0.48)
	_add_sign_label(Vector3(0.0, 12.9, -18.5), hall_title, hall_col, 38)
	_add_sign_label(Vector3(0.0, 9.5, 29.0), gate_title, hall_col, 34)
	_add_sign_label(Vector3(19.2, 7.3, 9.5), "神兵强化 & 合成铺", Color(1.0, 0.72, 0.35), 28)
	_add_sign_label(Vector3(-19.2, 10.1, 9.5), "江湖客栈 · 补给", Color(1.0, 0.80, 0.86), 28)

	var emblem: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 4.45
	torus.outer_radius = 4.82
	torus.rings = 40
	torus.ring_segments = 12
	emblem.mesh = torus
	var e_mat: StandardMaterial3D = StandardMaterial3D.new()
	e_mat.albedo_color = Color(0.84, 0.24, 0.26) if current_map_id == "sanxie" else (
		Color(0.28, 0.82, 0.86) if current_map_id == "liuzheng" else Color(0.84, 0.64, 0.24)
	)
	e_mat.metallic = 0.78
	e_mat.roughness = 0.30
	emblem.material_override = e_mat
	emblem.position = Vector3(0.0, 0.03, 2.0)
	emblem.scale = Vector3(1.0, 0.28, 1.0)
	add_child(emblem)


func _build_town_walls() -> void:
	# Open gateways on ALL 4 sides (gaps at x ∈ [-6..+6] on N/S, z ∈ [-6..+6] on E/W)
	var spans: Array[Dictionary] = [
		{"pos": Vector3(-24.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-16.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-10.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(10.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(16.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(24.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-24.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(-16.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(-10.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(10.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(16.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(24.0, 0.0, 29.0), "yaw": PI},
	]
	for z_off: float in [-24.0, -16.0, -10.0, 10.0, 16.0, 24.0]:
		spans.append({"pos": Vector3(-29.2, 0.0, z_off), "yaw": PI * 0.5})
		spans.append({"pos": Vector3(29.2, 0.0, z_off), "yaw": -PI * 0.5})

	for sp: Dictionary in spans:
		_place_glb("architecture/xuanbo_wall_segment", sp["pos"] as Vector3, float(sp["yaw"]), 4.1)

	for cx: float in [-29.2, 29.2]:
		for cz: float in [-29.2, 29.0]:
			_place_glb("architecture/xuanbo_corner_tower", Vector3(cx, 0.0, cz), 0.0, 9.2)

	var colliders: Array[Dictionary] = [
		{"pos": Vector3(-17.8, 1.8, -29.2), "size": Vector3(22.5, 3.6, 1.5)},
		{"pos": Vector3(17.8, 1.8, -29.2), "size": Vector3(22.5, 3.6, 1.5)},
		{"pos": Vector3(-17.8, 1.8, 29.0), "size": Vector3(22.5, 3.6, 1.5)},
		{"pos": Vector3(17.8, 1.8, 29.0), "size": Vector3(22.5, 3.6, 1.5)},
		{"pos": Vector3(-29.2, 1.8, -17.8), "size": Vector3(1.5, 3.6, 22.5)},
		{"pos": Vector3(-29.2, 1.8, 17.8), "size": Vector3(1.5, 3.6, 22.5)},
		{"pos": Vector3(29.2, 1.8, -17.8), "size": Vector3(1.5, 3.6, 22.5)},
		{"pos": Vector3(29.2, 1.8, 17.8), "size": Vector3(1.5, 3.6, 22.5)},
	]
	for seg: Dictionary in colliders:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = seg["pos"] as Vector3
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = seg["size"] as Vector3
		cs.shape = shape
		sb.add_child(cs)
		add_child(sb)


func _build_river_and_bridge() -> void:
	# Shimmering turquoise mountain creek winding along x ≈ 48
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps: int = 56
	var z_min: float = -125.0
	var z_max: float = 125.0
	var dz: float = (z_max - z_min) / float(steps)
	for i: int in range(steps):
		var z0: float = z_min + float(i) * dz
		var z1: float = z0 + dz
		var rx0: float = 48.0 + sin(z0 * 0.045) * 6.0
		var rx1: float = 48.0 + sin(z1 * 0.045) * 6.0
		var wy: float = -0.35
		var p00: Vector3 = Vector3(rx0 - 5.2, wy, z0)
		var p10: Vector3 = Vector3(rx0 + 5.2, wy, z0)
		var p11: Vector3 = Vector3(rx1 + 5.2, wy, z1)
		var p01: Vector3 = Vector3(rx1 - 5.2, wy, z1)
		for v: Vector3 in [p00, p10, p11, p00, p11, p01]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)

	var water_mi: MeshInstance3D = MeshInstance3D.new()
	water_mi.name = "MountainCreekWater"
	water_mi.mesh = st.commit()
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.albedo_color = Color(0.16, 0.72, 0.86, 0.76)
	wmat.emission_enabled = true
	wmat.emission = Color(0.10, 0.42, 0.56)
	wmat.emission_energy_multiplier = 0.35
	wmat.roughness = 0.14
	wmat.metallic = 0.25
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mi.material_override = wmat
	add_child(water_mi)

	# Classic arched stone & vermilion railing wuxia bridge at (48, 0, 0)
	var bridge: Node3D = Node3D.new()
	bridge.name = "EastArchedBridge"
	bridge.position = Vector3(48.0, 0.0, 0.0)
	add_child(bridge)

	var deck_mat: StandardMaterial3D = StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.68, 0.58, 0.46)
	deck_mat.roughness = 0.75
	var rail_mat: StandardMaterial3D = StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.76, 0.18, 0.16)
	rail_mat.roughness = 0.52

	for bi: int in range(-4, 5):
		var bx: float = float(bi) * 1.45
		var arch_y: float = 0.18 + (1.0 - pow(float(bi) / 4.5, 2.0)) * 0.85
		var plank: MeshInstance3D = MeshInstance3D.new()
		var pm: BoxMesh = BoxMesh.new()
		pm.size = Vector3(1.55, 0.28, 5.4)
		plank.mesh = pm
		plank.material_override = deck_mat
		plank.position = Vector3(bx, arch_y, 0.0)
		bridge.add_child(plank)
		for sz: float in [-2.55, 2.55]:
			var post: MeshInstance3D = MeshInstance3D.new()
			var pmesh: BoxMesh = BoxMesh.new()
			pmesh.size = Vector3(0.22, 1.05, 0.22)
			post.mesh = pmesh
			post.material_override = rail_mat
			post.position = Vector3(bx, arch_y + 0.58, sz)
			bridge.add_child(post)

	for sz: float in [-2.55, 2.55]:
		var rail: MeshInstance3D = MeshInstance3D.new()
		var rmesh: BoxMesh = BoxMesh.new()
		rmesh.size = Vector3(13.2, 0.16, 0.18)
		rail.mesh = rmesh
		rail.material_override = rail_mat
		rail.position = Vector3(0.0, 1.45, sz)
		bridge.add_child(rail)

	var b_body: StaticBody3D = StaticBody3D.new()
	var b_cs: CollisionShape3D = CollisionShape3D.new()
	var b_box: BoxShape3D = BoxShape3D.new()
	b_box.size = Vector3(13.8, 0.4, 5.5)
	b_cs.shape = b_box
	b_cs.position = Vector3(0.0, 0.55, 0.0)
	b_body.add_child(b_cs)
	bridge.add_child(b_body)


func _build_portals(map_data: Dictionary) -> void:
	var rune_shader: Shader = load(RUNE_SHADER_PATH) as Shader
	var lotus_tex: Texture2D = load(LOTUS_TEX_PATH) as Texture2D
	for p: Variant in map_data.get("portals", []) as Array:
		if not (p is Dictionary):
			continue
		var pd: Dictionary = p as Dictionary
		var parr: Array = pd.get("pos", [0.0, 0.0]) as Array
		var px: float = float(parr[0])
		var pz: float = float(parr[1])
		var py: float = TerrainHeight.get_height(px, pz)
		var target_id: String = str(pd.get("target", "xuanbo"))
		var col: Color = Color.from_string(str(pd.get("color", "#44e8ff")), Color.CYAN)

		var root_p: Node3D = Node3D.new()
		root_p.name = "Portal_" + target_id
		root_p.position = Vector3(px, py, pz)
		add_child(root_p)

		# Ground glowing rune pad
		var pad: MeshInstance3D = MeshInstance3D.new()
		var pm: PlaneMesh = PlaneMesh.new()
		pm.size = Vector2(4.2, 4.2)
		pad.mesh = pm
		var rmat: ShaderMaterial = ShaderMaterial.new()
		rmat.shader = rune_shader
		if lotus_tex != null:
			rmat.set_shader_parameter("rune_tex", lotus_tex)
			rmat.set_shader_parameter("use_rune_tex", true)
		rmat.set_shader_parameter("primary_color", col)
		rmat.set_shader_parameter("secondary_color", Color.WHITE)
		rmat.set_shader_parameter("progress", 0.45)
		rmat.set_shader_parameter("intensity", 2.2)
		rmat.set_shader_parameter("spin_speed", 0.8)
		pad.material_override = rmat
		pad.position = Vector3(0.0, 0.08, 0.0)
		root_p.add_child(pad)

		# Vertical spinning arcane gateway ring
		var ring: MeshInstance3D = MeshInstance3D.new()
		var tm: TorusMesh = TorusMesh.new()
		tm.inner_radius = 1.45
		tm.outer_radius = 1.68
		ring.mesh = tm
		var tmat: StandardMaterial3D = StandardMaterial3D.new()
		tmat.albedo_color = col
		tmat.emission_enabled = true
		tmat.emission = col
		tmat.emission_energy_multiplier = 2.8
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = tmat
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.position = Vector3(0.0, 2.0, 0.0)
		root_p.add_child(ring)
		_portal_rings.append(ring)

		# Translucent portal energy column
		var beam: MeshInstance3D = MeshInstance3D.new()
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 1.15
		cyl.bottom_radius = 1.45
		cyl.height = 4.2
		beam.mesh = cyl
		var bmat: StandardMaterial3D = StandardMaterial3D.new()
		bmat.albedo_color = Color(col.r, col.g, col.b, 0.24)
		bmat.emission_enabled = true
		bmat.emission = col
		bmat.emission_energy_multiplier = 1.8
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bmat
		beam.position = Vector3(0.0, 2.1, 0.0)
		root_p.add_child(beam)

		var lbl: Label3D = Label3D.new()
		lbl.text = str(pd.get("label", "传送阵"))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 32
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.06, 0.08, 0.14, 0.95)
		lbl.modulate = col.lerp(Color.WHITE, 0.35)
		lbl.position = Vector3(0.0, 4.4, 0.0)
		root_p.add_child(lbl)

		var body: StaticBody3D = StaticBody3D.new()
		body.set_meta("portal_target", target_id)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var shp: CylinderShape3D = CylinderShape3D.new()
		shp.radius = 1.8
		shp.height = 4.0
		cs.shape = shp
		cs.position = Vector3(0.0, 2.0, 0.0)
		body.add_child(cs)
		root_p.add_child(body)
		portal_nodes.append(root_p)


func _build_courtyard_props(_map_data: Dictionary) -> void:
	var barrels: Array[Vector2] = [
		Vector2(15.2, 5.2), Vector2(16.1, 4.7), Vector2(-15.8, 5.0), Vector2(-15.0, 4.2), Vector2(13.8, 70.5)
	]
	for b: Vector2 in barrels:
		_place_glb("props/prop_barrel", Vector3(b.x, 0.0, b.y), b.x * 0.7, 0.96)
	var crates: Array[Vector2] = [
		Vector2(15.6, 3.8), Vector2(-16.2, 3.8), Vector2(21.4, 71.2)
	]
	for c: Vector2 in crates:
		_place_glb("props/prop_crate", Vector3(c.x, 0.0, c.y), c.y * 0.5, 0.88)
	_place_glb("props/prop_bonfire", Vector3(15.2, 0.0, 74.0), 0.0, 0.88)
	var camp_light: OmniLight3D = OmniLight3D.new()
	camp_light.position = Vector3(15.2, TerrainHeight.get_height(15.2, 74.0) + 1.1, 74.0)
	camp_light.light_color = Color(1.0, 0.52, 0.16)
	camp_light.light_energy = 2.0
	camp_light.omni_range = 9.5
	add_child(camp_light)


func _load_nature_scene(name_slug: String, tint_col: Color = Color.WHITE) -> Node3D:
	var path: String = "res://assets/models/nature/%s.glb" % name_slug
	if not ResourceLoader.exists(path):
		return null
	var packed: Resource = ResourceLoader.load(path)
	if packed is PackedScene:
		var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
		if inst != null:
			_enforce_cutout_double_sided(inst, tint_col)
			return inst
	return null


func _enforce_cutout_double_sided(node: Node, tint_col: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var surf_cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(surf_cnt):
			var mat: Material = mi.get_active_material(si)
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat as BaseMaterial3D
				var mn: String = bm.resource_name.to_lower()
				if "leaf" in mn or "leaves" in mn or "flower" in mn or "grass" in mn or "fern" in mn:
					var dup: BaseMaterial3D = bm.duplicate() as BaseMaterial3D
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					dup.alpha_scissor_threshold = 0.40
					dup.roughness = 0.78
					if tint_col != Color.WHITE:
						dup.albedo_color = dup.albedo_color.lerp(tint_col, 0.72)
					mi.set_surface_override_material(si, dup)
	for ch: Node in node.get_children():
		_enforce_cutout_double_sided(ch, tint_col)


func _build_nature_props(map_data: Dictionary) -> void:
	var tree_tint: Color = Color.from_string(str(map_data.get("tree_tint", "#ffffff")), Color.WHITE)
	var peach_coords: Array[Dictionary] = [
		{"p": Vector2(-23.0, -21.5), "h": 6.8, "y": 0.4},
		{"p": Vector2(23.0, -21.5), "h": 7.2, "y": 1.8},
		{"p": Vector2(-12.2, -23.8), "h": 6.4, "y": 2.6},
		{"p": Vector2(12.2, -23.8), "h": 6.5, "y": 0.9},
		{"p": Vector2(-22.8, 22.0), "h": 6.6, "y": 1.2},
		{"p": Vector2(22.8, 22.0), "h": 6.9, "y": 3.5},
		{"p": Vector2(-7.8, 36.2), "h": 6.2, "y": 0.7},
		{"p": Vector2(7.8, 36.2), "h": 6.5, "y": 2.1},
	]
	for idx: int in range(peach_coords.size()):
		var item: Dictionary = peach_coords[idx]
		var slug: String = "tree_peach_1" if idx % 2 == 0 else "tree_peach_2"
		if current_map_id == "liuzheng":
			slug = "tree_pine_1" if idx % 2 == 0 else "tree_green_1"
		_place_nature_instance(slug, item["p"] as Vector2, float(item["h"]), float(item["y"]), tree_tint)

	var wild_trees: Array[Vector2] = [
		Vector2(-25.0, 39.0), Vector2(25.5, 41.0), Vector2(-27.0, 56.0), Vector2(-23.5, 72.0),
		Vector2(28.5, 57.0), Vector2(29.5, 75.0), Vector2(-3.5, 58.5), Vector2(4.8, 72.5),
		Vector2(-36.5, 44.0), Vector2(36.5, 47.0), Vector2(-42.0, 14.0), Vector2(38.0, 16.0),
		Vector2(-42.0, -14.0), Vector2(38.0, -16.0), Vector2(-28.0, -42.0), Vector2(-12.0, -44.0),
		Vector2(14.0, -44.0), Vector2(30.0, -42.0), Vector2(-35.0, 68.0), Vector2(36.0, 66.0),
		Vector2(-18.0, 88.0), Vector2(2.0, 92.0), Vector2(24.0, 90.0),
		Vector2(68.0, -24.0), Vector2(76.0, 22.0), Vector2(82.0, -6.0), Vector2(-68.0, -22.0),
		Vector2(-74.0, 24.0), Vector2(-24.0, -76.0), Vector2(24.0, -76.0), Vector2(0.0, -118.0),
	]
	var tree_slugs: Array[String] = ["tree_green_1", "tree_green_2", "tree_pine_1", "tree_twisted_1"]
	for idx: int in range(wild_trees.size()):
		var slug: String = tree_slugs[idx % tree_slugs.size()]
		var h: float = 7.6 + fmod(float(idx) * 1.37, 3.8)
		_place_nature_instance(slug, wild_trees[idx], h, float(idx) * 1.1, tree_tint)

	var rocks: Array[Dictionary] = [
		{"p": Vector2(-19.5, 42.0), "h": 2.4, "slug": "rock_big_1"},
		{"p": Vector2(21.5, 44.0), "h": 2.2, "slug": "rock_med_1"},
		{"p": Vector2(-22.5, 62.5), "h": 3.1, "slug": "rock_big_1"},
		{"p": Vector2(25.5, 65.0), "h": 2.8, "slug": "rock_big_1"},
		{"p": Vector2(40.0, -22.0), "h": 2.9, "slug": "rock_big_1"},
		{"p": Vector2(-46.0, 22.0), "h": 2.6, "slug": "rock_med_2"},
		{"p": Vector2(-18.0, -68.0), "h": 3.2, "slug": "rock_big_1"},
		{"p": Vector2(20.0, -70.0), "h": 2.7, "slug": "rock_med_1"},
	]
	for idx: int in range(rocks.size()):
		var r: Dictionary = rocks[idx]
		_place_nature_instance(str(r["slug"]), r["p"] as Vector2, float(r["h"]), float(idx) * 0.9, Color.WHITE)


func _place_nature_instance(
	slug: String,
	pos2: Vector2,
	target_h: float,
	yaw: float,
	tint_col: Color = Color.WHITE
) -> void:
	var n: Node3D = _load_nature_scene(slug, tint_col)
	if n == null:
		return
	var box: AABB = AssetSlots._compute_combined_aabb(n, Transform3D.IDENTITY)
	if box.size.y > 0.001:
		var sc: float = target_h / box.size.y
		n.scale = Vector3.ONE * sc
		n.position = Vector3(pos2.x, TerrainHeight.get_height(pos2.x, pos2.y) - box.position.y * sc - 0.05, pos2.y)
	else:
		n.position = Vector3(pos2.x, TerrainHeight.get_height(pos2.x, pos2.y), pos2.y)
	n.rotation.y = yaw
	add_child(n)


func _extract_mesh_and_mat(slug: String) -> Dictionary:
	var path: String = "res://assets/models/nature/%s.glb" % slug
	if not ResourceLoader.exists(path):
		return {}
	var inst: Node3D = (ResourceLoader.load(path) as PackedScene).instantiate() as Node3D
	var mi: MeshInstance3D = WuxiaRigFactory.find_first_node(inst, "MeshInstance3D") as MeshInstance3D
	var out: Dictionary = {}
	if mi != null and mi.mesh != null:
		out["mesh"] = mi.mesh
		var m: Material = mi.get_active_material(0)
		if m is BaseMaterial3D:
			out["tex"] = (m as BaseMaterial3D).albedo_texture
	inst.queue_free()
	return out


func _build_multimesh_meadow(map_data: Dictionary) -> void:
	var g_tint: Color = Color(0.88, 0.56, 0.34) if current_map_id == "sanxie" else (
		Color(0.58, 0.96, 0.72) if current_map_id == "liuzheng" else Color(0.84, 0.96, 0.72)
	)
	var configs: Array[Dictionary] = [
		{"slug": "grass_short", "count": 900, "smin": 0.22, "smax": 0.36, "tint": g_tint, "seed": 11},
		{"slug": "grass_tall", "count": 620, "smin": 0.20, "smax": 0.32, "tint": g_tint.darkened(0.08), "seed": 23},
		{"slug": "flower_1", "count": 210, "smin": 0.22, "smax": 0.36, "tint": Color(1.0, 0.98, 0.94), "seed": 37},
	]
	var keep_clear: Array[Vector2] = []
	for mdata: Variant in map_data.get("monsters", []) as Array:
		if not (mdata is Dictionary):
			continue
		for sp: Variant in ((mdata as Dictionary).get("spawns", []) as Array):
			if sp is Array and (sp as Array).size() >= 2:
				keep_clear.append(Vector2(float((sp as Array)[0]), float((sp as Array)[1])))
	var wind_shader: Shader = load(FOLIAGE_SHADER_PATH) as Shader

	for cfg: Dictionary in configs:
		var data: Dictionary = _extract_mesh_and_mat(str(cfg["slug"]))
		if data.is_empty():
			continue
		var mesh: Mesh = data["mesh"] as Mesh
		var count: int = int(cfg["count"])
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(cfg["seed"])

		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		var valid: Array[Transform3D] = []
		var tries: int = 0
		while valid.size() < count and tries < count * 5:
			tries += 1
			var x: float = rng.randf_range(-95.0, 95.0)
			var z: float = rng.randf_range(-95.0, 95.0)
			if maxf(absf(x), absf(z)) < 32.5:
				continue
			if absf(x) < 4.2 or absf(z) < 4.2:
				continue
			if bool(map_data.get("has_river", false)) and absf(x - (48.0 + sin(z * 0.045) * 6.0)) < 7.0:
				continue
			var too_close: bool = false
			var pt2: Vector2 = Vector2(x, z)
			for kc: Vector2 in keep_clear:
				if pt2.distance_squared_to(kc) < 7.84:
					too_close = true
					break
			if too_close:
				continue
			var y: float = TerrainHeight.get_height(x, z)
			var sc: float = rng.randf_range(float(cfg["smin"]), float(cfg["smax"]))
			var basis: Basis = Basis.from_euler(Vector3(0.0, rng.randf() * TAU, 0.0)).scaled(Vector3.ONE * sc)
			valid.append(Transform3D(basis, Vector3(x, y - 0.02, z)))

		mm.instance_count = valid.size()
		for i: int in range(valid.size()):
			mm.set_instance_transform(i, valid[i])

		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "MultiMesh_" + str(cfg["slug"])
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if wind_shader != null and str(cfg["slug"]).begins_with("grass"):
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = wind_shader
			sm.set_shader_parameter("tint_color", cfg["tint"] as Color)
			var tex: Texture2D = data.get("tex") as Texture2D
			if tex != null:
				sm.set_shader_parameter("albedo_tex", tex)
				sm.set_shader_parameter("use_albedo_tex", true)
			mmi.material_override = sm
		add_child(mmi)


func _build_ambient_petals(_map_data: Dictionary) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = "AmbientLeafDrift"
	p.position = Vector3(0.0, 9.5, 4.0)
	p.amount = 54
	p.lifetime = 8.5
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(28.0, 1.8, 28.0)
	p.direction = Vector3(0.7, -0.5, 0.4).normalized()
	p.spread = 35.0
	p.gravity = Vector3(0.25, -0.45, 0.12)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.angular_velocity_min = -45.0
	p.angular_velocity_max = 45.0
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.20, 0.12)
	var pm: StandardMaterial3D = StandardMaterial3D.new()
	pm.albedo_color = Color(0.98, 0.28, 0.16, 0.90) if current_map_id == "sanxie" else (
		Color(0.54, 0.96, 0.72, 0.88) if current_map_id == "liuzheng" else Color(1.0, 0.72, 0.82, 0.88)
	)
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = pm
	p.mesh = q
	add_child(p)


func _build_zone_signposts(map_data: Dictionary) -> void:
	for item: Variant in map_data.get("zone_signs", []) as Array:
		if not (item is Dictionary):
			continue
		var sd: Dictionary = item as Dictionary
		var arr: Array = sd.get("pos", [0.0, 40.0]) as Array
		var px: float = float(arr[0])
		var pz: float = float(arr[1])
		_place_glb("architecture/xuanbo_signpost", Vector3(px, 0.0, pz), 0.0, 3.1)

		var lbl: Label3D = Label3D.new()
		lbl.text = str(sd.get("text", ""))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 28
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.14, 0.07, 0.03, 0.95)
		lbl.modulate = Color(1.0, 0.94, 0.62)
		lbl.position = Vector3(px, TerrainHeight.get_height(px, pz) + 3.55, pz)
		add_child(lbl)


func _spawn_npcs(map_data: Dictionary) -> void:
	var rune_shader: Shader = load(RUNE_SHADER_PATH) as Shader
	var btex: Texture2D = load(LOTUS_TEX_PATH) as Texture2D
	for item: Variant in map_data.get("npcs", []) as Array:
		if not (item is Dictionary):
			continue
		var npc: Dictionary = item as Dictionary
		var nid: String = str(npc.get("id", ""))
		var p_arr: Array = npc.get("pos", [0.0, 0.0]) as Array
		var px: float = float(p_arr[0])
		var pz: float = float(p_arr[1])
		var robe: Color = Color.from_string(str(npc.get("robe_color", "#1d5f78")), Color.TEAL)
		var trim: Color = Color.from_string(str(npc.get("trim_color", "#f2c64d")), Color.GOLD)
		var hair: Color = Color.from_string(str(npc.get("hair_color", "#2b2420")), Color.BLACK)
		var is_master: bool = nid in ["xuanbo_master", "liuzheng_master", "sanxie_master"]
		var rig: Dictionary = WuxiaRigFactory.build_humanoid_rig(
			str(npc.get("slot", "")), robe, trim, hair, is_master, robe.darkened(0.2), 1.76
		)
		var node: Node3D = rig["root"] as Node3D
		node.name = "NPC_" + nid
		node.position = Vector3(px, TerrainHeight.get_height(px, pz), pz)
		node.rotation.y = float(npc.get("yaw", 0.0))
		node.set_meta("npc_id", nid)
		add_child(node)
		var npc_anim: AnimationPlayer = rig.get("anim_player") as AnimationPlayer
		if npc_anim != null:
			for raw_clip: String in npc_anim.get_animation_list():
				if "idle" in raw_clip.to_lower():
					npc_anim.play(raw_clip)
					npc_anim.advance(0.05)
					break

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

		var ring: MeshInstance3D = MeshInstance3D.new()
		var rm: PlaneMesh = PlaneMesh.new()
		rm.size = Vector2(2.3, 2.3)
		ring.mesh = rm
		var rmat: ShaderMaterial = ShaderMaterial.new()
		rmat.shader = rune_shader
		if btex != null:
			rmat.set_shader_parameter("rune_tex", btex)
			rmat.set_shader_parameter("use_rune_tex", true)
		rmat.set_shader_parameter("primary_color", Color(1.0, 0.84, 0.28))
		rmat.set_shader_parameter("secondary_color", Color(1.0, 0.96, 0.65))
		rmat.set_shader_parameter("progress", 0.45)
		rmat.set_shader_parameter("intensity", 1.25)
		rmat.set_shader_parameter("spin_speed", 0.45)
		ring.material_override = rmat
		ring.position = Vector3(0.0, 0.06, 0.0)
		node.add_child(ring)

		var name_lbl: Label3D = Label3D.new()
		name_lbl.text = "%s\n[%s]" % [str(npc.get("name", "")), str(npc.get("role", ""))]
		name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_lbl.font_size = 30
		name_lbl.outline_size = 8
		name_lbl.outline_modulate = Color(0.14, 0.08, 0.04, 0.95)
		name_lbl.modulate = Color(1.0, 0.92, 0.48)
		name_lbl.position = Vector3(0.0, 2.48, 0.0)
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
