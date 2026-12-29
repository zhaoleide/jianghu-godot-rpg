extends Node

## Manages the 3 switchable world regions (maps_data.json: Xuanbo 4x, Liuzheng, Sanxie)
## and the Lv.1-50 6-quest main & job advancement storyline (quests_data.json).

signal map_changed(map_id: String)
signal quests_changed

var maps_list: Array[Dictionary] = []
var maps_by_id: Dictionary = {}
var current_map_id: String = "xuanbo"

var quests_list: Array[Dictionary] = []
var quest_progress: Dictionary = {}
var quest_claimed: Dictionary = {}


func _ready() -> void:
	_load_maps()
	_load_quests()
	GameState.job_changed.connect(func(_j: int) -> void: _sync_job_quests())


func _load_maps() -> void:
	var path: String = "res://data/maps_data.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for m: Variant in (parsed as Dictionary).get("maps", []) as Array:
		if m is Dictionary:
			var md: Dictionary = m as Dictionary
			maps_list.append(md)
			maps_by_id[str(md.get("id", ""))] = md


func _load_quests() -> void:
	var path: String = "res://data/quests_data.json"
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for q: Variant in (parsed as Dictionary).get("quests", []) as Array:
		if q is Dictionary:
			quests_list.append(q as Dictionary)


func get_map_data(map_id: String = "") -> Dictionary:
	var target: String = current_map_id if map_id.is_empty() else map_id
	return maps_by_id.get(target, maps_list[0] if not maps_list.is_empty() else {}) as Dictionary


func set_current_map(map_id: String) -> Dictionary:
	if not maps_by_id.has(map_id):
		return {}
	current_map_id = map_id
	TerrainHeight.current_map_id = map_id
	var md: Dictionary = get_map_data(map_id)
	map_changed.emit(map_id)
	return md


func get_total_monster_types() -> int:
	var total: int = 0
	for m: Dictionary in maps_list:
		total += (m.get("monsters", []) as Array).size()
	return total


func get_total_monster_spawns() -> int:
	var total: int = 0
	for m: Dictionary in maps_list:
		for mon: Variant in m.get("monsters", []) as Array:
			if mon is Dictionary:
				total += ((mon as Dictionary).get("spawns", []) as Array).size()
	return total


func get_active_quest() -> Dictionary:
	for q: Dictionary in quests_list:
		var qid: String = str(q.get("id", ""))
		if not bool(quest_claimed.get(qid, false)):
			return q
	return {}


func get_quest_count(qid: String) -> int:
	for q: Dictionary in quests_list:
		if str(q.get("id", "")) == qid:
			if str(q.get("type", "")) == "job_tier":
				return GameState.job_tier
			return int(quest_progress.get(qid, 0))
	return 0


func is_quest_complete(qid: String) -> bool:
	for q: Dictionary in quests_list:
		if str(q.get("id", "")) == qid:
			return get_quest_count(qid) >= int(q.get("required", 1))
	return false


func is_quest_claimed(qid: String) -> bool:
	return bool(quest_claimed.get(qid, false))


func on_enemy_killed(monster_id: String) -> void:
	var updated: bool = false
	for q: Dictionary in quests_list:
		var qid: String = str(q.get("id", ""))
		if is_quest_claimed(qid):
			continue
		if str(q.get("type", "")) != "kill_any":
			continue
		var targets: Array = q.get("targets", []) as Array
		if monster_id in targets:
			var req: int = int(q.get("required", 1))
			var cur: int = int(quest_progress.get(qid, 0))
			if cur < req:
				quest_progress[qid] = cur + 1
				updated = true
				if cur + 1 >= req:
					GameState.add_log("★ 任务完成：【%s】！按 L 打开任务面板领取奖励！" % str(q.get("title", "")), "#ffe855")
	if updated:
		quests_changed.emit()


func _sync_job_quests() -> void:
	for q: Dictionary in quests_list:
		var qid: String = str(q.get("id", ""))
		if not is_quest_claimed(qid) and str(q.get("type", "")) == "job_tier":
			if GameState.job_tier >= int(q.get("required", 1)):
				GameState.add_log("★ 任务完成：【%s】！按 L 领取丰厚转职奖励！" % str(q.get("title", "")), "#ffe855")
	quests_changed.emit()


func claim_quest(qid: String) -> bool:
	if is_quest_claimed(qid) or not is_quest_complete(qid):
		return false
	for q: Dictionary in quests_list:
		if str(q.get("id", "")) != qid:
			continue
		quest_claimed[qid] = true
		var exp_r: int = int(q.get("reward_exp", 0))
		var gold_r: int = int(q.get("reward_gold", 0))
		var es_r: int = int(q.get("reward_enhance_stones", 0))
		var st_id: String = str(q.get("reward_stone_id", ""))
		var it_id: String = str(q.get("reward_item_id", ""))
		GameState.enhance_stones += es_r
		GameState.add_exp_and_loot(exp_r, gold_r, false, false)
		var extra: String = ""
		if not st_id.is_empty():
			InventorySystem.add_stone(st_id, 1)
			extra += " +【%s】" % str(InventorySystem.get_stone_info(st_id).get("name", st_id))
		if not it_id.is_empty():
			var item: Dictionary = InventorySystem.create_item(it_id, 0)
			if not item.is_empty():
				InventorySystem.add_item(item)
				extra += " +【%s】" % str(item.get("name", it_id))
		GameState.add_log(
			"★ 领取任务奖励【%s】：EXP+%d 银两+%d 强化石+%d%s" % [
				str(q.get("title", "")), exp_r, gold_r, es_r, extra
			],
			"#7effb8"
		)
		quests_changed.emit()
		return true
	return false


func get_hud_tracker_text() -> String:
	var q: Dictionary = get_active_quest()
	var m_name: String = str(get_map_data().get("name", "泫勃派全境"))
	if q.is_empty():
		return "【%s】全主线已通关！按 M 驰骋三界刷宝！" % m_name
	var qid: String = str(q.get("id", ""))
	var cur: int = mini(get_quest_count(qid), int(q.get("required", 1)))
	var req: int = int(q.get("required", 1))
	var ready_tag: String = " [可领奖·按L]" if cur >= req else " (%d/%d)" % [cur, req]
	return "【%s】\n主线：%s%s" % [m_name, str(q.get("title", "")), ready_tag]
