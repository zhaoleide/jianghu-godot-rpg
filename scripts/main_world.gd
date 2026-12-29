class_name MainWorld
extends Node3D

## Root coordinator tying together WorldBuilder, PlayerController, OrbitCamera,
## SkillVfxFactory, CombatSystem, and GameHUD with Option-3 hybrid controls.

var world_builder: WorldBuilder = null
var player: PlayerController = null
var orbit_camera: OrbitCamera = null
var vfx_factory: SkillVfxFactory = null
var combat_system: CombatSystem = null
var hud: GameHUD = null


func _ready() -> void:
	_register_inputs()

	world_builder = WorldBuilder.new()
	world_builder.name = "WorldBuilder"
	add_child(world_builder)
	world_builder.build_world()

	vfx_factory = SkillVfxFactory.new()
	vfx_factory.name = "SkillVfxFactory"
	add_child(vfx_factory)

	player = PlayerController.new()
	player.position = Vector3(0.0, TerrainHeight.get_height(0.0, 12.0), 12.0)
	add_child(player)

	orbit_camera = OrbitCamera.new()
	orbit_camera.name = "OrbitCamera"
	add_child(orbit_camera)
	orbit_camera.set_target(player)
	orbit_camera.set_view(0.0, -22.0, 13.0)
	player.orbit_camera = orbit_camera

	combat_system = CombatSystem.new()
	combat_system.name = "CombatSystem"
	add_child(combat_system)
	combat_system.setup(player, vfx_factory, orbit_camera)

	var hud_scene: PackedScene = load("res://scenes/ui/GameHUD.tscn") as PackedScene
	hud = hud_scene.instantiate() as GameHUD
	add_child(hud)
	hud.bind_world(player, combat_system, world_builder)
	hud.hotbar_triggered.connect(_on_hotbar_triggered)
	hud.quick_enhance_requested.connect(_on_enhance_effect)
	hud.job1_requested.connect(_on_job1_effect)
	hud.job2_requested.connect(_on_job2_effect)
	hud.map_switch_requested.connect(switch_map)


func switch_map(target_map_id: String) -> void:
	var mdata: Dictionary = QuestSystem.set_current_map(target_map_id)
	if mdata.is_empty():
		return
	if hud != null:
		hud.close_modal()
	world_builder.build_world(target_map_id)
	combat_system.reload_for_map(target_map_id)
	var sp: Array = mdata.get("spawn", [0.0, 12.0]) as Array
	var sx: float = float(sp[0])
	var sz: float = float(sp[1])
	player.global_position = Vector3(sx, TerrainHeight.get_height(sx, sz), sz)
	player.face_toward_world_pos(Vector3(0.0, 0.0, -20.0))
	if vfx_factory != null:
		vfx_factory.spawn_level_up_pillar(player.global_position, false)
	JianghuAudio.play_talisman()
	GameState.add_log(
		"★ 传送抵达【%s】（%s）！" % [str(mdata.get("name", target_map_id)), str(mdata.get("level_range", ""))],
		"#7ef7ff"
	)


func _register_inputs() -> void:
	_ensure_key("move_forward", [KEY_W, KEY_UP])
	_ensure_key("move_back", [KEY_S, KEY_DOWN])
	_ensure_key("move_left", [KEY_A, KEY_LEFT])
	_ensure_key("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key("jump", [KEY_SPACE])
	_ensure_key("interact", [KEY_F, KEY_E])
	_ensure_key("basic_attack", [KEY_J])
	_ensure_key("target_next", [KEY_TAB])
	_ensure_key("toggle_panel", [KEY_C])
	_ensure_key("toggle_qigong", [KEY_K])
	_ensure_key("toggle_bag", [KEY_B, KEY_I])
	_ensure_key("toggle_world_map", [KEY_M])
	_ensure_key("toggle_quests", [KEY_L])
	_ensure_key("return_town", [KEY_H])
	_ensure_key("pickup_loot", [KEY_G])
	_ensure_key("dodge_roll", [KEY_Q])
	_ensure_key("toggle_meditate", [KEY_Z])
	_ensure_key("close_modal", [KEY_ESCAPE])

	var f_keys: Array[int] = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10]
	var n_keys: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
	for i: int in range(10):
		_ensure_key("hotbar_%d" % (i + 1), [f_keys[i], n_keys[i]])


func _ensure_key(action_name: String, keys: Array[int]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for kc: int in keys:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = kc as Key
		ev.keycode = kc as Key
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _unhandled_input(event: InputEvent) -> void:
	if _handle_ui_shortcuts(event):
		return
	if event.is_action_pressed("target_next"):
		combat_system.cycle_target()
		return
	if event.is_action_pressed("interact"):
		_try_interact_nearest_npc()
		return
	if event.is_action_pressed("pickup_loot"):
		if combat_system.pickup_nearby_loot() == 0:
			GameState.add_log("附近没有可拾取的地面战利品。", "#cfd8dc")
		return
	if event.is_action_pressed("dodge_roll"):
		player.trigger_dodge_roll()
		return
	if event.is_action_pressed("basic_attack"):
		combat_system.cast_basic_attack()
		return
	if event.is_action_pressed("toggle_meditate"):
		player.toggle_meditate()
		return
	for i: int in range(1, 11):
		if event.is_action_pressed("hotbar_%d" % i):
			_on_hotbar_triggered(i)
			return

	# Option-3 left-click: click NPC, portal, loot pillar, enemy, or ground
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and orbit_camera != null and orbit_camera.camera != null:
			_handle_world_left_click(mb.position)


func _handle_ui_shortcuts(event: InputEvent) -> bool:
	if event.is_action_pressed("close_modal") and hud != null and hud.is_modal_open():
		hud.close_modal()
		return true
	if event.is_action_pressed("toggle_qigong") and hud != null:
		hud.open_qigong_modal()
		return true
	if event.is_action_pressed("toggle_bag") and hud != null:
		hud.open_bag_modal()
		return true
	if event.is_action_pressed("toggle_world_map") and hud != null:
		hud.open_world_map_modal()
		return true
	if event.is_action_pressed("toggle_quests") and hud != null:
		hud.open_quest_modal()
		return true
	if event.is_action_pressed("return_town"):
		switch_map("xuanbo")
		GameState.add_log("使用【回城符】瞬间返回泫勃派中心广场！", "#ffe066")
		return true
	if event.is_action_pressed("toggle_panel") and hud != null:
		if hud.is_modal_open():
			hud.close_modal()
		else:
			hud.open_character_modal()
		return true
	return false


func _handle_world_left_click(screen_pos: Vector2) -> void:
	var cam: Camera3D = orbit_camera.camera
	var from: Vector3 = cam.project_ray_origin(screen_pos)
	var to: Vector3 = from + cam.project_ray_normal(screen_pos) * 180.0
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is Node and (collider as Node).has_meta("npc_id") and hud != null:
		hud.open_npc_modal(str((collider as Node).get_meta("npc_id")))
		JianghuAudio.play_ui_click()
		return
	if collider is Node and (collider as Node).has_meta("portal_target"):
		switch_map(str((collider as Node).get_meta("portal_target")))
		return
	if collider is Node and (collider as Node).has_meta("loot_ref"):
		var drop: LootDrop3D = (collider as Node).get_meta("loot_ref") as LootDrop3D
		if is_instance_valid(drop) and drop.collect():
			JianghuAudio.play_ui_click()
		return
	if collider is Node and (collider as Node).has_meta("enemy_ref"):
		var enemy: EnemyActor = (collider as Node).get_meta("enemy_ref") as EnemyActor
		if GameState.current_target == enemy:
			combat_system.cast_basic_attack()
		else:
			combat_system.select_enemy(enemy)
			JianghuAudio.play_ui_click()
		return
	var hit_pos: Vector3 = hit.get("position", Vector3.ZERO) as Vector3
	player.set_click_move_destination(hit_pos)
	vfx_factory.spawn_click_marker(hit_pos)


func _try_interact_nearest_npc() -> void:
	var nearest_id: String = ""
	var best_d: float = 5.5
	for k: Variant in world_builder.npc_nodes.keys():
		var nid: String = str(k)
		var npc: Node3D = world_builder.npc_nodes[nid] as Node3D
		if is_instance_valid(npc):
			var d: float = npc.global_position.distance_to(player.global_position)
			if d < best_d:
				best_d = d
				nearest_id = nid
	if not nearest_id.is_empty() and hud != null:
		hud.open_npc_modal(nearest_id)
		JianghuAudio.play_ui_click()
	else:
		GameState.add_log("附近没有可交互 NPC（靠近门主 / 刀剑笑 / 金香玉 / 韦大宝 按 F/E 或左键点击）。", "#cfd8dc")


func _on_hotbar_triggered(slot_num: int) -> void:
	match slot_num:
		1, 2, 3, 4, 5:
			combat_system.cast_skill_slot(slot_num)
		6:
			player.toggle_qinggong()
		7:
			if GameState.trigger_rage_burst():
				vfx_factory.spawn_rage_burst(player.global_position)
				JianghuAudio.play_level_up()
				orbit_camera.add_trauma(0.45)
		8:
			if GameState.use_hp_potion():
				JianghuAudio.play_potion()
				vfx_factory.spawn_floating_number(player.global_position, "+气血", Color(1.0, 0.55, 0.65), false)
		9:
			if GameState.use_mp_potion():
				JianghuAudio.play_potion()
				vfx_factory.spawn_floating_number(player.global_position, "+内力", Color(0.45, 0.85, 1.0), false)
		10:
			if hud != null:
				hud.open_qigong_modal()


func _on_enhance_effect(lvl: int) -> void:
	vfx_factory.spawn_enhance_result(player.global_position, lvl, true)
	vfx_factory.spawn_floating_number(player.global_position, "兵器 +%d!" % lvl, Color(1.0, 0.88, 0.30), true)


func _on_job1_effect() -> void:
	vfx_factory.spawn_level_up_pillar(player.global_position, true)
	vfx_factory.spawn_floating_number(player.global_position, "★ 一转成功!", Color(1.0, 0.90, 0.30), true)
	orbit_camera.add_trauma(0.55)


func _on_job2_effect(faction_id: String) -> void:
	vfx_factory.spawn_job2_ascension(player.global_position, faction_id)
	var is_evil: bool = faction_id == "evil"
	var txt: String = "★ 邪派二转成功!" if is_evil else "★ 正派二转成功!"
	var col: Color = Color(1.0, 0.32, 0.52) if is_evil else Color(0.42, 0.96, 1.0)
	vfx_factory.spawn_floating_number(player.global_position, txt, col, true)
	orbit_camera.add_trauma(0.68)
