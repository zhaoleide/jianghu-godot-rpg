class_name OrbitCamera
extends Node3D

## Smooth third-person MMORPG orbit camera: right-drag rotate, scroll zoom, subtle hit-shake.

@export var target_path: NodePath
@export var distance: float = 11.5
@export var min_distance: float = 4.8
@export var max_distance: float = 22.0
@export var pitch_deg: float = -22.0
@export var yaw_deg: float = 180.0
@export var look_offset: Vector3 = Vector3(0.0, 1.55, 0.0)

var camera: Camera3D = null
var _target: Node3D = null
var _dragging: bool = false
var _trauma: float = 0.0
var _base_fov: float = 52.0
var _fov_offset: float = 0.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = _base_fov
	camera.far = 260.0
	add_child(camera)
	camera.make_current()
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	_update_transform(true)


func set_target(node: Node3D) -> void:
	_target = node
	_update_transform(true)


func set_view(new_yaw_deg: float, new_pitch_deg: float, new_distance: float) -> void:
	yaw_deg = new_yaw_deg
	pitch_deg = clampf(new_pitch_deg, -65.0, -4.0)
	distance = clampf(new_distance, min_distance, max_distance)
	_update_transform(true)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func punch_fov(delta_fov: float) -> void:
	_fov_offset = clampf(_fov_offset + delta_fov, -8.5, 8.5)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 1.2, min_distance, max_distance)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 1.2, min_distance, max_distance)
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		yaw_deg -= mm.relative.x * 0.28
		pitch_deg = clampf(pitch_deg - mm.relative.y * 0.22, -62.0, -8.0)


func _process(delta: float) -> void:
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 2.4)
	if absf(_fov_offset) > 0.02 and camera != null:
		_fov_offset = lerpf(_fov_offset, 0.0, clampf(delta * 8.5, 0.0, 1.0))
		camera.fov = _base_fov + _fov_offset
	elif camera != null:
		camera.fov = _base_fov
	_update_transform(false, delta)


func _update_transform(instant: bool, delta: float = 0.016) -> void:
	if _target == null or camera == null:
		return
	var focus: Vector3 = _target.global_position + look_offset
	if instant:
		global_position = focus
	else:
		global_position = global_position.lerp(focus, clampf(delta * 10.0, 0.0, 1.0))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var offset: Vector3 = Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		-sin(pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	) * distance

	var cam_pos: Vector3 = global_position + offset
	var min_ground: float = TerrainHeight.get_height(cam_pos.x, cam_pos.z) + 0.9
	cam_pos.y = maxf(cam_pos.y, min_ground)

	if _trauma > 0.01:
		var shake: float = _trauma * _trauma * 0.42
		cam_pos += Vector3(randf_range(-shake, shake), randf_range(-shake, shake), randf_range(-shake, shake))

	camera.look_at_from_position(cam_pos, global_position, Vector3.UP)
