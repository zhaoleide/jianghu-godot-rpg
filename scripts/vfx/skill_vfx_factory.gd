class_name SkillVfxFactory
extends Node3D

## Commercial-grade Korean-wuxia VFX factory using 7 sculpted Blender 3D VFX meshes
## and 6 hand-painted HDR additive masks (zero raw cylinder pipes or blurry dot sprites!).

const ENERGY_SHADER_PATH: String = "res://shaders/vfx_energy_mesh.gdshader"
const RUNE_SHADER_PATH: String = "res://shaders/vfx_rune_tex.gdshader"

const TEX_SLASH: String = "res://assets/textures/vfx/vfx_slash_brush.png"
const TEX_FLAME: String = "res://assets/textures/vfx/vfx_flame_swirl.png"
const TEX_BAGUA: String = "res://assets/textures/vfx/vfx_bagua_array.png"
const TEX_LOTUS: String = "res://assets/textures/vfx/vfx_lotus_array.png"
const TEX_CRACKS: String = "res://assets/textures/vfx/vfx_ground_cracks.png"
const TEX_SPARK: String = "res://assets/textures/vfx/vfx_spark_streak.png"

var _energy_shader: Shader = null
var _rune_shader: Shader = null
var _tex_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}


func _ready() -> void:
	_energy_shader = load(ENERGY_SHADER_PATH) as Shader
	_rune_shader = load(RUNE_SHADER_PATH) as Shader
	for key_path: Array in [
		["slash", TEX_SLASH], ["flame", TEX_FLAME], ["bagua", TEX_BAGUA],
		["lotus", TEX_LOTUS], ["cracks", TEX_CRACKS], ["spark", TEX_SPARK],
	]:
		var t: Texture2D = load(str(key_path[1])) as Texture2D
		if t != null:
			_tex_cache[str(key_path[0])] = t
	for mname: String in [
		"vfx_slash_crescent", "vfx_vortex_helix", "vfx_spirit_sword",
		"vfx_lightning_bolt", "vfx_shockwave_dome", "vfx_arrow_streak", "vfx_talisman_scroll",
	]:
		var m: Mesh = _extract_first_mesh("res://assets/models/vfx/%s.glb" % mname)
		if m != null:
			_mesh_cache[mname] = m


func _extract_first_mesh(res_path: String) -> Mesh:
	if not ResourceLoader.exists(res_path):
		return null
	var packed: Resource = ResourceLoader.load(res_path)
	if not (packed is PackedScene):
		return null
	var inst: Node = (packed as PackedScene).instantiate()
	var mi: MeshInstance3D = WuxiaRigFactory.find_first_node(inst, "MeshInstance3D") as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi != null else null
	inst.free()
	return mesh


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
			_spawn_crescent(caster_pos + Vector3(0.0, 1.25, 0.0), yaw, 1.65, primary, secondary, {"tilt": 0.25})
			_spawn_crescent(
				caster_pos + Vector3(0.0, 1.48, 0.0), yaw + 0.18, 1.92, secondary, primary,
				{"tilt": -0.32, "delay": 0.10, "dur": 0.44}
			)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.05, 0.0), primary, secondary, 24, 6.2)
		"blade_cyclone":
			_spawn_rune_circle(caster_pos, 6.4, "bagua", primary, secondary, 0.72, 2.2)
			_spawn_vortex_helix(caster_pos, 1.15, 0.82, primary, secondary, 0.72)
			_spawn_crescent(caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 1.95, primary, secondary, {"dur": 0.52})
			_spawn_crescent(
				caster_pos + Vector3(0.0, 1.65, 0.0), yaw + PI, 2.15, secondary, primary, {"delay": 0.10, "dur": 0.54}
			)
			_spawn_spark_burst(caster_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 36, 7.8)
		"blade_flame_aoe":
			_spawn_rune_circle(target_pos, 8.8, "cracks", Color(1.0, 0.42, 0.08), Color(1.0, 0.90, 0.35), 1.55, 3.1)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.06, 0.0), 7.8, "bagua", primary, secondary, 1.35, 2.4)
			_spawn_vortex_helix(target_pos, 1.45, 1.18, primary, secondary, 1.05)
			_spawn_shockwave_dome(target_pos, 2.65, primary, secondary, 0.62)
			_spawn_crescent(target_pos + Vector3(0.0, 1.45, 0.0), yaw, 2.45, primary, secondary, {"tilt": 0.16, "dur": 0.58})
			_spawn_crescent(
				target_pos + Vector3(0.0, 2.05, 0.0), yaw + 2.0, 2.15, secondary, primary,
				{"tilt": -0.22, "delay": 0.08, "dur": 0.62}
			)
			_spawn_flash_light(target_pos + Vector3(0.0, 2.0, 0.0), Color(1.0, 0.45, 0.12), 5.2, 11.5, 0.55)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.1, 0.0), primary, Color(1.0, 0.92, 0.42), 52, 9.5)

		"sword_wave":
			_spawn_crescent_projectile(
				caster_pos + Vector3(0.0, 1.25, 0.0), target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary
			)
			_spawn_crescent(caster_pos + Vector3(0.0, 1.3, 0.0), yaw, 1.35, primary, secondary, {"dur": 0.34})
		"sword_combo":
			var tilts: Array[float] = [0.62, -0.68, 1.18, -1.08]
			for i: int in range(tilts.size()):
				_spawn_crescent(
					target_pos + Vector3(0.0, 1.28, 0.0), yaw + float(i) * 0.78, 1.42,
					primary if i % 2 == 0 else secondary, Color.WHITE,
					{"tilt": tilts[i], "delay": float(i) * 0.08, "dur": 0.36}
				)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 34, 7.2)
		"sword_lotus_rain":
			_spawn_rune_circle(target_pos, 8.6, "lotus", primary, secondary, 1.65, 2.85)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 5.4, "lotus", secondary, primary, 1.45, 2.2)
			_spawn_shockwave_dome(target_pos, 2.15, primary, Color.WHITE, 0.58, 0.14)
			for i: int in range(14):
				var ang: float = float(i) * TAU / 14.0 + (0.12 if i % 2 == 1 else -0.06)
				var rad: float = 1.45 + float(i % 3) * 1.12
				var land_p: Vector3 = target_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
				_spawn_spirit_sword_strike(land_p, 1.05 + float(i % 2) * 0.25, primary, secondary, 0.02 + float(i) * 0.022)
			_spawn_spirit_sword_strike(target_pos, 2.15, secondary, Color.WHITE, 0.06)
			_spawn_flash_light(target_pos + Vector3(0.0, 2.2, 0.0), primary, 4.5, 11.0, 0.60)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.1, 0.0), primary, Color.WHITE, 48, 8.5)

		"spear_dragon_thrust":
			var mid: Vector3 = caster_pos.lerp(target_pos, 0.55) + Vector3(0.0, 1.2, 0.0)
			_spawn_vortex_helix_oriented(caster_pos + Vector3(0.0, 1.25, 0.0), yaw, primary, secondary, 0.52)
			_spawn_shockwave_dome(mid, 1.35, primary, secondary, 0.42)
			_spawn_spark_burst(mid, primary, secondary, 30, 6.8)
		"spear_sweep":
			_spawn_rune_circle(caster_pos, 6.8, "bagua", primary, secondary, 0.85, 2.1)
			_spawn_crescent(caster_pos + Vector3(0.0, 1.25, 0.0), yaw, 2.25, primary, secondary, {"dur": 0.46})
			_spawn_crescent(
				caster_pos + Vector3(0.0, 1.55, 0.0), yaw - 0.55, 2.45, secondary, primary,
				{"delay": 0.08, "dur": 0.48}
			)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 34, 7.6)
		"spear_vortex_slam":
			_spawn_rune_circle(target_pos, 8.4, "cracks", primary, secondary, 1.55, 2.9)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.06, 0.0), 7.6, "bagua", secondary, primary, 1.35, 2.3)
			_spawn_vortex_helix(target_pos, 1.35, 1.48, primary, secondary, 1.05)
			_spawn_shockwave_dome(target_pos, 2.75, primary, secondary, 0.65)
			_spawn_crescent(target_pos + Vector3(0.0, 1.85, 0.0), yaw, 2.25, primary, secondary, {"dur": 0.62})
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 52, 9.6)

		"bow_pierce":
			_spawn_arrow_streak(
				caster_pos + Vector3(0.0, 1.35, 0.0), target_pos + Vector3(0.0, 1.05, 0.0), primary, secondary, 0.22
			)
			_spawn_shockwave_dome(target_pos + Vector3(0.0, 1.0, 0.0), 1.05, primary, secondary, 0.36, 0.14)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.05, 0.0), primary, secondary, 24, 6.2)
		"bow_triple_fan":
			for i: int in range(-1, 2):
				var side_vec: Vector3 = Vector3(fwd.z, 0.0, -fwd.x) * float(i) * 1.65
				_spawn_arrow_streak(
					caster_pos + Vector3(0.0, 1.35, 0.0), target_pos + side_vec + Vector3(0.0, 1.05, 0.0),
					primary, secondary, 0.24, float(absi(i)) * 0.05
				)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.05, 0.0), primary, secondary, 30, 6.8)
		"bow_arrow_rain":
			_spawn_rune_circle(target_pos, 8.2, "lotus", primary, secondary, 1.5, 2.4)
			for i: int in range(16):
				var r: float = 0.6 + fmod(float(i) * 1.37, 3.8)
				var a: float = float(i) * 1.85
				var p: Vector3 = target_pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
				_spawn_arrow_rain_drop(p, primary, secondary, 0.04 + float(i) * 0.04)
			_spawn_shockwave_dome(target_pos, 2.05, primary, secondary, 0.55, 0.20)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 44, 8.2)

		"doctor_talisman":
			_spawn_talisman_projectile(
				caster_pos + Vector3(0.0, 1.35, 0.0), target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary
			)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.1, 0.0), 4.2, "bagua", primary, secondary, 0.92, 2.2)
		"doctor_heal_lotus":
			_spawn_rune_circle(caster_pos, 5.8, "lotus", primary, secondary, 1.45, 2.6)
			_spawn_vortex_helix(caster_pos, 0.85, 0.85, primary, secondary, 1.05)
			_spawn_spark_burst(caster_pos + Vector3(0.0, 1.0, 0.0), primary, secondary, 38, 4.8)
		"doctor_bagua_thunder":
			_spawn_rune_circle(target_pos, 9.2, "bagua", primary, secondary, 1.85, 3.0)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 7.2, "cracks", secondary, primary, 1.45, 2.2)
			_spawn_shockwave_dome(target_pos, 2.5, secondary, Color.WHITE, 0.58, 0.08)
			for i: int in range(5):
				var ang: float = float(i) * TAU / 5.0
				var offset: Vector3 = Vector3.ZERO if i == 0 else Vector3(cos(ang) * 3.05, 0.0, sin(ang) * 3.05)
				_spawn_lightning_strike(
					target_pos + offset, 1.18 if i == 0 else 0.92, secondary, Color.WHITE, float(i) * 0.075
				)
				_spawn_spark_burst(target_pos + offset + Vector3(0.0, 1.0, 0.0), primary, Color.WHITE, 22, 7.6)
			_spawn_flash_light(target_pos + Vector3(0.0, 3.2, 0.0), Color(0.55, 0.92, 1.0), 6.0, 14.0, 0.52)
		"job2_righteous_blade":
			_spawn_rune_circle(target_pos, 10.2, "bagua", primary, secondary, 1.9, 3.3)
			_spawn_rune_circle(
				target_pos + Vector3(0.0, 0.08, 0.0), 8.8, "cracks", Color(1.0, 0.72, 0.16), Color.WHITE, 1.6, 2.8
			)
			_spawn_vortex_helix(target_pos, 1.75, 1.45, primary, secondary, 1.25)
			_spawn_vortex_helix(target_pos, 1.15, 1.85, secondary, Color.WHITE, 1.15, 0.08)
			_spawn_shockwave_dome(target_pos, 3.1, primary, secondary, 0.72)
			for i: int in range(3):
				_spawn_crescent(
					target_pos + Vector3(0.0, 1.2 + float(i) * 0.6, 0.0), yaw + float(i) * 1.1, 2.8,
					primary if i % 2 == 0 else secondary, Color.WHITE,
					{"tilt": 0.22 - float(i) * 0.24, "delay": float(i) * 0.06, "dur": 0.62}
				)
			_spawn_flash_light(target_pos + Vector3(0.0, 2.8, 0.0), primary, 6.2, 14.0, 0.65)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, Color.WHITE, 64, 10.5)
		"job2_evil_blade":
			_spawn_rune_circle(target_pos, 10.6, "bagua", primary, secondary, 1.95, 3.5)
			_spawn_rune_circle(
				target_pos + Vector3(0.0, 0.08, 0.0), 9.2, "cracks", primary, Color(1.0, 0.35, 0.55), 1.65, 3.0
			)
			_spawn_vortex_helix(target_pos, 1.85, 1.55, primary, secondary, 1.28)
			_spawn_vortex_helix(target_pos, 1.25, 1.92, secondary, primary, 1.18, 0.08)
			_spawn_shockwave_dome(target_pos, 3.25, primary, secondary, 0.74)
			for i: int in range(4):
				_spawn_crescent(
					target_pos + Vector3(0.0, 1.1 + float(i) * 0.52, 0.0), yaw + float(i) * 1.45, 2.95,
					primary if i % 2 == 0 else secondary, Color(1.0, 0.75, 0.90),
					{"tilt": -0.35 + float(i) * 0.24, "delay": float(i) * 0.05, "dur": 0.62}
				)
			_spawn_flash_light(target_pos + Vector3(0.0, 2.8, 0.0), primary, 6.4, 14.0, 0.65)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 68, 11.0)
		"job2_righteous_sword", "job2_evil_sword":
			var is_evil_s: bool = vfx_type == "job2_evil_sword"
			_spawn_rune_circle(target_pos, 10.4, "bagua" if is_evil_s else "lotus", primary, secondary, 1.95, 3.3)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 6.8, "lotus", secondary, primary, 1.75, 2.6)
			_spawn_vortex_helix(target_pos, 1.4, 1.65, primary, secondary, 1.15)
			_spawn_shockwave_dome(target_pos, 2.8, primary, secondary, 0.65, 0.08)
			for i: int in range(18):
				var ang_s: float = float(i) * TAU / 18.0
				var rad_s: float = 1.3 + float(i % 3) * 1.35
				var lp_s: Vector3 = target_pos + Vector3(cos(ang_s) * rad_s, 0.0, sin(ang_s) * rad_s)
				_spawn_spirit_sword_strike(lp_s, 1.2 + float(i % 2) * 0.3, primary, secondary, 0.02 + float(i) * 0.018)
			_spawn_spirit_sword_strike(target_pos, 2.55, secondary, Color.WHITE, 0.04)
			_spawn_flash_light(target_pos + Vector3(0.0, 2.8, 0.0), primary, 5.8, 14.0, 0.65)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 64, 10.0)
		"job2_righteous_spear", "job2_evil_spear":
			_spawn_rune_circle(target_pos, 10.2, "cracks", primary, secondary, 1.85, 3.3)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 8.8, "bagua", secondary, primary, 1.65, 2.8)
			_spawn_vortex_helix(target_pos, 1.65, 1.85, primary, secondary, 1.25)
			_spawn_vortex_helix(target_pos, 1.05, 2.15, secondary, Color.WHITE, 1.15, 0.10)
			_spawn_shockwave_dome(target_pos, 3.2, primary, secondary, 0.72)
			for i: int in range(3):
				var ang_p: float = float(i) * TAU / 3.0
				var sp_pos: Vector3 = target_pos + Vector3(cos(ang_p) * 2.6, 0.0, sin(ang_p) * 2.6)
				_spawn_lightning_strike(sp_pos, 1.05, secondary, primary, 0.04 + float(i) * 0.06)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.3, 0.0), primary, secondary, 62, 10.6)
		"job2_righteous_bow", "job2_evil_bow":
			_spawn_rune_circle(target_pos, 10.0, "lotus", primary, secondary, 1.85, 3.1)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 8.4, "cracks", secondary, primary, 1.55, 2.4)
			for i: int in range(22):
				var rb: float = 0.5 + fmod(float(i) * 1.43, 4.4)
				var ab: float = float(i) * 1.68
				var bp: Vector3 = target_pos + Vector3(cos(ab) * rb, 0.0, sin(ab) * rb)
				_spawn_arrow_rain_drop(bp, primary, secondary, 0.02 + float(i) * 0.025)
			_spawn_lightning_strike(target_pos, 1.25, secondary, Color.WHITE, 0.08)
			_spawn_shockwave_dome(target_pos, 2.7, primary, secondary, 0.65, 0.12)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.1, 0.0), primary, secondary, 58, 9.6)
		"job2_righteous_doctor", "job2_evil_doctor":
			_spawn_rune_circle(target_pos, 10.8, "bagua", primary, secondary, 2.0, 3.4)
			_spawn_rune_circle(target_pos + Vector3(0.0, 0.08, 0.0), 8.6, "cracks", secondary, primary, 1.7, 2.7)
			_spawn_vortex_helix(target_pos, 1.35, 1.65, primary, secondary, 1.25)
			_spawn_shockwave_dome(target_pos, 2.95, secondary, Color.WHITE, 0.68, 0.06)
			for i: int in range(7):
				var ang_d: float = float(i) * TAU / 7.0
				var off_d: Vector3 = Vector3.ZERO if i == 0 else Vector3(cos(ang_d) * 3.4, 0.0, sin(ang_d) * 3.4)
				_spawn_lightning_strike(target_pos + off_d, 1.32 if i == 0 else 1.0, secondary, primary, float(i) * 0.05)
			_spawn_flash_light(target_pos + Vector3(0.0, 3.4, 0.0), secondary, 6.8, 15.0, 0.62)
			_spawn_spark_burst(target_pos + Vector3(0.0, 1.2, 0.0), primary, secondary, 64, 9.2)
		_:
			_spawn_crescent(caster_pos + Vector3(0.0, 1.2, 0.0), yaw, 1.45, primary, secondary, {"dur": 0.36})


func spawn_job2_ascension(origin: Vector3, faction_id: String) -> void:
	var is_evil: bool = faction_id == "evil"
	var c1: Color = Color(0.95, 0.12, 0.32) if is_evil else Color(1.0, 0.86, 0.22)
	var c2: Color = Color(0.68, 0.20, 1.0) if is_evil else Color(0.24, 0.96, 1.0)
	_spawn_rune_circle(origin, 10.2, "bagua", c1, c2, 2.3, 3.5)
	_spawn_rune_circle(origin + Vector3(0.0, 0.08, 0.0), 7.2, "lotus", c2, Color.WHITE, 2.1, 2.8)
	_spawn_vortex_helix(origin, 1.55, 1.95, c1, c2, 1.85)
	_spawn_vortex_helix(origin, 1.02, 2.25, c2, Color.WHITE, 1.72, 0.12)
	_spawn_shockwave_dome(origin, 3.1, c1, c2, 0.85)
	_spawn_flash_light(origin + Vector3(0.0, 3.0, 0.0), c1, 6.4, 15.0, 0.95)
	_spawn_spark_burst(origin + Vector3(0.0, 1.5, 0.0), c1, c2, 72, 9.5)


func spawn_passive_proc(origin: Vector3, proc_type: String) -> void:
	if proc_type == "guard":
		_spawn_shockwave_dome(origin + Vector3(0.0, 0.9, 0.0), 1.35, Color(0.28, 0.92, 1.0), Color.WHITE, 0.45)
	elif proc_type == "reflect":
		_spawn_shockwave_dome(origin + Vector3(0.0, 0.9, 0.0), 1.75, Color(1.0, 0.28, 0.12), Color(1.0, 0.88, 0.32), 0.48)
		_spawn_spark_burst(origin + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.35, 0.12), Color(1.0, 0.92, 0.42), 28, 7.4)


func spawn_rage_burst(origin: Vector3) -> void:
	_spawn_rune_circle(origin, 7.2, "bagua", Color(1.0, 0.28, 0.06), Color(1.0, 0.90, 0.25), 1.45, 3.0)
	_spawn_vortex_helix(origin, 1.12, 1.35, Color(1.0, 0.26, 0.06), Color(1.0, 0.90, 0.25), 1.15)
	_spawn_shockwave_dome(origin, 2.15, Color(1.0, 0.35, 0.08), Color(1.0, 0.94, 0.45), 0.58)
	_spawn_flash_light(origin + Vector3(0.0, 2.0, 0.0), Color(1.0, 0.42, 0.12), 4.5, 10.5, 0.55)
	_spawn_spark_burst(origin + Vector3(0.0, 1.1, 0.0), Color(1.0, 0.35, 0.08), Color(1.0, 0.94, 0.45), 48, 8.2)


func spawn_level_up_pillar(origin: Vector3, is_job1: bool = false) -> void:
	var c1: Color = Color(1.0, 0.80, 0.18) if is_job1 else Color(1.0, 0.88, 0.36)
	var c2: Color = Color(0.28, 0.94, 1.0) if is_job1 else Color(1.0, 1.0, 0.86)
	_spawn_rune_circle(origin, 8.4 if is_job1 else 6.0, "bagua", c1, c2, 2.0, 3.1)
	_spawn_vortex_helix(origin, 1.25 if is_job1 else 0.95, 1.65 if is_job1 else 1.25, c1, c2, 1.55)
	_spawn_vortex_helix(origin, 0.85 if is_job1 else 0.65, 1.95 if is_job1 else 1.45, c2, Color.WHITE, 1.45, 0.12)
	_spawn_shockwave_dome(origin, 2.4 if is_job1 else 1.6, c1, c2, 0.72)
	_spawn_flash_light(origin + Vector3(0.0, 2.8, 0.0), c1, 5.0, 12.0, 0.85)
	_spawn_spark_burst(origin + Vector3(0.0, 1.4, 0.0), c1, c2, 58 if is_job1 else 36, 7.8)


func spawn_enhance_result(origin: Vector3, enhance_level: int, success: bool) -> void:
	var c1: Color = Color(1.0, 0.30, 0.08) if enhance_level >= 10 else (
		Color(0.80, 0.28, 1.0) if enhance_level >= 8 else Color(0.18, 0.88, 1.0)
	)
	var c2: Color = Color(1.0, 0.94, 0.42)
	if not success:
		c1 = Color(0.85, 0.45, 0.35)
		c2 = Color(0.55, 0.55, 0.6)
	_spawn_rune_circle(origin, 4.8, "lotus", c1, c2, 0.95, 2.6)
	_spawn_vortex_helix(origin, 0.68, 0.78, c1, c2, 0.78)
	_spawn_spark_burst(origin + Vector3(0.0, 1.3, 0.0), c1, c2, 42 if success else 18, 6.2)


func spawn_click_marker(pos: Vector3) -> void:
	_spawn_rune_circle(
		pos + Vector3(0.0, 0.08, 0.0), 1.5, "lotus", Color(0.32, 1.0, 0.72), Color(1.0, 0.94, 0.55), 0.52, 1.8
	)


func spawn_floating_number(
	pos: Vector3,
	text: String,
	color: Color,
	is_crit: bool = false,
	hit_index: int = 0
) -> void:
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 32 if is_crit else 24
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.12, 0.04, 0.02, 0.95)
	lbl.modulate = color
	lbl.fixed_size = true
	lbl.pixel_size = 0.00086 if is_crit else 0.00066
	var fan_side: float = -1.0 if hit_index % 2 == 1 else 1.0
	var fan_mag: float = 0.45 + float((hit_index + 1) / 2) * 0.52
	var start_x: float = 0.0 if hit_index == 0 else fan_side * fan_mag
	lbl.position = pos + Vector3(start_x, 2.1 + float(hit_index) * 0.28, randf_range(-0.25, 0.25))
	add_child(lbl)

	var target_y: float = lbl.position.y + (1.75 if is_crit else 1.25)
	var tw: Tween = lbl.create_tween()
	tw.set_parallel(true)
	lbl.scale = Vector3.ONE * (0.55 if is_crit else 0.72)
	tw.tween_property(lbl, "scale", Vector3.ONE * (1.16 if is_crit else 1.0), 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", target_y, 0.88).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.36).set_delay(0.50)
	tw.chain().tween_callback(lbl.queue_free)


func _make_energy_mat(
	tex_key: String,
	primary: Color,
	secondary: Color,
	intensity: float = 2.6,
	scroll_1: Vector2 = Vector2(1.4, 0.0),
	fresnel_p: float = 0.0
) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _energy_shader
	var t: Texture2D = _tex_cache.get(tex_key) as Texture2D
	if t != null:
		mat.set_shader_parameter("mask_tex", t)
		mat.set_shader_parameter("use_mask_tex", true)
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("uv_scroll", scroll_1)
	mat.set_shader_parameter("uv_scroll_2", -scroll_1 * 0.72)
	mat.set_shader_parameter("fresnel_power", fresnel_p)
	mat.set_shader_parameter("progress", 0.38)
	return mat


func _spawn_crescent(
	center: Vector3,
	yaw: float,
	scale_val: float,
	primary: Color,
	secondary: Color,
	opts: Dictionary = {}
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_slash_crescent") as Mesh
	if mesh == null:
		return
	var dur: float = float(opts.get("dur", 0.44))
	var tilt: float = float(opts.get("tilt", 0.0))
	var delay: float = float(opts.get("delay", 0.0))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("slash", primary, secondary, 2.85, Vector2(-1.6, 0.0))
	mi.material_override = mat
	mi.position = center
	mi.rotation = Vector3(tilt, yaw, 0.0)
	mi.scale = Vector3.ONE * scale_val * 0.78
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mat.set_shader_parameter("dissolve_amount", maxf(0.0, (v - 0.55) * 2.0))
		mi.rotate_y(0.075)
		mi.scale = Vector3.ONE * lerpf(scale_val * 0.78, scale_val * 1.18, v)
	, 0.12, 0.98, dur)
	tw.tween_callback(mi.queue_free)


func _spawn_crescent_projectile(start_pos: Vector3, end_pos: Vector3, primary: Color, secondary: Color) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_slash_crescent") as Mesh
	if mesh == null:
		return
	var dir: Vector3 = end_pos - start_pos
	var yaw: float = atan2(dir.x, dir.z)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _make_energy_mat("slash", primary, secondary, 3.0, Vector2(-2.2, 0.0))
	mi.position = start_pos
	mi.rotation = Vector3(0.12, yaw, 0.0)
	add_child(mi)

	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "position", end_pos, 0.32).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * 1.55, 0.32)
	tw.tween_callback(mi.queue_free)


func _spawn_vortex_helix(
	base_pos: Vector3,
	width_scale: float,
	height_scale: float,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_vortex_helix") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("flame", primary, secondary, 2.75, Vector2(0.4, -2.2))
	mat.set_shader_parameter("edge_softness", 0.12)
	mi.material_override = mat
	mi.position = base_pos
	mi.scale = Vector3(width_scale, height_scale, width_scale)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mat.set_shader_parameter("dissolve_amount", maxf(0.0, (v - 0.58) * 2.1))
		mi.rotate_y(0.12)
		var sc_w: float = lerpf(width_scale * 0.78, width_scale * 1.24, v)
		mi.scale = Vector3(sc_w, height_scale * lerpf(0.75, 1.15, v), sc_w)
	, 0.16, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_vortex_helix_oriented(
	origin: Vector3,
	yaw: float,
	primary: Color,
	secondary: Color,
	duration: float
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_vortex_helix") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("flame", primary, secondary, 2.9, Vector2(0.4, -3.2))
	mi.material_override = mat
	mi.position = origin
	mi.rotation = Vector3(PI * 0.5, yaw, 0.0)
	mi.scale = Vector3(0.48, 1.25, 0.48)
	add_child(mi)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mi.rotate_object_local(Vector3.UP, 0.18)
	, 0.18, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_spirit_sword_strike(
	land_pos: Vector3,
	scale_val: float,
	primary: Color,
	secondary: Color,
	delay: float
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_spirit_sword") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("slash", primary, secondary, 3.8, Vector2(0.0, 1.8), 1.2)
	mat.set_shader_parameter("edge_softness", 0.04)
	mat.set_shader_parameter("alpha_boost", 1.85)
	mat.set_shader_parameter("progress", 0.5)
	mi.material_override = mat
	mi.position = land_pos + Vector3(randf_range(-0.35, 0.35), 5.4, randf_range(-0.35, 0.35))
	mi.rotation_degrees = Vector3(randf_range(-12.0, 12.0), randf_range(0.0, 360.0), randf_range(-12.0, 12.0))
	mi.scale = Vector3.ONE * (scale_val * 1.55)
	mi.visible = false
	add_child(mi)

	var tw: Tween = mi.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_property(mi, "position", land_pos + Vector3(0.0, 0.15, 0.0), 0.14).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		_spawn_rune_circle(land_pos, 1.8 * scale_val, "lotus", primary, secondary, 0.34, 2.0)
	)
	tw.tween_interval(0.45)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
	, 0.5, 0.99, 0.35)
	tw.tween_callback(mi.queue_free)


func _spawn_lightning_strike(
	land_pos: Vector3,
	scale_val: float,
	primary: Color,
	secondary: Color,
	delay: float
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_lightning_bolt") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("flame", primary, secondary, 4.6, Vector2(0.0, -4.5), 0.8)
	mat.set_shader_parameter("edge_softness", 0.03)
	mat.set_shader_parameter("alpha_boost", 1.75)
	mat.set_shader_parameter("progress", 0.45)
	mi.material_override = mat
	mi.position = land_pos
	mi.rotation.y = randf() * TAU
	var w_sc: float = scale_val * 1.65
	mi.scale = Vector3(w_sc, 1.32 * scale_val, w_sc)
	mi.visible = false
	add_child(mi)

	var tw: Tween = mi.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		mi.visible = true
		_spawn_rune_circle(land_pos, 3.2 * scale_val, "cracks", Color(0.35, 0.92, 1.0), Color.WHITE, 0.68, 2.5)
	)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mi.scale.x = w_sc * lerpf(1.18, 0.45, v)
		mi.scale.z = mi.scale.x
	, 0.34, 0.99, 0.48)
	tw.tween_callback(mi.queue_free)


func _spawn_shockwave_dome(
	center: Vector3,
	scale_val: float,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_shockwave_dome") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("flame", primary, secondary, 2.5, Vector2(0.8, 1.4), 2.2)
	mi.material_override = mat
	mi.position = center
	mi.scale = Vector3.ONE * (scale_val * 0.25)
	mi.visible = delay <= 0.0
	add_child(mi)

	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
		mi.scale = Vector3.ONE * lerpf(scale_val * 0.28, scale_val * 1.25, ease(v, 0.45))
	, 0.14, 0.98, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_arrow_streak(
	start_pos: Vector3,
	end_pos: Vector3,
	primary: Color,
	secondary: Color,
	duration: float,
	delay: float = 0.0
) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_arrow_streak") as Mesh
	if mesh == null:
		return
	var dir: Vector3 = (end_pos - start_pos).normalized()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("slash", primary, secondary, 3.0, Vector2(0.0, -2.5))
	mat.set_shader_parameter("edge_softness", 0.05)
	mi.material_override = mat
	mi.position = start_pos
	mi.look_at_from_position(start_pos, end_pos, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	mi.visible = delay <= 0.0
	add_child(mi)

	var _unused: Vector3 = dir
	var tw: Tween = mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: mi.visible = true)
	tw.tween_property(mi, "position", end_pos, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_arrow_rain_drop(land_pos: Vector3, primary: Color, secondary: Color, delay: float) -> void:
	var start: Vector3 = land_pos + Vector3(randf_range(-1.8, 1.8), 11.5, randf_range(-1.8, 1.8))
	_spawn_arrow_streak(start, land_pos, primary, secondary, 0.22, delay)


func _spawn_talisman_projectile(start_pos: Vector3, end_pos: Vector3, primary: Color, secondary: Color) -> void:
	var mesh: Mesh = _mesh_cache.get("vfx_talisman_scroll") as Mesh
	if mesh == null:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_energy_mat("bagua", primary, secondary, 2.8, Vector2.ZERO)
	mat.set_shader_parameter("edge_softness", 0.04)
	mi.material_override = mat
	mi.position = start_pos
	add_child(mi)
	var tw: Tween = mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		mi.position = start_pos.lerp(end_pos, t) + Vector3(0.0, sin(t * PI) * 1.15, 0.0)
		mi.rotation_degrees = Vector3(t * 720.0, t * 540.0, 0.0)
	, 0.0, 1.0, 0.30)
	tw.tween_callback(mi.queue_free)


func _spawn_rune_circle(
	center: Vector3,
	diameter: float,
	tex_key: String,
	primary: Color,
	secondary: Color,
	duration: float,
	intensity: float = 2.4
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(diameter, diameter)
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = _rune_shader
	var t: Texture2D = _tex_cache.get(tex_key) as Texture2D
	if t != null:
		mat.set_shader_parameter("rune_tex", t)
		mat.set_shader_parameter("use_rune_tex", true)
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("progress", 0.35)
	mat.set_shader_parameter("intensity", intensity)
	mi.material_override = mat
	mi.position = Vector3(center.x, center.y + 0.14, center.z)
	add_child(mi)

	var tw: Tween = mi.create_tween()
	tw.tween_method(func(v: float) -> void:
		mat.set_shader_parameter("progress", v)
	, 0.14, 0.99, duration)
	tw.tween_callback(mi.queue_free)


func _spawn_flash_light(pos: Vector3, col: Color, energy: float, rng_val: float, dur: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_val
	l.shadow_enabled = false
	add_child(l)
	var tw: Tween = l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dur).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)


func _spawn_spark_burst(origin: Vector3, primary: Color, secondary: Color, amount: int, speed: float) -> void:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.position = origin
	p.one_shot = true
	p.explosiveness = 0.90
	p.amount = amount
	p.lifetime = 0.56
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 82.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -8.2, 0.0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.85
	p.color = primary.lerp(secondary, 0.45)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var stex: Texture2D = _tex_cache.get("spark") as Texture2D
	if stex != null:
		mat.albedo_texture = stex
	quad.material = mat
	p.mesh = quad
	add_child(p)
	p.emitting = true
	var tw: Tween = p.create_tween()
	tw.tween_interval(0.95)
	tw.tween_callback(p.queue_free)


func spawn_charge_up(caster_pos: Vector3, primary: Color, secondary: Color, heavy: bool = false) -> void:
	var scale_r: float = 4.6 if heavy else 2.8
	_spawn_rune_circle(caster_pos, scale_r, "lotus", primary, secondary, 0.42 if heavy else 0.28, 2.4)
	_spawn_flash_light(caster_pos + Vector3(0.0, 1.4, 0.0), primary, 4.2 if heavy else 2.6, 8.5, 0.26)
	_spawn_spark_burst(caster_pos + Vector3(0.0, 1.15, 0.0), primary, Color.WHITE, 26 if heavy else 14, 4.5)


func spawn_hit_impact(hit_pos: Vector3, primary: Color, secondary: Color, is_crit: bool = false) -> void:
	var center: Vector3 = hit_pos + Vector3(0.0, 1.05, 0.0)
	var yaw: float = randf() * TAU
	_spawn_crescent(
		center, yaw, 1.35 if is_crit else 0.92, primary, Color.WHITE,
		{"tilt": randf_range(-0.85, 0.85), "dur": 0.24}
	)
	if is_crit:
		_spawn_crescent(
			center, yaw + 1.57, 1.55, secondary, Color.WHITE,
			{"tilt": randf_range(-0.85, 0.85), "dur": 0.26}
		)
		_spawn_shockwave_dome(center, 1.25, primary, Color.WHITE, 0.26)
	_spawn_flash_light(center, secondary if is_crit else primary, 4.5 if is_crit else 2.8, 7.5, 0.18)
	_spawn_spark_burst(center, primary, Color.WHITE, 30 if is_crit else 16, 8.8 if is_crit else 6.2)
