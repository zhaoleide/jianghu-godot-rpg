extends SceneTree

## Comprehensive headless regression test verifying Phase 2 Blender + CC0 + VFX overhaul.
## Uses dynamic Node references so SceneTree --script compiles cleanly before autoload registration.

var _errors: Array[String] = []


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)
		printerr("ASSERT FAIL: ", msg)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await process_frame
	var gs: Node = root.get_node_or_null("GameState")
	var slots: Node = root.get_node_or_null("AssetSlots")
	var audio: Node = root.get_node_or_null("JianghuAudio")
	_assert_true(gs != null, "GameState autoload missing")
	_assert_true(slots != null, "AssetSlots autoload missing")
	_assert_true(audio != null, "JianghuAudio autoload missing")
	if gs == null or slots == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return

	# 1. Verify all 5 classes, 30 Qigong passives, and 35 active skills
	var classes: Array = gs.get("classes_data") as Array
	_assert_true(classes.size() == 5, "Expected 5 classes, got %d" % classes.size())
	var total_skills: int = 0
	var total_qigong: int = 0
	for c: Variant in classes:
		if c is Dictionary:
			total_skills += ((c as Dictionary).get("skills", []) as Array).size()
			total_qigong += ((c as Dictionary).get("qigong", []) as Array).size()
	_assert_true(total_skills == 35, "Expected 35 skills (5x7), got %d" % total_skills)
	_assert_true(total_qigong == 30, "Expected 30 Qigong passives (5x6), got %d" % total_qigong)

	# 2. Verify all Phase 2 bundled GLB assets load cleanly through AssetSlots
	var required_glbs: Array[String] = [
		"player/hero",
		"npcs/xuanbo_master",
		"npcs/daojianxiao",
		"npcs/jinxiangyu",
		"npcs/weidabao",
		"enemies/frog",
		"enemies/boar",
		"enemies/wolf",
		"enemies/bandit_boss",
		"architecture/xuanbo_main_hall",
		"architecture/xuanbo_paifang",
		"architecture/xuanbo_smith",
		"architecture/xuanbo_inn",
		"architecture/xuanbo_lantern_post",
		"architecture/xuanbo_banner",
		"architecture/xuanbo_wall_segment",
		"architecture/xuanbo_corner_tower",
		"architecture/xuanbo_signpost",
		"weapons/weapon_blade",
		"weapons/weapon_sword",
		"weapons/weapon_spear",
		"weapons/weapon_bow",
		"weapons/weapon_staff",
		"props/prop_wuxia_cloak",
		"props/prop_topknot",
		"props/prop_boss_axe",
		"props/prop_barrel",
		"props/prop_crate",
		"props/prop_bonfire",
	]
	for sid: String in required_glbs:
		var loaded: Node3D = slots.call("try_load_slot", sid, -1.0, -1) as Node3D
		_assert_true(loaded != null, "GLB failed to load: " + sid)
		if loaded != null:
			loaded.queue_free()

	# 2.5 Verify 7 sculpted VFX GLBs and 6 hand-painted VFX masks exist and load
	for mname: String in [
		"vfx_slash_crescent", "vfx_vortex_helix", "vfx_spirit_sword",
		"vfx_lightning_bolt", "vfx_shockwave_dome", "vfx_arrow_streak", "vfx_talisman_scroll",
	]:
		var vp: String = "res://assets/models/vfx/%s.glb" % mname
		_assert_true(ResourceLoader.exists(vp), "VFX GLB missing: " + vp)
	for tname: String in [
		"vfx_slash_brush", "vfx_flame_swirl", "vfx_bagua_array",
		"vfx_lotus_array", "vfx_ground_cracks", "vfx_spark_streak",
	]:
		var tp: String = "res://assets/textures/vfx/%s.png" % tname
		_assert_true(ResourceLoader.exists(tp), "VFX texture missing: " + tp)

	# 3. Verify MainWorld instantiates with town, NPCs, monsters, and HUD
	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	_assert_true(packed != null, "MainWorld.tscn failed to load")
	if packed == null:
		print(JSON.stringify({"ok": false, "errors": _errors.size(), "details": _errors}))
		quit(1)
		return
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	await physics_frame
	await physics_frame

	var wb: Node3D = world.get("world_builder") as Node3D
	var player: Node3D = world.get("player") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var vfx: Node3D = world.get("vfx_factory") as Node3D
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	_assert_true(wb != null, "WorldBuilder missing")
	_assert_true(player != null, "Player missing")
	_assert_true(cs != null, "CombatSystem missing")
	_assert_true(vfx != null, "SkillVfxFactory missing")
	_assert_true(hud != null, "GameHUD missing")
	_assert_true(wb.get("main_hall_node") != null, "Main hall missing")
	_assert_true(wb.get("paifang_node") != null, "Paifang missing")
	_assert_true((wb.get("npc_nodes") as Dictionary).size() == 4, "Expected 4 Xuanbo NPCs")
	var enemies_arr: Array = cs.get("enemies") as Array
	_assert_true(enemies_arr.size() >= 10, "Expected >= 10 monsters across 4 zones")

	# 4. Verify cloak switching (3 cloaks)
	for i: int in range(3):
		gs.call("set_cloak", i)
		_assert_true(int(gs.get("cloak_index")) == i, "Cloak switch failed for index %d" % i)

	# 5. Verify enhancement +0 -> +6 -> +8 -> +10 glow tiers
	var tier_map: Dictionary = {0: 0, 6: 2, 8: 3, 10: 4}
	var w_glow: Node = player.get("weapon_glow") as Node
	for lvl: Variant in tier_map.keys():
		gs.call("set_enhance_level_preview", int(lvl))
		await process_frame
		_assert_true(int(w_glow.call("get_active_tier")) == int(tier_map[lvl]), "Glow tier mismatch at +%d" % int(lvl))

	# 6. Verify Qinggong & Meditate toggles
	_assert_true(bool(player.call("toggle_qinggong")), "Qinggong failed to turn ON")
	_assert_true(not bool(player.call("toggle_qinggong")), "Qinggong failed to turn OFF")
	_assert_true(bool(player.call("toggle_meditate")), "Meditate failed to turn ON")
	_assert_true(not bool(player.call("toggle_meditate")), "Meditate failed to turn OFF")

	# 7. Verify Job-1 advancement at Level 10
	gs.set("level", 10)
	gs.call("recalc_stats", true)
	_assert_true(bool(gs.call("can_advance_job1")), "Should be eligible for Job-1 at Lv.10")
	_assert_true(bool(gs.call("advance_job1")), "Job-1 advancement failed")
	_assert_true(int(gs.get("job_tier")) == 1, "job_tier should be 1 after advancement")

	# 8. Verify switching across all 5 classes & casting ALL 15 skills
	var target_enemy: Node3D = enemies_arr[0] as Node3D
	player.global_position = target_enemy.global_position + Vector3(0.0, 0.0, -3.2)
	cs.call("select_enemy", target_enemy)
	for cid: String in ["blade", "sword", "spear", "bow", "doctor"]:
		gs.call("switch_class", cid)
		await process_frame
		_assert_true(player.get("current_weapon_node") != null, "Weapon missing after switching to " + cid)
		target_enemy.call("respawn")
		cs.call("select_enemy", target_enemy)
		for slot_num: int in [1, 2, 3]:
			gs.set("mp", int(gs.get("max_mp")))
			(gs.get("skill_cooldowns") as Dictionary).clear()
			var ok_cast: bool = bool(cs.call("cast_skill_slot", slot_num))
			_assert_true(ok_cast, "Skill cast failed for %s slot %d" % [cid, slot_num])
			await process_frame

	target_enemy.call("respawn")
	cs.call("select_enemy", target_enemy)
	_assert_true(bool(cs.call("cast_basic_attack")), "Basic attack failed")

	# 9. Verify Rage Burst, Level-Up & Enhance VFX hooks + EXP/Loot
	gs.set("rage", 100.0)
	_assert_true(bool(gs.call("trigger_rage_burst")), "Rage burst failed when rage=100")
	vfx.call("spawn_level_up_pillar", player.global_position, true)
	vfx.call("spawn_enhance_result", player.global_position, 10, true)
	var kills_before: int = int(gs.get("kills_total"))
	gs.call("add_exp_and_loot", 500, 300, true, true)
	_assert_true(int(gs.get("kills_total")) == kills_before + 1, "kills_total did not increment")

	# 10. Verify NPC & Qigong modal opening
	hud.call("open_npc_modal", "daojianxiao")
	_assert_true(bool(hud.call("is_modal_open")), "Daojianxiao modal failed to open")
	hud.call("close_modal")
	_assert_true(not bool(hud.call("is_modal_open")), "Modal failed to close")

	# 11. Verify Lv.45 Job-2 Righteous & Evil factions, Qigong allocation, and F4/F5 casting
	gs.set("level", 45)
	gs.call("recalc_stats", true)
	for fac: String in ["righteous", "evil"]:
		_assert_true(bool(gs.call("advance_job2", fac)), "Job-2 advance failed for " + fac)
		_assert_true(str(gs.get("faction")) == fac, "Faction mismatch for " + fac)
		for cid: String in ["blade", "sword", "spear", "bow", "doctor"]:
			gs.call("switch_class", cid)
			target_enemy.call("respawn")
			cs.call("select_enemy", target_enemy)
			for slot_num: int in [4, 5]:
				gs.set("mp", int(gs.get("max_mp")))
				(gs.get("skill_cooldowns") as Dictionary).clear()
				var ok_j2: bool = bool(cs.call("cast_skill_slot", slot_num))
				_assert_true(ok_j2, "Job-2 skill failed for %s (%s) slot %d" % [cid, fac, slot_num])
				await process_frame

	gs.call("switch_class", "blade")
	var atk_before_qg: int = int(gs.call("get_atk"))
	_assert_true(bool(gs.call("allocate_qigong", "blade_lipi", 10)), "Failed to allocate blade_lipi")
	_assert_true(bool(gs.call("allocate_qigong", "blade_siliang", 10)), "Failed to allocate Job-2 qigong blade_siliang")
	_assert_true(int(gs.call("get_atk")) > atk_before_qg, "blade_lipi did not increase ATK")
	hud.call("open_qigong_modal")
	_assert_true(bool(hud.call("is_modal_open")), "Qigong modal failed to open")
	hud.call("close_modal")
	gs.call("reset_class_qigong")
	_assert_true(int(gs.call("get_spent_qigong_points")) == 0, "Qigong reset failed")

	# 12. Phase 3B: Verify InventorySystem, 8-slot equipment, faction restrictions, synthesis, 3D loot, Save/Load
	var inv: Node = root.get_node_or_null("InventorySystem")
	_assert_true(inv != null, "InventorySystem autoload missing")
	var templates_cnt: int = (inv.get("templates_catalog") as Dictionary).size()
	_assert_true(templates_cnt >= 60, "Expected >= 60 equipment templates, got %d" % templates_cnt)

	# Verify Righteous player cannot equip Evil Lv.35 weapon
	gs.set("level", 45)
	gs.call("advance_job2", "righteous")
	gs.call("switch_class", "sword")
	var evil_wp: Dictionary = inv.call("create_item", "wp_sword_35_e", 0) as Dictionary
	var chk_evil: Dictionary = inv.call("can_equip", evil_wp) as Dictionary
	_assert_true(not bool(chk_evil.get("ok", true)), "Righteous player should NOT equip Evil weapon")

	# Grant full Lv.50 Righteous 8-slot set & verify all 8 slots populated + stats boosted
	var atk_pre_set: int = int(gs.call("get_atk"))
	inv.call("grant_demo_set", 50, "righteous")
	var eq_dict: Dictionary = inv.get("equipped") as Dictionary
	_assert_true(eq_dict.size() == 8, "Expected all 8 equipment slots filled, got %d" % eq_dict.size())
	_assert_true(int(gs.call("get_atk")) > atk_pre_set + 100, "Lv.50 equipment set did not boost ATK")
	_assert_true(int(gs.get("qigong_bonus_all")) >= 4, "Expected qigong_bonus_all >= 4 from Lv.50 set + socket")

	# Verify 4-socket synthesis on a fresh weapon
	var fresh_wp: Dictionary = inv.call("create_item", "wp_sword_50_r", 0) as Dictionary
	inv.call("add_item", fresh_wp)
	var eq_res: Dictionary = inv.call("equip_item", int(fresh_wp.get("uid", -1))) as Dictionary
	_assert_true(bool(eq_res.get("ok", false)), "Failed to equip fresh Lv.50 Righteous sword")
	inv.call("add_stone", "diamond_atk", 20)
	inv.call("add_stone", "lucky_charm", 20)
	gs.set("silver", 20000)
	var synth_successes: int = 0
	for _attempt: int in range(15):
		var sres: Dictionary = inv.call("synthesize_stone", "weapon", "diamond_atk", true) as Dictionary
		if bool(sres.get("success", false)):
			synth_successes += 1
		if int(sres.get("sockets", 0)) >= 2:
			break
	_assert_true(synth_successes >= 1, "Stone synthesis never succeeded in 15 attempts")

	# Verify 3D loot drop pillar spawn & pickup
	var bag_before_pick: int = (inv.get("bag") as Array).size()
	var drop_it: Dictionary = inv.call("create_item", "ring_50", 0) as Dictionary
	cs.call(
		"spawn_loot_drop",
		{"kind": "item", "item": drop_it, "name": str(drop_it.get("name", "")), "rarity": "legendary"},
		player.global_position + Vector3(1.5, 0.0, 0.0)
	)
	var picked: int = int(cs.call("pickup_nearby_loot", 8.0))
	_assert_true(picked >= 1, "3D ground loot pickup failed")
	_assert_true((inv.get("bag") as Array).size() >= bag_before_pick + 1, "Picked item missing from bag")

	# Verify Bag & Smith modals open cleanly
	hud.call("open_bag_modal")
	_assert_true(bool(hud.call("is_modal_open")), "Bag modal failed to open")
	hud.call("close_modal")
	hud.set("_smith_tab", "synth")
	hud.call("open_npc_modal", "daojianxiao")
	_assert_true(bool(hud.call("is_modal_open")), "Daojianxiao synthesis modal failed to open")
	hud.call("close_modal")

	# Verify JSON Save/Load round-trip to scratch save file
	var test_save: String = "user://test_verify_save.json"
	gs.set("silver", 12345)
	_assert_true(bool(inv.call("save_game", test_save)), "Save game failed")
	gs.set("silver", 1)
	_assert_true(bool(inv.call("load_game", test_save)), "Load game failed")
	_assert_true(int(gs.get("silver")) == 12345, "Loaded silver mismatch after save/load round-trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))

	# 13. Phase 3C: Verify 3 switchable maps, 17 monster types (64 spawns), portals, World Map & Quests
	var qs: Node = root.get_node_or_null("QuestSystem")
	_assert_true(qs != null, "QuestSystem autoload missing")
	var map_cnt: int = (qs.get("maps_list") as Array).size()
	var mon_types: int = int(qs.call("get_total_monster_types"))
	var mon_spawns: int = int(qs.call("get_total_monster_spawns"))
	var quest_cnt: int = (qs.get("quests_list") as Array).size()
	_assert_true(map_cnt == 3, "Expected 3 switchable maps, got %d" % map_cnt)
	_assert_true(mon_types == 17, "Expected 17 monster types, got %d" % mon_types)
	_assert_true(mon_spawns >= 60, "Expected >= 60 total monster spawns, got %d" % mon_spawns)
	_assert_true(quest_cnt == 6, "Expected 6 main quests, got %d" % quest_cnt)

	# Switch Xuanbo -> Liuzheng -> Sanxie -> Xuanbo and verify monsters/portals/NPCs rebuild cleanly
	world.call("switch_map", "liuzheng")
	await physics_frame
	_assert_true(str(qs.get("current_map_id")) == "liuzheng", "Failed switching to liuzheng")
	_assert_true((cs.get("enemies") as Array).size() == 15, "Expected 15 monsters in liuzheng")
	_assert_true((wb.get("portal_nodes") as Array).size() == 2, "Expected 2 portals in liuzheng")

	world.call("switch_map", "sanxie")
	await physics_frame
	_assert_true(str(qs.get("current_map_id")) == "sanxie", "Failed switching to sanxie")
	_assert_true((cs.get("enemies") as Array).size() == 15, "Expected 15 monsters in sanxie")

	world.call("switch_map", "xuanbo")
	await physics_frame
	_assert_true(str(qs.get("current_map_id")) == "xuanbo", "Failed returning to xuanbo")
	_assert_true((cs.get("enemies") as Array).size() == 34, "Expected 34 monsters in expanded xuanbo")

	# Verify quest tracking & reward claim
	qs.call("on_enemy_killed", "frog")
	qs.call("on_enemy_killed", "frog")
	qs.call("on_enemy_killed", "frog")
	_assert_true(bool(qs.call("is_quest_complete", "q1_south_frogs")), "q1_south_frogs should complete after 3 frogs")
	var gold_pre_q: int = int(gs.get("silver"))
	_assert_true(bool(qs.call("claim_quest", "q1_south_frogs")), "Failed claiming q1_south_frogs")
	_assert_true(int(gs.get("silver")) > gold_pre_q, "Claiming quest did not award silver")

	# Verify World Map & Quest modals open cleanly
	hud.call("open_world_map_modal")
	_assert_true(bool(hud.call("is_modal_open")), "World Map modal failed to open")
	hud.call("close_modal")
	hud.call("open_quest_modal")
	_assert_true(bool(hud.call("is_modal_open")), "Quest modal failed to open")
	hud.call("close_modal")

	# 14. Phase 4A: Verify 17 mocap clips, LOOP_LINEAR, BoneAttachment3D grip & monster Death anim
	var p_rig: Dictionary = player.get("rig") as Dictionary
	var p_anim: AnimationPlayer = p_rig.get("anim_player") as AnimationPlayer
	_assert_true(p_anim != null, "Hero AnimationPlayer missing")
	var hero_clip_cnt: int = p_anim.get_animation_list().size() if p_anim != null else 0
	_assert_true(hero_clip_cnt >= 16, "Expected >= 16 retargeted hero mocap clips, got %d" % hero_clip_cnt)
	_assert_true(bool(p_rig.get("weapon_bone_bound", false)), "Hero weapon must be bound to BoneAttachment3D hand bone")
	if p_anim != null and p_anim.has_animation("Jog"):
		_assert_true(
			p_anim.get_animation("Jog").loop_mode == Animation.LOOP_LINEAR,
			"Hero Jog animation must have LOOP_LINEAR enabled"
		)
	player.call("trigger_dodge_roll")
	await physics_frame
	var test_mob: Node3D = (cs.get("enemies") as Array)[0] as Node3D
	test_mob.call("respawn")
	var m_anim: AnimationPlayer = test_mob.get("_anim_player") as AnimationPlayer
	var m_gallop: String = str(test_mob.get("_clip_gallop"))
	if m_anim != null and not m_gallop.is_empty():
		_assert_true(
			m_anim.get_animation(m_gallop).loop_mode == Animation.LOOP_LINEAR,
			"Monster locomotion clip must have LOOP_LINEAR enabled"
		)
	# Verify monster plays Death animation instead of vanishing immediately
	test_mob.call("apply_damage", 999999, Vector3(1.0, 0.0, 0.0), 8.0)
	_assert_true(bool(test_mob.get("_dying")), "Defeated monster should enter _dying state to play Death anim")
	_assert_true(test_mob.visible, "Defeated monster should remain visible during Death animation")

	var summary: Dictionary = {
		"ok": _errors.is_empty(),
		"errors": _errors.size(),
		"classes": classes.size(),
		"qigong": total_qigong,
		"skills": total_skills,
		"equip_templates": templates_cnt,
		"maps": map_cnt,
		"monster_types": mon_types,
		"monster_spawns": mon_spawns,
		"quests": quest_cnt,
		"hero_clips": hero_clip_cnt,
		"weapon_bone_bound": bool(p_rig.get("weapon_bone_bound", false)),
		"enemies": (cs.get("enemies") as Array).size(),
		"npcs": (wb.get("npc_nodes") as Dictionary).size(),
		"slots_checked": required_glbs.size(),
		"details": _errors,
	}
	print(JSON.stringify(summary))
	quit(0 if _errors.is_empty() else 1)
