class_name WeaponTrail3D
extends Node3D

## Lightweight world-space ribbon trail that sweeps behind a melee weapon during attacks & skills.
## Rendered with additive HDR energy shader so blade swings produce crisp dynamic motion arcs.

const ENERGY_SHADER_PATH: String = "res://shaders/vfx_energy_mesh.gdshader"
const SLASH_MASK_PATH: String = "res://assets/textures/vfx/vfx_slash_brush.png"

var emitting: bool = false
var max_points: int = 28
var point_lifetime: float = 0.28
var primary_color: Color = Color(0.22, 0.86, 1.0)
var secondary_color: Color = Color(1.0, 0.98, 0.86)

var _base_marker: Node3D = null
var _tip_marker: Node3D = null
var _mesh_instance: MeshInstance3D = null
var _imm_mesh: ImmediateMesh = null
var _material: ShaderMaterial = null
var _samples: Array[Dictionary] = []


func _ready() -> void:
	_imm_mesh = ImmediateMesh.new()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "WeaponTrailMesh"
	_mesh_instance.top_level = true
	_mesh_instance.global_transform = Transform3D.IDENTITY
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.mesh = _imm_mesh

	_material = ShaderMaterial.new()
	_material.shader = load(ENERGY_SHADER_PATH) as Shader
	_material.set_shader_parameter("use_mask_tex", false)
	_material.set_shader_parameter("uv_scale", Vector2(1.4, 1.0))
	_material.set_shader_parameter("uv_scroll", Vector2(-3.2, 0.0))
	_material.set_shader_parameter("uv_scroll_2", Vector2(-5.4, 0.4))
	_material.set_shader_parameter("primary_color", primary_color)
	_material.set_shader_parameter("secondary_color", secondary_color)
	_material.set_shader_parameter("progress", 0.5)
	_material.set_shader_parameter("intensity", 3.6)
	_material.set_shader_parameter("edge_softness", 0.05)
	_material.set_shader_parameter("alpha_boost", 1.95)
	_mesh_instance.material_override = _material
	add_child(_mesh_instance)


func attach_to_weapon(weapon_node: Node3D) -> void:
	_cleanup_markers()
	_samples.clear()
	if weapon_node == null:
		return
	var span_y: float = 1.45
	var box_data: Dictionary = _get_local_height_range(weapon_node)
	var min_y: float = float(box_data["min_y"])
	var max_y: float = float(box_data["max_y"])
	if max_y - min_y > 0.25:
		span_y = max_y + 0.22
		min_y = maxf(0.10, min_y + 0.20)
	else:
		min_y = 0.20

	_base_marker = Node3D.new()
	_base_marker.name = "TrailBase"
	_base_marker.position = Vector3(0.0, min_y, 0.0)
	weapon_node.add_child(_base_marker)

	_tip_marker = Node3D.new()
	_tip_marker.name = "TrailTip"
	_tip_marker.position = Vector3(0.0, span_y, 0.0)
	weapon_node.add_child(_tip_marker)


func set_colors(primary: Color, secondary: Color) -> void:
	primary_color = primary
	secondary_color = secondary
	if _material != null:
		_material.set_shader_parameter("primary_color", primary)
		_material.set_shader_parameter("secondary_color", secondary)


func clear_trail() -> void:
	_samples.clear()
	if _imm_mesh != null:
		_imm_mesh.clear_surfaces()


func _process(delta: float) -> void:
	if _imm_mesh == null:
		return
	var i: int = _samples.size() - 1
	while i >= 0:
		var age: float = float(_samples[i]["age"]) + delta
		if age >= point_lifetime:
			_samples.remove_at(i)
		else:
			_samples[i]["age"] = age
		i -= 1

	if emitting and _base_marker != null and _tip_marker != null:
		if is_instance_valid(_base_marker) and is_instance_valid(_tip_marker):
			_samples.insert(0, {
				"base": _base_marker.global_position,
				"tip": _tip_marker.global_position,
				"age": 0.0,
			})
			while _samples.size() > max_points:
				_samples.pop_back()

	_rebuild_ribbon()


func _rebuild_ribbon() -> void:
	_imm_mesh.clear_surfaces()
	if _samples.size() < 2:
		return
	_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count: int = _samples.size()
	for idx: int in range(count):
		var s: Dictionary = _samples[idx]
		var u: float = float(idx) / float(maxi(1, count - 1))
		var life_t: float = 1.0 - clampf(float(s["age"]) / point_lifetime, 0.0, 1.0)
		var base_p: Vector3 = s["base"] as Vector3
		var tip_p: Vector3 = s["tip"] as Vector3
		var c: Color = Color(life_t, life_t, life_t, life_t)
		_imm_mesh.surface_set_color(c)
		_imm_mesh.surface_set_uv(Vector2(u, 0.0))
		_imm_mesh.surface_add_vertex(base_p)
		_imm_mesh.surface_set_color(c)
		_imm_mesh.surface_set_uv(Vector2(u, 1.0))
		_imm_mesh.surface_add_vertex(tip_p)
	_imm_mesh.surface_end()


func _get_local_height_range(root_node: Node3D) -> Dictionary:
	var min_y: float = 0.25
	var max_y: float = 1.25
	var found: bool = false
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var aabb: AABB = mi.get_aabb()
			var lo: float = aabb.position.y
			var hi: float = aabb.position.y + aabb.size.y
			if not found:
				min_y = lo
				max_y = hi
				found = true
			else:
				min_y = minf(min_y, lo)
				max_y = maxf(max_y, hi)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return {"min_y": min_y, "max_y": max_y}


func _cleanup_markers() -> void:
	if _base_marker != null and is_instance_valid(_base_marker):
		_base_marker.queue_free()
	if _tip_marker != null and is_instance_valid(_tip_marker):
		_tip_marker.queue_free()
	_base_marker = null
	_tip_marker = null
