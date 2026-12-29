extends Node

## Zero-code hot-swap loader for .glb / .gltf / .vrm assets.
## Priority: user://custom_models/<slot> -> res://assets/models/<slot> -> null (procedural fallback).

const USER_MODELS_DIR: String = "user://custom_models"

const SLOTS: Dictionary = {
	"player/hero": {"label": "主角（Blender精修武侠）", "height": 1.72, "align_bottom": true},
	"weapons/weapon_blade": {"label": "刀客 · 霸王大刀", "height": 1.45, "align_bottom": false},
	"weapons/weapon_sword": {"label": "剑客 · 青锋长剑", "height": 1.35, "align_bottom": false},
	"weapons/weapon_spear": {"label": "枪客 · 盘龙长枪", "height": 2.25, "align_bottom": false},
	"weapons/weapon_bow": {"label": "弓手 · 追风雕弓", "height": 1.50, "align_bottom": false},
	"weapons/weapon_staff": {"label": "医生 · 太极玄杖", "height": 1.95, "align_bottom": false},
	"npcs/xuanbo_master": {"label": "NPC · 泫勃派门主", "height": 1.82, "align_bottom": true},
	"npcs/daojianxiao": {"label": "NPC · 刀剑笑", "height": 1.78, "align_bottom": true},
	"npcs/jinxiangyu": {"label": "NPC · 金香玉", "height": 1.68, "align_bottom": true},
	"npcs/weidabao": {"label": "NPC · 韦大宝", "height": 1.72, "align_bottom": true},
	"enemies/frog": {"label": "野怪 · 巨臂灵蛙", "height": 1.25, "align_bottom": true},
	"enemies/boar": {"label": "野怪 · 狂暴野猪", "height": 1.25, "align_bottom": true},
	"enemies/wolf": {"label": "野怪 · 荒原灰狼", "height": 1.30, "align_bottom": true},
	"enemies/bandit_boss": {"label": "首领 · 血斧山贼首领", "height": 2.35, "align_bottom": true},
	"architecture/xuanbo_main_hall": {"label": "建筑 · 泫勃门主大殿", "height": 11.8, "align_bottom": true},
	"architecture/xuanbo_paifang": {"label": "建筑 · 南门牌坊", "height": 8.4, "align_bottom": true},
	"architecture/xuanbo_smith": {"label": "建筑 · 刀剑笑铁匠铺", "height": 6.4, "align_bottom": true},
	"architecture/xuanbo_inn": {"label": "建筑 · 金香玉客栈", "height": 9.2, "align_bottom": true},
	"architecture/xuanbo_lantern_post": {"label": "道具 · 灯笼柱", "height": 3.8, "align_bottom": true},
	"architecture/xuanbo_banner": {"label": "道具 · 门派旗帜", "height": 4.8, "align_bottom": true},
	"architecture/xuanbo_wall_segment": {"label": "建筑 · 琉璃瓦庭院城墙", "height": 4.1, "align_bottom": true},
	"architecture/xuanbo_corner_tower": {"label": "建筑 · 城角望楼", "height": 9.2, "align_bottom": true},
	"architecture/xuanbo_signpost": {"label": "道具 · 飞檐路牌", "height": 3.1, "align_bottom": true},
	"props/prop_wuxia_cloak": {"label": "挂件 · 门派披风", "height": 0.96, "align_bottom": false},
	"props/prop_topknot": {"label": "挂件 · 侠客发髻红带", "height": 0.36, "align_bottom": false},
	"props/prop_boss_axe": {"label": "兵器 · 血斧双刃", "height": 1.45, "align_bottom": false},
	"props/prop_barrel": {"label": "道具 · 木桶", "height": 0.95, "align_bottom": true},
	"props/prop_crate": {"label": "道具 · 木箱", "height": 0.85, "align_bottom": true},
	"props/prop_bonfire": {"label": "道具 · 篝火", "height": 0.82, "align_bottom": true},
}

var _loaded_sources: Dictionary = {}


func _ready() -> void:
	for cat: String in ["player", "weapons", "npcs", "enemies", "architecture", "props", "nature", "vfx"]:
		var dir_path: String = ProjectSettings.globalize_path(USER_MODELS_DIR + "/" + cat)
		DirAccess.make_dir_recursive_absolute(dir_path)


func get_user_models_display_path() -> String:
	return ProjectSettings.globalize_path(USER_MODELS_DIR)


func try_load_slot(slot_id: String, target_height: float = -1.0, force_align_bottom: int = -1) -> Node3D:
	var meta: Dictionary = SLOTS.get(slot_id, {}) as Dictionary
	var final_h: float = target_height if target_height > 0.0 else float(meta.get("height", 1.8))
	var align_bottom: bool = bool(meta.get("align_bottom", true))
	if force_align_bottom == 0:
		align_bottom = false
	elif force_align_bottom == 1:
		align_bottom = true

	# 1. Runtime user hot-swap override
	for ext: String in ["glb", "gltf", "vrm"]:
		var user_path: String = "%s/%s.%s" % [USER_MODELS_DIR, slot_id, ext]
		if FileAccess.file_exists(user_path):
			var node: Node3D = _load_gltf_runtime(user_path)
			if node != null:
				_normalize_model(node, final_h, align_bottom)
				_loaded_sources[slot_id] = "外部热替换: " + user_path
				return node

	# 2. Bundled repo asset
	for ext: String in ["tscn", "glb", "gltf", "vrm"]:
		var res_path: String = "res://assets/models/%s.%s" % [slot_id, ext]
		if ResourceLoader.exists(res_path):
			var packed: Resource = ResourceLoader.load(res_path)
			if packed is PackedScene:
				var inst: Node = (packed as PackedScene).instantiate()
				if inst is Node3D:
					var n3: Node3D = inst as Node3D
					_normalize_model(n3, final_h, align_bottom)
					_loaded_sources[slot_id] = "内置 GLB: " + res_path
					return n3

	_loaded_sources[slot_id] = "程序化 5头身 Q版兜底"
	return null


func _load_gltf_runtime(virtual_path: String) -> Node3D:
	var abs_path: String = ProjectSettings.globalize_path(virtual_path)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(abs_path, state)
	if err != OK:
		push_warning("AssetSlots failed to load %s (err=%d)" % [abs_path, err])
		return null
	var root_node: Node = doc.generate_scene(state)
	if root_node is Node3D:
		return root_node as Node3D
	return null


func _normalize_model(model: Node3D, target_height: float, align_bottom: bool) -> void:
	var aabb: AABB = _compute_combined_aabb(model, Transform3D.IDENTITY)
	if aabb.size.y > 0.001:
		var scale_factor: float = target_height / aabb.size.y
		model.scale = Vector3.ONE * scale_factor
		if align_bottom:
			model.position.y -= aabb.position.y * scale_factor


func _compute_combined_aabb(node: Node, parent_xform: Transform3D) -> AABB:
	var cur_xform: Transform3D = parent_xform
	if node is Node3D:
		cur_xform = parent_xform * (node as Node3D).transform
	var result: AABB = AABB()
	var has_box: bool = false
	if node is VisualInstance3D:
		var local_box: AABB = (node as VisualInstance3D).get_aabb()
		var use_xform: Transform3D = cur_xform
		if node is MeshInstance3D and (node as MeshInstance3D).skin != null:
			var sc: Vector3 = cur_xform.basis.get_scale()
			if sc.x > 20.0 or sc.y > 20.0 or sc.z > 20.0:
				use_xform = Transform3D(Basis.IDENTITY, cur_xform.origin)
		var world_box: AABB = use_xform * local_box
		result = world_box
		has_box = true
	for child: Node in node.get_children():
		var child_box: AABB = _compute_combined_aabb(child, cur_xform)
		if child_box.size.length_squared() > 0.00001:
			if has_box:
				result = result.merge(child_box)
			else:
				result = child_box
				has_box = true
	return result


func get_slot_status_report() -> Array[Dictionary]:
	var report: Array[Dictionary] = []
	for slot_id: Variant in SLOTS.keys():
		var sid: String = str(slot_id)
		var meta: Dictionary = SLOTS[sid] as Dictionary
		var status: String = str(_loaded_sources.get(sid, "程序化 5头身 Q版兜底"))
		report.append({
			"id": sid,
			"label": str(meta.get("label", sid)),
			"height": float(meta.get("height", 1.8)),
			"status": status,
			"is_custom": status != "程序化 5头身 Q版兜底",
		})
	return report
