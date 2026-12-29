extends SceneTree

## Real in-engine screenshot capture for gl_compatibility and forward_plus.
## Uses dynamic Node references so Godot 4.8 --script compiles cleanly before autoload registration.

var _out_dir: String = "/tmp/jianghu-shots"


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
	await _wait_frames(3)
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
	await _wait_frames(6)

	var gs: Node = root.get_node("GameState")
	var player: Node3D = world.get("player") as Node3D
	var cam: Node3D = world.get("orbit_camera") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var vfx: Node3D = world.get("vfx_factory") as Node3D
	var hud: CanvasLayer = world.get("hud") as CanvasLayer
	var enemies: Array = cs.get("enemies") as Array

	# Shot 1: Sunlit Xuanbo Town Overview inside plaza framing Hero + Main Hall + Inn + Smithy + Lanterns
	player.global_position = Vector3(0.0, 0.0, 6.0)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, -21.0))
	cam.call("set_view", 14.0, -15.0, 14.5)
	gs.call("switch_class", "sword")
	gs.call("set_cloak", 0)
	gs.call("set_enhance_level_preview", 6)
	await _save_shot("01_xuanbo_town_overview.png")

	# Shot 2: Daojianxiao Blacksmith with +10 blazing Flame-Dragon blade on LEFT + Smith modal on RIGHT
	player.global_position = Vector3(13.2, 0.0, 5.2)
	player.call("face_toward_world_pos", Vector3(11.5, 0.0, 9.5))
	cam.call("set_view", -24.0, -13.0, 7.6)
	gs.call("switch_class", "blade")
	gs.call("set_cloak", 2)
	gs.call("set_enhance_level_preview", 10)
	hud.call("open_npc_modal", "daojianxiao")
	await _wait_frames(2)
	vfx.call("spawn_enhance_result", player.global_position, 10, true)
	await _save_shot("02_weapon_enhance_plus10.png")
	hud.call("close_modal")

	# Shot 3: Rolling Green Hills outside South Gate — Sword Job-1 Lotus Rain hitting live Frog!
	gs.set("level", 10)
	gs.call("recalc_stats", true)
	gs.call("advance_job1")
	gs.call("switch_class", "sword")
	gs.call("set_enhance_level_preview", 8)
	var frog_mob: Node3D = enemies[0] as Node3D
	frog_mob.call("respawn")
	frog_mob.set("hp", 5000)
	frog_mob.set("max_hp", 5000)
	var p3: Vector3 = frog_mob.global_position + Vector3(-2.6, 0.0, -3.4)
	p3.y = frog_mob.global_position.y
	player.global_position = p3
	cs.call("select_enemy", frog_mob)
	cam.call("set_view", 32.0, -22.0, 11.8)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 3)
	await _save_shot("03_skill_vfx_sword_lotus.png")

	# Shot 4: Doctor Bagua Thunder Formation vs Bandit Boss with crisp rings & sky beams!
	gs.call("switch_class", "doctor")
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	gs.call("set_cloak", 1)
	gs.call("set_enhance_level_preview", 10)
	var boss_mob: Node3D = enemies[enemies.size() - 1] as Node3D
	boss_mob.call("respawn")
	boss_mob.set("hp", 6000)
	boss_mob.set("max_hp", 6000)
	var p4: Vector3 = boss_mob.global_position + Vector3(-4.2, 0.0, -5.8)
	p4.y = boss_mob.global_position.y
	player.global_position = p4
	cs.call("select_enemy", boss_mob)
	cam.call("set_view", 142.0, -23.0, 13.0)
	await _wait_frames(2)
	cs.call("cast_skill_slot", 3)
	await _save_shot("04_skill_vfx_doctor_bagua.png")

	# Shot 5: Job-1 Translucent Golden Aura Pillar & Rage Burst facing South Gate Paifang
	cs.call("select_enemy", null)
	player.global_position = Vector3(0.0, 0.0, 16.5)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, 32.0))
	cam.call("set_view", 162.0, -16.0, 11.0)
	gs.call("switch_class", "spear")
	gs.call("set_cloak", 2)
	gs.set("rage", 100.0)
	gs.call("trigger_rage_burst")
	vfx.call("spawn_level_up_pillar", player.global_position, true)
	await _save_shot("05_job1_paifang_rage.png")

	print("ALL_SHOTS_DONE")
	quit(0)
