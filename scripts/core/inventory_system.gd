extends Node

## Manages 8-slot tiered equipment (Lv.1-60, Righteous/Evil splits), 48-slot Bag,
## classic 4-socket Diamond/Jade synthesis (合1~合4), +1..+10 weapon/armor enhancement,
## auto-potion thresholds, and local JSON Save/Load.

signal inventory_changed
signal equipment_changed

const MAX_BAG_SLOTS: int = 48
const SYNTH_RATES: Array[float] = [0.85, 0.65, 0.45, 0.28]
const SAVE_PATH: String = "user://jianghu_save.json"

var slots_meta: Array[Dictionary] = []
var stones_catalog: Dictionary = {}
var templates_catalog: Dictionary = {}

var equipped: Dictionary = {}
var bag: Array[Dictionary] = []
var stones: Dictionary = {}
var _next_uid: int = 100

var auto_hp_pct: int = 45
var auto_mp_pct: int = 30
var _auto_pot_cd: float = 0.0


func _ready() -> void:
	_load_catalog()
	_init_starter_gear()
	GameState.class_changed.connect(_on_class_changed)
	GameState.enhance_changed.connect(_on_global_enhance_changed)
	_sync_to_game_state()


func _process(delta: float) -> void:
	if _auto_pot_cd > 0.0:
		_auto_pot_cd = maxf(0.0, _auto_pot_cd - delta)
		return
	if auto_hp_pct > 0 and GameState.max_hp > 0 and GameState.hp > 0:
		var hp_ratio: int = int(round(float(GameState.hp) * 100.0 / float(GameState.max_hp)))
		if hp_ratio <= auto_hp_pct and GameState.hp_potions > 0:
			if GameState.use_hp_potion():
				_auto_pot_cd = 1.5
				return
	if auto_mp_pct > 0 and GameState.max_mp > 0:
		var mp_ratio: int = int(round(float(GameState.mp) * 100.0 / float(GameState.max_mp)))
		if mp_ratio <= auto_mp_pct and GameState.mp_potions > 0:
			if GameState.use_mp_potion():
				_auto_pot_cd = 1.5


func _load_catalog() -> void:
	var path: String = "res://data/equipment_data.json"
	if not FileAccess.file_exists(path):
		push_warning("Missing equipment_data.json")
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var root_dict: Dictionary = parsed as Dictionary
	for s: Variant in root_dict.get("slots", []) as Array:
		if s is Dictionary:
			slots_meta.append(s as Dictionary)
	for st: Variant in root_dict.get("stones", []) as Array:
		if st is Dictionary:
			var sd: Dictionary = st as Dictionary
			stones_catalog[str(sd.get("id", ""))] = sd
	for t: Variant in root_dict.get("templates", []) as Array:
		if t is Dictionary:
			var td: Dictionary = t as Dictionary
			templates_catalog[str(td.get("id", ""))] = td


func _init_starter_gear() -> void:
	equipped.clear()
	bag.clear()
	stones = {
		"diamond_atk": 4,
		"diamond_wugong": 3,
		"diamond_chase": 2,
		"diamond_qigong": 1,
		"jade_def": 4,
		"jade_hp": 3,
		"jade_dodge": 2,
		"jade_wudef": 2,
		"lucky_charm": 5,
		"guard_charm": 3,
	}
	var cid: String = GameState.class_id
	equipped["weapon"] = create_item("wp_%s_1" % cid, GameState.enhance_level)
	equipped["armor"] = create_item("arm_1", 0)
	equipped["bracer_l"] = create_item("bracer_l_1", 0)
	equipped["bracer_r"] = create_item("bracer_r_1", 0)
	equipped["boots"] = create_item("boots_1", 0)
	add_item(create_item("wp_%s_10" % cid, 0))
	add_item(create_item("arm_10", 0))
	add_item(create_item("neck_10", 0))
	add_item(create_item("ring_10", 0))


func create_item(template_id: String, enhance_lvl: int = 0) -> Dictionary:
	var tpl: Dictionary = templates_catalog.get(template_id, {}) as Dictionary
	if tpl.is_empty():
		return {}
	_next_uid += 1
	var item: Dictionary = tpl.duplicate(true)
	item["uid"] = _next_uid
	item["template_id"] = template_id
	item["enhance"] = clampi(enhance_lvl, 0, 10)
	item["sockets"] = []
	return item


func add_item(item: Dictionary) -> bool:
	if item.is_empty() or bag.size() >= MAX_BAG_SLOTS:
		return false
	bag.append(item)
	inventory_changed.emit()
	return true


func add_stone(stone_id: String, count: int = 1) -> void:
	if count <= 0 or not stones_catalog.has(stone_id):
		return
	stones[stone_id] = int(stones.get(stone_id, 0)) + count
	inventory_changed.emit()


func get_stone_count(stone_id: String) -> int:
	return int(stones.get(stone_id, 0))


func get_stone_info(stone_id: String) -> Dictionary:
	return stones_catalog.get(stone_id, {}) as Dictionary


func get_rarity_color(rarity: String) -> String:
	match rarity:
		"rare":
			return "#5ecfff"
		"epic":
			return "#d682ff"
		"legendary":
			return "#ffd652"
		_:
			return "#e8eef2"


func get_item_display_name(item: Dictionary) -> String:
	if item.is_empty():
		return "（空）"
	var base_name: String = str(item.get("name", "未知装备"))
	var sock_cnt: int = (item.get("sockets", []) as Array).size()
	var enh: int = int(item.get("enhance", 0))
	var prefix: String = ""
	if sock_cnt > 0:
		prefix += "[合%d]" % sock_cnt
	if enh > 0:
		prefix += "[+%d]" % enh
	return "%s %s" % [prefix, base_name] if not prefix.is_empty() else base_name


func get_item_power(item: Dictionary) -> int:
	if item.is_empty():
		return 0
	var atk: int = int(item.get("atk", 0)) + int(item.get("enhance", 0)) * (
		14 if str(item.get("slot", "")) == "weapon" else 2
	)
	var df: int = int(item.get("def", 0)) + int(item.get("enhance", 0)) * (
		6 if str(item.get("slot", "")) != "weapon" else 0
	)
	var hp: int = int(item.get("hp", 0))
	var qg: int = int(item.get("qigong_all", 0)) * 55
	var sock_bonus: int = (item.get("sockets", []) as Array).size() * 35
	return atk * 3 + df * 2 + int(hp / 8.0) + qg + sock_bonus


func can_equip(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {"ok": false, "reason": "无效装备"}
	var lreq: int = int(item.get("level_req", 1))
	if GameState.level < lreq:
		return {"ok": false, "reason": "需要等级 Lv.%d" % lreq}
	var jreq: int = int(item.get("job_req", 0))
	if GameState.job_tier < jreq:
		var jtxt: String = "二转" if jreq >= 2 else "一转"
		return {"ok": false, "reason": "需要完成%s" % jtxt}
	var creq: String = str(item.get("class_req", "any"))
	if creq != "any" and creq != GameState.class_id:
		return {"ok": false, "reason": "职业不符（仅限 %s）" % creq}
	var freq: String = str(item.get("faction_req", "any"))
	if freq != "any" and freq != GameState.faction:
		var ftxt: String = "正派" if freq == "righteous" else "邪派"
		return {"ok": false, "reason": "阵营不符（仅限%s）" % ftxt}
	return {"ok": true, "reason": ""}


func equip_item(uid: int) -> Dictionary:
	var idx: int = -1
	for i: int in range(bag.size()):
		if int(bag[i].get("uid", -1)) == uid:
			idx = i
			break
	if idx < 0:
		return {"ok": false, "reason": "背包中未找到该装备"}
	var item: Dictionary = bag[idx]
	var check: Dictionary = can_equip(item)
	if not bool(check.get("ok", false)):
		GameState.add_log("无法穿戴【%s】：%s" % [str(item.get("name", "")), str(check.get("reason", ""))], "#ff9478")
		return check
	var slot_name: String = str(item.get("slot", ""))
	if slot_name.is_empty():
		return {"ok": false, "reason": "未知装备部位"}
	bag.remove_at(idx)
	if equipped.has(slot_name) and not (equipped[slot_name] as Dictionary).is_empty():
		bag.append(equipped[slot_name] as Dictionary)
	equipped[slot_name] = item
	if slot_name == "weapon":
		GameState.enhance_level = int(item.get("enhance", 0))
		GameState.enhance_changed.emit(GameState.enhance_level)
	_sync_to_game_state()
	equipment_changed.emit()
	inventory_changed.emit()
	GameState.add_log("已装备【%s】！" % get_item_display_name(item), get_rarity_color(str(item.get("rarity", "common"))))
	return {"ok": true, "item": item}


func unequip_slot(slot_name: String) -> bool:
	if not equipped.has(slot_name) or bag.size() >= MAX_BAG_SLOTS:
		return false
	var item: Dictionary = equipped[slot_name] as Dictionary
	if item.is_empty():
		return false
	equipped.erase(slot_name)
	bag.append(item)
	if slot_name == "weapon":
		GameState.enhance_level = 0
		GameState.enhance_changed.emit(0)
	_sync_to_game_state()
	equipment_changed.emit()
	inventory_changed.emit()
	return true


func sell_item(uid: int) -> int:
	for i: int in range(bag.size()):
		if int(bag[i].get("uid", -1)) == uid:
			var item: Dictionary = bag[i]
			var price: int = int(item.get("sell_price", 50))
			bag.remove_at(i)
			GameState.silver += price
			GameState.stats_changed.emit()
			inventory_changed.emit()
			GameState.add_log("出售【%s】获得 %d 银两。" % [str(item.get("name", "")), price], "#ffe07d")
			return price
	return 0


func auto_equip_best() -> int:
	var count: int = 0
	var changed: bool = true
	while changed:
		changed = false
		for item: Dictionary in bag.duplicate():
			if not bool(can_equip(item).get("ok", false)):
				continue
			var slot_name: String = str(item.get("slot", ""))
			var cur: Dictionary = equipped.get(slot_name, {}) as Dictionary
			if get_item_power(item) > get_item_power(cur):
				if bool(equip_item(int(item.get("uid", -1))).get("ok", false)):
					count += 1
					changed = true
					break
	return count


func grant_demo_set(target_lvl: int, fac: String) -> void:
	var safe_fac: String = "evil" if fac == "evil" else "righteous"
	GameState.level = maxi(GameState.level, target_lvl)
	if target_lvl >= 35:
		GameState.advance_job2(safe_fac)
	elif target_lvl >= 10 and GameState.job_tier < 1:
		GameState.advance_job1()
	var cid: String = GameState.class_id
	var suffix: String = "r" if safe_fac == "righteous" else "e"
	var tier: int = 60 if target_lvl >= 60 else (50 if target_lvl >= 50 else (35 if target_lvl >= 35 else 20))
	var wp_id: String = "wp_%s_%d_%s" % [cid, tier, suffix] if tier >= 35 else "wp_%s_%d" % [cid, tier]
	var arm_id: String = "arm_%d_%s" % [tier, suffix] if tier >= 35 else "arm_%d" % tier
	var bl_id: String = "bracer_l_50" if tier >= 50 else ("bracer_l_35_%s" % suffix if tier >= 35 else "bracer_l_20")
	var br_id: String = "bracer_r_50" if tier >= 50 else ("bracer_r_35_%s" % suffix if tier >= 35 else "bracer_r_20")
	var bt_id: String = "boots_50" if tier >= 50 else ("boots_35_%s" % suffix if tier >= 35 else "boots_20")
	var acc_tier: int = 50 if tier >= 50 else (35 if tier >= 35 else 10)
	var ids: Array[String] = [
		wp_id, arm_id, bl_id, br_id, bt_id,
		"neck_%d" % acc_tier, "ear_%d" % (15 if acc_tier == 10 else acc_tier), "ring_%d" % acc_tier
	]
	for tid: String in ids:
		var it: Dictionary = create_item(tid, 8 if tid.begins_with("wp_") else 6)
		if it.is_empty():
			continue
		if str(it.get("slot", "")) == "weapon":
			it["sockets"] = [
				stones_catalog["diamond_wugong"].duplicate(),
				stones_catalog["diamond_wugong"].duplicate(),
				stones_catalog["diamond_atk"].duplicate(),
				stones_catalog["diamond_qigong"].duplicate(),
			]
		elif str(it.get("slot", "")) == "armor":
			it["sockets"] = [
				stones_catalog["jade_def"].duplicate(),
				stones_catalog["jade_hp"].duplicate(),
				stones_catalog["jade_wudef"].duplicate(),
				stones_catalog["jade_dodge"].duplicate(),
			]
		var slot_n: String = str(it.get("slot", ""))
		equipped[slot_n] = it
	var wp: Dictionary = equipped.get("weapon", {}) as Dictionary
	GameState.enhance_level = int(wp.get("enhance", 8))
	GameState.enhance_changed.emit(GameState.enhance_level)
	_sync_to_game_state()
	equipment_changed.emit()
	inventory_changed.emit()
	GameState.add_log(
		"★ 演武试装：已穿戴 Lv.%d %s 极品合4神兵战甲全套！" % [tier, "正派" if safe_fac == "righteous" else "邪派"],
		"#ffe066"
	)


func synthesize_stone(slot_name: String, stone_id: String, use_lucky: bool = false) -> Dictionary:
	if not equipped.has(slot_name):
		return {"ok": false, "success": false, "reason": "该部位未穿戴装备"}
	var item: Dictionary = equipped[slot_name] as Dictionary
	var st: Dictionary = get_stone_info(stone_id)
	if st.is_empty():
		return {"ok": false, "success": false, "reason": "未知石头类型"}
	var expected_kind: String = "diamond" if slot_name == "weapon" else "jade"
	if slot_name in ["necklace", "earring", "ring"]:
		return {"ok": false, "success": false, "reason": "饰品不可合成石头"}
	if str(st.get("kind", "")) != expected_kind:
		var need_txt: String = "金刚石" if expected_kind == "diamond" else "寒玉石"
		return {"ok": false, "success": false, "reason": "该部位仅支持合成【%s】" % need_txt}
	var socks: Array = item.get("sockets", []) as Array
	if socks.size() >= 4:
		return {"ok": false, "success": false, "reason": "已达最高 4 孔（合4）！"}
	if get_stone_count(stone_id) <= 0:
		return {"ok": false, "success": false, "reason": "库存【%s】不足" % str(st.get("name", ""))}
	var gold_cost: int = 120 * (socks.size() + 1)
	if GameState.silver < gold_cost:
		return {"ok": false, "success": false, "reason": "银两不足（需要 %d）" % gold_cost}

	stones[stone_id] = get_stone_count(stone_id) - 1
	GameState.silver -= gold_cost
	var rate: float = SYNTH_RATES[clampi(socks.size(), 0, SYNTH_RATES.size() - 1)]
	if use_lucky and get_stone_count("lucky_charm") > 0:
		stones["lucky_charm"] = get_stone_count("lucky_charm") - 1
		rate = minf(0.98, rate + 0.10)

	var ok_hit: bool = randf() <= rate
	if ok_hit:
		socks.append(st.duplicate())
		item["sockets"] = socks
		_sync_to_game_state()
		equipment_changed.emit()
		GameState.add_log(
			"★ 合成成功！【%s】镶嵌【%s】（合%d）！" % [str(item.get("name", "")), str(st.get("name", "")), socks.size()],
			"#7ef7ff"
		)
	else:
		GameState.add_log("合成未成，石头碎裂，原装备属性保持完好。", "#ff9478")
	inventory_changed.emit()
	GameState.stats_changed.emit()
	return {"ok": true, "success": ok_hit, "sockets": socks.size(), "rate": rate}


func enhance_slot(slot_name: String, use_lucky: bool = false, use_guard: bool = false) -> Dictionary:
	if slot_name != "weapon" and slot_name != "armor":
		return {"ok": false, "success": false, "reason": "仅兵器与战甲可强化"}
	if not equipped.has(slot_name):
		return {"ok": false, "success": false, "reason": "该部位未穿戴装备"}
	var item: Dictionary = equipped[slot_name] as Dictionary
	var cur_enh: int = int(item.get("enhance", 0))
	if cur_enh >= 10:
		return {"ok": false, "success": false, "reason": "已达最高强化 +10！"}
	var next_info: Dictionary = GameState.get_enhance_info(cur_enh + 1)
	var stone_cost: int = int(next_info.get("stone_cost", 1))
	var gold_cost: int = int(next_info.get("gold_cost", 100))
	if GameState.enhance_stones < stone_cost:
		return {"ok": false, "success": false, "reason": "强化石不足（需 %d 颗）" % stone_cost}
	if GameState.silver < gold_cost:
		return {"ok": false, "success": false, "reason": "银两不足（需 %d）" % gold_cost}

	GameState.enhance_stones -= stone_cost
	GameState.silver -= gold_cost
	var rate: float = float(next_info.get("rate", 0.8))
	if use_lucky and get_stone_count("lucky_charm") > 0:
		stones["lucky_charm"] = get_stone_count("lucky_charm") - 1
		rate = minf(0.98, rate + 0.10)
	var guarded: bool = false
	if use_guard and get_stone_count("guard_charm") > 0:
		stones["guard_charm"] = get_stone_count("guard_charm") - 1
		guarded = true

	var ok_hit: bool = randf() <= rate
	if ok_hit:
		cur_enh += 1
		item["enhance"] = cur_enh
		if slot_name == "weapon":
			GameState.enhance_level = cur_enh
			GameState.enhance_changed.emit(cur_enh)
		GameState.add_log("★ 强化成功！【%s】晋升至 +%d！" % [str(item.get("name", "")), cur_enh], "#ffe855")
	else:
		if cur_enh >= 6 and not guarded:
			cur_enh = maxi(5, cur_enh - 1)
			item["enhance"] = cur_enh
			if slot_name == "weapon":
				GameState.enhance_level = cur_enh
				GameState.enhance_changed.emit(cur_enh)
			GameState.add_log("强化失败，未使用守护符，装备略微回落至 +%d！" % cur_enh, "#ff7866")
		else:
			GameState.add_log("强化未成，守护符/刀剑笑护佑生效，保持 +%d！" % cur_enh, "#ffaa77")
	_sync_to_game_state()
	equipment_changed.emit()
	inventory_changed.emit()
	return {"ok": true, "success": ok_hit, "level": cur_enh}


func get_total_bonuses() -> Dictionary:
	var out: Dictionary = {
		"atk": 0, "def": 0, "hp": 0, "mp": 0,
		"wugong_pct": 0.0, "chase_dmg": 0, "dodge_pct": 0.0,
		"wudef_pct": 0.0, "qigong_all": 0,
	}
	for slot_k: Variant in equipped.keys():
		var item: Dictionary = equipped[slot_k] as Dictionary
		if item.is_empty():
			continue
		var slot_n: String = str(slot_k)
		var enh: int = int(item.get("enhance", 0))
		out["atk"] = int(out["atk"]) + int(item.get("atk", 0))
		out["def"] = int(out["def"]) + int(item.get("def", 0)) + (enh * 7 if slot_n == "armor" else 0)
		out["hp"] = int(out["hp"]) + int(item.get("hp", 0)) + (enh * 40 if slot_n == "armor" else 0)
		out["mp"] = int(out["mp"]) + int(item.get("mp", 0))
		out["qigong_all"] = int(out["qigong_all"]) + int(item.get("qigong_all", 0))
		for s: Variant in item.get("sockets", []) as Array:
			if not (s is Dictionary):
				continue
			var sd: Dictionary = s as Dictionary
			var stat_k: String = str(sd.get("stat", ""))
			if stat_k in ["atk", "def", "hp", "mp", "chase_dmg", "qigong_all"]:
				out[stat_k] = int(out[stat_k]) + int(sd.get("value", 0))
			elif stat_k in ["wugong_pct", "dodge_pct", "wudef_pct"]:
				out[stat_k] = float(out[stat_k]) + float(sd.get("value", 0.0))
	return out


func get_armor_visual_info() -> Dictionary:
	var arm: Dictionary = equipped.get("armor", {}) as Dictionary
	return {
		"primary": str(arm.get("visual_primary", "#386894")),
		"trim": str(arm.get("visual_trim", "#d8be7c")),
		"accent": str(arm.get("visual_accent", "#9e3c3c")),
	}


func get_weapon_visual_info() -> Dictionary:
	var wp: Dictionary = equipped.get("weapon", {}) as Dictionary
	return {
		"name": str(wp.get("name", GameState.get_class_data().get("weapon_name", "青钢长剑"))),
		"tint": str(wp.get("tint", "#cfe6f5")),
		"rarity": str(wp.get("rarity", "common")),
		"enhance": int(wp.get("enhance", GameState.enhance_level)),
		"faction": str(wp.get("faction_req", "any")),
	}


func roll_monster_drop(monster_lvl: int, is_boss: bool) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	var stone_pool: Array[String] = [
		"diamond_atk", "diamond_wugong", "diamond_chase", "jade_def", "jade_hp", "jade_dodge", "jade_wudef"
	]
	if is_boss or randf() < 0.42:
		var sid: String = stone_pool[randi() % stone_pool.size()]
		if is_boss and randf() < 0.35:
			sid = "diamond_qigong" if randf() < 0.5 else "lucky_charm"
		var sinfo: Dictionary = get_stone_info(sid)
		drops.append({
			"kind": "stone",
			"stone_id": sid,
			"name": str(sinfo.get("name", "强化石")),
			"rarity": "epic" if sid in ["diamond_qigong", "lucky_charm"] else "rare",
		})
	var eq_chance: float = 1.0 if is_boss else 0.48
	if randf() <= eq_chance:
		var cands: Array[String] = []
		var max_req: int = 10
		if monster_lvl >= 46:
			max_req = 60
		elif monster_lvl >= 34:
			max_req = 50
		elif monster_lvl >= 20:
			max_req = 35
		elif monster_lvl >= 10:
			max_req = 20
		var min_req: int = 35 if monster_lvl >= 36 else (20 if monster_lvl >= 20 else (10 if monster_lvl >= 8 else 1))
		for tid: Variant in templates_catalog.keys():
			var tpl: Dictionary = templates_catalog[tid] as Dictionary
			var lreq: int = int(tpl.get("level_req", 1))
			if lreq >= min_req and lreq <= max_req:
				var creq: String = str(tpl.get("class_req", "any"))
				if creq == "any" or creq == GameState.class_id or randf() < 0.25:
					cands.append(str(tid))
		if not cands.is_empty():
			var picked_tid: String = cands[randi() % cands.size()]
			var it: Dictionary = create_item(picked_tid, 0)
			if not it.is_empty():
				drops.append({
					"kind": "item",
					"item": it,
					"name": str(it.get("name", "装备")),
					"rarity": str(it.get("rarity", "common")),
				})
	return drops


func save_game(path: String = SAVE_PATH) -> bool:
	var data: Dictionary = {
		"version": 3,
		"class_id": GameState.class_id,
		"level": GameState.level,
		"exp_val": GameState.exp_val,
		"job_tier": GameState.job_tier,
		"faction": GameState.faction,
		"silver": GameState.silver,
		"enhance_stones": GameState.enhance_stones,
		"hp_potions": GameState.hp_potions,
		"mp_potions": GameState.mp_potions,
		"enhance_level": GameState.enhance_level,
		"cloak_index": GameState.cloak_index,
		"kills_total": GameState.kills_total,
		"qigong_levels": GameState.qigong_levels,
		"equipped": equipped,
		"bag": bag,
		"stones": stones,
		"auto_hp_pct": auto_hp_pct,
		"auto_mp_pct": auto_mp_pct,
		"current_map_id": QuestSystem.current_map_id,
		"quest_progress": QuestSystem.quest_progress,
		"quest_claimed": QuestSystem.quest_claimed,
	}
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		GameState.add_log("存档写入失败！", "#ff7866")
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	GameState.add_log("★ 江湖进度已保存至本地存档！", "#8cffb5")
	return true


func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		GameState.add_log("未找到本地存档文件。", "#ffaa77")
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	GameState.class_id = str(d.get("class_id", "sword"))
	GameState.level = int(d.get("level", 1))
	GameState.exp_val = int(d.get("exp_val", 0))
	GameState.job_tier = int(d.get("job_tier", 0))
	GameState.faction = str(d.get("faction", "neutral"))
	GameState.silver = int(d.get("silver", 2800))
	GameState.enhance_stones = int(d.get("enhance_stones", 14))
	GameState.hp_potions = int(d.get("hp_potions", 15))
	GameState.mp_potions = int(d.get("mp_potions", 15))
	GameState.enhance_level = int(d.get("enhance_level", 0))
	GameState.cloak_index = int(d.get("cloak_index", 0))
	GameState.kills_total = int(d.get("kills_total", 0))
	GameState.qigong_levels = (d.get("qigong_levels", {}) as Dictionary).duplicate(true)
	equipped = (d.get("equipped", {}) as Dictionary).duplicate(true)
	bag.clear()
	for it: Variant in d.get("bag", []) as Array:
		if it is Dictionary:
			bag.append((it as Dictionary).duplicate(true))
	stones = (d.get("stones", {}) as Dictionary).duplicate(true)
	auto_hp_pct = int(d.get("auto_hp_pct", 45))
	auto_mp_pct = int(d.get("auto_mp_pct", 30))
	if d.has("quest_progress"):
		QuestSystem.quest_progress = (d.get("quest_progress", {}) as Dictionary).duplicate(true)
	if d.has("quest_claimed"):
		QuestSystem.quest_claimed = (d.get("quest_claimed", {}) as Dictionary).duplicate(true)
	QuestSystem.quests_changed.emit()
	_sync_to_game_state()
	GameState.recalc_stats(true)
	GameState.class_changed.emit(GameState.class_id)
	GameState.cloak_changed.emit(GameState.cloak_index)
	GameState.enhance_changed.emit(GameState.enhance_level)
	GameState.job_changed.emit(GameState.job_tier)
	GameState.faction_changed.emit(GameState.faction)
	GameState.qigong_changed.emit()
	equipment_changed.emit()
	inventory_changed.emit()
	GameState.add_log(
		"★ 已读取江湖存档：Lv.%d %s（%s）！" % [
			GameState.level, GameState.get_job_title(), GameState.get_faction_label()
		],
		"#7ef2ff"
	)
	return true


func _on_class_changed(new_cid: String) -> void:
	var cur_wp: Dictionary = equipped.get("weapon", {}) as Dictionary
	if str(cur_wp.get("class_req", "")) == new_cid:
		return
	var cur_enh: int = int(cur_wp.get("enhance", GameState.enhance_level))
	var cur_lreq: int = int(cur_wp.get("level_req", 1))
	var best_idx: int = -1
	var best_pow: int = -1
	for i: int in range(bag.size()):
		var it: Dictionary = bag[i]
		if str(it.get("slot", "")) == "weapon" and str(it.get("class_req", "")) == new_cid:
			if bool(can_equip(it).get("ok", false)) and get_item_power(it) > best_pow:
				best_pow = get_item_power(it)
				best_idx = i
	if best_idx >= 0:
		equip_item(int(bag[best_idx].get("uid", -1)))
		return
	var suffix: String = "e" if GameState.faction == "evil" else "r"
	var tid: String = "wp_%s_%d_%s" % [new_cid, cur_lreq, suffix] if cur_lreq >= 35 else "wp_%s_%d" % [new_cid, cur_lreq]
	if not templates_catalog.has(tid):
		tid = "wp_%s_1" % new_cid
	var new_wp: Dictionary = create_item(tid, cur_enh)
	if not cur_wp.is_empty():
		new_wp["sockets"] = (cur_wp.get("sockets", []) as Array).duplicate(true)
	equipped["weapon"] = new_wp
	_sync_to_game_state()
	equipment_changed.emit()
	inventory_changed.emit()


func _on_global_enhance_changed(new_lvl: int) -> void:
	if equipped.has("weapon"):
		var wp: Dictionary = equipped["weapon"] as Dictionary
		if int(wp.get("enhance", 0)) != new_lvl:
			wp["enhance"] = new_lvl
			_sync_to_game_state()
			inventory_changed.emit()


func _sync_to_game_state() -> void:
	var b: Dictionary = get_total_bonuses()
	GameState.qigong_bonus_all = int(b.get("qigong_all", 0))
	GameState.recalc_stats(false)
