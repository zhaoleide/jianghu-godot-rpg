extends SceneTree

## Real in-engine 6-shot showcase capture for Phase 2 (Forward+ Bloom/SSAO & GL Compatibility).
## Uses dynamic Node references so Godot 4.8 --script compiles cleanly before autoload registration.

var _out_dir: String = "/tmp/jianghu-shots-v2"


func _initialize() -> void:
	var env_dir: String = OS.get_environment("OUT_DIR")
	if not env_dir.is_empty():
		_out_dir = env_dir
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame
	await RenderingServer.frame_post_draw


func _save_shot(filename: String) -> void:
	await _wait_frames(2)
	var img: Image = root.get_viewport().get_texture().get_image()
	var full_path: String = _out_dir.path_join(filename)
	var err: Error = img.save_png(full_path)
	if err != OK:
		printerr("SHOT_FAIL ", full_path, " err=", err)
	else:
		print("SHOT_OK ", full_path, " ", img.get_width(), "x", img.get_height())


func _run_captures() -> void:
	root.size = Vector2i(1280, 720)
	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	await _wait_frames(8)

	var gs: Node = root.get_node("GameState")
	var player: Node3D = world.get("player") as Node3D
	var cam: Node3D = world.get("orbit_camera") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var vfx: Node3D = world.get("vfx_factory") as Node3D
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	var enemies: Array = cs.get("enemies") as Array

	# Shot 1: Sunlit Xuanbo Town Overview — cloud HDRI, sakura peach blossom trees, Main Hall, watchtower, hero
	player.global_position = Vector3(0.0, 0.0, 5.5)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, -21.0))
	cam.call("set_view", 10.0, -15.0, 14.2)
	gs.call("switch_class", "sword")
	gs.call("set_cloak", 0)
	gs.call("set_enhance_level_preview", 6)
	await _save_shot("01_xuanbo_town_overview.png")

	# Shot 2: 3/4 Close-up Hero + Daojianxiao at revamped Forge Pavilion with +10 blazing flame-dragon Dao!
	player.global_position = Vector3(12.6, 0.0, 5.2)
	player.call("face_toward_world_pos", Vector3(10.2, 0.0, 8.8))
	cam.call("set_view", -24.0, -11.0, 6.2)
	gs.call("switch_class", "blade")
	gs.call("set_cloak", 2)
	gs.call("set_enhance_level_preview", 10)
	hud.call("close_modal")
	await _wait_frames(2)
	vfx.call("spawn_enhance_result", player.global_position, 10, true)
	await _save_shot("02_hero_smithy_plus10.png")

	# Shot 3: Sword Job-1 回柳剑阵·万剑青莲 raining 3D spirit swords onto animated Frog amid lush ankle-high grass!
	gs.set("level", 10)
	gs.call("recalc_stats", true)
	gs.call("advance_job1")
	gs.call("switch_class", "sword")
	gs.call("set_enhance_level_preview", 8)
	var frog_mob: Node3D = enemies[0] as Node3D
	frog_mob.call("respawn")
	frog_mob.set("hp", 5000)
	frog_mob.set("max_hp", 5000)
	var p3: Vector3 = frog_mob.global_position + Vector3(-2.6, 0.0, -3.6)
	p3.y = frog_mob.global_position.y
	player.global_position = p3
	cs.call("select_enemy", frog_mob)
	cam.call("set_view", 32.0, -21.0, 12.2)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 3)
	await _wait_frames(1)
	await _save_shot("03_skill_sword_lotus_rain.png")

	# Shot 4: Doctor Job-1 八卦天雷阵 — jagged 3D lightning bolts + Bagua array + cracks vs Bandit Boss!
	gs.call("switch_class", "doctor")
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	gs.call("set_cloak", 1)
	gs.call("set_enhance_level_preview", 10)
	var boss_mob: Node3D = enemies[enemies.size() - 1] as Node3D
	boss_mob.call("respawn")
	boss_mob.set("hp", 6000)
	boss_mob.set("max_hp", 6000)
	var p4: Vector3 = boss_mob.global_position + Vector3(-4.0, 0.0, -5.6)
	p4.y = boss_mob.global_position.y
	player.global_position = p4
	cs.call("select_enemy", boss_mob)
	cam.call("set_view", 142.0, -22.0, 13.5)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 3)
	await _wait_frames(1)
	await _save_shot("04_skill_doctor_bagua_thunder.png")

	# Shot 5: Blade Job-1 霸王破甲·群刀烈焰 — fiery crescent arcs + helical flame vortex + ground cracks vs Boars!
	gs.call("switch_class", "blade")
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	gs.call("set_cloak", 2)
	gs.call("set_enhance_level_preview", 10)
	var boar_mob: Node3D = enemies[4] as Node3D
	boar_mob.call("respawn")
	boar_mob.set("hp", 6000)
	boar_mob.set("max_hp", 6000)
	var p5: Vector3 = boar_mob.global_position + Vector3(-3.0, 0.0, -3.5)
	p5.y = boar_mob.global_position.y
	player.global_position = p5
	cs.call("select_enemy", boar_mob)
	cam.call("set_view", 28.0, -20.0, 11.8)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 3)
	await _wait_frames(1)
	await _save_shot("05_skill_blade_flame_aoe.png")

	# Shot 6: South Gate Paifang with twin golden helical Job-1 ascension & Rage Burst vortex!
	for ch: Node in vfx.get_children():
		ch.queue_free()
	cs.call("select_enemy", null)
	player.global_position = Vector3(0.0, 0.0, 17.5)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, 32.0))
	cam.call("set_view", 160.0, -15.0, 11.6)
	gs.call("switch_class", "spear")
	gs.call("set_cloak", 2)
	gs.set("rage", 100.0)
	gs.call("trigger_rage_burst")
	vfx.call("spawn_level_up_pillar", player.global_position, true)
	await _save_shot("06_paifang_job1_ascension.png")

	# Shot 7: Unobstructed front 3/4 portrait of Hero & Jinxiangyu in sunlit Xuanbo courtyard!
	for ch: Node in vfx.get_children():
		ch.queue_free()
	gs.set("rage", 0.0)
	gs.set("rage_active_timer", 0.0)
	var rage_ring: Node3D = player.get("_rage_aura_ring") as Node3D
	if rage_ring != null:
		rage_ring.visible = false
	gs.call("switch_class", "sword")
	gs.call("set_cloak", 0)
	gs.call("set_enhance_level_preview", 6)
	player.global_position = Vector3(-13.8, 0.0, 5.1)
	player.call("face_toward_world_pos", Vector3(-11.2, 0.0, 8.2))
	cam.call("set_view", 142.0, -5.0, 3.6)
	await _wait_frames(3)
	await _save_shot("07_hero_jinxiangyu_closeup.png")

	# Shot 8: Lv.45 Evil Job-2 Crimson-Violet Ultimate (血影魔剑·万煞归宗) vs Bandit Boss!
	gs.set("level", 45)
	gs.call("advance_job2", "evil")
	gs.call("switch_class", "sword")
	gs.call("allocate_qigong", "sword_changhong", 15)
	gs.call("allocate_qigong", "sword_lianhuan", 15)
	gs.call("allocate_qigong", "sword_hushen", 10)
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	boss_mob.call("respawn")
	boss_mob.set("hp", 9000)
	boss_mob.set("max_hp", 9000)
	player.global_position = boss_mob.global_position + Vector3(-3.6, 0.0, -5.0)
	player.global_position.y = boss_mob.global_position.y
	cs.call("select_enemy", boss_mob)
	cam.call("set_view", 140.0, -21.0, 12.8)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 5)
	await _wait_frames(1)
	await _save_shot("08_job2_evil_sword_ult.png")

	# Shot 9: Qigong Allocation Panel (K key) open cleanly in sunlit Xuanbo courtyard!
	for ch: Node in vfx.get_children():
		ch.queue_free()
	cs.call("select_enemy", null)
	player.global_position = Vector3(0.0, 0.0, 6.0)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, -21.0))
	cam.call("set_view", 14.0, -14.0, 11.5)
	hud.call("open_qigong_modal")
	await _wait_frames(2)
	await _save_shot("09_qigong_panel_ui.png")

	# Shot 10: Phase 3B — Lv.50 Righteous Armor & Weapon + 8-Slot Bag UI (B key)
	var inv: Node = root.get_node("InventorySystem")
	hud.call("close_modal")
	gs.call("switch_class", "sword")
	inv.call("grant_demo_set", 50, "righteous")
	gs.call("set_cloak", 0)
	player.global_position = Vector3(-2.5, 0.0, 5.2)
	player.call("face_toward_world_pos", Vector3(-6.0, 0.0, 12.0))
	cam.call("set_view", 155.0, -10.0, 5.8)
	hud.call("open_bag_modal")
	await _wait_frames(3)
	await _save_shot("10_phase3b_bag_righteous_lv50.png")

	# Shot 11: Phase 3B — Lv.50 Evil Armor (血煞修罗甲) + +10 Weapon + Glowing 3D Ground Loot Pillars!
	hud.call("close_modal")
	gs.call("switch_class", "blade")
	inv.call("grant_demo_set", 50, "evil")
	gs.call("set_cloak", 2)
	gs.call("set_enhance_level_preview", 10)
	player.global_position = Vector3(0.0, 0.0, 27.0)
	player.call("face_toward_world_pos", Vector3(2.0, 0.0, 32.0))
	var d_leg: Dictionary = inv.call("create_item", "wp_blade_50_e", 0) as Dictionary
	var d_ep: Dictionary = inv.call("create_item", "arm_35_e", 0) as Dictionary
	cs.call(
		"spawn_loot_drop",
		{"kind": "item", "item": d_leg, "name": str(d_leg.get("name", "")), "rarity": "legendary"},
		player.global_position + Vector3(-2.0, 0.0, 2.2)
	)
	cs.call(
		"spawn_loot_drop",
		{"kind": "item", "item": d_ep, "name": str(d_ep.get("name", "")), "rarity": "epic"},
		player.global_position + Vector3(1.8, 0.0, 2.4)
	)
	cs.call(
		"spawn_loot_drop",
		{"kind": "stone", "stone_id": "diamond_wugong", "name": "金刚石（武功+18%）", "rarity": "rare"},
		player.global_position + Vector3(0.0, 0.0, 3.3)
	)
	cam.call("set_view", 162.0, -14.0, 6.8)
	await _wait_frames(3)
	await _save_shot("11_phase3b_evil_armor_loot_pillars.png")

	# Shot 12: Phase 3B — Daojianxiao 4-Socket Synthesis UI open at Forge Pavilion
	player.global_position = Vector3(12.2, 0.0, 5.5)
	player.call("face_toward_world_pos", Vector3(10.0, 0.0, 9.0))
	cam.call("set_view", -22.0, -12.0, 6.6)
	hud.set("_smith_tab", "synth")
	hud.set("_smith_slot", "weapon")
	hud.call("open_npc_modal", "daojianxiao")
	await _wait_frames(3)
	await _save_shot("12_phase3b_smith_synthesis_ui.png")

	# Shot 13: Phase 3C — Expanded 4x Xuanbo East Creek & Arched Stone Bridge + Red Fox Woods!
	hud.call("close_modal")
	gs.call("switch_class", "sword")
	inv.call("grant_demo_set", 50, "righteous")
	gs.call("set_cloak", 0)
	player.global_position = Vector3(44.5, TerrainHeight.get_height(44.5, 0.0) + 0.65, 0.0)
	player.call("face_toward_world_pos", Vector3(62.0, 0.0, 2.0))
	cam.call("set_view", -65.0, -18.0, 14.5)
	await _wait_frames(3)
	await _save_shot("13_phase3c_xuanbo_bridge_creek.png")

	# Shot 14: Phase 3C — Liuzheng Righteous Bamboo Mountain Fortress (柳正关 · 正派山城)
	world.call("switch_map", "liuzheng")
	await _wait_frames(4)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, -18.0))
	cam.call("set_view", 18.0, -16.0, 15.2)
	await _wait_frames(3)
	await _save_shot("14_phase3c_liuzheng_righteous_fortress.png")

	# Shot 15: Phase 3C — Sanxie Evil Red-Maple Sunset Canyon Fortress (三邪关 · 红枫邪堡) + Evil Set
	world.call("switch_map", "sanxie")
	await _wait_frames(4)
	gs.call("switch_class", "blade")
	inv.call("grant_demo_set", 50, "evil")
	gs.call("set_cloak", 2)
	gs.call("set_enhance_level_preview", 10)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, -18.0))
	cam.call("set_view", -18.0, -16.0, 15.2)
	await _wait_frames(3)
	await _save_shot("15_phase3c_sanxie_evil_redmaple.png")

	# Shot 16: Phase 3C — World Map UI (M key) + 3D Teleport Portals in Xuanbo Courtyard
	world.call("switch_map", "xuanbo")
	await _wait_frames(4)
	player.global_position = Vector3(14.0, 0.0, -18.0)
	player.call("face_toward_world_pos", Vector3(22.0, 0.0, -22.5))
	cam.call("set_view", 150.0, -14.0, 11.5)
	hud.call("open_world_map_modal")
	await _wait_frames(3)
	await _save_shot("16_phase3c_worldmap_portals_ui.png")

	print("ALL_SHOTS_DONE")
	quit(0)
