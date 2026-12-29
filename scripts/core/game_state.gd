extends Node

## Central RPG state autoload for Phase 1 Yulgang vertical slice.

signal stats_changed
signal class_changed(class_id: String)
signal enhance_changed(level: int)
signal cloak_changed(cloak_index: int)
signal job_changed(job_tier: int)
signal log_added(message: String, color_hex: String)
signal target_changed(target_node: Node3D)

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

var current_target: Node3D = null
var qinggong_active: bool = false
var meditating: bool = false
var skill_cooldowns: Dictionary = {}
var event_log: Array[Dictionary] = []


func _ready() -> void:
	_load_data()
	recalc_stats(true)
	add_log("欢迎来到泫勃派！WASD/左键点地移动，Tab锁怪，F1–F3(1–3)放武功。", "#ffe082")
	add_log("提示：去东侧找【刀剑笑】强化 +6/+8/+10，升至 10 级找【门主】一转！", "#8be8ff")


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

	if meditating:
		var old_hp: int = hp
		var old_mp: int = mp
		hp = mini(max_hp, hp + maxi(1, int(ceil(float(max_hp) * 0.14 * delta))))
		mp = mini(max_mp, mp + maxi(1, int(ceil(float(max_mp) * 0.22 * delta))))
		if hp != old_hp or mp != old_mp:
			changed = true
	else:
		# Gentle out-of-combat mana breathing regen
		if mp < max_mp:
			var regen: int = maxi(0, int(floor(float(max_mp) * 0.025 * delta)))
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


func get_skill_by_slot(slot_num: int) -> Dictionary:
	for s: Dictionary in get_class_skills():
		if int(s.get("slot", 0)) == slot_num:
			return s
	return {}


func get_job_title() -> String:
	var c: Dictionary = get_class_data()
	if job_tier >= 1:
		return str(c.get("job1_title", "一转高手"))
	return str(c.get("job0_title", "江湖新秀"))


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


func get_atk() -> int:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	var enh: Dictionary = get_enhance_info()
	var base: int = int(c.get("base_atk", 46))
	var lvl_gain: int = (level - 1) * 7
	var job_gain: int = 28 if job_tier >= 1 else 0
	var total: int = base + lvl_gain + job_gain + int(cloak.get("atk_bonus", 0)) + int(enh.get("atk_bonus", 0))
	if rage_burst_timer > 0.0:
		total = int(round(float(total) * 1.45))
	return total


func get_def() -> int:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	var base: int = int(c.get("base_def", 18))
	var total: int = base + (level - 1) * 3 + (12 if job_tier >= 1 else 0) + int(cloak.get("def_bonus", 0))
	if shield_timer > 0.0:
		total = int(round(float(total) * 1.5))
	return total


func recalc_stats(refill: bool = false) -> void:
	var c: Dictionary = get_class_data()
	var cloak: Dictionary = get_cloak_data()
	max_hp = int(c.get("base_hp", 420)) + (level - 1) * 65 + (180 if job_tier >= 1 else 0) + int(cloak.get("hp_bonus", 0))
	max_mp = int(c.get("base_mp", 200)) + (level - 1) * 28 + (90 if job_tier >= 1 else 0)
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
	while level < 30 and exp_val >= exp_to_next:
		exp_val -= exp_to_next
		level += 1
		leveled_up = true
		recalc_stats(true)
		add_log("恭喜升级！当前等级 Lv.%d（攻击 +%d / 气血上限 %d）" % [level, 7, max_hp], "#ffe866")
		if level == 10 and job_tier == 0:
			add_log("已达 10 级！回泫勃派找【泫勃派门主】即可完成一转！", "#78f5ff")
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
	add_log("恭喜完成【一转】晋升【%s】！已解锁 F3 终极绝技！" % get_job_title(), "#ffdf55")
	return true


func add_rage(amount: float) -> void:
	rage = clampf(rage + amount, 0.0, 100.0)
	stats_changed.emit()


func trigger_rage_burst() -> bool:
	if rage < 100.0:
		add_log("怒气未满（当前 %d%%），击杀或攻击怪物积攒怒气！" % int(rage), "#ffb366")
		return false
	rage = 0.0
	rage_burst_timer = 15.0
	meditating = false
	add_log("怒气爆发！攻击力暴涨 45%，持续 15 秒！", "#ff6644")
	stats_changed.emit()
	return true


func use_hp_potion() -> bool:
	if hp_potions <= 0:
		add_log("金创药已用完，回城找金香玉补充。", "#ff8877")
		return false
	if hp >= max_hp:
		return false
	hp_potions -= 1
	var amount: int = maxi(120, int(round(float(max_hp) * 0.42)))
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
	var amount: int = maxi(80, int(round(float(max_mp) * 0.55)))
	mp = mini(max_mp, mp + amount)
	add_log("服用野生人参，回复 %d 点内力。" % amount, "#7ae5ff")
	stats_changed.emit()
	return true


func take_damage(raw_dmg: int) -> int:
	if meditating:
		meditating = false
	var mitigated: int = maxi(4, raw_dmg - int(round(float(get_def()) * 0.45)))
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
	if event_log.size() > 40:
		event_log.remove_at(0)
	log_added.emit(msg, color_hex)


func get_quest_summary() -> String:
	if job_tier >= 1:
		return "已完成一转【%s】· 可挑战山贼首领与强化 +10！" % get_job_title()
	if level >= 10:
		return "★ 已达 10 级！回城找【泫勃派门主】完成一转解禁 F3 绝技"
	return "南门外翠坡刷怪升至 Lv.10（当前 Lv.%d / 10，已击杀 %d）" % [level, kills_total]
