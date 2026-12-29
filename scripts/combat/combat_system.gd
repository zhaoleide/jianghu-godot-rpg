class_name CombatSystem
extends Node3D

## Manages enemy spawns/respawns, Tab target cycling, skill casting pipeline,
## 30 Qigong passive combat procs (combo, dodge, guard, reflect, super-crit),
## multi-hit staggered damage numbers, loot drops, and level-up/job VFX hooks.

var player: PlayerController = null
var vfx: SkillVfxFactory = null
var orbit_camera: OrbitCamera = null
var enemies: Array[EnemyActor] = []
var loot_drops: Array[LootDrop3D] = []
var _respawn_timers: Dictionary = {}
var _target_cycle_idx: int = 0
var _basic_attack_cd: float = 0.0
var _basic_combo_step: int = 0
var _basic_combo_reset: float = 0.0


func setup(player_node: PlayerController, vfx_node: SkillVfxFactory, cam_node: OrbitCamera) -> void:
	player = player_node
	vfx = vfx_node
	orbit_camera = cam_node
	if not GameState.defense_proc_triggered.is_connected(_on_defense_proc):
		GameState.defense_proc_triggered.connect(_on_defense_proc)
	_spawn_all_zones()


func _on_defense_proc(proc_type: String, amount: int, attacker: Node3D) -> void:
	if player == null or vfx == null:
		return
	match proc_type:
		"dodge":
			vfx.spawn_floating_number(player.global_position, "百变神行 · 闪避!", Color(0.55, 0.96, 1.0), true)
		"guard":
			vfx.spawn_passive_proc(player.global_position, "guard")
			vfx.spawn_floating_number(player.global_position, "护身罡气 -50%!", Color(0.42, 0.92, 1.0), true)
		"reflect":
			vfx.spawn_passive_proc(player.global_position, "reflect")
			var target_p: Vector3 = attacker.global_position if attacker != null else player.global_position
			vfx.spawn_floating_number(target_p, "四两千金 反伤 %d!" % amount, Color(1.0, 0.42, 0.25), true)
			GameState.add_log("触发【四两千金】，反弹 %d 点伤害！" % amount, "#ff8855")


func _spawn_all_zones(map_id: String = "") -> void:
	var md: Dictionary = QuestSystem.get_map_data(map_id)
	var m_list: Array = md.get("monsters", GameState.monsters_data) as Array
	for item: Variant in m_list:
		if not (item is Dictionary):
			continue
		var data: Dictionary = item as Dictionary
		var spawns: Array = data.get("spawns", []) as Array
		for s: Variant in spawns:
			if s is Array and (s as Array).size() >= 2:
				var sa: Array = s as Array
				var pos: Vector3 = Vector3(float(sa[0]), 0.0, float(sa[1]))
				spawn_enemy(data, pos)


func reload_for_map(map_id: String) -> void:
	select_enemy(null)
	_respawn_timers.clear()
	_target_cycle_idx = 0
	for e: EnemyActor in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for d: LootDrop3D in loot_drops:
		if is_instance_valid(d):
			d.queue_free()
	loot_drops.clear()
	_spawn_all_zones(map_id)


func spawn_enemy(data: Dictionary, pos: Vector3) -> EnemyActor:
	var e: EnemyActor = EnemyActor.new()
	e.name = "Enemy_%s_%d" % [str(data.get("id", "mob")), enemies.size()]
	add_child(e)
	e.setup(data, pos, player)
	e.defeated.connect(_on_enemy_defeated)
	enemies.append(e)
	return e


func _process(delta: float) -> void:
	if _basic_attack_cd > 0.0:
		_basic_attack_cd = maxf(0.0, _basic_attack_cd - delta)
	if _basic_combo_reset > 0.0:
		_basic_combo_reset = maxf(0.0, _basic_combo_reset - delta)
		if _basic_combo_reset <= 0.0:
			_basic_combo_step = 0
	var expired: Array[EnemyActor] = []
	for key: Variant in _respawn_timers.keys():
		var e: EnemyActor = key as EnemyActor
		var rem: float = float(_respawn_timers[e]) - delta
		if rem <= 0.0:
			expired.append(e)
		else:
			_respawn_timers[e] = rem
	for e: EnemyActor in expired:
		_respawn_timers.erase(e)
		if is_instance_valid(e):
			e.respawn()


func select_enemy(enemy: EnemyActor) -> void:
	for e: EnemyActor in enemies:
		if is_instance_valid(e):
			e.set_selected(e == enemy and e.is_alive)
	if enemy != null and enemy.is_alive:
		GameState.set_target(enemy)
	else:
		GameState.set_target(null)


func cycle_target() -> EnemyActor:
	if player == null:
		return null
	var alive: Array[EnemyActor] = []
	for e: EnemyActor in enemies:
		if is_instance_valid(e) and e.is_alive:
			alive.append(e)
	if alive.is_empty():
		select_enemy(null)
		return null
	alive.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool:
		var da: float = a.global_position.distance_squared_to(player.global_position)
		var db: float = b.global_position.distance_squared_to(player.global_position)
		return da < db
	)
	_target_cycle_idx = (_target_cycle_idx) % alive.size()
	var pick: EnemyActor = alive[_target_cycle_idx]
	_target_cycle_idx = (_target_cycle_idx + 1) % alive.size()
	select_enemy(pick)
	return pick


func _get_effective_target(skill_range: float) -> EnemyActor:
	var cur: EnemyActor = GameState.current_target as EnemyActor
	if cur != null and is_instance_valid(cur) and cur.is_alive:
		return cur
	var best: EnemyActor = null
	var best_d: float = maxf(skill_range + 4.0, 10.0)
	for e: EnemyActor in enemies:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best != null:
		select_enemy(best)
	return best


func cast_basic_attack() -> bool:
	if player == null or vfx == null or _basic_attack_cd > 0.0:
		return false
	var c: Dictionary = GameState.get_class_data()
	var bonuses: Dictionary = GameState.get_combat_bonuses()
	var atk_range: float = float(c.get("attack_range", 4.5)) + float(bonuses.get("range_bonus", 0.0))
	var target: EnemyActor = _get_effective_target(atk_range)
	var hit_pos: Vector3 = player.global_position + player.get_facing_forward() * minf(atk_range * 0.7, 3.5)
	if target != null:
		player.face_toward_world_pos(target.global_position)
		hit_pos = target.global_position

	# 3-hit rhythmic martial-arts combo: Combo_A -> Combo_B -> Slash finisher!
	var step: int = _basic_combo_step
	_basic_combo_step = (_basic_combo_step + 1) % 3
	_basic_combo_reset = 1.4
	_basic_attack_cd = 0.36 if step < 2 else 0.48
	GameState.meditating = false

	var is_ranged: bool = GameState.class_id in ["bow", "doctor"]
	var clip_names: Array[String] = ["combo_a", "combo_b", "slash"]
	var clip_pick: String = "cast_spell" if is_ranged else clip_names[step]
	var lunge_val: float = 0.0 if is_ranged else (4.2 if step == 0 else (5.0 if step == 1 else 6.8))
	player.play_combat_action(clip_pick, 0.42 if step < 2 else 0.56, 1.55, lunge_val, 0.0, not is_ranged)

	var c1: Color = Color.from_string(str(c.get("primary_color", "#38d8ff")), Color.CYAN)
	var c2: Color = Color.from_string(str(c.get("secondary_color", "#ffffff")), Color.WHITE)
	var basic_vfx: String = "blade_cleave"
	match GameState.class_id:
		"bow":
			basic_vfx = "bow_pierce"
		"doctor":
			basic_vfx = "doctor_talisman"
		"sword":
			basic_vfx = "sword_wave"
		"spear":
			basic_vfx = "spear_dragon_thrust"
	_play_class_sfx()

	# Sync VFX & hit impact to the actual blade swing frame (~0.12s)!
	var hit_mult: float = 1.0 if step < 2 else 1.25
	var kb_force: float = 4.2 if step < 2 else 7.2
	var impact_cb: Callable = func() -> void:
		if not is_instance_valid(player):
			return
		vfx.spawn_skill_vfx(basic_vfx, player.global_position, hit_pos, player.get_facing_forward(), c1, c2)
		if target != null and is_instance_valid(target) and target.is_alive:
			if target.global_position.distance_to(player.global_position) <= atk_range + 3.2:
				var hits_arr: Array[EnemyActor] = [target]
				_apply_hit_wave(hits_arr, hit_mult, c1, c2, 0, false, kb_force, step == 2)
				var combo_p: float = float(bonuses.get("combo_chance", 0.0))
				if combo_p > 0.0 and randf() < combo_p:
					var extra_hits: int = 2 if GameState.class_id == "sword" else 1
					vfx.spawn_floating_number(player.global_position + Vector3(0.0, 0.4, 0.0), "连环飞舞!", c1, true)
					for ci: int in range(extra_hits):
						var tw_c: Tween = create_tween()
						tw_c.tween_interval(0.11 * float(ci + 1))
						tw_c.tween_callback(_apply_hit_wave.bind(hits_arr, 0.78, c1, c2, ci + 1, false, 3.2, false))
				GameState.add_rage(12.0)
			else:
				GameState.add_rage(3.0)
		else:
			GameState.add_rage(3.0)

	var swing_tw: Tween = create_tween()
	swing_tw.tween_interval(0.11)
	swing_tw.tween_callback(impact_cb)
	return true


func _pick_skill_choreography(slot_num: int, is_ranged: bool) -> Dictionary:
	if is_ranged:
		return {
			"clip": "cast_spell", "dur": 0.56, "spd": 1.35,
			"lunge": 0.0, "leap": 3.5 if slot_num >= 3 else 0.0, "delay": 0.14,
		}
	match slot_num:
		1:
			return {"clip": "dash_strike", "dur": 0.62, "spd": 1.65, "lunge": 11.0, "leap": 0.0, "delay": 0.15}
		2:
			return {"clip": "combo_c", "dur": 0.85, "spd": 1.85, "lunge": 6.5, "leap": 0.0, "delay": 0.16}
		3:
			return {"clip": "heavy_combo", "dur": 1.05, "spd": 1.95, "lunge": 8.5, "leap": 6.0, "delay": 0.20}
		4:
			return {"clip": "dash_strike", "dur": 0.90, "spd": 1.55, "lunge": 12.5, "leap": 5.5, "delay": 0.20}
		_:
			return {"clip": "heavy_combo", "dur": 1.25, "spd": 1.85, "lunge": 9.5, "leap": 7.2, "delay": 0.22}


func cast_skill_slot(slot_num: int) -> bool:
	if player == null or vfx == null:
		return false
	var skill: Dictionary = GameState.get_skill_by_slot(slot_num)
	if skill.is_empty():
		return false
	var sid: String = str(skill.get("id", ""))
	var sname: String = str(skill.get("name", ""))
	var job_req: int = int(skill.get("job_req", 0))
	var lvl_req: int = int(skill.get("level_req", 0))
	if GameState.job_tier < job_req:
		if job_req >= 2:
			GameState.add_log("【%s】需要 Lv.35 并找门主完成【正派/邪派二转】后解锁！" % sname, "#ff94ff")
		else:
			GameState.add_log("【%s】需要达到 10 级并找泫勃派门主完成【一转】后解锁！" % sname, "#ffaa66")
		return false
	if lvl_req > 0 and GameState.level < lvl_req:
		GameState.add_log("【%s】需要角色达到 Lv.%d 才可施展！" % [sname, lvl_req], "#ffaa66")
		return false
	if GameState.skill_cooldowns.has(sid):
		return false
	var mp_cost: int = GameState.get_mp_cost(int(skill.get("mp_cost", 10)))
	if GameState.mp < mp_cost:
		GameState.add_log("内力不足，请按 F9(9) 服用野生人参或按 Z 打坐运功！", "#7ad8ff")
		return false

	GameState.mp = maxi(0, GameState.mp - mp_cost)
	GameState.skill_cooldowns[sid] = float(skill.get("cooldown", 1.5))
	GameState.meditating = false
	GameState.stats_changed.emit()

	var bonuses: Dictionary = GameState.get_combat_bonuses()
	var vfx_type: String = str(skill.get("vfx_type", "blade_cleave"))
	var c1: Color = Color.from_string(str(skill.get("primary_color", "#38d8ff")), Color.CYAN)
	var c2: Color = Color.from_string(str(skill.get("secondary_color", "#ffffff")), Color.WHITE)
	var heal_pct: float = float(skill.get("heal_pct", 0.0))

	if heal_pct > 0.0:
		var heal_amt: int = int(round(float(GameState.max_hp) * heal_pct * float(bonuses.get("heal_mult", 1.0))))
		GameState.hp = mini(GameState.max_hp, GameState.hp + heal_amt)
		GameState.shield_timer = 8.0
		GameState.stats_changed.emit()
		player.play_combat_action("cast_spell", 0.55, 1.15, 0.0, 0.0, false)
		vfx.spawn_skill_vfx(vfx_type, player.global_position, player.global_position, player.get_facing_forward(), c1, c2)
		vfx.spawn_floating_number(player.global_position, "+%d 气血" % heal_amt, Color(0.45, 1.0, 0.72), true)
		JianghuAudio.play_talisman()
		GameState.add_log("施展【%s】，回复 %d 气血并凝聚青莲护体！" % [sname, heal_amt], "#6effc8")
		return true

	var s_range: float = float(skill.get("range", 6.0)) + float(bonuses.get("range_bonus", 0.0))
	var aoe_r: float = float(skill.get("aoe_radius", 4.0))
	var hits: int = maxi(1, int(skill.get("hits", 1)))
	var dmg_mult: float = float(skill.get("damage_mult", 1.2))
	var target: EnemyActor = _get_effective_target(s_range)
	var cast_target_pos: Vector3 = player.global_position + player.get_facing_forward() * minf(s_range * 0.65, 5.2)
	if target != null:
		player.face_toward_world_pos(target.global_position)
		cast_target_pos = target.global_position
		if target.global_position.distance_to(player.global_position) > s_range:
			cast_target_pos = player.global_position + player.get_facing_forward() * s_range * 0.85

	# Phase A: Real martial-arts anticipation pose, forward lunge/leap, gather-qi aura, and blazing blade trail!
	var is_ranged: bool = GameState.class_id in ["bow", "doctor"]
	var choreo: Dictionary = _pick_skill_choreography(slot_num, is_ranged)
	player.play_combat_action(
		str(choreo["clip"]),
		float(choreo["dur"]),
		float(choreo["spd"]),
		float(choreo["lunge"]),
		float(choreo["leap"]),
		not is_ranged
	)
	vfx.spawn_charge_up(player.global_position, c1, c2, slot_num >= 3)
	_play_class_sfx()

	var impacted: Array[EnemyActor] = []
	for e: EnemyActor in enemies:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		var d_target: float = e.global_position.distance_to(cast_target_pos)
		var d_player: float = e.global_position.distance_to(player.global_position)
		if d_target <= aoe_r or (aoe_r >= 4.2 and d_player <= aoe_r * 0.90):
			impacted.append(e)

	if target != null and target.is_alive and not impacted.has(target):
		if target.global_position.distance_to(player.global_position) <= s_range + 2.5:
			impacted.append(target)

	GameState.add_rage(8.0 if not impacted.is_empty() else 2.0)
	var hit_note: String = "（命中 %d 个目标 · %d 段）" % [impacted.size(), hits] if not impacted.is_empty() else ""
	GameState.add_log("施展武功【%s】%s" % [sname, hit_note], "#8ef2ff")

	# Phase B & C: Fire main VFX and staggered multi-hit impacts synchronized with the mocap strike frame!
	var strike_delay: float = float(choreo["delay"])
	var main_kb: float = 6.5 + float(slot_num) * 1.4
	var launch_vfx_cb: Callable = func() -> void:
		if not is_instance_valid(player):
			return
		vfx.spawn_skill_vfx(vfx_type, player.global_position, cast_target_pos, player.get_facing_forward(), c1, c2)
		if orbit_camera != null:
			orbit_camera.add_trauma(0.42 if slot_num >= 4 else (0.30 if slot_num >= 3 else 0.18))
			orbit_camera.punch_fov(-5.2 if slot_num >= 4 else (-3.6 if slot_num >= 3 else -2.2))

	var tw_vfx: Tween = create_tween()
	tw_vfx.tween_interval(strike_delay)
	tw_vfx.tween_callback(launch_vfx_cb)

	for h_idx: int in range(hits):
		var delay: float = strike_delay + float(h_idx) * 0.095
		var is_heavy_wave: bool = (h_idx == 0 and slot_num >= 3) or (h_idx == hits - 1)
		var tw: Tween = create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(
			_apply_hit_wave.bind(impacted, dmg_mult, c1, c2, h_idx, true, main_kb if h_idx == hits - 1 else 3.5, is_heavy_wave)
		)
	return true


func _apply_hit_wave(
	targets: Array[EnemyActor],
	dmg_mult: float,
	primary: Color,
	accent: Color,
	hit_index: int = 0,
	is_skill: bool = true,
	kb_force: float = 4.5,
	trigger_hitstop: bool = false
) -> void:
	var bonuses: Dictionary = GameState.get_combat_bonuses()
	var skill_bonus: float = float(bonuses.get("skill_dmg_mult", 1.0)) if is_skill else 1.0
	var base_atk: float = float(GameState.get_atk()) * dmg_mult * skill_bonus
	var min_floor: float = float(bonuses.get("min_floor", 0.90))
	var crit_p: float = float(bonuses.get("crit_chance", 0.20))
	var crit_m: float = float(bonuses.get("crit_mult", 1.55))
	var super_p: float = float(bonuses.get("super_crit", 0.0))
	var chase_dmg: int = int(bonuses.get("chase_dmg", 0))

	var hit_any: bool = false
	var any_crit: bool = false
	for e: EnemyActor in targets:
		if not is_instance_valid(e) or not e.is_alive:
			continue
		hit_any = true
		var is_super: bool = super_p > 0.0 and randf() < super_p
		var is_crit: bool = is_super or (randf() < crit_p)
		if is_crit:
			any_crit = true
		var variance: float = randf_range(min_floor, 1.12)
		var mult: float = 2.30 if is_super else (crit_m if is_crit else 1.0)
		var dmg: int = maxi(10, int(round(base_atk * variance * mult)) + chase_dmg)
		var kb_dir: Vector3 = (e.global_position - player.global_position) if player != null else Vector3.FORWARD
		e.apply_damage(dmg, kb_dir, kb_force * (1.35 if is_crit else 1.0))
		if trigger_hitstop or is_crit:
			e.apply_hitstop(0.055 if is_crit else 0.04)
		if vfx != null:
			vfx.spawn_hit_impact(e.global_position, primary, accent, is_crit)
			var pop_col: Color = Color(1.0, 0.30, 0.25) if is_super else (
				Color(1.0, 0.88, 0.22) if is_crit else accent.lerp(Color.WHITE, 0.45)
			)
			var txt: String = ("超必杀 %d!" % dmg) if is_super else (("暴击 %d!" % dmg) if is_crit else ("%d" % dmg))
			vfx.spawn_floating_number(e.global_position, txt, pop_col, is_crit, hit_index)

	if hit_any:
		if any_crit or trigger_hitstop:
			JianghuAudio.play_heavy_hit()
			if player != null:
				player.apply_hitstop(0.055 if any_crit else 0.04)
			if orbit_camera != null:
				orbit_camera.add_trauma(0.16 if any_crit else 0.10)
		else:
			JianghuAudio.play_steel_clash()


func _on_enemy_defeated(enemy: EnemyActor) -> void:
	_respawn_timers[enemy] = 10.0 if not enemy.is_boss else 22.0
	if GameState.current_target == enemy:
		select_enemy(null)
	var got_stone: bool = randf() <= enemy.stone_chance
	var got_pot: bool = randf() <= 0.55
	var leveled: bool = GameState.add_exp_and_loot(enemy.exp_reward, enemy.gold_reward, got_stone, got_pot)
	var loot_note: String = "银两+%d EXP+%d" % [enemy.gold_reward, enemy.exp_reward]
	if got_stone:
		loot_note += " 强化石+1"
	if got_pot:
		loot_note += " 金创药+1"
	GameState.add_log("击败【%s】！%s" % [enemy.display_name, loot_note], "#ffe07d")
	GameState.add_rage(14.0 if not enemy.is_boss else 40.0)
	QuestSystem.on_enemy_killed(enemy.monster_id)
	JianghuAudio.play_heavy_hit()

	var drops: Array[Dictionary] = InventorySystem.roll_monster_drop(enemy.level, enemy.is_boss)
	for di: int in range(drops.size()):
		var ang: float = float(di) * 2.2 + randf_range(-0.4, 0.4)
		var off: Vector3 = Vector3(cos(ang) * 1.15, 0.0, sin(ang) * 1.15)
		spawn_loot_drop(drops[di], enemy.global_position + off)

	if vfx != null:
		vfx.spawn_floating_number(enemy.global_position, "+%d EXP" % enemy.exp_reward, Color(0.55, 1.0, 0.65), false)
		if got_stone:
			vfx.spawn_floating_number(enemy.global_position + Vector3(0.4, 0.5, 0.0), "强化石 +1", Color(0.45, 0.92, 1.0), true)
		if leveled and player != null:
			vfx.spawn_level_up_pillar(player.global_position, false)
			JianghuAudio.play_level_up()


func spawn_loot_drop(drop_data: Dictionary, world_pos: Vector3) -> LootDrop3D:
	var pillar: LootDrop3D = LootDrop3D.new()
	pillar.name = "LootDrop_%d" % loot_drops.size()
	add_child(pillar)
	pillar.setup(drop_data, world_pos)
	pillar.picked_up.connect(func(node: LootDrop3D) -> void: loot_drops.erase(node))
	loot_drops.append(pillar)
	return pillar


func pickup_nearby_loot(max_dist: float = 9.5) -> int:
	if player == null:
		return 0
	var count: int = 0
	for drop: LootDrop3D in loot_drops.duplicate():
		if not is_instance_valid(drop):
			loot_drops.erase(drop)
			continue
		if drop.global_position.distance_to(player.global_position) <= max_dist:
			if drop.collect():
				count += 1
	if count > 0:
		JianghuAudio.play_ui_click()
		if vfx != null:
			vfx.spawn_floating_number(player.global_position, "拾取 %d 件战利品!" % count, Color(1.0, 0.88, 0.42), true)
	return count


func _play_class_sfx() -> void:
	match GameState.class_id:
		"bow":
			JianghuAudio.play_bow()
		"doctor":
			JianghuAudio.play_talisman()
		"blade", "spear":
			JianghuAudio.play_heavy_hit()
		_:
			JianghuAudio.play_slash()
