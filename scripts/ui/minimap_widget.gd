class_name MinimapWidget
extends Control

## Fog-free live minimap showing Xuanbo Town plaza, South Gate road, NPCs, monsters, and player heading.

var player: Node3D = null
var combat_system: CombatSystem = null
var world_builder: WorldBuilder = null


func _ready() -> void:
	custom_minimum_size = Vector2(180, 180)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_delta: float) -> void:
	queue_redraw()


func _world_to_map(wx: float, wz: float) -> Vector2:
	# Map covers x: [-40..40], z: [-32..88]
	var nx: float = (wx + 40.0) / 80.0
	var nz: float = (wz + 32.0) / 120.0
	return Vector2(clampf(nx, 0.04, 0.96) * size.x, clampf(nz, 0.04, 0.96) * size.y)


func _draw() -> void:
	# Lush emerald hills backdrop (zero fog of war!)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.56, 0.30, 0.94), true)

	# Dirt road south out of Paifang
	var road_top: Vector2 = _world_to_map(-4.0, 29.0)
	var road_bot: Vector2 = _world_to_map(4.0, 80.0)
	draw_rect(Rect2(road_top, road_bot - road_top), Color(0.74, 0.63, 0.44, 0.92), true)

	# Xuanbo cream flagstone plaza
	var tl: Vector2 = _world_to_map(-29.0, -29.0)
	var br: Vector2 = _world_to_map(29.0, 29.0)
	draw_rect(Rect2(tl, br - tl), Color(0.84, 0.77, 0.60, 0.96), true)
	draw_rect(Rect2(tl, br - tl), Color(0.54, 0.32, 0.22, 0.95), false, 2.0)

	# Landmark building rectangles
	draw_rect(Rect2(_world_to_map(-8.0, -25.0), Vector2(36, 16)), Color(0.88, 0.68, 0.22), true)
	draw_rect(Rect2(_world_to_map(15.0, -1.0), Vector2(18, 12)), Color(0.22, 0.64, 0.74), true)
	draw_rect(Rect2(_world_to_map(-24.0, -1.0), Vector2(18, 14)), Color(0.22, 0.64, 0.74), true)
	draw_rect(Rect2(_world_to_map(-6.0, 27.0), Vector2(26, 6)), Color(0.84, 0.26, 0.22), true)

	# Live monsters (orange/red dots, big crimson star dot for Boss)
	if combat_system != null:
		for e: EnemyActor in combat_system.enemies:
			if not is_instance_valid(e) or not e.is_alive:
				continue
			var mp: Vector2 = _world_to_map(e.global_position.x, e.global_position.z)
			if e.is_boss:
				draw_circle(mp, 5.5, Color(1.0, 0.2, 0.16))
				draw_circle(mp, 2.5, Color(1.0, 0.9, 0.35))
			else:
				draw_circle(mp, 3.0, Color(1.0, 0.45, 0.22))

	# NPCs (golden markers)
	if world_builder != null:
		for k: Variant in world_builder.npc_nodes.keys():
			var npc: Node3D = world_builder.npc_nodes[k] as Node3D
			if is_instance_valid(npc):
				var np: Vector2 = _world_to_map(npc.global_position.x, npc.global_position.z)
				draw_circle(np, 3.8, Color(1.0, 0.88, 0.24))

	# Player position arrow
	if player != null:
		var pp: Vector2 = _world_to_map(player.global_position.x, player.global_position.z)
		draw_circle(pp, 4.8, Color(0.18, 0.92, 1.0))
		draw_circle(pp, 2.4, Color.WHITE)

	# Gold border frame
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.90, 0.72, 0.30, 1.0), false, 2.5)
