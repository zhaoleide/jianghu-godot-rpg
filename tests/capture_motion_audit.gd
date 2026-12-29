extends SceneTree

## Multi-frame live motion audit script for Phase 4A:
## Captures consecutive frames of running, hand-gripped sword stance, 3-hit combo,
## Dash_Strike impact (with ribbon trail, hit-flash, knockback), Heavy_Combo ultimate,
## and monster Death animation to visually prove grounded motion (zero floating/skating!).

var _out_dir: String = "/tmp/jianghu-motion-p4a"


func _initialize() -> void:
	var env_dir: String = OS.get_environment("OUT_DIR")
	if not env_dir.is_empty():
		_out_dir = env_dir
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_audit")


func _step_frames(n: int) -> void:
	for _i: int in range(n):
		await physics_frame
		await process_frame
	await RenderingServer.frame_post_draw


func _save(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var fp: String = _out_dir.path_join(fname)
	var err: Error = img.save_png(fp)
	if err == OK:
		print("MOTION_OK ", fp, " ", img.get_width(), "x", img.get_height())
	else:
		printerr("MOTION_FAIL ", fp)


func _run_audit() -> void:
	root.size = Vector2i(1280, 720)
	var packed: PackedScene = load("res://scenes/MainWorld.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	await _step_frames(8)

	var gs: Node = root.get_node("GameState")
	var inv: Node = root.get_node("InventorySystem")
	var player: Node3D = world.get("player") as Node3D
	var cam: Node3D = world.get("orbit_camera") as Node3D
	var cs: Node3D = world.get("combat_system") as Node3D
	var enemies: Array = cs.get("enemies") as Array

	gs.set("level", 45)
	gs.call("advance_job2", "righteous")
	gs.call("switch_class", "sword")
	inv.call("grant_demo_set", 50, "righteous")
	gs.call("set_cloak", 0)
	gs.call("set_enhance_level_preview", 8)

	# 1. Close-up Sword_Idle stance — verify hand gripping sword hilt & feet grounded + contact shadow!
	player.global_position = Vector3(0.0, 0.0, 6.0)
	player.call("face_toward_world_pos", Vector3(0.0, 0.0, 14.0))
	player.set("_combat_stance_timer", 10.0)
	cam.call("set_view", 145.0, -10.0, 4.4)
	await _step_frames(6)
	await _save("01_sword_idle_hand_grip.png")

	# 2. Live Running 2-Frame Stride Audit — move player with real click-target so Jog loops cleanly!
	player.global_position = Vector3(-6.0, 0.0, 10.0)
	player.call("set_click_move_destination", Vector3(12.0, 0.0, 10.0))
	cam.call("set_view", 172.0, -10.0, 5.2)
	await _step_frames(14)
	await _save("02_jog_stride_frame_a.png")
	await _step_frames(14)
	await _save("03_jog_stride_frame_b.png")

	# 3. Live Combat: F1 Dash_Strike lunge + blade ribbon trail + wolf hit-flash & knockback!
	var wolf_mob: Node3D = enemies[16] as Node3D  # Arid Wolf
	wolf_mob.call("respawn")
	wolf_mob.set("hp", 12000)
	wolf_mob.set("max_hp", 12000)
	var p_fight: Vector3 = wolf_mob.global_position + Vector3(-3.8, 0.0, -2.8)
	p_fight.y = wolf_mob.global_position.y
	player.global_position = p_fight
	player.call("set_click_move_destination", p_fight)
	cs.call("select_enemy", wolf_mob)
	cam.call("set_view", 118.0, -15.0, 6.2)
	await _step_frames(3)
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	cs.call("cast_skill_slot", 1)
	await _step_frames(2)
	await _save("04_f1_dash_strike_midswing.png")
	await _step_frames(2)
	await _save("05_f1_dash_strike_impact_flash.png")

	# 4. Live Combat: F5 Job-2 Ultimate Heavy_Combo leap + blade trail + multi-hit impact!
	wolf_mob.call("respawn")
	wolf_mob.set("hp", 15000)
	wolf_mob.set("max_hp", 15000)
	player.global_position = wolf_mob.global_position + Vector3(-3.5, 0.0, -2.8)
	player.global_position.y = wolf_mob.global_position.y
	cs.call("select_enemy", wolf_mob)
	gs.set("mp", int(gs.get("max_mp")))
	(gs.get("skill_cooldowns") as Dictionary).clear()
	cam.call("set_view", 128.0, -18.0, 8.8)
	await _step_frames(3)
	cs.call("cast_skill_slot", 5)
	await _step_frames(4)
	await _save("06_f5_heavy_leap_ult_impact.png")

	# 5. Monster real Death fall animation (wolf collapsing on open meadow instead of vanishing!)
	wolf_mob.call("respawn")
	player.global_position = wolf_mob.global_position + Vector3(-3.4, 0.0, -2.4)
	player.global_position.y = wolf_mob.global_position.y
	player.call("face_toward_world_pos", wolf_mob.global_position)
	cam.call("set_view", 122.0, -16.0, 5.6)
	await _step_frames(3)
	wolf_mob.call("apply_damage", 999999, wolf_mob.global_position - player.global_position, 7.5)
	await _step_frames(6)
	await _save("07_monster_death_fall_anim.png")

	print("MOTION_AUDIT_DONE")
	quit(0)
