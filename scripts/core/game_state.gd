extends Node

## Central RPG state autoload: 5 classic classes, 30 Qigong passives, 35 active skills,
## Lv.10 Job-1 & Lv.35 Righteous/Evil Job-2 advancement, weapon enhancement, and cloaks.

signal stats_changed
signal class_changed(class_id: String)
signal enhance_changed(level: int)
signal cloak_changed(cloak_index: int)
signal job_changed(job_tier: int)
signal faction_changed(faction_id: String)
signal qigong_changed
signal log_added(message: String, color_hex: String)
signal target_changed(target_node: Node3D)
signal defense_proc_triggered(proc_type: String, amount: int, attacker: Node3D)

var classes_data: Array[Dictionary] = []
var cloaks_data: Array[Dictionary] = []
var enhance_table: Array[Dictionary] = []
var npcs_data: Array[Dictionary] = []
var monsters_data: Array[Dictionary] = []
var zone_signs: Array[Dictionary] = []

var class_id: String = "sword"
var level: int = 1
var exp_val: int = 0
var exp_to_next: int = 100
var job_tier: int = 0
var faction: String = "neutral"  # "neutral" | "righteous" | "evil"
var hp: int = 460
var max_hp: int = 460
var mp: int = 230
var max_mp: int = 230
var rage: float = 45.0
var rage_burst_timer: float = 0.0
var shield_timer: float = 0.0

var silver: int = 2800
var enhance_stones: int = 14
var hp_potions: int = 15
var mp_potions: int = 15
var enhance_level: int = 0
var cloak_index: int = 0
var kills_total: int = 0

var qigong_levels: Dictionary = {}
var qigong_bonus_all: int = 0

var current_target: Node3D = null
var qinggong_active: bool = false
var meditating: bool = false
var skill_cooldowns: Dictionary = {}
var event_log: Array[Dictionary] = []


func _ready() -> void:
	_load_data()
	recalc_stats(true)
	add_log("欢迎来到泫勃派！WASD/左键点地移动，Tab锁怪，F1–F5(1–5)放武功，K开气功面板。", "#ffe082")
	add_log("提示：10级找【门主】一转，35级开启【正派/邪派二转】解锁阵营神技与终极气功！", "#8be8ff")


func _load_data() -> void:
	var c_dict: Dictionary = _read_json("res://data/classes_skills.json")
	for item: Variant in c_dict.get("classes", []) as Array:
		if item is Dictionary:
			classes_data.append(item as Dictionary)

	var w_dict: Dictionary = _read_json("res://data/world_data.json")
	for item: Variant in w_dict.get("cloaks", []) as Array:
		if item is Dictionary:
			cloaks_data.append(item as Dictionary)
	for item: Variant in w_dict.get("enhance_table", []) as Array:
		if item is Dictionary:
			enhance_table.append(item as Dictionary)
	for item: Variant in w_dict.get("npcs", []) as Array:
		if item is Dictionary:
			npcs_data.append(item as Dictionary)
	for item: Variant in w_dict.get("monsters", []) as Array:
		if item is Dictionary:
			monsters_data.append(item as Dictionary)
	for item: Variant in w_dict.get("zone_signs", []) as Array:
		if item is Dictionary:
			zone_signs.append(item as Dictionary)


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Missing JSON data file: " + path)
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _process(delta: float) -> void:
	var changed: bool = false
	for k: Variant in skill_cooldowns.keys():
		var sid: String = str(k)
		var rem: float = float(skill_cooldowns[sid]) - delta
		if rem <= 0.0:
			skill_cooldowns.erase(sid)
		else:
			skill_cooldowns[sid] = rem
		changed = true

	if rage_burst_timer > 0.0:
		rage_burst_timer = maxf(0.0, rage_burst_timer - delta)
		if rage_burst_timer <= 0.0:
			add_log("怒气爆发状态结束。", "#ffaa66")
		changed = true

	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
		changed = true

	var mp_regen_mult: float = 1.0 + get_qigong_stat("mp_regen_pct")
	if meditating:
		var old_hp: int = hp
		var old_mp: int = mp
		hp = mini(max_hp, hp + maxi(1, int(ceil(float(max_hp) * 0.14 * delta))))
		mp = mini(max_mp, mp + maxi(1, int(ceil(float(max_mp) * 0.22 * mp_regen_mult * delta))))
		if hp != old_hp or mp != old_mp:
			changed = true
	else:
		if mp < max_mp:
			var regen: int = maxi(0, int(floor(float(max_mp) * 0.025 * mp_regen_mult * delta)))
			if regen > 0:
				mp = mini(max_mp, mp + regen)
				changed = true

	if changed:
		stats_changed.emit()


func get_class_data(cid: String = "") -> Dictionary:
	var target_id: String = class_id if cid.is_empty() else cid
	for c: Dictionary in classes_data:
		if str(c.get("id", "")) == target_id:
			return c
	return classes_data[0] if not classes_data.is_empty() else {}


func get_class_skills(cid: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Dictionary = get_class_data(cid)
	for s: Variant in c.get("skills", []) as Array:
		if s is Dictionary:
			out.append(s as Dictionary)
	return out


func get_class_qigong(cid: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: Dictionary = get_class_data(cid)
	for q: Variant in c.get("qigong", []) as Array:
		if q is Dictionary:
			out.append(q as Dictionary)
	return out


func get_skill_by_slot(slot_num: int) -> Dictionary:
	var fallback: Dictionary = {}
	for s: Dictionary in get_class_skills():
		if int(s.get("slot", 0)) != slot_num:
			continue
		var req_fac: String = str(s.get("faction", "any"))
		if req_fac == "any" or req_fac == faction:
			return s
		if fallback.is_empty() and req_fac == "righteous":
			fallback = s
	return fallback


func get_faction_label() -> String:
	if faction == "righteous":
		return "正派"
	if faction == "evil":
		return "邪派"
	return "中立"


func get_job_title() -> String:
	var c: Dictionary = get_class_data()
	if job_tier >= 2:
		if faction == "evil":
			return str(c.get("job2_evil_title", "邪二转高手"))
		return str(c.get("job2_righteous_title", "正二转高手"))
	if job_tier >= 1:
		return str(c.get("job1_title", "一转高手"))
	return str(c.get("job0_title", "江湖新秀"))


func get_total_qigong_points() -> int:
	return maxi(1, level) + (5 if job_tier >= 1 else 0) + (10 if job_tier >= 2 else 0)


func get_spent_qigong_points(cid: String = "") -> int:
	var spent: int = 0
	for q: Dictionary in get_class_qigong(cid):
		spent += int(qigong_levels.get(str(q.get("id", "")), 0))
	return spent


func get_unspent_qigong_points(cid: String = "") -> int:
	return maxi(0, get_total_qigong_points() - get_spent_qigong_points(cid))


func get_qigong_invested(qid: String) -> int:
	return int(qigong_levels.get(qid, 0))


func get_qigong_effective_level(qid: String) -> int:
	var invested: int = get_qigong_invested(qid)
	if invested <= 0:
		return 0
	return invested + qigong_bonus_all


func get_qigong_stat(effect_type: String, cid: String = "") -> float:
	var total: float = 0.0
	for q: Dictionary in get_class_qigong(cid):
		if str(q.get("effect_type", "")) != effect_type:
			continue
		if job_tier < int(q.get("job_req", 0)):
			continue
		var eff_lvl: int = get_qigong_effective_level(str(q.get("id", "")))
		total += float(eff_lvl) * float(q.get("per_level", 0.0))
	return total


func allocate_qigong(qid: String, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	var target_q: Dictionary = {}
	for q: Dictionary in get_class_qigong():
		if str(q.get("id", "")) == qid:
			target_q = q
			break
	if target_q.is_empty():
		return false
	var req_job: int = int(target_q.get("job_req", 0))
	if job_tier < req_job:
		add_log("【%s】需要完成【二转（Lv.35）】后方可修炼！" % str(target_q.get("name", "")), "#ffaa66")
		return false
	var max_lvl: int = int(target_q.get("max_level", 20))
	var cur: int = get_qigong_invested(qid)
	var avail: int = get_unspent_qigong_points()
	var add_n: int = mini(amount, mini(max_lvl - cur, avail))
	if add_n <= 0:
		return false
	qigong_levels[qid] = cur + add_n
	recalc_stats(false)
	qigong_changed.emit()
	add_log(
		"气功修炼：【%s】提升至 %d / %d 级！" % [str(target_q.get("name", "")), cur + add_n, max_lvl],
		"#8ef2ff"
	)
	return true


func reset_class_qigong() -> void:
	for q: Dictionary in get_class_qigong():
		qigong_levels.erase(str(q.get("id", "")))
	recalc_stats(false)
	qigong_changed.emit()
	add_log("已洗点重置当前职业气功，气功点已全部返还！", "#ffe07d")


func get_cloak_data(idx: int = -1) -> Dictionary:
	var i: int = cloak_index if idx < 0 else idx
	if cloaks_data.is_empty():
		return {}
	return cloaks_data[clampi(i, 0, cloaks_data.size() - 1)]


func get_enhance_info(lvl: int = -1) -> Dictionary:
	var target_lvl: int = enhance_level if lvl < 0 else lvl
	if enhance_table.is_empty():
		return {"level": 0, "atk_bonus": 0, "tier": "none", "label": "凡铁无光"}
	return enhance_table[clampi(target_lvl, 0, enhance_table.size() - 1)]


func get_glow_tier_int(lvl: int = -1) -> int:
	var tier_name: String = str(get_enhance_info(lvl).get("tier", "none"))
	match tier_name:
		"faint":
			return 1
		"cyan_6":
			return 2
		"gold_violet_8":
			return 3
		"flame_dragon_10":
			return 4
		_:
			return 0


func _equip_bonuses() -> Dictionary:
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null and inv.has_method("get_total_bonuses"):
		return inv.call("get_total_bonuses") as Dictionary
	return {}


func get_atk() -> int:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	var enh: Dictionary = get_enhance_info()
	var eq: Dictionary = _equip_bonuses()
	var base: int = int(c.get("base_atk", 46))
	var lvl_gain: int = (level - 1) * 7
	var job_gain: int = (28 if job_tier >= 1 else 0) + (65 if job_tier >= 2 else 0)
	var raw_total: float = float(
		base + lvl_gain + job_gain + int(cloak.get("atk_bonus", 0))
		+ int(enh.get("atk_bonus", 0)) + int(eq.get("atk", 0))
	)
	raw_total *= (1.0 + get_qigong_stat("atk_pct"))
	if rage_burst_timer > 0.0:
		raw_total *= 1.45
	return int(round(raw_total))


func get_def() -> int:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	var eq: Dictionary = _equip_bonuses()
	var base: int = int(c.get("base_def", 18))
	var job_gain: int = (12 if job_tier >= 1 else 0) + (28 if job_tier >= 2 else 0)
	var raw_total: float = float(
		base + (level - 1) * 3 + job_gain + int(cloak.get("def_bonus", 0)) + int(eq.get("def", 0))
	)
	raw_total *= (1.0 + get_qigong_stat("def_pct"))
	if shield_timer > 0.0:
		raw_total *= 1.5
	return int(round(raw_total))


func get_combat_bonuses() -> Dictionary:
	var base_c: float = 0.34 if rage_burst_timer > 0.0 else 0.20
	var eq: Dictionary = _equip_bonuses()
	return {
		"crit_chance": clampf(base_c + get_qigong_stat("crit_chance"), 0.05, 0.85),
		"crit_mult": 1.55 + get_qigong_stat("crit_dmg"),
		"super_crit": clampf(get_qigong_stat("super_crit_chance"), 0.0, 0.55),
		"combo_chance": clampf(get_qigong_stat("combo_chance"), 0.0, 0.65),
		"skill_dmg_mult": 1.0 + get_qigong_stat("skill_dmg_pct") + float(eq.get("wugong_pct", 0.0)),
		"chase_dmg": int(eq.get("chase_dmg", 0)),
		"min_floor": clampf(0.90 + get_qigong_stat("min_dmg_floor") * 0.5, 0.90, 1.08),
		"range_bonus": get_qigong_stat("range_bonus"),
		"heal_mult": 1.0 + get_qigong_stat("heal_pct"),
	}


func get_mp_cost(raw_cost: int) -> int:
	var red: float = clampf(get_qigong_stat("mp_cost_red"), 0.0, 0.45)
	return maxi(1, int(round(float(raw_cost) * (1.0 - red))))


func _rage_duration() -> float:
	return 15.0 + get_qigong_stat("rage_ext")


func _rage_gain_mult() -> float:
	return 1.0 + get_qigong_stat("rage_ext") * 0.04


func recalc_stats(refill: bool = false) -> void:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	var eq: Dictionary = _equip_bonuses()
	var job_hp: int = (180 if job_tier >= 1 else 0) + (420 if job_tier >= 2 else 0)
	var job_mp: int = (90 if job_tier >= 1 else 0) + (220 if job_tier >= 2 else 0)
	var base_hp: float = float(
		int(c.get("base_hp", 420)) + (level - 1) * 65 + job_hp
		+ int(cloak.get("hp_bonus", 0)) + int(eq.get("hp", 0))
	)
	var base_mp: float = float(
		int(c.get("base_mp", 200)) + (level - 1) * 28 + job_mp + int(eq.get("mp", 0))
	)
	max_hp = int(round(base_hp * (1.0 + get_qigong_stat("hp_pct"))))
	max_mp = int(round(base_mp * (1.0 + get_qigong_stat("mp_pct"))))
	exp_to_next = 90 + (level - 1) * 55
	if refill:
		hp = max_hp
		mp = max_mp
	else:
		hp = mini(hp, max_hp)
		mp = mini(mp, max_mp)
	stats_changed.emit()


func switch_class(new_class_id: String) -> void:
	var found: bool = false
	for c: Dictionary in classes_data:
		if str(c.get("id", "")) == new_class_id:
			found = true
			break
	if not found:
		return
	class_id = new_class_id
	skill_cooldowns.clear()
	recalc_stats(true)
	class_changed.emit(class_id)
	qigong_changed.emit()
	var c_data: Dictionary = get_class_data()
	add_log(
		"切换职业为【%s · %s】，兵器：%s" % [
			c_data.get("name", ""), get_job_title(), c_data.get("weapon_name", "")
		],
		"#8ef2ff"
	)


func set_cloak(index: int) -> void:
	if cloaks_data.is_empty():
		return
	cloak_index = clampi(index, 0, cloaks_data.size() - 1)
	recalc_stats(false)
	cloak_changed.emit(cloak_index)
	add_log("已换装门派披风：【%s】" % str(get_cloak_data().get("name", "")), "#ffd970")


func set_enhance_level_preview(target_lvl: int) -> void:
	enhance_level = clampi(target_lvl, 0, 10)
	enhance_changed.emit(enhance_level)
	stats_changed.emit()
	add_log("演武试光：兵器已预览为 +%d【%s】！" % [enhance_level, str(get_enhance_info().get("label", ""))], "#ffe066")


func try_enhance_weapon() -> Dictionary:
	if enhance_level >= 10:
		return {"ok": false, "success": false, "reason": "已达最高强化 +10！"}
	var next_info: Dictionary = get_enhance_info(enhance_level + 1)
	var stone_cost: int = int(next_info.get("stone_cost", 1))
	var gold_cost: int = int(next_info.get("gold_cost", 100))
	if enhance_stones < stone_cost:
		return {"ok": false, "success": false, "reason": "强化石不足（需要 %d 颗）" % stone_cost}
	if silver < gold_cost:
		return {"ok": false, "success": false, "reason": "银两不足（需要 %d）" % gold_cost}
	enhance_stones -= stone_cost
	silver -= gold_cost
	var rate: float = float(next_info.get("rate", 0.8))
	var success: bool = randf() <= rate
	if success:
		enhance_level += 1
		enhance_changed.emit(enhance_level)
		add_log("强化成功！兵器升至 +%d【%s】！" % [enhance_level, str(get_enhance_info().get("label", ""))], "#ffea66")
	else:
		add_log("强化未成，刀剑笑保底护符生效，兵器保持 +%d！" % enhance_level, "#ff9977")
	stats_changed.emit()
	return {"ok": true, "success": success, "level": enhance_level}


func add_exp_and_loot(exp_gain: int, gold_gain: int, got_stone: bool, got_pot: bool) -> bool:
	kills_total += 1
	silver += gold_gain
	if got_stone:
		enhance_stones += 1
	if got_pot:
		hp_potions += 1
	exp_val += exp_gain
	var leveled_up: bool = false
	while level < 60 and exp_val >= exp_to_next:
		exp_val -= exp_to_next
		level += 1
		leveled_up = true
		recalc_stats(true)
		qigong_changed.emit()
		add_log("恭喜升级！当前 Lv.%d（获得气功点+1 · 剩余 %d 点）" % [level, get_unspent_qigong_points()], "#ffe866")
		if level == 10 and job_tier == 0:
			add_log("已达 10 级！回泫勃派找【泫勃派门主】完成一转！", "#78f5ff")
		elif level == 35 and job_tier < 2:
			add_log("已达 35 级！回城找【泫勃派门主】抉择【正派/邪派二转】！", "#ff94ff")
	stats_changed.emit()
	return leveled_up


func can_advance_job1() -> bool:
	return job_tier == 0 and level >= 10


func advance_job1() -> bool:
	if not can_advance_job1():
		return false
	job_tier = 1
	recalc_stats(true)
	job_changed.emit(job_tier)
	qigong_changed.emit()
	add_log("恭喜完成【一转】晋升【%s】！解锁 F3 绝技并获赠 5 点气功点！" % get_job_title(), "#ffdf55")
	return true


func can_advance_job2() -> bool:
	return level >= 35 and job_tier < 2


func advance_job2(chosen_faction: String) -> bool:
	if chosen_faction != "righteous" and chosen_faction != "evil":
		return false
	if level < 35:
		return false
	job_tier = 2
	faction = chosen_faction
	skill_cooldowns.clear()
	recalc_stats(true)
	job_changed.emit(job_tier)
	faction_changed.emit(faction)
	qigong_changed.emit()
	var col: String = "#6ef7ff" if faction == "righteous" else "#ff5588"
	add_log(
		"★ 晋升【%s】（%s）！解锁 F4/F5 阵营绝技与第 6 终极气功（+10气功点）！" % [
			get_job_title(), get_faction_label()
		],
		col
	)
	return true


func add_rage(amount: float) -> void:
	rage = clampf(rage + amount * _rage_gain_mult(), 0.0, 100.0)
	stats_changed.emit()


func trigger_rage_burst() -> bool:
	if rage < 100.0:
		add_log("怒气未满（当前 %d%%），击杀或攻击怪物积攒怒气！" % int(rage), "#ffb366")
		return false
	rage = 0.0
	var dur: float = _rage_duration()
	rage_burst_timer = dur
	meditating = false
	add_log("怒气爆发！攻击力暴涨 45%%，持续 %.1f 秒（受狂风万破加成）！" % dur, "#ff6644")
	stats_changed.emit()
	return true


func use_hp_potion() -> bool:
	if hp_potions <= 0:
		add_log("金创药已用完，回城找金香玉补充。", "#ff8877")
		return false
	if hp >= max_hp:
		return false
	hp_potions -= 1
	var h_mult: float = 1.0 + get_qigong_stat("heal_pct")
	var amount: int = maxi(120, int(round(float(max_hp) * 0.42 * h_mult)))
	hp = mini(max_hp, hp + amount)
	add_log("服用金创药，回复 %d 点气血。" % amount, "#ff99aa")
	stats_changed.emit()
	return true


func use_mp_potion() -> bool:
	if mp_potions <= 0:
		add_log("野生人参已用完，回城找金香玉补充。", "#ff8877")
		return false
	if mp >= max_mp:
		return false
	mp_potions -= 1
	var mp_mult: float = 1.0 + get_qigong_stat("mp_regen_pct") * 0.5
	var amount: int = maxi(80, int(round(float(max_mp) * 0.55 * mp_mult)))
	mp = mini(max_mp, mp + amount)
	add_log("服用野生人参，回复 %d 点内力。" % amount, "#7ae5ff")
	stats_changed.emit()
	return true


func take_damage(raw_dmg: int, attacker: Node3D = null) -> int:
	if meditating:
		meditating = false
	var eq: Dictionary = _equip_bonuses()
	# 1. 百变神行 + 寒玉石回避判定
	var dodge_p: float = clampf(get_qigong_stat("dodge_chance") + float(eq.get("dodge_pct", 0.0)), 0.0, 0.60)
	if dodge_p > 0.0 and randf() < dodge_p:
		defense_proc_triggered.emit("dodge", 0, attacker)
		return 0

	var wudef_red: float = clampf(float(eq.get("wudef_pct", 0.0)), 0.0, 0.45)
	var mitigated: int = maxi(4, int(round(float(raw_dmg - int(round(float(get_def()) * 0.45))) * (1.0 - wudef_red))))

	# 2. 护身罡气（50% 减伤护体）
	var guard_p: float = clampf(get_qigong_stat("guard_chance"), 0.0, 0.55)
	if guard_p > 0.0 and randf() < guard_p:
		mitigated = maxi(2, int(round(float(mitigated) * 0.5)))
		defense_proc_triggered.emit("guard", mitigated, attacker)

	# 3. 四两千金（二转刀客反伤）
	var refl_p: float = clampf(get_qigong_stat("reflect_chance"), 0.0, 0.55)
	if refl_p > 0.0 and attacker != null and is_instance_valid(attacker) and randf() < refl_p:
		var refl_dmg: int = maxi(15, int(round(float(raw_dmg) * 0.95 + float(get_atk()) * 0.35)))
		if attacker.has_method("apply_damage"):
			attacker.call("apply_damage", refl_dmg)
		defense_proc_triggered.emit("reflect", refl_dmg, attacker)

	hp = maxi(0, hp - mitigated)
	add_rage(6.0)
	if hp <= 0:
		hp = max_hp
		mp = max_mp
		add_log("气血耗尽，已被泫勃派弟子救回城内满血复生！", "#ffd27a")
	stats_changed.emit()
	return mitigated


func set_target(node: Node3D) -> void:
	if current_target != node:
		current_target = node
		target_changed.emit(node)


func add_log(msg: String, color_hex: String = "#f0ead6") -> void:
	event_log.append({"text": msg, "color": color_hex})
	if event_log.size() > 50:
		event_log.remove_at(0)
	log_added.emit(msg, color_hex)


func get_quest_summary() -> String:
	var unspent: int = get_unspent_qigong_points()
	var qg_tip: String = "（有 %d 气功点按K加点）" % unspent if unspent > 0 else ""
	if job_tier >= 2:
		return "★ %s【%s】· 强化+10与正邪镇派大招已解禁%s" % [get_faction_label(), get_job_title(), qg_tip]
	if job_tier >= 1:
		if level >= 35:
			return "★ 已达 35 级！回城找【门主】抉择正/邪二转！"
		return "一转【%s】· 升至 Lv.35 开启正邪二转（当前 Lv.%d）%s" % [get_job_title(), level, qg_tip]
	if level >= 10:
		return "★ 已达 10 级！回城找【泫勃派门主】完成一转"
	return "南门外刷怪升至 Lv.10（当前 Lv.%d / 10）%s" % [level, qg_tip]
