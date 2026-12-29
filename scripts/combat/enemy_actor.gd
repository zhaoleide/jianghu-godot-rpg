class_name EnemyActor
extends Node3D

## Monster actor with patrol/aggro/chase/attack AI, safe-zone leash, selection ring, and overhead HP bar.

signal defeated(enemy: EnemyActor)

var monster_id: String = "frog"
var display_name: String = "巨臂灵蛙"
var level: int = 2
var max_hp: int = 170
var hp: int = 170
var atk: int = 14
var exp_reward: int = 85
var gold_reward: int = 120
var stone_chance: float = 0.65
var is_boss: bool = false
var speed: float = 3.6
var aggro_range: float = 8.0
var attack_range: float = 2.6
var home_pos: Vector3 = Vector3.ZERO
var is_alive: bool = true

var _rig_body: Node3D = null
var _select_ring: MeshInstance3D = null
var _hp_bar_fill: MeshInstance3D = null
var _name_label: Label3D = null
var _attack_cd: float = 0.0
var _patrol_timer: float = 0.0
var _patrol_dir: Vector3 = Vector3.ZERO
var _anim_t: float = 0.0
var _hurt_flash: float = 0.0
var _player_ref: Node3D = null


func setup(data: Dictionary, spawn_pos: Vector3, player_ref: Node3D) -> void:
	monster_id = str(data.get("id", "frog"))
	display_name = str(data.get("name", "野怪"))
	level = int(data.get("level", 1))
	max_hp = int(data.get("hp", 180))
	hp = max_hp
	atk = int(data.get("atk", 15))
	exp_reward = int(data.get("exp", 80))
	gold_reward = int(data.get("gold", 100))
	stone_chance = float(data.get("stone_chance", 0.65))
	is_boss = bool(data.get("is_boss", false))
	speed = float(data.get("speed", 3.6))
	aggro_range = float(data.get("aggro_range", 8.0))
	attack_range = float(data.get("attack_range", 2.6))
	home_pos = Vector3(spawn_pos.x, TerrainHeight.get_height(spawn_pos.x, spawn_pos.z), spawn_pos.z)
	position = home_pos
	_player_ref = player_ref

	var rig: Dictionary = WuxiaRigFactory.build_monster_rig(
		monster_id, str(data.get("slot", "enemies/" + monster_id)), float(data.get("scale", 1.0))
	)
	_rig_body = rig["root"] as Node3D
	add_child(_rig_body)

	# Clickable collision body for left-click monster targeting
	var area: StaticBody3D = StaticBody3D.new()
	area.name = "TargetBody"
	area.set_meta("enemy_ref", self)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.95 if is_boss else 0.72
	cap.height = 2.4 if is_boss else 1.45
	cs.shape = cap
	cs.position = Vector3(0.0, cap.height * 0.5, 0.0)
	area.add_child(cs)
	add_child(area)

	# Classic red target selection ring underfoot
	_select_ring = MeshInstance3D.new()
	var rm: PlaneMesh = PlaneMesh.new()
	var rs: float = 3.6 if is_boss else 2.2
	rm.size = Vector2(rs, rs)
	_select_ring.mesh = rm
	var rmat: ShaderMaterial = ShaderMaterial.new()
	rmat.shader = load("res://shaders/skill_rune_circle.gdshader") as Shader
	rmat.set_shader_parameter("primary_color", Color(1.0, 0.18, 0.14))
	rmat.set_shader_parameter("secondary_color", Color(1.0, 0.72, 0.25))
	rmat.set_shader_parameter("pattern_mode", 0.0)
	rmat.set_shader_parameter("progress", 0.5)
	rmat.set_shader_parameter("intensity", 2.0)
	_select_ring.material_override = rmat
	_select_ring.position = Vector3(0.0, 0.10, 0.0)
	_select_ring.visible = false
	add_child(_select_ring)

	# Overhead nameplate + miniature HP bar
	var bar_y: float = 3.1 if is_boss else 1.95
	_name_label = Label3D.new()
	_name_label.text = "%s Lv.%d" % [display_name, level]
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 34 if is_boss else 28
	_name_label.outline_size = 8
	_name_label.modulate = Color(1.0, 0.48, 0.36) if is_boss else Color(1.0, 0.92, 0.78)
	_name_label.position = Vector3(0.0, bar_y + 0.36, 0.0)
	add_child(_name_label)

	var bg_bar: MeshInstance3D = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(1.5 if is_boss else 1.15, 0.14)
	bg_bar.mesh = bg_m
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.12, 0.08, 0.08, 0.85)
	bg_bar.material_override = bg_mat
	bg_bar.position = Vector3(0.0, bar_y, 0.0)
	add_child(bg_bar)

	_hp_bar_fill = MeshInstance3D.new()
	var fg_m: QuadMesh = QuadMesh.new()
	fg_m.size = Vector2(1.42 if is_boss else 1.07, 0.09)
	_hp_bar_fill.mesh = fg_m
	var fg_mat: StandardMaterial3D = StandardMaterial3D.new()
	fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fg_mat.albedo_color = Color(0.96, 0.22, 0.20)
	_hp_bar_fill.material_override = fg_mat
	_hp_bar_fill.position = Vector3(0.0, bar_y, 0.02)
	add_child(_hp_bar_fill)


func set_selected(selected: bool) -> void:
	if _select_ring != null:
		_select_ring.visible = selected


func apply_damage(amount: int) -> bool:
	if not is_alive:
		return false
	hp = maxi(0, hp - amount)
	_hurt_flash = 0.18
	_update_hp_bar()
	if hp <= 0:
		is_alive = false
		set_selected(false)
		visible = false
		defeated.emit(self)
		return true
	return false


func respawn() -> void:
	hp = max_hp
	is_alive = true
	position = home_pos
	visible = true
	_update_hp_bar()


func _update_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = clampf(float(hp) / maxf(float(max_hp), 1.0), 0.0, 1.0)
	_hp_bar_fill.scale.x = maxf(0.01, ratio)


func _process(delta: float) -> void:
	if not is_alive:
		return
	_anim_t += delta
	if _attack_cd > 0.0:
		_attack_cd -= delta
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		if _rig_body != null:
			_rig_body.position.y = sin(_hurt_flash * 40.0) * 0.12
	elif _rig_body != null:
		_rig_body.position.y = absf(sin(_anim_t * 3.8)) * 0.06

	if _select_ring != null and _select_ring.visible:
		_select_ring.rotate_y(delta * 1.5)

	# Keep enemies out of Xuanbo Town safe plaza (z < 33)
	if _player_ref != null and _player_ref.global_position.z > 33.5:
		var dist_to_player: float = global_position.distance_to(_player_ref.global_position)
		if dist_to_player <= aggro_range and global_position.distance_to(home_pos) < 18.0:
			var dir: Vector3 = _player_ref.global_position - global_position
			dir.y = 0.0
			if dir.length() > attack_range:
				var step_dir: Vector3 = dir.normalized()
				position += step_dir * speed * delta
				if _rig_body != null:
					_rig_body.rotation.y = atan2(step_dir.x, step_dir.z)
			elif _attack_cd <= 0.0:
				_attack_cd = 1.65
				GameState.take_damage(atk)
		else:
			_patrol_idle(delta)
	else:
		_patrol_idle(delta)

	position.z = maxf(position.z, 34.5)
	position.y = TerrainHeight.get_height(position.x, position.z)


func _patrol_idle(delta: float) -> void:
	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		_patrol_timer = randf_range(2.2, 4.4)
		var back: Vector3 = home_pos - global_position
		back.y = 0.0
		if back.length() > 4.2:
			_patrol_dir = back.normalized()
		else:
			var a: float = randf() * TAU
			_patrol_dir = Vector3(cos(a), 0.0, sin(a)) * 0.45
	position += _patrol_dir * speed * 0.35 * delta
	if _patrol_dir.length_squared() > 0.04 and _rig_body != null:
		_rig_body.rotation.y = lerp_angle(_rig_body.rotation.y, atan2(_patrol_dir.x, _patrol_dir.z), delta * 4.0)
