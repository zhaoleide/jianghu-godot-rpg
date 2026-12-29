class_name MinimapWidget
extends Control

## Fog-free live minimap supporting all 3 Phase 3C regions (4x Xuanbo, Liuzheng, Sanxie),
## 4 cardinal roads, eastern mountain creek, 3D teleport portals, NPCs, monsters, and player.

var player: Node3D = null
var combat_system: CombatSystem = null
var world_builder: WorldBuilder = null


func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	queue_redraw()


func _world_to_map(wx: float, wz: float) -> Vector2:
	# Expanded 4x view covering x: [-115..115], z: [-115..115]
	var nx: float = (wx + 115.0) / 230.0
	var nz: float = (wz + 115.0) / 230.0
	return Vector2(clampf(nx, 0.04, 0.96) * size.x, clampf(nz, 0.04, 0.96) * size.y)


func _draw() -> void:
	var mid: String = QuestSystem.current_map_id
	var bg_col: Color = Color(0.24, 0.56, 0.30, 0.94)
	if mid == "liuzheng":
		bg_col = Color(0.16, 0.54, 0.42, 0.94)
	elif mid == "sanxie":
		bg_col = Color(0.46, 0.24, 0.20, 0.94)
	draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)

	# Eastern mountain creek ribbon (Xuanbo & Liuzheng)
	var mdata: Dictionary = QuestSystem.get_map_data(mid)
	if bool(mdata.get("has_river", false)):
		var r_top: Vector2 = _world_to_map(43.0, -110.0)
		var r_bot: Vector2 = _world_to_map(53.0, 110.0)
		draw_rect(Rect2(r_top, r_bot - r_top), Color(0.22, 0.72, 0.88, 0.85), true)

	# 4 cardinal roads (N / S / E / W)
	var road_c: Color = Color(0.74, 0.63, 0.44, 0.86)
	var ns_tl: Vector2 = _world_to_map(-4.0, -102.0)
	var ns_br: Vector2 = _world_to_map(4.0, 102.0)
	draw_rect(Rect2(ns_tl, ns_br - ns_tl), road_c, true)
	var ew_tl: Vector2 = _world_to_map(-95.0, -4.0)
	var ew_br: Vector2 = _world_to_map(95.0, 4.0)
	draw_rect(Rect2(ew_tl, ew_br - ew_tl), road_c, true)

	# Central walled fortress / town plaza
	var tl: Vector2 = _world_to_map(-29.0, -29.0)
	var br: Vector2 = _world_to_map(29.0, 29.0)
	draw_rect(Rect2(tl, br - tl), Color(0.84, 0.77, 0.60, 0.96), true)
	draw_rect(Rect2(tl, br - tl), Color(0.54, 0.32, 0.22, 0.95), false, 2.0)

	# Teleport portals (cyan / crimson circles)
	for p: Variant in mdata.get("portals", []) as Array:
		if not (p is Dictionary):
			continue
		var parr: Array = (p as Dictionary).get("pos", [0.0, 0.0]) as Array
		var pp: Vector2 = _world_to_map(float(parr[0]), float(parr[1]))
		var pcol: Color = Color.from_string(str((p as Dictionary).get("color", "#44e8ff")), Color.CYAN)
		draw_circle(pp, 4.2, pcol)
		draw_circle(pp, 2.0, Color.WHITE)

	# Live monsters (orange/red dots, big crimson-gold marker for Boss)
	if combat_system != null:
		for e: EnemyActor in combat_system.enemies:
			if not is_instance_valid(e) or not e.is_alive:
				continue
			var mp: Vector2 = _world_to_map(e.global_position.x, e.global_position.z)
			if e.is_boss:
				draw_circle(mp, 4.8, Color(1.0, 0.18, 0.16))
				draw_circle(mp, 2.2, Color(1.0, 0.92, 0.35))
			else:
				draw_circle(mp, 2.4, Color(1.0, 0.45, 0.22))

	# NPCs (golden dots)
	if world_builder != null:
		for k: Variant in world_builder.npc_nodes.keys():
			var npc: Node3D = world_builder.npc_nodes[k] as Node3D
			if is_instance_valid(npc):
				var np: Vector2 = _world_to_map(npc.global_position.x, npc.global_position.z)
				draw_circle(np, 3.2, Color(1.0, 0.88, 0.24))

	# Player position indicator
	if player != null:
		var pp: Vector2 = _world_to_map(player.global_position.x, player.global_position.z)
		draw_circle(pp, 4.6, Color(0.18, 0.92, 1.0))
		draw_circle(pp, 2.2, Color.WHITE)

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.90, 0.72, 0.30, 1.0), false, 2.5)
