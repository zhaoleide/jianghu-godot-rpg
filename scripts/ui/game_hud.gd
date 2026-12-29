class_name GameHUD
extends CanvasLayer

## Classic Yulgang MMORPG HUD: Character Frame, Target Frame, Fog-Free Minimap, Quest Tracker,
## F1-F10 (1-0) Hotbar, Combat Log, and Interactive NPC / Character Hot-Swap Modals.

signal hotbar_triggered(slot_num: int)
signal quick_enhance_requested(target_lvl: int)
signal job1_requested
signal job2_requested(faction_id: String)

var player: PlayerController = null
var combat_system: CombatSystem = null
var world_builder: WorldBuilder = null

var _theme_res: Theme = null
var _title_lbl: Label = null
var _lvl_lbl: Label = null
var _stats_lbl: Label = null
var _hp_bar: ProgressBar = null
var _mp_bar: ProgressBar = null
var _rage_bar: ProgressBar = null
var _exp_bar: ProgressBar = null
var _loot_lbl: Label = null
var _quest_lbl: Label = null
var _target_panel: PanelContainer = null
var _target_name_lbl: Label = null
var _target_hp_bar: ProgressBar = null
var _log_box: RichTextLabel = null
var _minimap: MinimapWidget = null
var _hotbar_buttons: Array[Button] = []
var _modal_layer: PanelContainer = null
var _modal_title: Label = null
var _modal_body: VBoxContainer = null
var _current_modal_id: String = ""


func _ready() -> void:
	_theme_res = WuxiaTheme.build_theme()
	var root_ctrl: Control = Control.new()
	root_ctrl.name = "HUDRoot"
	root_ctrl.theme = _theme_res
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ctrl)

	_build_player_frame(root_ctrl)
	_build_target_frame(root_ctrl)
	_build_minimap_and_quest(root_ctrl)
	_build_log_panel(root_ctrl)
	_build_hotbar(root_ctrl)
	_build_modal_shell(root_ctrl)

	GameState.stats_changed.connect(_refresh_hud)
	GameState.class_changed.connect(func(_c: String) -> void: _refresh_hud())
	GameState.enhance_changed.connect(func(_l: int) -> void: _refresh_hud())
	GameState.cloak_changed.connect(func(_i: int) -> void: _refresh_hud())
	GameState.job_changed.connect(func(_j: int) -> void: _refresh_hud())
	GameState.faction_changed.connect(func(_f: String) -> void: _refresh_hud())
	GameState.qigong_changed.connect(_refresh_hud)
	GameState.target_changed.connect(func(_t: Node3D) -> void: _refresh_target())
	GameState.log_added.connect(_append_log)
	_refresh_hud()
	_refresh_target()
	for entry: Dictionary in GameState.event_log:
		_append_log(str(entry.get("text", "")), str(entry.get("color", "#f0ead6")))


func bind_world(p_node: PlayerController, c_sys: CombatSystem, w_bld: WorldBuilder) -> void:
	player = p_node
	combat_system = c_sys
	world_builder = w_bld
	if _minimap != null:
		_minimap.player = p_node
		_minimap.combat_system = c_sys
		_minimap.world_builder = w_bld


func _process(_delta: float) -> void:
	_refresh_hotbar_cooldowns()
	_refresh_target()


func _build_player_frame(parent: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(16, 14)
	panel.custom_minimum_size = Vector2(310, 0)
	panel.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.08, 0.16, 0.22, 0.88), Color(0.90, 0.72, 0.30, 0.95), 2, 10)
	)
	parent.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	vb.add_child(top_hb)
	_lvl_lbl = Label.new()
	_lvl_lbl.add_theme_font_size_override("font_size", 18)
	_lvl_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	top_hb.add_child(_lvl_lbl)
	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(_title_lbl)

	_hp_bar = _make_bar(vb, Color(0.28, 0.08, 0.08), Color(0.90, 0.24, 0.22), 16)
	_mp_bar = _make_bar(vb, Color(0.08, 0.14, 0.28), Color(0.24, 0.64, 0.98), 14)
	_rage_bar = _make_bar(vb, Color(0.22, 0.12, 0.04), Color(1.0, 0.60, 0.14), 10)
	_exp_bar = _make_bar(vb, Color(0.14, 0.18, 0.12), Color(0.46, 0.92, 0.42), 8)

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", Color(0.86, 0.95, 0.98))
	vb.add_child(_stats_lbl)

	_loot_lbl = Label.new()
	_loot_lbl.add_theme_font_size_override("font_size", 12)
	_loot_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	vb.add_child(_loot_lbl)


func _build_target_frame(parent: Control) -> void:
	_target_panel = PanelContainer.new()
	_target_panel.anchor_left = 0.5
	_target_panel.anchor_right = 0.5
	_target_panel.offset_left = -165
	_target_panel.offset_right = 165
	_target_panel.offset_top = 14
	_target_panel.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.22, 0.08, 0.09, 0.90), Color(0.95, 0.48, 0.30, 0.95), 2, 8)
	)
	_target_panel.visible = false
	parent.add_child(_target_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	_target_panel.add_child(vb)
	_target_name_lbl = Label.new()
	_target_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_name_lbl.add_theme_font_size_override("font_size", 15)
	_target_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.62))
	vb.add_child(_target_name_lbl)
	_target_hp_bar = _make_bar(vb, Color(0.18, 0.06, 0.06), Color(0.96, 0.24, 0.20), 15)


func _build_minimap_and_quest(parent: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -212
	panel.offset_right = -14
	panel.offset_top = 14
	panel.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.08, 0.16, 0.22, 0.88), Color(0.90, 0.72, 0.30, 0.95), 2, 10)
	)
	parent.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var map_title: Label = Label.new()
	map_title.text = "泫勃派 · 无迷雾小地图"
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.add_theme_font_size_override("font_size", 13)
	map_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(map_title)

	_minimap = MinimapWidget.new()
	vb.add_child(_minimap)

	_quest_lbl = Label.new()
	_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_lbl.custom_minimum_size = Vector2(176, 0)
	_quest_lbl.add_theme_font_size_override("font_size", 12)
	_quest_lbl.add_theme_color_override("font_color", Color(0.95, 0.94, 0.82))
	vb.add_child(_quest_lbl)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "WASD/左键走 · Tab锁怪 · 右键转视角 · F交互 · C面板"
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(0.72, 0.86, 0.92))
	vb.add_child(hint_lbl)


func _build_log_panel(parent: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 14
	panel.offset_right = 380
	panel.offset_top = -176
	panel.offset_bottom = -94
	panel.clip_contents = true
	panel.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.05, 0.11, 0.16, 0.84), Color(0.84, 0.68, 0.30, 0.78), 1, 6)
	)
	parent.add_child(panel)

	_log_box = RichTextLabel.new()
	_log_box.bbcode_enabled = true
	_log_box.scroll_following = true
	_log_box.add_theme_font_size_override("normal_font_size", 12)
	panel.add_child(_log_box)


func _build_hotbar(parent: Control) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -492
	panel.offset_right = 492
	panel.offset_top = -82
	panel.offset_bottom = -12
	panel.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.07, 0.15, 0.20, 0.92), Color(0.90, 0.72, 0.30, 0.96), 2, 10)
	)
	parent.add_child(panel)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(hb)

	for i: int in range(1, 11):
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(90, 50)
		btn.add_theme_font_size_override("font_size", 11)
		var slot_num: int = i
		btn.pressed.connect(func() -> void:
			JianghuAudio.play_ui_click()
			hotbar_triggered.emit(slot_num)
		)
		hb.add_child(btn)
		_hotbar_buttons.append(btn)


func _build_modal_shell(parent: Control) -> void:
	_modal_layer = PanelContainer.new()
	_modal_layer.anchor_left = 0.5
	_modal_layer.anchor_right = 0.5
	_modal_layer.anchor_top = 0.5
	_modal_layer.anchor_bottom = 0.5
	_modal_layer.offset_left = 105
	_modal_layer.offset_right = 565
	_modal_layer.offset_top = -205
	_modal_layer.offset_bottom = 205
	_modal_layer.add_theme_stylebox_override(
		"panel", WuxiaTheme.make_panel_style(Color(0.08, 0.15, 0.21, 0.94), Color(0.95, 0.78, 0.34, 1.0), 3, 12)
	)
	_modal_layer.visible = false
	parent.add_child(_modal_layer)

	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_modal_layer.add_child(outer)

	var hdr: HBoxContainer = HBoxContainer.new()
	outer.add_child(hdr)
	_modal_title = Label.new()
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_title.add_theme_font_size_override("font_size", 18)
	_modal_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	hdr.add_child(_modal_title)
	var close_btn: Button = Button.new()
	close_btn.text = "关闭 (Esc)"
	close_btn.pressed.connect(close_modal)
	hdr.add_child(close_btn)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_modal_body)


func _make_bar(parent: Node, bg: Color, fill: Color, h: int) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, h)
	bar.show_percentage = false
	var styles: Array[StyleBoxFlat] = WuxiaTheme.make_bar_style(bg, fill)
	bar.add_theme_stylebox_override("background", styles[0])
	bar.add_theme_stylebox_override("fill", styles[1])
	parent.add_child(bar)
	return bar


func _refresh_hud() -> void:
	if _lvl_lbl == null:
		return
	var c: Dictionary = GameState.get_class_data()
	_lvl_lbl.text = "Lv.%d" % GameState.level
	_title_lbl.text = "  %s · %s" % [str(c.get("name", "剑客")), GameState.get_job_title()]
	_hp_bar.max_value = GameState.max_hp
	_hp_bar.value = GameState.hp
	_mp_bar.max_value = GameState.max_mp
	_mp_bar.value = GameState.mp
	_rage_bar.max_value = 100.0
	_rage_bar.value = GameState.rage
	_exp_bar.max_value = GameState.exp_to_next
	_exp_bar.value = GameState.exp_val
	_stats_lbl.text = "气血 %d/%d  内力 %d/%d  攻 %d  防 %d  气功点 %d" % [
		GameState.hp, GameState.max_hp, GameState.mp, GameState.max_mp,
		GameState.get_atk(), GameState.get_def(), GameState.get_unspent_qigong_points()
	]
	_loot_lbl.text = "银两 %d · 强化石 %d · %s +%d · %s" % [
		GameState.silver, GameState.enhance_stones, str(c.get("weapon_name", "")),
		GameState.enhance_level, GameState.get_faction_label()
	]
	if _quest_lbl != null:
		_quest_lbl.text = GameState.get_quest_summary()
	_refresh_hotbar_cooldowns()


func _refresh_hotbar_cooldowns() -> void:
	if _hotbar_buttons.size() < 10:
		return
	for slot_num: int in range(1, 6):
		var btn: Button = _hotbar_buttons[slot_num - 1]
		var s: Dictionary = GameState.get_skill_by_slot(slot_num)
		var sid: String = str(s.get("id", ""))
		var nm: String = str(s.get("name", "武功"))
		if nm.length() > 5:
			nm = nm.substr(0, 4) + "…"
		var job_req: int = int(s.get("job_req", 0))
		var lvl_req: int = int(s.get("level_req", 0))
		var locked_job: bool = GameState.job_tier < job_req
		var locked_lvl: bool = lvl_req > 0 and GameState.level < lvl_req
		var key_lbl: String = "F%d/%d" % [slot_num, slot_num]
		if locked_job:
			var tag: String = "二转" if job_req >= 2 else "一转"
			btn.text = "%s\n[%s]%s" % [key_lbl, tag, str(s.get("name", "武功")).substr(0, 2)]
		elif locked_lvl:
			btn.text = "%s\n[Lv%d]%s" % [key_lbl, lvl_req, str(s.get("name", "武功")).substr(0, 2)]
		elif GameState.skill_cooldowns.has(sid):
			btn.text = "%s\n%.1fs" % [key_lbl, float(GameState.skill_cooldowns[sid])]
		else:
			btn.text = "%s\n%s" % [key_lbl, nm]

	_hotbar_buttons[5].text = "F6/6\n轻功%s" % ("●" if GameState.qinggong_active else "")
	_hotbar_buttons[6].text = "F7/7\n怒气%d%%" % int(GameState.rage)
	_hotbar_buttons[7].text = "F8/8\n金创(%d)" % GameState.hp_potions
	_hotbar_buttons[8].text = "F9/9\n人参(%d)" % GameState.mp_potions
	var unspent: int = GameState.get_unspent_qigong_points()
	_hotbar_buttons[9].text = "F10/K\n气功%s" % ("(+%d)" % unspent if unspent > 0 else "")


func _refresh_target() -> void:
	if _target_panel == null:
		return
	var e: EnemyActor = GameState.current_target as EnemyActor
	if e != null and is_instance_valid(e) and e.is_alive:
		_target_panel.visible = true
		_target_name_lbl.text = "%s  (Lv.%d)  %d / %d" % [e.display_name, e.level, e.hp, e.max_hp]
		_target_hp_bar.max_value = e.max_hp
		_target_hp_bar.value = e.hp
	else:
		_target_panel.visible = false


func _append_log(msg: String, color_hex: String) -> void:
	if _log_box == null:
		return
	_log_box.append_text("[color=%s]%s[/color]\n" % [color_hex, msg])


func close_modal() -> void:
	_current_modal_id = ""
	if _modal_layer != null:
		_modal_layer.visible = false


func is_modal_open() -> bool:
	return _modal_layer != null and _modal_layer.visible


func open_npc_modal(npc_id: String) -> void:
	match npc_id:
		"daojianxiao":
			_open_smith_modal()
		"xuanbo_master":
			_open_master_modal()
		"jinxiangyu":
			_open_inn_modal()
		"weidabao":
			_open_shop_modal()
		_:
			open_character_modal()


func _reset_modal(modal_id: String, title_text: String) -> void:
	_current_modal_id = modal_id
	_modal_title.text = title_text
	for ch: Node in _modal_body.get_children():
		ch.queue_free()
	_modal_layer.visible = true


func _add_modal_label(txt: String, col: Color = Color(0.95, 0.93, 0.85)) -> Label:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", col)
	_modal_body.add_child(lbl)
	return lbl


func open_qigong_modal() -> void:
	if is_modal_open() and _current_modal_id == "qigong":
		close_modal()
		return
	var c: Dictionary = GameState.get_class_data()
	var unspent: int = GameState.get_unspent_qigong_points()
	var spent: int = GameState.get_spent_qigong_points()
	_reset_modal("qigong", "气功修炼 · %s（剩余 %d 点）" % [str(c.get("name", "")), unspent])
	_add_modal_label(
		"称号：%s（%s） · 已用 %d / 总计 %d 气功点（按 K / F10 随时打开，按 C 切换职业）" % [
			GameState.get_job_title(), GameState.get_faction_label(), spent, GameState.get_total_qigong_points()
		],
		Color(1.0, 0.90, 0.52)
	)
	for q: Dictionary in GameState.get_class_qigong():
		var qid: String = str(q.get("id", ""))
		var qname: String = str(q.get("name", ""))
		var max_l: int = int(q.get("max_level", 20))
		var req_j: int = int(q.get("job_req", 0))
		var cur_l: int = GameState.get_qigong_invested(qid)
		var locked: bool = GameState.job_tier < req_j

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_modal_body.add_child(row)

		var info: Label = Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bonus_txt: String = "+%d" % GameState.qigong_bonus_all if GameState.qigong_bonus_all > 0 and cur_l > 0 else ""
		var lock_txt: String = " [二转解锁]" if locked else ""
		info.text = "【%s】 Lv.%d%s/%d%s\n%s" % [qname, cur_l, bonus_txt, max_l, lock_txt, str(q.get("desc", ""))]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_font_size_override("font_size", 12)
		info.add_theme_color_override("font_color", Color(0.62, 0.65, 0.70) if locked else Color(0.90, 0.97, 1.0))
		row.add_child(info)

		var b1: Button = Button.new()
		b1.text = "+1"
		b1.disabled = locked or unspent <= 0 or cur_l >= max_l
		var target_id: String = qid
		b1.pressed.connect(func() -> void:
			if GameState.allocate_qigong(target_id, 1):
				JianghuAudio.play_ui_click()
				_current_modal_id = ""
				open_qigong_modal()
		)
		row.add_child(b1)

		var b5: Button = Button.new()
		b5.text = "+5"
		b5.disabled = locked or unspent <= 0 or cur_l >= max_l
		b5.pressed.connect(func() -> void:
			if GameState.allocate_qigong(target_id, 5):
				JianghuAudio.play_enhance_success()
				_current_modal_id = ""
				open_qigong_modal()
		)
		row.add_child(b5)

	var reset_btn: Button = Button.new()
	reset_btn.text = "洗点重置当前职业气功（返还全部气功点）"
	reset_btn.disabled = spent <= 0
	reset_btn.pressed.connect(func() -> void:
		GameState.reset_class_qigong()
		JianghuAudio.play_ui_click()
		_current_modal_id = ""
		open_qigong_modal()
	)
	_modal_body.add_child(reset_btn)


func _open_smith_modal() -> void:
	var c: Dictionary = GameState.get_class_data()
	var cur_info: Dictionary = GameState.get_enhance_info(GameState.enhance_level)
	var next_info: Dictionary = GameState.get_enhance_info(mini(10, GameState.enhance_level + 1))
	_reset_modal("daojianxiao", "刀剑笑 · 神兵强化铺")
	_add_modal_label("“哈哈！想让兵器发光？给我强化石和银两，包你打出 +6 寒青流光、+8 鎏金紫芒、+10 炽焰龙纹！”", Color(1.0, 0.86, 0.56))
	_add_modal_label("当前兵器：%s +%d（%s）\n当前强化石：%d 颗 · 银两：%d" % [
		str(c.get("weapon_name", "")), GameState.enhance_level, str(cur_info.get("label", "")),
		GameState.enhance_stones, GameState.silver
	])
	if GameState.enhance_level < 10:
		_add_modal_label("下一阶 +%d 消耗：%d 颗强化石 / %d 银两（成功率 %d%%，保底不碎）" % [
			GameState.enhance_level + 1, int(next_info.get("stone_cost", 1)),
			int(next_info.get("gold_cost", 100)), int(float(next_info.get("rate", 0.8)) * 100.0)
		], Color(0.65, 0.94, 1.0))

	var enh_btn: Button = Button.new()
	enh_btn.text = "强化兵器（+%d → +%d）" % [GameState.enhance_level, mini(10, GameState.enhance_level + 1)]
	enh_btn.disabled = GameState.enhance_level >= 10
	enh_btn.pressed.connect(func() -> void:
		var res: Dictionary = GameState.try_enhance_weapon()
		if bool(res.get("ok", false)):
			var ok_flag: bool = bool(res.get("success", false))
			if ok_flag:
				JianghuAudio.play_enhance_success()
			else:
				JianghuAudio.play_enhance_fail()
			quick_enhance_requested.emit(GameState.enhance_level)
		_open_smith_modal()
	)
	_modal_body.add_child(enh_btn)

	_add_modal_label("— 演武试光（直接预览标志性武器流光）—", Color(1.0, 0.90, 0.45))
	var row: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(row)
	for lvl: int in [0, 6, 8, 10]:
		var b: Button = Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = "+%d" % lvl
		var target_lvl: int = lvl
		b.pressed.connect(func() -> void:
			GameState.set_enhance_level_preview(target_lvl)
			quick_enhance_requested.emit(target_lvl)
			JianghuAudio.play_enhance_success()
			_open_smith_modal()
		)
		row.add_child(b)


func _open_master_modal() -> void:
	_reset_modal("xuanbo_master", "泫勃派门主 · 一转 / 正邪二转")
	_add_modal_label(
		"“10级可晋升【一转】解禁 F3 绝技；35级可择【正/邪二转】，解禁 F4/F5 阵营神技与终极气功！”",
		Color(0.86, 0.96, 1.0)
	)
	_add_modal_label(
		"当前等级：Lv.%d   阵营：%s   称号：%s" % [
			GameState.level, GameState.get_faction_label(), GameState.get_job_title()
		]
	)

	var job1_btn: Button = Button.new()
	if GameState.job_tier >= 1:
		job1_btn.text = "✓ 已完成一转"
		job1_btn.disabled = true
	elif GameState.can_advance_job1():
		job1_btn.text = "★ 立即晋升【一转】（解锁 F3 绝技 + 5 气功点）"
	else:
		job1_btn.text = "一转需 Lv.10（当前 Lv.%d）" % GameState.level
		job1_btn.disabled = true
	job1_btn.pressed.connect(func() -> void:
		if GameState.advance_job1():
			job1_requested.emit()
			JianghuAudio.play_level_up()
			_open_master_modal()
	)
	_modal_body.add_child(job1_btn)

	_add_modal_label("— 35 级正邪派二转（解锁 F4/F5 正邪绝技 & 终极气功）—", Color(1.0, 0.86, 0.45))
	var fac_row: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(fac_row)

	var r_btn: Button = Button.new()
	r_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_btn.text = "★ 晋升【正派二转】" if GameState.faction != "righteous" else "✓ 已入正派"
	r_btn.disabled = GameState.level < 35 or GameState.faction == "righteous"
	r_btn.pressed.connect(func() -> void:
		if GameState.advance_job2("righteous"):
			job2_requested.emit("righteous")
			JianghuAudio.play_level_up()
			_open_master_modal()
	)
	fac_row.add_child(r_btn)

	var e_btn: Button = Button.new()
	e_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_btn.text = "★ 晋升【邪派二转】" if GameState.faction != "evil" else "✓ 已入邪派"
	e_btn.disabled = GameState.level < 35 or GameState.faction == "evil"
	e_btn.pressed.connect(func() -> void:
		if GameState.advance_job2("evil"):
			job2_requested.emit("evil")
			JianghuAudio.play_level_up()
			_open_master_modal()
	)
	fac_row.add_child(e_btn)

	_add_modal_label("— 演武试炼（快速体验一转 / 正邪二转与镇派大招）—", Color(0.75, 0.95, 1.0))
	var sim_row: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(sim_row)
	var b_r45: Button = Button.new()
	b_r45.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_r45.text = "直达 Lv.45 正派"
	b_r45.pressed.connect(func() -> void:
		GameState.level = maxi(GameState.level, 45)
		GameState.advance_job2("righteous")
		job2_requested.emit("righteous")
		JianghuAudio.play_level_up()
		_open_master_modal()
	)
	sim_row.add_child(b_r45)

	var b_e45: Button = Button.new()
	b_e45.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_e45.text = "直达 Lv.45 邪派"
	b_e45.pressed.connect(func() -> void:
		GameState.level = maxi(GameState.level, 45)
		GameState.advance_job2("evil")
		job2_requested.emit("evil")
		JianghuAudio.play_level_up()
		_open_master_modal()
	)
	sim_row.add_child(b_e45)


func _open_inn_modal() -> void:
	_reset_modal("jinxiangyu", "金香玉客栈 · 休憩补给")
	_add_modal_label("“打怪累了吧？客栈歇脚免费回满气血内力，金创药和野生人参管够！”", Color(1.0, 0.84, 0.88))
	var rest_btn: Button = Button.new()
	rest_btn.text = "免费歇脚（气血/内力全满）"
	rest_btn.pressed.connect(func() -> void:
		GameState.hp = GameState.max_hp
		GameState.mp = GameState.max_mp
		GameState.stats_changed.emit()
		JianghuAudio.play_potion()
		GameState.add_log("在金香玉客栈小憩片刻，气血内力全满！", "#8effc2")
	)
	_modal_body.add_child(rest_btn)
	var buy_hp: Button = Button.new()
	buy_hp.text = "购买 金创药 ×5（200 银两）"
	buy_hp.pressed.connect(func() -> void:
		if GameState.silver >= 200:
			GameState.silver -= 200
			GameState.hp_potions += 5
			GameState.stats_changed.emit()
			GameState.add_log("购入 金创药 ×5。", "#ffaaaa")
	)
	_modal_body.add_child(buy_hp)
	var buy_mp: Button = Button.new()
	buy_mp.text = "购买 野生人参 ×5（200 银两）"
	buy_mp.pressed.connect(func() -> void:
		if GameState.silver >= 200:
			GameState.silver -= 200
			GameState.mp_potions += 5
			GameState.stats_changed.emit()
			GameState.add_log("购入 野生人参 ×5。", "#8ee6ff")
	)
	_modal_body.add_child(buy_mp)


func _open_shop_modal() -> void:
	_reset_modal("weidabao", "韦大宝 · 门派披风与强化石")
	_add_modal_label("“行走江湖怎能少了一件拉风的门派披风？青锋、白狐、烈焰金龙随你换着穿！”", Color(0.75, 1.0, 0.85))
	for i: int in range(GameState.cloaks_data.size()):
		var cl: Dictionary = GameState.cloaks_data[i]
		var b: Button = Button.new()
		var mark: String = " [已穿戴]" if i == GameState.cloak_index else ""
		b.text = "%s%s（气血+%d 攻+%d）" % [str(cl.get("name", "")), mark, int(cl.get("hp_bonus", 0)), int(cl.get("atk_bonus", 0))]
		var idx: int = i
		b.pressed.connect(func() -> void:
			GameState.set_cloak(idx)
			JianghuAudio.play_ui_click()
			_open_shop_modal()
		)
		_modal_body.add_child(b)
	var buy_stone: Button = Button.new()
	buy_stone.text = "购买 强化石 ×3（300 银两）"
	buy_stone.pressed.connect(func() -> void:
		if GameState.silver >= 300:
			GameState.silver -= 300
			GameState.enhance_stones += 3
			GameState.stats_changed.emit()
			GameState.add_log("购入 强化石 ×3。", "#ffe066")
	)
	_modal_body.add_child(buy_stone)


func open_character_modal() -> void:
	_reset_modal("character", "角色 · 职业切换 & 热替换槽位")
	_add_modal_label("— 一键体验经典五职业（兵器与 3 个招牌武功同步切换）—", Color(1.0, 0.88, 0.45))
	var row: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(row)
	for c: Dictionary in GameState.classes_data:
		var cid: String = str(c.get("id", ""))
		var b: Button = Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = str(c.get("name", ""))
		b.pressed.connect(func() -> void:
			GameState.switch_class(cid)
			JianghuAudio.play_ui_click()
			open_character_modal()
		)
		row.add_child(b)

	_add_modal_label("— 门派披风快速换装 —", Color(0.75, 1.0, 0.85))
	var crow: HBoxContainer = HBoxContainer.new()
	_modal_body.add_child(crow)
	for i: int in range(GameState.cloaks_data.size()):
		var cl: Dictionary = GameState.cloaks_data[i]
		var cb: Button = Button.new()
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.text = str(cl.get("name", "")).substr(0, 4)
		var idx: int = i
		cb.pressed.connect(func() -> void:
			GameState.set_cloak(idx)
			open_character_modal()
		)
		crow.add_child(cb)

	_add_modal_label("— 零代码 .glb 热替换目录 —\n%s" % AssetSlots.get_user_models_display_path(), Color(0.68, 0.90, 1.0))
	for item: Dictionary in AssetSlots.get_slot_status_report():
		_add_modal_label("• %s  [%s]" % [str(item.get("label", "")), str(item.get("status", ""))], Color(0.84, 0.88, 0.90))
