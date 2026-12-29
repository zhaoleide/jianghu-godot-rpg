class_name SkillVfxFactory
extends Node3D

## High-impact Korean-wuxia VFX factory for all 15 class skills, Rage Burst, Level-Up,
## Enhancement Forging, click markers, and floating multi-hit damage numbers.

const SLASH_SHADER_PATH: String = "res://shaders/skill_slash_ribbon.gdshader"
const RUNE_SHADER_PATH: String = "res://shaders/skill_rune_circle.gdshader"

var _slash_shader: Shader = null
var _rune_shader: Shader = null


func _ready() -> void:
	_slash_shader = load(SLASH_SHADER_PATH) as Shader
	_rune_shader = load(RUNE_SHADER_PATH) as Shader


func spawn_skill_vfx(
	vfx_type: String,
	caster_pos: Vector3,
	target_pos: Vector3,
	forward: Vector3,
	primary: Color,
	secondary: Color
) -> void:
	var fwd: Vector3 = forward
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3(0.0, 0.0, 1.0)
	fwd = fwd.normalized()
	var yaw: float = atan2(fwd.x, fwd.z)

	match vfx_type:
		"blade_cleave":
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 3.8, 0.72, 165.0, primary, secondary, {"dur": 0.42, "tilt": 0.28}
			)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.4, 0.0), yaw + 0.15, 4.3, 0.85, 175.0, secondary, primary,
				{"dur": 0.48, "tilt": -0.35, "delay": 0.12}
			)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 28, 5.5)
		"blade_cyclone":
			_spawn_rune_circle(caster_pos, 5.4, primary, secondary, 2.0, 0.58, 2.6)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.1, 0.0), yaw, 4.2, 0.85, 330.0, primary, secondary, {"dur": 0.52, "tilt": 0.08}
			)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.55, 0.0), yaw + PI, 4.6, 0.9, 320.0, secondary, primary,
				{"dur": 0.56, "tilt": -0.1, "delay": 0.12}
			)
			_spawn_burst_particles(caster_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 42, 7.0)
		"blade_flame_aoe":
			_spawn_rune_circle(target_pos, 6.8, primary, secondary, 0.0, 1.25, 2.8)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.06, 0.0), 7.6, secondary, primary, 2.0, 0.75, 3.0)
			_spawn_pillar(target_pos, 1.8, 8.5, primary, secondary, 0.78)
			for i: int in range(6):
				var ang: float = float(i) * TAU / 6.0
				var offset: Vector3 = Vector3(cos(ang) * 3.1, 0.0, sin(ang) * 3.1)
				_spawn_pillar(target_pos + offset, 0.58, 5.2, primary, secondary, 0.65, 0.08 + float(i) * 0.05)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 55, 9.0)

		"sword_wave":
			_spawn_projectile_wave(
				caster_pos + Vector3(0.0, 1.2, 0.0), target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary
			)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.3, 0.0), yaw, 3.2, 0.65, 145.0, primary, secondary, {"dur": 0.36, "tilt": 0.18}
			)
		"sword_combo":
			var angles: Array[float] = [0.65, -0.68, 1.25, -1.15]
			for i: int in range(angles.size()):
				var delay: float = float(i) * 0.09
				_spawn_slash_arc(
					target_pos + Vector3(0.0, 1.25, 0.0),
					yaw + float(i) * 0.72,
					3.0,
					0.65,
					160.0,
					primary if i % 2 == 0 else secondary,
					Color.WHITE,
					{"dur": 0.34, "tilt": angles[i], "delay": delay}
				)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 36, 6.5)
		"sword_lotus_rain":
			_spawn_rune_circle(target_pos, 6.6, primary, secondary, 1.0, 1.45, 2.8)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 7.2, secondary, primary, 2.0, 0.72, 2.8)
			for i: int in range(8):
				var ang: float = float(i) * TAU / 8.0
				var p: Vector3 = target_pos + Vector3(cos(ang) * 2.5, 0.0, sin(ang) * 2.5)
				_spawn_falling_beam(p, 0.28, 11.5, primary, secondary, 0.45, 0.06 + float(i) * 0.065)
			_spawn_pillar(target_pos, 1.2, 10.5, secondary, primary, 0.72, 0.28)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.2, 0.0), primary, Color.WHITE, 52, 8.0)

		"spear_dragon_thrust":
			var mid: Vector3 = caster_pos.lerp(target_pos, 0.55) + Vector3(0.0, 1.2, 0.0)
			_spawn_thrust_cone(caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 7.6, 1.35, primary, secondary, 0.48)
			for i: int in range(3):
				var ring_pos: Vector3 = caster_pos.lerp(target_pos, 0.25 + float(i) * 0.30) + Vector3(0.0, 1.2, 0.0)
				_spawn_vertical_ring(ring_pos, yaw, 1.1 + float(i) * 0.45, primary, secondary, 0.42, float(i) * 0.06)
			_spawn_burst_particles(mid, primary, secondary, 30, 6.2)
		"spear_sweep":
			_spawn_rune_circle(caster_pos, 5.8, primary, secondary, 2.0, 0.55, 2.4)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 5.0, 0.78, 250.0, primary, secondary, {"dur": 0.46, "tilt": 0.05}
			)
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.5, 0.0), yaw - 0.4, 5.4, 0.65, 240.0, secondary, primary,
				{"dur": 0.48, "tilt": -0.06, "delay": 0.10}
			)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 36, 7.0)
		"spear_vortex_slam":
			_spawn_rune_circle(target_pos, 6.8, primary, secondary, 0.0, 1.35, 3.0)
			_spawn_pillar(target_pos, 2.1, 10.5, primary, secondary, 0.85)
			_spawn_slash_arc(
				target_pos + Vector3(0.0, 1.6, 0.0), yaw, 4.6, 1.0, 350.0, primary, secondary, {"dur": 0.68, "tilt": 0.15}
			)
			_spawn_slash_arc(
				target_pos + Vector3(0.0, 3.0, 0.0), yaw + 1.1, 3.8, 0.9, 340.0, secondary, primary,
				{"dur": 0.72, "tilt": -0.18, "delay": 0.08}
			)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.3, 0.0), primary, secondary, 56, 9.5)

		"bow_pierce":
			_spawn_arrow_projectile(
				caster_pos + Vector3(0.0, 1.35, 0.0), target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 0.24
			)
			_spawn_vertical_ring(target_pos + Vector3(0.0, 1.1, 0.0), yaw, 1.7, primary, secondary, 0.42, 0.16)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 24, 5.5)
		"bow_triple_fan":
			for i: int in range(-1, 2):
				var side_vec: Vector3 = Vector3(fwd.z, 0.0, -fwd.x) * float(i) * 1.65
				_spawn_arrow_projectile(
					caster_pos + Vector3(0.0, 1.35, 0.0),
					target_pos + side_vec + Vector3(0.0, 1.05, 0.0),
					primary,
					secondary,
					0.26,
					float(absi(i)) * 0.05
				)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 30, 6.2)
		"bow_arrow_rain":
			_spawn_rune_circle(target_pos, 6.8, primary, secondary, 1.0, 1.35, 2.5)
			for i: int in range(14):
				var r: float = 0.7 + randf() * 4.4
				var a: float = float(i) * 1.9 + randf() * 0.5
				var p: Vector3 = target_pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
				_spawn_falling_beam(p, 0.18, 12.0, primary, secondary, 0.38, 0.04 + float(i) * 0.045)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.05, 0.0), 7.6, secondary, primary, 2.0, 0.85, 2.6)
			_spawn_burst_particles(target_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 48, 8.2)

		"doctor_talisman":
			_spawn_talisman_projectile(
				caster_pos + Vector3(0.0, 1.3, 0.0), target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary
			)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.12, 0.0), 3.6, primary, secondary, 0.0, 0.72, 2.4)
		"doctor_heal_lotus":
			_spawn_rune_circle(caster_pos, 4.8, primary, secondary, 1.0, 1.35, 2.8)
			_spawn_pillar(caster_pos, 1.4, 6.5, primary, secondary, 0.92)
			_spawn_burst_particles(caster_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 42, 4.8)
		"doctor_bagua_thunder":
			_spawn_rune_circle(target_pos, 7.6, primary, secondary, 0.0, 1.65, 3.0)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 8.2, secondary, primary, 2.0, 0.92, 2.8)
			for i: int in range(5):
				var ang: float = float(i) * TAU / 5.0
				var offset: Vector3 = Vector3.ZERO if i == 0 else Vector3(cos(ang) * 3.1, 0.0, sin(ang) * 3.1)
				_spawn_falling_beam(target_pos + offset, 0.62, 16.0, secondary, Color.WHITE, 0.52, float(i) * 0.09)
				_spawn_burst_particles(target_pos + offset + Vector3(0.0, 1.0, 0.0), primary, secondary, 24, 6.8)
		_:
			_spawn_slash_arc(
				caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 3.2, 0.65, 160.0, primary, secondary, {"dur": 0.36, "tilt": 0.2}
			)


func spawn_rage_burst(origin: Vector3) -> void:
	_spawn_rune_circle(origin, 5.8, Color(1.0, 0.26, 0.08), Color(1.0, 0.88, 0.25), 0.0, 1.2, 3.2)
	_spawn_rune_circle(
		origin + Vector3(0.0, 0.06, 0.0), 7.2, Color(1.0, 0.72, 0.18), Color(1.0, 0.22, 0.08), 2.0, 0.75, 3.0
	)
	_spawn_pillar(origin, 1.8, 12.0, Color(1.0, 0.25, 0.08), Color(1.0, 0.88, 0.32), 0.95)
	_spawn_burst_particles(origin + Vector3(0.0, 1.2, 0.0), Color(1.0, 0.35, 0.1), Color(1.0, 0.92, 0.4), 52, 8.5)


func spawn_level_up_pillar(origin: Vector3, is_job1: bool = false) -> void:
	var c1: Color = Color(1.0, 0.82, 0.22) if is_job1 else Color(1.0, 0.88, 0.38)
	var c2: Color = Color(0.32, 0.95, 1.0) if is_job1 else Color(1.0, 1.0, 0.86)
	var radius: float = 6.8 if is_job1 else 4.8
	var height: float = 18.0 if is_job1 else 12.5
	_spawn_rune_circle(origin, radius, c1, c2, 1.0 if not is_job1 else 0.0, 2.0, 3.2)
	_spawn_pillar(origin, 2.0 if is_job1 else 1.4, height, c1, c2, 1.55 if is_job1 else 1.15)
	_spawn_burst_particles(origin + Vector3(0.0, 1.5, 0.0), c1, c2, 65 if is_job1 else 40, 7.8)


func spawn_enhance_result(origin: Vector3, enhance_level: int, success: bool) -> void:
	var c1: Color = Color(1.0, 0.35, 0.12) if enhance_level >= 10 else (
		Color(0.8, 0.35, 1.0) if enhance_level >= 8 else Color(0.2, 0.88, 1.0)
	)
	var c2: Color = Color(1.0, 0.94, 0.42)
	if not success:
		c1 = Color(0.85, 0.45, 0.35)
		c2 = Color(0.55, 0.55, 0.6)
	_spawn_rune_circle(origin, 4.4, c1, c2, 2.0, 0.9, 2.8)
	_spawn_burst_particles(origin + Vector3(0.0, 1.5, 0.0), c1, c2, 48 if success else 20, 6.5)


func spawn_click_marker(pos: Vector3) -> void:
	_spawn_rune_circle(pos + Vector3(0.0, 0.08, 0.0), 1.4, Color(0.35, 1.0, 0.72), Color(1.0, 0.94, 0.55), 2.0, 0.55, 1.8)


func spawn_floating_number(pos: Vector3, text: String, color: Color, is_crit: bool = false) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 54 if is_crit else 40
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.14, 0.05, 0.03, 0.95)
	lbl.modulate = color
	lbl.fixed_size = true
	lbl.pixel_size = 0.0021 if is_crit else 0.0016
	lbl.position = pos + Vector3(randf_range(-0.55, 0.55), 2.1 + randf_range(0.0, 0.45), randf_range(-0.35, 0.35))
	add_child(lbl)

	var target_y: float = lbl.position.y + (2.3 if is_crit else 1.65)
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	lbl.scale = Vector3.ONE * (0.45 if is_crit else 0.65)
	tw.tween_property(lbl, "scale", Vector3.ONE * (1.28 if is_crit else 1.0), 0.14).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", target_y, 0.95).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.42).set_delay(0.55)
	tw.chain().tween_callback(lbl.queue_free)


func _spawn_slash_arc(
	center: Vector3,
	yaw: float,
	radius: float,
	band_width: float,
	arc_degrees: float,
	primary: Color,
	secondary: Color,
	opts: Dictionary = {}
) -> void:
	var duration: float = float(opts.get("dur", 0.42))
	var tilt_rad: float = float(opts.get("tilt", 0.0))
	var delay: float = float(opts.get("delay", 0.0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _build_arc_ribbon_mesh(radius, band_width, arc_degrees, 24)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("progress", 0.01)
	mat.set_shader_parameter("intensity", 1.35)
	mat.set_shader_parameter("alpha_cap", 0.72)
	mi.material_override = mat
	mi.position = center
	mi.rotation = Vector3(tilt_rad, yaw, 0.0)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mi.rotate_y(0.08)
	, 0.02, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_rune_circle(
	center: Vector3,
	diameter: float,
	primary: Color,
	secondary: Color,
	pattern_mode: float,
	duration: float,
	_intensity: float = 1.15
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(diameter, diameter)
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _rune_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("pattern_mode", pattern_mode)
	mat.set_shader_parameter("progress", 0.1)
	mat.set_shader_parameter("intensity", 1.18)
	mi.material_override = mat
	mi.position = Vector3(center.x, center.y + 0.12, center.z)
	add_child(mi)

	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
	, 0.04, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_pillar(
	base_pos: Vector3,
	radius: float,
	height: float,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius * 0.62
	cyl.bottom_radius = radius * 0.85
	cyl.height = height
	cyl.radial_segments = 18
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("progress", 0.18)
	mat.set_shader_parameter("intensity", 0.68)
	mat.set_shader_parameter("alpha_cap", 0.36)
	mat.set_shader_parameter("scroll_speed", 4.6)
	mi.material_override = mat
	mi.position = base_pos + Vector3(0.0, height * 0.5, 0.0)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		var sc: float = lerpf(0.75, 1.22, v)
		mi.scale = Vector3(sc, 1.0, sc)
	, 0.08, 0.96, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_falling_beam(
	impact_pos: Vector3,
	radius: float,
	height: float,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius * 0.42
	cyl.bottom_radius = radius * 0.92
	cyl.height = height
	cyl.radial_segments = 10
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(secondary.r, secondary.g, secondary.b, 0.58)
	mi.material_override = mat
	mi.position = impact_pos + Vector3(0.0, height * 0.95, 0.0)
	mi.visible = false
	add_child(mi)

	var tw: Tween = create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		mi.visible = true
		_spawn_rune_circle(impact_pos, maxf(1.8, radius * 5.2), primary, secondary, 2.0, 0.36, 1.2)
	)
	tw.tween_property(mi, "position:y", impact_pos.y + height * 0.35, duration * 0.42)
	tw.tween_property(mat, "albedo_color:a", 0.0, duration * 0.58)
	tw.tween_callback(mi.queue_free)


func _spawn_thrust_cone(
	origin: Vector3,
	yaw: float,
	length: float,
	radius: float,
	primary: Color,
	secondary: Color,
	duration: float
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", 1.35)
	mat.set_shader_parameter("alpha_cap", 0.65)
	mat.set_shader_parameter("progress", 0.1)
	mi.material_override = mat
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	mi.position = origin + dir * (length * 0.45)
	mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
	add_child(mi)

	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
	, 0.05, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_vertical_ring(
	center: Vector3,
	yaw: float,
	radius: float,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _rune_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("pattern_mode", 2.0)
	mat.set_shader_parameter("intensity", 1.25)
	mi.material_override = mat
	mi.position = center
	mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
	, 0.06, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_projectile_wave(start_pos: Vector3, end_pos: Vector3, primary: Color, secondary: Color) -> void:
	var dir: Vector3 = end_pos - start_pos
	var yaw: float = atan2(dir.x, dir.z)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _build_arc_ribbon_mesh(2.3, 0.72, 130.0, 18)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", 1.4)
	mat.set_shader_parameter("alpha_cap", 0.72)
	mat.set_shader_parameter("progress", 0.45)
	mi.material_override = mat
	mi.position = start_pos
	mi.rotation = Vector3(0.15, yaw, 0.0)
	add_child(mi)

	var tw: Tween = create_tween()
	tw.tween_property(mi, "position", end_pos, 0.34).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3(1.55, 1.35, 1.55), 0.34)
	tw.tween_callback(mi.queue_free)


func _spawn_arrow_projectile(
	start_pos: Vector3,
	end_pos: Vector3,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var dir: Vector3 = (end_pos - start_pos).normalized()
	var yaw: float = atan2(dir.x, dir.z)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.04
	cyl.bottom_radius = 0.16
	cyl.height = 2.6
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = secondary.lerp(primary, 0.35)
	mi.material_override = mat
	mi.position = start_pos
	mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_property(mi, "position", end_pos, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_talisman_projectile(start_pos: Vector3, end_pos: Vector3, primary: Color, secondary: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.58, 0.92, 0.08)
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = primary.lerp(secondary, 0.35)
	mi.material_override = mat
	mi.position = start_pos
	add_child(mi)

	var tw: Tween = create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.position = start_pos.lerp(end_pos, t) + Vector3(0.0, sin(t * PI) * 1.1, 0.0)
		mi.rotation_degrees = Vector3(t * 720.0, t * 540.0, 0.0)
	, 0.0, 1.0, 0.32)
	tw.tween_callback(mi.queue_free)


func _spawn_burst_particles(origin: Vector3, primary: Color, secondary: Color, amount: int, speed: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.position = origin
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = amount
	p.lifetime = 0.65
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 82.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -7.5, 0.0)
	p.scale_amount_min = 0.14
	p.scale_amount_max = 0.34
	p.color = primary.lerp(secondary, 0.42)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.32, 0.32)
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.94, 0.82, 0.58),
		Color(1.0, 0.82, 0.52, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.width = 64
	gtex.height = 64
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = gtex
	quad.material = mat
	p.mesh = quad
	add_child(p)
	p.emitting = true
	var tw: Tween = create_tween()
	tw.tween_interval(1.1)
	tw.tween_callback(p.queue_free)


func _build_arc_ribbon_mesh(radius: float, band_width: float, arc_degrees: float, segs: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_arc: float = deg_to_rad(arc_degrees) * 0.5
	var r_in: float = maxf(0.15, radius - band_width * 0.5)
	var r_out: float = radius + band_width * 0.5
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-half_arc, half_arc, u0)
		var a1: float = lerpf(-half_arc, half_arc, u1)
		var p00: Vector3 = Vector3(sin(a0) * r_in, 0.0, cos(a0) * r_in)
		var p01: Vector3 = Vector3(sin(a0) * r_out, 0.0, cos(a0) * r_out)
		var p10: Vector3 = Vector3(sin(a1) * r_in, 0.0, cos(a1) * r_in)
		var p11: Vector3 = Vector3(sin(a1) * r_out, 0.0, cos(a1) * r_out)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(p01)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p11)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(p10)
	st.generate_normals()
	return st.commit()
