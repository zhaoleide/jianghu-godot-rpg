class_name LootDrop3D
extends Node3D

## Glowing 3D ground loot drop pillar with rarity-colored light beam, spinning crystal,
## floating Label3D, and click/proximity pickup support.

signal picked_up(drop_node: LootDrop3D)

var drop_data: Dictionary = {}
var rarity: String = "common"
var display_name: String = "战利品"
var _spin_mesh: MeshInstance3D = null
var _age: float = 0.0
var _collected: bool = false


func setup(data: Dictionary, world_pos: Vector3) -> void:
	drop_data = data
	rarity = str(data.get("rarity", "common"))
	display_name = str(data.get("name", "战利品"))
	var ground_y: float = TerrainHeight.get_height(world_pos.x, world_pos.z)
	global_position = Vector3(world_pos.x, ground_y + 0.05, world_pos.z)

	var col: Color = _rarity_color()

	# Tall translucent rarity light pillar
	var beam: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.24
	cyl.height = 3.2 if rarity == "legendary" else (2.5 if rarity == "epic" else 1.8)
	beam.mesh = cyl
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.32)
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 2.6 if rarity in ["epic", "legendary"] else 1.6
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.position = Vector3(0.0, cyl.height * 0.5, 0.0)
	add_child(beam)

	# Ground glow ring
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tor: TorusMesh = TorusMesh.new()
	tor.inner_radius = 0.28
	tor.outer_radius = 0.42
	ring.mesh = tor
	ring.material_override = bmat
	ring.position = Vector3(0.0, 0.08, 0.0)
	add_child(ring)

	# Spinning crystal / parcel mesh
	_spin_mesh = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.32, 0.32, 0.32)
	_spin_mesh.mesh = box
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = col
	cmat.emission_enabled = true
	cmat.emission = col
	cmat.emission_energy_multiplier = 1.4
	cmat.roughness = 0.22
	cmat.metallic = 0.55
	_spin_mesh.material_override = cmat
	_spin_mesh.position = Vector3(0.0, 0.48, 0.0)
	_spin_mesh.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	add_child(_spin_mesh)

	# Floating rarity-colored Label3D
	var lbl: Label3D = Label3D.new()
	lbl.text = "【%s】" % display_name
	lbl.font_size = 34
	lbl.pixel_size = 0.008
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = col
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.04, 0.05, 0.08, 0.95)
	lbl.position = Vector3(0.0, cyl.height + 0.35, 0.0)
	add_child(lbl)

	# Clickable collision body
	var body: StaticBody3D = StaticBody3D.new()
	body.set_meta("loot_ref", self)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shp: SphereShape3D = SphereShape3D.new()
	shp.radius = 0.75
	cs.shape = shp
	cs.position = Vector3(0.0, 0.65, 0.0)
	body.add_child(cs)
	add_child(body)


func _process(delta: float) -> void:
	_age += delta
	if _spin_mesh != null:
		_spin_mesh.rotate_y(delta * 2.4)
		_spin_mesh.position.y = 0.48 + sin(_age * 3.8) * 0.12
	if _age > 90.0:
		queue_free()


func collect() -> bool:
	if _collected:
		return false
	var kind: String = str(drop_data.get("kind", ""))
	if kind == "stone":
		InventorySystem.add_stone(str(drop_data.get("stone_id", "")), 1)
		GameState.add_log("拾取宝石：【%s】！" % display_name, _rarity_hex())
	elif kind == "item":
		var it: Dictionary = drop_data.get("item", {}) as Dictionary
		if not InventorySystem.add_item(it):
			GameState.add_log("背包已满（48/48），无法拾取【%s】！" % display_name, "#ff8866")
			return false
		GameState.add_log("拾取装备：【%s】！" % display_name, _rarity_hex())
	_collected = true
	picked_up.emit(self)
	queue_free()
	return true


func _rarity_hex() -> String:
	return InventorySystem.get_rarity_color(rarity)


func _rarity_color() -> Color:
	return Color.from_string(_rarity_hex(), Color.WHITE)
