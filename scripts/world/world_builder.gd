class_name WorldBuilder
extends Node3D

## Builds sunlit Xuanbo Town with real Poly Haven HDRI cloud sky, Forward+ HDR Bloom & SSAO,
## Blender East-Asian buildings/walls/corner watchtowers/signposts, CC0 Stylized Nature trees
## and rocks, 1,600+ MultiMesh wind-swaying grass/wildflowers, drifting petals, and 4 NPCs.

const TERRAIN_SHADER_PATH: String = "res://shaders/grass_terrain.gdshader"
const TOON_SHADER_PATH: String = "res://shaders/wuxia_toon.gdshader"
const FOLIAGE_SHADER_PATH: String = "res://shaders/foliage_wind.gdshader"
const FLAGSTONE_TEX_PATH: String = "res://assets/textures/tex_flagstone_xuanbo.png"
const HDRI_SKY_PATH: String = "res://assets/textures/sky_xuanbo_puresky_1k.hdr"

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
	_build_courtyard_props()
	_build_nature_props()
	_build_multimesh_meadow()
	_build_sakura_petals()
	_build_zone_signposts()
	_spawn_npcs()


func _setup_sky_and_sun() -> void:
	var is_forward: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	var sky: Sky = Sky.new()
	var hdri_tex: Texture2D = load(HDRI_SKY_PATH) as Texture2D if ResourceLoader.exists(HDRI_SKY_PATH) else null
	if hdri_tex != null:
		var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		pano.panorama = hdri_tex
		pano.energy_multiplier = 0.80 if is_forward else 0.70
		sky.sky_material = pano
	else:
		var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.14, 0.44, 0.86)
		sky_mat.sky_horizon_color = Color(0.62, 0.84, 0.96)
		sky_mat.ground_bottom_color = Color(0.24, 0.48, 0.24)
		sky_mat.ground_horizon_color = Color(0.56, 0.76, 0.68)
		sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.36 if is_forward else 0.28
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
	env.fog_light_color = Color(0.68, 0.84, 0.96)
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.42 if is_forward else 0.0
	env.fog_sky_affect = 0.16

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.18 if is_forward else 0.92
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 120.0
	sun.rotation_degrees = Vector3(-40.0, -34.0, 0.0)
	add_child(sun)


func _build_terrain_mesh() -> void:
	var half_size: float = 112.0
	var subdiv: int = 92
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
		"architecture/xuanbo_main_hall", Vector3(0.0, 0.0, -21.0), 0.0, 11.8, Vector3(14.8, 6.2, 9.8)
	)
	paifang_node = _place_glb("architecture/xuanbo_paifang", Vector3(0.0, 0.0, 29.0), 0.0, 8.4, Vector3.ZERO)
	for sx: float in [-4.5, 4.5]:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = Vector3(sx, 2.5, 29.0)
		var cs: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(2.2, 5.0, 1.4)
		cs.shape = box
		sb.add_child(cs)
		add_child(sb)

	smith_node = _place_glb("architecture/xuanbo_smith", Vector3(19.8, 0.0, 2.5), -1.42, 6.4, Vector3(8.4, 4.5, 5.8))
	inn_node = _place_glb("architecture/xuanbo_inn", Vector3(-19.8, 0.0, 2.5), 1.42, 9.2, Vector3(9.6, 5.5, 7.0))

	var forge_light: OmniLight3D = OmniLight3D.new()
	forge_light.position = Vector3(17.5, 2.4, 1.8)
	forge_light.light_color = Color(1.0, 0.56, 0.18)
	forge_light.light_energy = 2.0
	forge_light.omni_range = 10.0
	add_child(forge_light)

	var lantern_pts: Array[Vector3] = [
		Vector3(-6.2, 0.0, -9.5), Vector3(6.2, 0.0, -9.5),
		Vector3(-6.2, 0.0, 4.5), Vector3(6.2, 0.0, 4.5),
		Vector3(-6.2, 0.0, 18.0), Vector3(6.2, 0.0, 18.0),
		Vector3(-6.8, 0.0, 33.5), Vector3(6.8, 0.0, 33.5),
	]
	for pt: Vector3 in lantern_pts:
		var yaw: float = 0.0 if pt.x < 0.0 else PI
		_place_glb("architecture/xuanbo_lantern_post", pt, yaw, 3.8)
		var l: OmniLight3D = OmniLight3D.new()
		l.position = pt + Vector3(0.75 if pt.x < 0.0 else -0.75, 2.8, 0.0)
		l.light_color = Color(1.0, 0.52, 0.22)
		l.light_energy = 0.92
		l.omni_range = 6.8
		add_child(l)

	var banner_pts: Array[Vector3] = [
		Vector3(-10.5, 0.0, -14.5), Vector3(10.5, 0.0, -14.5),
		Vector3(-7.6, 0.0, 26.8), Vector3(7.6, 0.0, 26.8),
		Vector3(12.0, 0.0, 68.0), Vector3(22.5, 0.0, 68.0),
	]
	for pt: Vector3 in banner_pts:
		_place_glb("architecture/xuanbo_banner", pt, 0.0 if pt.x < 0.0 else PI, 4.8)

	_add_sign_label(Vector3(0.0, 12.9, -18.5), "泫勃派门主大殿", Color(1.0, 0.90, 0.45), 38)
	_add_sign_label(Vector3(0.0, 9.5, 29.0), "泫勃派南门", Color(1.0, 0.92, 0.55), 34)
	_add_sign_label(Vector3(19.5, 7.3, 2.5), "刀剑笑 · 神兵强化", Color(1.0, 0.70, 0.35), 30)
	_add_sign_label(Vector3(-19.5, 10.1, 2.5), "金香玉客栈", Color(1.0, 0.80, 0.86), 30)

	# Ornate central courtyard bronze compass inlay flush with flagstones
	var emblem: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 4.45
	torus.outer_radius = 4.82
	torus.rings = 40
	torus.ring_segments = 12
	emblem.mesh = torus
	var e_mat: StandardMaterial3D = StandardMaterial3D.new()
	e_mat.albedo_color = Color(0.84, 0.64, 0.24)
	e_mat.metallic = 0.78
	e_mat.roughness = 0.30
	emblem.material_override = e_mat
	emblem.position = Vector3(0.0, 0.03, 2.0)
	emblem.scale = Vector3(1.0, 0.28, 1.0)
	add_child(emblem)


func _build_town_walls() -> void:
	# Tile curved-tile courtyard wall segments seamlessly along North/East/West/split South perimeter
	var spans: Array[Dictionary] = [
		{"pos": Vector3(-24.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-16.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-8.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(0.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(8.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(16.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(24.0, 0.0, -29.2), "yaw": 0.0},
		{"pos": Vector3(-24.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(-16.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(-10.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(10.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(16.0, 0.0, 29.0), "yaw": PI},
		{"pos": Vector3(24.0, 0.0, 29.0), "yaw": PI},
	]
	for z_off: float in [-24.0, -16.0, -8.0, 0.0, 8.0, 16.0, 24.0]:
		spans.append({"pos": Vector3(-29.2, 0.0, z_off), "yaw": PI * 0.5})
		spans.append({"pos": Vector3(29.2, 0.0, z_off), "yaw": -PI * 0.5})

	for sp: Dictionary in spans:
		_place_glb("architecture/xuanbo_wall_segment", sp["pos"] as Vector3, float(sp["yaw"]), 4.1)

	# 4 corner watchtower pavilions for authentic MMORPG town skyline!
	for cx: float in [-29.2, 29.2]:
		for cz: float in [-29.2, 29.0]:
			_place_glb("architecture/xuanbo_corner_tower", Vector3(cx, 0.0, cz), 0.0, 9.2)

	# Invisible continuous physics collision boxes matching perimeter walls
	var colliders: Array[Dictionary] = [
		{"pos": Vector3(0.0, 1.8, -29.2), "size": Vector3(59.0, 3.6, 1.5)},
		{"pos": Vector3(-29.2, 1.8, 0.0), "size": Vector3(1.5, 3.6, 59.0)},
		{"pos": Vector3(29.2, 1.8, 0.0), "size": Vector3(1.5, 3.6, 59.0)},
		{"pos": Vector3(-17.8, 1.8, 29.0), "size": Vector3(23.2, 3.6, 1.5)},
		{"pos": Vector3(17.8, 1.8, 29.0), "size": Vector3(23.2, 3.6, 1.5)},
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


func _build_courtyard_props() -> void:
	# Authentic courtyard crates, barrels & glowing bandit camp bonfire
	var barrels: Array[Vector2] = [
		Vector2(15.2, -1.2), Vector2(16.1, -1.7), Vector2(-15.8, -1.0), Vector2(-15.0, -1.8), Vector2(13.8, 70.5)
	]
	for b: Vector2 in barrels:
		_place_glb("props/prop_barrel", Vector3(b.x, 0.0, b.y), b.x * 0.7, 0.96)
	var crates: Array[Vector2] = [
		Vector2(15.6, -2.5), Vector2(-16.2, -2.4), Vector2(21.4, 71.2)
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


func _load_nature_scene(name_slug: String) -> Node3D:
	var path: String = "res://assets/models/nature/%s.glb" % name_slug
	if not ResourceLoader.exists(path):
		return null
	var packed: Resource = ResourceLoader.load(path)
	if packed is PackedScene:
		var inst: Node3D = (packed as PackedScene).instantiate() as Node3D
		if inst != null:
			_enforce_cutout_double_sided(inst)
			return inst
	return null


func _enforce_cutout_double_sided(node: Node) -> void:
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
					mi.set_surface_override_material(si, dup)
	for ch: Node in node.get_children():
		_enforce_cutout_double_sided(ch)


func _build_nature_props() -> void:
	# Peach blossom trees framing Xuanbo courtyard & South Gate entrance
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
		_place_nature_instance(slug, item["p"] as Vector2, float(item["h"]), float(item["y"]))

	# Lush Stylized Nature green trees, pines & twisted ridge trees outside town
	var wild_trees: Array[Vector2] = [
		Vector2(-25.0, 39.0), Vector2(25.5, 41.0), Vector2(-27.0, 56.0), Vector2(-23.5, 72.0),
		Vector2(28.5, 57.0), Vector2(29.5, 75.0), Vector2(-3.5, 58.5), Vector2(4.8, 72.5),
		Vector2(-36.5, 44.0), Vector2(36.5, 47.0), Vector2(-38.0, 12.0), Vector2(38.0, 14.0),
		Vector2(-38.0, -14.0), Vector2(38.0, -12.0), Vector2(-28.0, -39.0), Vector2(-12.0, -42.0),
		Vector2(14.0, -41.0), Vector2(30.0, -38.0), Vector2(-35.0, 68.0), Vector2(36.0, 66.0),
		Vector2(-18.0, 84.0), Vector2(2.0, 86.0), Vector2(24.0, 86.0),
	]
	var tree_slugs: Array[String] = ["tree_green_1", "tree_green_2", "tree_pine_1", "tree_twisted_1"]
	for idx: int in range(wild_trees.size()):
		var slug: String = tree_slugs[idx % tree_slugs.size()]
		var h: float = 7.4 + fmod(float(idx) * 1.37, 3.6)
		_place_nature_instance(slug, wild_trees[idx], h, float(idx) * 1.1)

	# Sculpted boulders & cliff clusters
	var rocks: Array[Dictionary] = [
		{"p": Vector2(-19.5, 42.0), "h": 2.4, "slug": "rock_big_1"},
		{"p": Vector2(21.5, 44.0), "h": 2.2, "slug": "rock_med_1"},
		{"p": Vector2(-22.5, 62.5), "h": 3.1, "slug": "rock_big_1"},
		{"p": Vector2(25.5, 65.0), "h": 2.8, "slug": "rock_big_1"},
		{"p": Vector2(-6.5, 76.5), "h": 1.9, "slug": "rock_med_2"},
		{"p": Vector2(18.5, 81.5), "h": 2.6, "slug": "rock_big_1"},
		{"p": Vector2(-31.5, 52.0), "h": 3.4, "slug": "rock_big_1"},
		{"p": Vector2(32.5, 50.0), "h": 2.1, "slug": "rock_med_1"},
	]
	for idx: int in range(rocks.size()):
		var r: Dictionary = rocks[idx]
		_place_nature_instance(str(r["slug"]), r["p"] as Vector2, float(r["h"]), float(idx) * 0.9)

	# Flowering bushes & woodland ferns
	var bushes: Array[Vector2] = [
		Vector2(-11.0, 34.0), Vector2(11.0, 34.0), Vector2(-16.0, 39.0), Vector2(14.5, 40.5),
		Vector2(-24.0, 48.0), Vector2(24.0, 50.0), Vector2(-10.5, 61.5), Vector2(11.0, 62.0),
		Vector2(-21.5, -18.0), Vector2(21.5, -18.0), Vector2(-11.5, -19.5), Vector2(11.5, -19.5),
	]
	for idx: int in range(bushes.size()):
		var bslug: String = "bush_flower_1" if idx % 3 == 0 else ("bush_flower_2" if idx % 3 == 1 else "fern_1")
		_place_nature_instance(bslug, bushes[idx], 1.15 if bslug != "fern_1" else 0.85, float(idx) * 1.4)


func _place_nature_instance(slug: String, pos2: Vector2, target_h: float, yaw: float) -> void:
	var n: Node3D = _load_nature_scene(slug)
	if n == null:
		return
	# Normalize height using combined AABB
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


func _build_multimesh_meadow() -> void:
	var configs: Array[Dictionary] = [
		{"slug": "grass_short", "count": 760, "smin": 0.22, "smax": 0.36, "tint": Color(0.84, 0.96, 0.72), "seed": 11},
		{"slug": "grass_tall", "count": 560, "smin": 0.20, "smax": 0.32, "tint": Color(0.78, 0.92, 0.66), "seed": 23},
		{"slug": "flower_1", "count": 190, "smin": 0.22, "smax": 0.36, "tint": Color(1.0, 0.98, 0.94), "seed": 37},
		{"slug": "flower_2", "count": 170, "smin": 0.22, "smax": 0.36, "tint": Color(1.0, 0.94, 0.96), "seed": 53},
	]
	var keep_clear: Array[Vector2] = []
	for mdata: Dictionary in GameState.monsters_data:
		for sp: Variant in (mdata.get("spawns", []) as Array):
			if sp is Array and (sp as Array).size() >= 2:
				keep_clear.append(Vector2(float((sp as Array)[0]), float((sp as Array)[1])))
	for sdata: Dictionary in GameState.zone_signs:
		var sa: Array = sdata.get("pos", []) as Array
		if sa.size() >= 2:
			keep_clear.append(Vector2(float(sa[0]), float(sa[1])))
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
			var x: float = rng.randf_range(-44.0, 44.0)
			var z: float = rng.randf_range(32.5, 86.0)
			var road_x: float = sin((z - 28.0) * 0.08) * 1.6
			if absf(x - road_x) < 3.7 and z < 74.0:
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


func _build_sakura_petals() -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = "SakuraPetalDrift"
	p.position = Vector3(0.0, 9.5, 4.0)
	p.amount = 48
	p.lifetime = 8.5
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(26.0, 1.8, 28.0)
	p.direction = Vector3(0.7, -0.5, 0.4).normalized()
	p.spread = 35.0
	p.gravity = Vector3(0.25, -0.45, 0.12)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.angular_velocity_min = -45.0
	p.angular_velocity_max = 45.0
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.18, 0.11)
	var pm: StandardMaterial3D = StandardMaterial3D.new()
	pm.albedo_color = Color(1.0, 0.72, 0.82, 0.88)
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = pm
	p.mesh = q
	add_child(p)


func _build_zone_signposts() -> void:
	for item: Dictionary in GameState.zone_signs:
		var arr: Array = item.get("pos", [0.0, 40.0]) as Array
		var px: float = float(arr[0])
		var pz: float = float(arr[1])
		_place_glb("architecture/xuanbo_signpost", Vector3(px, 0.0, pz), 0.0, 3.1)

		var lbl: Label3D = Label3D.new()
		lbl.text = str(item.get("text", ""))
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 28
		lbl.outline_size = 8
		lbl.outline_modulate = Color(0.14, 0.07, 0.03, 0.95)
		lbl.modulate = Color(1.0, 0.94, 0.62)
		lbl.position = Vector3(px, TerrainHeight.get_height(px, pz) + 3.55, pz)
		add_child(lbl)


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
		rmat.shader = load("res://shaders/vfx_rune_tex.gdshader") as Shader
		var btex: Texture2D = load("res://assets/textures/vfx/vfx_lotus_array.png") as Texture2D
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
