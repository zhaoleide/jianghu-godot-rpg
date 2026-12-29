class_name EnemyActor
extends Node3D

## Living, responsive 3D monster actor with full looping Walk/Gallop/Idle,
## real Attack telegraph + strike timing, HitReact + white hit-flash + physical knockback,
## real Death fall animation + corpse sink, terrain slope alignment, and hitstop.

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
var _anim_player: AnimationPlayer = null
var _clip_idle: String = ""
var _clip_walk: String = ""
var _clip_gallop: String = ""
var _clip_attack: String = ""
var _clip_hit: String = ""
var _clip_death: String = ""
var _last_clip: String = ""
var _select_ring: MeshInstance3D = null
var _hp_bar_bg: MeshInstance3D = null
var _hp_bar_fill: MeshInstance3D = null
var _name_label: Label3D = null
var _flash_mats: Array[StandardMaterial3D] = []
var _orig_emissive: Array[bool] = []
var _orig_emissive_col: Array[Color] = []

var _attack_cd: float = 0.0
var _attack_anim: float = 0.0
var _attack_hit_pending: bool = false
var _attack_hit_timer: float = 0.0
var _patrol_timer: float = 0.0
var _patrol_dir: Vector3 = Vector3.ZERO
var _hurt_flash: float = 0.0
var _hit_stagger: float = 0.0
var _hitstop_timer: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _dying: bool = false
var _death_timer: float = 0.0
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
		monster_id,
		str(data.get("slot", "enemies/" + monster_id)),
		float(data.get("scale", 1.0)),
		str(data.get("tint", "")),
		is_boss
	)
	_rig_body = rig["root"] as Node3D
	add_child(_rig_body)
	_anim_player = rig.get("anim_player") as AnimationPlayer
	_collect_flash_materials(_rig_body)
	_resolve_monster_clips()
	_play_clip(_clip_idle, 1.0, true)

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

	_select_ring = MeshInstance3D.new()
	var rm: PlaneMesh = PlaneMesh.new()
	var rs: float = 3.8 if is_boss else 2.4
	rm.size = Vector2(rs, rs)
	_select_ring.mesh = rm
	var rmat: ShaderMaterial = ShaderMaterial.new()
	rmat.shader = load("res://shaders/vfx_rune_tex.gdshader") as Shader
	var btex: Texture2D = load("res://assets/textures/vfx/vfx_bagua_array.png") as Texture2D
	if btex != null:
		rmat.set_shader_parameter("rune_tex", btex)
		rmat.set_shader_parameter("use_rune_tex", true)
	rmat.set_shader_parameter("primary_color", Color(1.0, 0.16, 0.12))
	rmat.set_shader_parameter("secondary_color", Color(1.0, 0.76, 0.22))
	rmat.set_shader_parameter("progress", 0.48)
	rmat.set_shader_parameter("intensity", 2.0)
	_select_ring.material_override = rmat
	_select_ring.position = Vector3(0.0, 0.10, 0.0)
	_select_ring.visible = false
	add_child(_select_ring)

	var bar_y: float = 3.15 if is_boss else 1.98
	_name_label = Label3D.new()
	_name_label.text = "%s Lv.%d" % [display_name, level]
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 30 if is_boss else 26
	_name_label.outline_size = 8
	_name_label.modulate = Color(1.0, 0.48, 0.36) if is_boss else Color(1.0, 0.92, 0.78)
	_name_label.position = Vector3(0.0, bar_y + 0.34, 0.0)
	add_child(_name_label)

	_hp_bar_bg = MeshInstance3D.new()
	var bg_m: QuadMesh = QuadMesh.new()
	bg_m.size = Vector2(1.5 if is_boss else 1.15, 0.14)
	_hp_bar_bg.mesh = bg_m
	var bg_mat: StandardMaterial3D = StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	bg_mat.render_priority = 1
	bg_mat.albedo_color = Color(0.10, 0.06, 0.06, 0.84)
	_hp_bar_bg.material_override = bg_mat
	_hp_bar_bg.position = Vector3(0.0, bar_y, 0.0)
	add_child(_hp_bar_bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fg_m: QuadMesh = QuadMesh.new()
	fg_m.size = Vector2(1.42 if is_boss else 1.07, 0.09)
	_hp_bar_fill.mesh = fg_m
	var fg_mat: StandardMaterial3D = StandardMaterial3D.new()
	fg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fg_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fg_mat.render_priority = 2
	fg_mat.albedo_color = Color(0.96, 0.22, 0.20, 0.98)
	_hp_bar_fill.material_override = fg_mat
	_hp_bar_fill.position = Vector3(0.0, bar_y, 0.0)
	add_child(_hp_bar_fill)


func _collect_flash_materials(node: Node) -> void:
	if node is MeshInstance3D and node.name != "ContactShadow":
		var mi: MeshInstance3D = node as MeshInstance3D
		var cnt: int = mi.mesh.get_surface_count() if mi.mesh != null else 0
		for si: int in range(cnt):
			var mat: Material = mi.get_active_material(si)
			if mat is StandardMaterial3D:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				mi.set_surface_override_material(si, dup)
				_flash_mats.append(dup)
				_orig_emissive.append(dup.emission_enabled)
				_orig_emissive_col.append(dup.emission)
	for ch: Node in node.get_children():
		_collect_flash_materials(ch)


func _set_hit_flash(active: bool) -> void:
	for i: int in range(_flash_mats.size()):
		var m: StandardMaterial3D = _flash_mats[i]
		if active:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.92, 0.84)
			m.emission_energy_multiplier = 1.65
		else:
			m.emission_enabled = _orig_emissive[i]
			m.emission = _orig_emissive_col[i]
			m.emission_energy_multiplier = 0.25 if _orig_emissive[i] else 0.0


func _resolve_monster_clips() -> void:
	if _anim_player == null:
		return
	for raw_name: String in _anim_player.get_animation_list():
		var low: String = raw_name.to_lower()
		if _clip_idle.is_empty() and "idle" in low and "hit" not in low and "jump" not in low and "headlow" not in low:
			_clip_idle = raw_name
		if _clip_walk.is_empty() and ("walk" in low or "frog_jump" in low):
			if "attack" not in low and "death" not in low:
				_clip_walk = raw_name
		if _clip_gallop.is_empty() and ("gallop" in low or "run" in low or "frog_jump" in low):
			if "attack" not in low and "death" not in low and "jump" not in low or "frog_jump" in low:
				_clip_gallop = raw_name
		if _clip_attack.is_empty() and ("attack" in low or "headbutt" in low):
			_clip_attack = raw_name
		if _clip_hit.is_empty() and "hitreact" in low:
			_clip_hit = raw_name
		if _clip_death.is_empty() and "death" in low:
			_clip_death = raw_name
	if _clip_gallop.is_empty():
		_clip_gallop = _clip_walk
	if _clip_walk.is_empty():
		_clip_walk = _clip_gallop


func _play_clip(clip_name: String, speed_scale: float = 1.0, force_restart: bool = false) -> void:
	if _anim_player == null or clip_name.is_empty():
		return
	if force_restart or clip_name != _last_clip or not _anim_player.is_playing():
		_anim_player.play(clip_name, 0.10, speed_scale)
		if force_restart:
			_anim_player.seek(0.0, true)
		_last_clip = clip_name
	else:
		_anim_player.speed_scale = speed_scale


func set_selected(selected: bool) -> void:
	if _select_ring != null:
		_select_ring.visible = selected and is_alive


func apply_hitstop(duration: float = 0.055) -> void:
	_hitstop_timer = maxf(_hitstop_timer, duration)


func apply_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO, knockback_force: float = 0.0) -> bool:
	if not is_alive:
		return false
	hp = maxi(0, hp - amount)
	_hurt_flash = 0.13
	_set_hit_flash(true)
	_hit_stagger = 0.22 if not is_boss else 0.10
	if knockback_force > 0.1 and knockback_dir.length_squared() > 0.001:
		var resist: float = 0.35 if is_boss else 1.0
		var kb: Vector3 = knockback_dir
		kb.y = 0.0
		_knockback_vel = kb.normalized() * knockback_force * resist
	if not _clip_hit.is_empty() and hp > 0:
		_play_clip(_clip_hit, 1.35, true)
	_update_hp_bar()
	if hp <= 0:
		is_alive = false
		_dying = true
		_death_timer = 2.35
		_attack_hit_pending = false
		set_selected(false)
		if _name_label != null:
			_name_label.visible = false
		if _hp_bar_bg != null:
			_hp_bar_bg.visible = false
		if _hp_bar_fill != null:
			_hp_bar_fill.visible = false
		if not _clip_death.is_empty():
			_play_clip(_clip_death, 1.05, true)
		defeated.emit(self)
		return true
	return false


func respawn() -> void:
	hp = max_hp
	is_alive = true
	_dying = false
	_death_timer = 0.0
	_hurt_flash = 0.0
	_hit_stagger = 0.0
	_knockback_vel = Vector3.ZERO
	_set_hit_flash(false)
	position = home_pos
	if _rig_body != null:
		_rig_body.position.y = 0.0
	visible = true
	if _name_label != null:
		_name_label.visible = true
	if _hp_bar_bg != null:
		_hp_bar_bg.visible = true
	if _hp_bar_fill != null:
		_hp_bar_fill.visible = true
	_last_clip = ""
	_play_clip(_clip_idle, 1.0, true)
	_update_hp_bar()


func _update_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = clampf(float(hp) / maxf(float(max_hp), 1.0), 0.0, 1.0)
	_hp_bar_fill.scale.x = maxf(0.01, ratio)


func _process(delta: float) -> void:
	if _dying:
		_death_timer -= delta
		if _hurt_flash > 0.0:
			_hurt_flash = maxf(0.0, _hurt_flash - delta)
			if _hurt_flash <= 0.0:
				_set_hit_flash(false)
		if _knockback_vel.length_squared() > 0.05:
			_apply_horizontal_step(_knockback_vel * delta)
			_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		if _death_timer < 0.65 and _rig_body != null:
			_rig_body.position.y -= delta * 1.4
		if _death_timer <= 0.0:
			_dying = false
			visible = false
		return

	if not is_alive:
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		if _anim_player != null:
			_anim_player.speed_scale = 0.04
		return

	if _attack_cd > 0.0:
		_attack_cd -= delta
	if _attack_anim > 0.0:
		_attack_anim = maxf(0.0, _attack_anim - delta)
	if _hit_stagger > 0.0:
		_hit_stagger = maxf(0.0, _hit_stagger - delta)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		if _hurt_flash <= 0.0:
			_set_hit_flash(false)

	# Delayed strike frame damage (synced to monster attack swing!)
	if _attack_hit_pending:
		_attack_hit_timer -= delta
		if _attack_hit_timer <= 0.0:
			_attack_hit_pending = false
			if _player_ref != null and global_position.distance_to(_player_ref.global_position) <= attack_range + 1.4:
				var dmg_taken: int = GameState.take_damage(atk, self)
				if dmg_taken > 0 and _player_ref.has_method("play_hit_react"):
					_player_ref.call("play_hit_react")

	# Physical knockback impulse with ground friction
	if _knockback_vel.length_squared() > 0.04:
		_apply_horizontal_step(_knockback_vel * delta)
		_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, clampf(delta * 9.0, 0.0, 1.0))

	if _select_ring != null and _select_ring.visible:
		_select_ring.rotate_y(delta * 1.3)

	var move_mode: String = "idle"
	var player_outside_town: bool = (
		_player_ref != null
		and maxf(absf(_player_ref.global_position.x), absf(_player_ref.global_position.z)) > 31.5
	)
	if _hit_stagger <= 0.0 and _attack_anim <= 0.0:
		if player_outside_town:
			var dist_to_player: float = global_position.distance_to(_player_ref.global_position)
			if dist_to_player <= aggro_range and global_position.distance_to(home_pos) < 22.0:
				var dir: Vector3 = _player_ref.global_position - global_position
				dir.y = 0.0
				if dir.length() > attack_range:
					var step_dir: Vector3 = dir.normalized()
					if _apply_horizontal_step(step_dir * speed * delta):
						move_mode = "gallop"
					if _rig_body != null:
						_rig_body.rotation.y = lerp_angle(_rig_body.rotation.y, atan2(step_dir.x, step_dir.z), delta * 10.0)
				elif _attack_cd <= 0.0:
					_attack_cd = 1.75
					_attack_anim = 0.72
					_attack_hit_pending = true
					_attack_hit_timer = 0.28
					if _rig_body != null and dir.length_squared() > 0.01:
						_rig_body.rotation.y = atan2(dir.x, dir.z)
					_knockback_vel = dir.normalized() * 3.0 if dir.length_squared() > 0.01 else Vector3.ZERO
					_play_clip(_clip_attack, 1.25, true)
			else:
				if _patrol_idle(delta):
					move_mode = "walk"
		else:
			if _patrol_idle(delta):
				move_mode = "walk"

	if _hit_stagger <= 0.0 and _attack_anim <= 0.0:
		if move_mode == "gallop":
			_play_clip(_clip_gallop, clampf(speed / 4.0, 0.9, 1.45), false)
		elif move_mode == "walk":
			_play_clip(_clip_walk, 0.95, false)
		else:
			_play_clip(_clip_idle, 1.0, false)

	position.y = TerrainHeight.get_height(position.x, position.z)
	_align_to_terrain_slope(delta)


func _apply_horizontal_step(step_vec: Vector3) -> bool:
	var next_pos: Vector3 = position + Vector3(step_vec.x, 0.0, step_vec.z)
	if maxf(absf(next_pos.x), absf(next_pos.z)) > 31.5:
		position.x = next_pos.x
		position.z = next_pos.z
		return true
	return false


func _align_to_terrain_slope(delta: float) -> void:
	if _rig_body == null:
		return
	var n: Vector3 = TerrainHeight.get_normal(position.x, position.z)
	var yaw: float = _rig_body.rotation.y
	var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var pitch: float = clampf(asin(clampf(-fwd.dot(n), -0.45, 0.45)), -0.35, 0.35)
	var roll: float = clampf(asin(clampf(right.dot(n), -0.45, 0.45)), -0.30, 0.30)
	_rig_body.rotation.x = lerpf(_rig_body.rotation.x, pitch, clampf(delta * 8.0, 0.0, 1.0))
	_rig_body.rotation.z = lerpf(_rig_body.rotation.z, roll, clampf(delta * 8.0, 0.0, 1.0))


func _patrol_idle(delta: float) -> bool:
	_patrol_timer -= delta
	if _patrol_timer <= 0.0:
		_patrol_timer = randf_range(2.4, 4.6)
		var back: Vector3 = home_pos - global_position
		back.y = 0.0
		if back.length() > 4.5:
			_patrol_dir = back.normalized()
		elif randf() < 0.35:
			_patrol_dir = Vector3.ZERO
		else:
			var a: float = randf() * TAU
			_patrol_dir = Vector3(cos(a), 0.0, sin(a)) * 0.55
	if _patrol_dir.length_squared() > 0.04:
		_apply_horizontal_step(_patrol_dir * speed * 0.38 * delta)
		if _rig_body != null:
			_rig_body.rotation.y = lerp_angle(_rig_body.rotation.y, atan2(_patrol_dir.x, _patrol_dir.z), delta * 5.0)
		return true
	return false
