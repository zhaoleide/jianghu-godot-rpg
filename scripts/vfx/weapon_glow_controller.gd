class_name WeaponGlowController
extends Node

## Manages iconic Yulgang +4/+6/+8/+10 weapon enhancement aura overlays using swirling dragon-flame
## textures, HDR Bloom peaks, razor spark particles, and dynamic weapon point light.

const GLOW_SHADER_PATH: String = "res://shaders/weapon_enhance_glow.gdshader"
const FLAME_TEX_PATH: String = "res://assets/textures/vfx/vfx_flame_swirl.png"
const SPARK_TEX_PATH: String = "res://assets/textures/vfx/vfx_spark_streak.png"

var _weapon_root: Node3D = null
var _glow_meshes: Array[MeshInstance3D] = []
var _glow_materials: Array[ShaderMaterial] = []
var _particles: CPUParticles3D = null
var _ring_particles: CPUParticles3D = null
var _light: OmniLight3D = null
var _current_level: int = 0


func attach_to_weapon(weapon_root: Node3D) -> void:
	clear()
	_weapon_root = weapon_root
	if _weapon_root == null:
		return

	var shader: Shader = load(GLOW_SHADER_PATH) as Shader
	var flame_tex: Texture2D = load(FLAME_TEX_PATH) as Texture2D
	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_meshes(_weapon_root, mesh_nodes)

	for m: MeshInstance3D in mesh_nodes:
		if m.mesh == null:
			continue
		var shell: MeshInstance3D = MeshInstance3D.new()
		shell.name = "EnhanceGlowShell"
		shell.mesh = m.mesh
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("tier", 0.0)
		if flame_tex != null:
			mat.set_shader_parameter("flame_tex", flame_tex)
			mat.set_shader_parameter("use_flame_tex", true)
		shell.material_override = mat
		m.add_child(shell)
		_glow_meshes.append(shell)
		_glow_materials.append(mat)

	# Rising sharp spark motes along weapon blade (+Y)
	_particles = CPUParticles3D.new()
	_particles.name = "EnhanceMotes"
	_particles.position = Vector3(0.0, 0.78, 0.0)
	_particles.amount = 26
	_particles.lifetime = 0.72
	_particles.preprocess = 0.35
	_particles.local_coords = false
	_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particles.emission_box_extents = Vector3(0.10, 0.56, 0.10)
	_particles.direction = Vector3(0.0, 1.0, 0.0)
	_particles.spread = 28.0
	_particles.gravity = Vector3(0.0, 1.8, 0.0)
	_particles.initial_velocity_min = 0.45
	_particles.initial_velocity_max = 1.45
	_particles.scale_amount_min = 0.08
	_particles.scale_amount_max = 0.22
	_particles.mesh = _make_spark_mesh()
	_particles.emitting = false
	_weapon_root.add_child(_particles)

	# Flame ember burst for +8 / +10 dragon-flame aura
	_ring_particles = CPUParticles3D.new()
	_ring_particles.name = "EnhanceFlameBurst"
	_ring_particles.position = Vector3(0.0, 0.92, 0.0)
	_ring_particles.amount = 20
	_ring_particles.lifetime = 0.52
	_ring_particles.preprocess = 0.25
	_ring_particles.local_coords = false
	_ring_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_ring_particles.emission_sphere_radius = 0.18
	_ring_particles.direction = Vector3(0.0, 1.0, 0.0)
	_ring_particles.spread = 52.0
	_ring_particles.gravity = Vector3(0.0, 2.6, 0.0)
	_ring_particles.initial_velocity_min = 0.65
	_ring_particles.initial_velocity_max = 1.9
	_ring_particles.scale_amount_min = 0.10
	_ring_particles.scale_amount_max = 0.28
	_ring_particles.mesh = _make_spark_mesh()
	_ring_particles.emitting = false
	_weapon_root.add_child(_ring_particles)

	_light = OmniLight3D.new()
	_light.name = "EnhanceGlowLight"
	_light.position = Vector3(0.0, 0.85, 0.0)
	_light.omni_range = 5.2
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_weapon_root.add_child(_light)

	apply_level(_current_level)


func apply_level(enhance_level: int) -> void:
	_current_level = clampi(enhance_level, 0, 10)
	var tier_int: int = 0
	var primary: Color = Color(0.3, 0.85, 1.0)
	var secondary: Color = Color(0.95, 1.0, 1.0)
	var intensity: float = 0.0
	var speed: float = 2.0
	var light_energy: float = 0.0
	var motes_on: bool = false
	var burst_on: bool = false

	if _current_level >= 10:
		tier_int = 4
		primary = Color(1.0, 0.26, 0.04)
		secondary = Color(1.0, 0.86, 0.22)
		intensity = 3.25
		speed = 3.8
		light_energy = 2.15
		motes_on = true
		burst_on = true
	elif _current_level >= 8:
		tier_int = 3
		primary = Color(0.76, 0.24, 1.0)
		secondary = Color(1.0, 0.82, 0.24)
		intensity = 2.45
		speed = 3.0
		light_energy = 1.45
		motes_on = true
		burst_on = true
	elif _current_level >= 6:
		tier_int = 2
		primary = Color(0.08, 0.82, 1.0)
		secondary = Color(0.78, 0.98, 1.0)
		intensity = 2.05
		speed = 2.3
		light_energy = 0.95
		motes_on = true
	elif _current_level >= 4:
		tier_int = 1
		primary = Color(0.55, 0.86, 1.0)
		secondary = Color(0.95, 0.98, 1.0)
		intensity = 1.15
		speed = 1.6
		light_energy = 0.45

	var inflate_val: float = 0.042 if tier_int >= 4 else (0.032 if tier_int >= 3 else 0.024)
	for mat: ShaderMaterial in _glow_materials:
		mat.set_shader_parameter("tier", float(tier_int))
		mat.set_shader_parameter("primary_color", primary)
		mat.set_shader_parameter("secondary_color", secondary)
		mat.set_shader_parameter("glow_intensity", intensity)
		mat.set_shader_parameter("inflate", inflate_val)
		mat.set_shader_parameter("scroll_speed", speed)

	if _particles != null:
		_particles.emitting = motes_on
		_particles.color = secondary.lerp(primary, 0.35)
		_particles.amount = 34 if tier_int >= 4 else (24 if tier_int >= 3 else 18)
	if _ring_particles != null:
		_ring_particles.emitting = burst_on
		_ring_particles.color = primary.lerp(secondary, 0.42)
	if _light != null:
		_light.light_color = primary.lerp(secondary, 0.42)
		_light.light_energy = light_energy
		_light.omni_range = 6.2 if tier_int >= 4 else 4.5


func get_active_tier() -> int:
	if _current_level >= 10:
		return 4
	if _current_level >= 8:
		return 3
	if _current_level >= 6:
		return 2
	if _current_level >= 4:
		return 1
	return 0


func clear() -> void:
	for s: MeshInstance3D in _glow_meshes:
		if is_instance_valid(s):
			s.queue_free()
	_glow_meshes.clear()
	_glow_materials.clear()
	if _particles != null and is_instance_valid(_particles):
		_particles.queue_free()
	_particles = null
	if _ring_particles != null and is_instance_valid(_ring_particles):
		_ring_particles.queue_free()
	_ring_particles = null
	if _light != null and is_instance_valid(_light):
		_light.queue_free()
	_light = null
	_weapon_root = null


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, out)


func _make_spark_mesh() -> QuadMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var spark_tex: Texture2D = load(SPARK_TEX_PATH) as Texture2D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	if spark_tex != null:
		mat.albedo_texture = spark_tex
	q.material = mat
	return q
