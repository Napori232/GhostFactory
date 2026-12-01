class_name DebugPanel
extends Control
## 开发者 / 测试专用 Debug 调试控制台（快捷键 F1 或 ` 随时开关）。
##
## 分层约定：
##   - 纯 UI 表现与命令分发层，绝不直接改 Sim 规则字段；
##   - 所有作弊 / 刷怪 / 切关 / 预设动作均通过信号交给 Main 调用 Sim 的公开方法；
##   - 可拖动、可一键折叠为角落胶囊，不遮挡右侧共振面板与左侧新手引导卡。

signal Closed
signal ToggleChanged(key: String, enabled: bool)
signal ActionRequested(action: String, payload: Variant)

const ACCENT := Color(0.84, 0.42, 0.98)
const ACCENT_DIM := Color(0.54, 0.24, 0.72)

var _sim: Sim
var _bold: Font
var _mono: Font

var _panel: PanelContainer
var _pill: PanelContainer
var _pill_label: Label
var _header_stats: Label
var _overlay_box: PanelContainer
var _overlay_label: Label
var _telemetry_label: Label

var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _active_tab: String = "cheats"
var _checks: Dictionary = {}
var _speed_buttons: Dictionary = {}

var _collapsed: bool = false
var _show_overlay: bool = true
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _refresh_t: float = 0.0
var _hover_cell: Vector2i = Vector2i(-999, -999)
var _selected_cell: Vector2i = Vector2i(-999, -999)
var _camera_summary: String = ""
var _reset_save_armed: bool = false


func Setup(sim_ref: Sim, bold_font: Font, mono_font: Font) -> void:
	_sim = sim_ref
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	_mono = mono_font if mono_font != null else ThemeFactory.MonoFont()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_build_overlay_chip()
	_build_pill()
	_build_panel()
	_switch_tab("cheats")


func _build_overlay_chip() -> void:
	_overlay_box = PanelContainer.new()
	_overlay_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_box.anchor_left = 0.0
	_overlay_box.anchor_top = 1.0
	_overlay_box.anchor_right = 0.0
	_overlay_box.anchor_bottom = 1.0
	_overlay_box.offset_left = 16.0
	_overlay_box.offset_top = -246.0
	_overlay_box.offset_right = 660.0
	_overlay_box.offset_bottom = -218.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.03, 0.10, 0.90)
	sb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.72)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	_overlay_box.add_theme_stylebox_override("panel", sb)
	add_child(_overlay_box)

	_overlay_label = _mono_lbl("DEBUG OVERLAY", 11, Color(0.95, 0.80, 1.0))
	_overlay_box.add_child(_overlay_label)


func _build_pill() -> void:
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_pill.anchor_left = 1.0
	_pill.anchor_top = 0.0
	_pill.anchor_right = 1.0
	_pill.anchor_bottom = 0.0
	_pill.offset_left = -196.0
	_pill.offset_top = 96.0
	_pill.offset_right = -16.0
	_pill.offset_bottom = 132.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.035, 0.13, 0.96)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.30)
	sb.shadow_size = 8
	_pill.add_theme_stylebox_override("panel", sb)
	_pill.visible = false
	add_child(_pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_pill.add_child(row)
	_pill_label = _mono_lbl("DEBUG · F1", 12, ACCENT.lightened(0.20))
	_pill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pill_label)
	var exp := Button.new()
	exp.text = "展开"
	exp.focus_mode = Control.FOCUS_NONE
	exp.custom_minimum_size = Vector2(46, 22)
	exp.add_theme_font_size_override("font_size", 11)
	exp.pressed.connect(func(): SetCollapsed(false))
	row.add_child(exp)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.anchor_left = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -456.0
	_panel.offset_top = 96.0
	_panel.offset_right = -16.0
	_panel.offset_bottom = 668.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.050, 0.036, 0.082, 0.95)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	sb.border_width_top = 4
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.30)
	sb.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	_panel.add_child(col)

	# 顶部可拖动标题栏
	var head_bar := PanelContainer.new()
	head_bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.16)
	hsb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.45)
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(7)
	hsb.content_margin_left = 8
	hsb.content_margin_right = 6
	hsb.content_margin_top = 4
	hsb.content_margin_bottom = 4
	head_bar.add_theme_stylebox_override("panel", hsb)
	head_bar.gui_input.connect(_on_header_gui_input)
	col.add_child(head_bar)

	var hrow := HBoxContainer.new()
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_theme_constant_override("separation", 6)
	head_bar.add_child(hrow)

	var title := _lbl("⚙ DEBUG 调试台 (F1)", 13, ACCENT.lightened(0.22), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title)

	var fold := Button.new()
	fold.text = "—"
	fold.tooltip_text = "折叠成角落小胶囊"
	fold.focus_mode = Control.FOCUS_NONE
	fold.custom_minimum_size = Vector2(28, 22)
	fold.add_theme_font_size_override("font_size", 11)
	fold.pressed.connect(func(): SetCollapsed(true))
	hrow.add_child(fold)

	var close := Button.new()
	close.text = "×"
	close.tooltip_text = "关闭调试模式 (F1 / `)"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(28, 22)
	close.add_theme_font_size_override("font_size", 12)
	close.pressed.connect(func(): Closed.emit())
	hrow.add_child(close)

	_header_stats = _mono_lbl("FPS 60 · T 0.0s · 预算 0", 11, Color(0.86, 0.80, 0.96))
	col.add_child(_header_stats)

	# 4 个分页按钮
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	col.add_child(tabs)
	for spec in [
		["cheats", "作弊与资源"],
		["combat", "波次与刷怪"],
		["scene", "关卡与教程"],
		["watch", "实时监视"],
	]:
		var tid := String(spec[0])
		var tb := Button.new()
		tb.text = String(spec[1])
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 28)
		tb.add_theme_font_size_override("font_size", 12)
		tb.pressed.connect(func(): _switch_tab(tid))
		tabs.add_child(tb)
		_tab_buttons[tid] = tb

	# 滚动内容区
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)

	var pages_host := VBoxContainer.new()
	pages_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_host.add_theme_constant_override("separation", 6)
	scroll.add_child(pages_host)

	_tab_pages["cheats"] = _build_page_cheats()
	_tab_pages["combat"] = _build_page_combat()
	_tab_pages["scene"] = _build_page_scene()
	_tab_pages["watch"] = _build_page_watch()
	for k in _tab_pages:
		pages_host.add_child(_tab_pages[k])


func _build_page_cheats() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)

	box.add_child(_section_label("规则开关"))
	_add_check(box, "god_mode", "无敌模式（漏怪 / 魅王不判负）")
	_add_check(box, "free_build", "免费建造（不检预算也不扣钱）")
	_add_check(box, "inf_energy", "无限鬼能（机关发力与搬运不耗电）")
	_add_check(box, "build_anywhere", "全图可建（无视领地框、无越界惩罚）")
	var ov_chk := _add_check(box, "overlay", "底部显示实时调试条（坐标 / 场强 / 物理）")
	ov_chk.set_pressed_no_signal(_show_overlay)

	box.add_child(_section_label("快捷资源与工场操作"))
	var g := _grid2()
	box.add_child(g)
	_add_btn(g, "+100 预算", "add_budget", 100)
	_add_btn(g, "+1000 预算", "add_budget", 1000)
	_add_btn(g, "解锁全部图纸", "unlock_all", null)
	_add_btn(g, "补满全部鬼晶", "refill_crystals", null)
	_add_btn(g, "生成满电鬼晶", "spawn_crystal", null)
	_add_btn(g, "触发机器共振", "trigger_resonance", null)
	_add_btn(g, "扩地 +1 圈", "expand_territory", 1)
	_add_btn(g, "扩满全图领地", "expand_territory", 12)
	_add_btn(g, "手记全破译", "unlock_codex_all", null)
	_add_btn(g, "重置手记发现", "reset_codex", null)
	return box


func _build_page_combat() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)

	box.add_child(_section_label("模拟时间流速"))
	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 4)
	box.add_child(spd_row)
	for mult in [0.25, 0.5, 1.0, 2.0, 4.0, 8.0]:
		var m := float(mult)
		var b := Button.new()
		b.text = _fmt_speed(m) + "×"
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 28)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func(): ActionRequested.emit("set_speed", m))
		spd_row.add_child(b)
		_speed_buttons[m] = b

	var step_row := _grid2()
	box.add_child(step_row)
	_add_btn(step_row, "暂停 / 继续", "toggle_pause", null)
	_add_btn(step_row, "单步 +1 Tick (0.05s)", "step_tick", null)

	box.add_child(_section_label("波次与胜负控制"))
	var wg := _grid2()
	box.add_child(wg)
	_add_btn(wg, "跳过准备 / 立即开波", "skip_prep", null)
	_add_btn(wg, "切换锁定试机", "toggle_prep_hold", null)
	_add_btn(wg, "清光场上所有魅", "clear_enemies", null)
	_add_btn(wg, "跳过本波（领奖励）", "skip_wave", null)
	_add_btn(wg, "漏怪计数归零", "reset_breaches", null)
	_add_btn(wg, "进入无尽守夜", "enter_endless", null)
	_add_btn(wg, "立即通关 (Win)", "force_win", null, Palette.ACCENT)
	_add_btn(wg, "立即判负 (Fail)", "force_fail", null, Palette.DANGER)

	box.add_child(_section_label("精准刷怪测试"))
	var eg := _grid2()
	box.add_child(eg)
	_add_btn(eg, "刷普通魅（西侧）", "spawn_enemy", "normal")
	_add_btn(eg, "刷疾魅（高速）", "spawn_enemy", "fast")
	_add_btn(eg, "刷甲魅（0.4 重甲）", "spawn_enemy", "armored")
	_add_btn(eg, "刷魅王（Boss）", "spawn_enemy", "boss", Palette.WARN)
	_add_btn(eg, "四向各刷 1 只魅", "spawn_enemy", "quad")
	_add_btn(eg, "刷木桩魅（原地不动）", "spawn_enemy", "dummy")
	return box


func _build_page_scene() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)

	box.add_child(_section_label("秒切夜幕关卡（保持 Debug 开启）"))
	var lg := _grid2()
	box.add_child(lg)
	for lid in GameData.LevelIds():
		var sid := String(lid)
		var ldef := GameData.Level(sid)
		var lname := String(ldef.get("name", sid))
		_add_btn(lg, "%s · %s" % [sid, lname.split("·")[0].strip_edges()], "load_level", sid)

	box.add_child(_section_label("快速切换夜规约束"))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 4)
	box.add_child(mrow)
	for m in [["", "标准"], ["tight", "紧箍"], ["solo", "孤军"], ["rush", "催命"]]:
		var mid := String(m[0])
		var mb := Button.new()
		mb.text = String(m[1])
		mb.focus_mode = Control.FOCUS_NONE
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 28)
		mb.add_theme_font_size_override("font_size", 11)
		mb.pressed.connect(func(): ActionRequested.emit("load_modifier", mid))
		mrow.add_child(mb)

	box.add_child(_section_label("Z 轴楼层与美术管线"))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 4)
	box.add_child(lrow)
	for li in 3:
		var lb := Button.new()
		lb.text = "L%d" % li
		lb.focus_mode = Control.FOCUS_NONE
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.custom_minimum_size = Vector2(0, 28)
		lb.add_theme_font_size_override("font_size", 11)
		var lval := li
		lb.pressed.connect(func(): ActionRequested.emit("set_layer", lval))
		lrow.add_child(lb)
	var slb := Button.new()
	slb.text = "层切(Z)"
	slb.focus_mode = Control.FOCUS_NONE
	slb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slb.custom_minimum_size = Vector2(0, 28)
	slb.add_theme_font_size_override("font_size", 11)
	slb.pressed.connect(func(): ActionRequested.emit("toggle_slice", null))
	lrow.add_child(slb)
	_add_btn(box, "✦ 美术资产接入自检（打印报告并刷新缓存）", "art_audit", null, Palette.ACCENT)

	box.add_child(_section_label("一键测试预设"))
	var pg := _grid2()
	box.add_child(pg)
	_add_btn(pg, "搭「双鬼清场+搬运」示范", "preset_duo", null, Palette.ACCENT)
	_add_btn(pg, "第三夜：搭庞然大物", "preset_behemoth", null, Palette.WARN)
	_add_btn(pg, "清空全场建筑", "clear_board", null, Palette.DANGER)
	_add_btn(pg, "回溯本波快照", "restore_snapshot", null)
	_add_btn(pg, "重开本夜", "restart_level", null)
	_add_btn(pg, "返回主页", "return_title", null)

	box.add_child(_section_label("新手教程与存档测试"))
	var tg := _grid2()
	box.add_child(tg)
	_add_btn(tg, "启动 / 重播新手教程", "start_tutorial", null, Palette.WARN)
	_add_btn(tg, "重置 tutorial_done", "reset_tutorial_flag", null)

	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 3)
	box.add_child(jrow)
	jrow.add_child(_lbl("跳步:", 11, Palette.MUTED))
	for i in TutorialGuide.STEP_COUNT:
		var jb := Button.new()
		jb.text = str(i + 1)
		jb.focus_mode = Control.FOCUS_NONE
		jb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jb.custom_minimum_size = Vector2(0, 24)
		jb.add_theme_font_size_override("font_size", 11)
		var step_idx := i
		jb.pressed.connect(func(): ActionRequested.emit("jump_tutorial", step_idx))
		jrow.add_child(jb)

	var wipe := Button.new()
	wipe.text = "重置全部元存档（连点两次确认）"
	wipe.focus_mode = Control.FOCUS_NONE
	wipe.custom_minimum_size = Vector2(0, 28)
	wipe.add_theme_font_size_override("font_size", 11)
	wipe.add_theme_color_override("font_color", Palette.DANGER)
	wipe.pressed.connect(func():
		if not _reset_save_armed:
			_reset_save_armed = true
			wipe.text = "再次点击确认清空全部存档！"
		else:
			_reset_save_armed = false
			wipe.text = "重置全部元存档（连点两次确认）"
			ActionRequested.emit("reset_save", null)
	)
	box.add_child(wipe)
	return box


func _build_page_watch() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)

	var copy_btn := Button.new()
	copy_btn.text = "复制当前诊断快照到剪贴板"
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.custom_minimum_size = Vector2(0, 28)
	copy_btn.add_theme_font_size_override("font_size", 11)
	copy_btn.pressed.connect(func():
		if _telemetry_label != null and DisplayServer.get_name() != "headless":
			DisplayServer.clipboard_set(_telemetry_label.text)
			ActionRequested.emit("toast", "已复制调试诊断信息到剪贴板")
	)
	box.add_child(copy_btn)

	var wrap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.018, 0.04, 0.92)
	sb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	wrap.add_theme_stylebox_override("panel", sb)
	box.add_child(wrap)

	_telemetry_label = _mono_lbl("等待同步…", 11, Color(0.86, 0.92, 0.98))
	_telemetry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wrap.add_child(_telemetry_label)
	return box


func SetOpen(on: bool) -> void:
	visible = on
	_reset_save_armed = false
	if on:
		_panel.visible = not _collapsed
		_pill.visible = _collapsed
		_overlay_box.visible = _show_overlay
		SyncFlags()
		if not _collapsed:
			UiMotion.PopIn(_panel, 0.18, 0.95, 6.0)


func IsOpen() -> bool:
	return visible


func SetCollapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if not visible:
		return
	_panel.visible = not _collapsed
	_pill.visible = _collapsed


func SetOverlayEnabled(on: bool) -> void:
	_show_overlay = on
	if _overlay_box != null:
		_overlay_box.visible = visible and _show_overlay
	var chk: CheckButton = _checks.get("overlay")
	if chk != null:
		chk.set_pressed_no_signal(on)


func SetSpeedHighlight(mult: float) -> void:
	for m in _speed_buttons:
		var btn: Button = _speed_buttons[m]
		var active := absf(float(m) - mult) < 0.05
		btn.add_theme_color_override("font_color", ACCENT.lightened(0.25) if active else Palette.TEXT)


func SyncFlags() -> void:
	if _sim == null:
		return
	var map := {
		"god_mode": _sim.debug_god_mode,
		"free_build": _sim.debug_free_build,
		"inf_energy": _sim.debug_infinite_energy,
		"build_anywhere": _sim.debug_build_anywhere,
		"overlay": _show_overlay,
	}
	for k in map:
		var chk: CheckButton = _checks.get(k)
		if chk != null:
			chk.set_pressed_no_signal(bool(map[k]))


func UpdateContext(hover_cell: Vector2i, selected_cell: Vector2i, cam_summary: String) -> void:
	_hover_cell = hover_cell
	_selected_cell = selected_cell
	_camera_summary = cam_summary


func Tick(dt: float, speed_mult: float) -> void:
	if not visible or _sim == null:
		return
	_refresh_t -= dt
	if _refresh_t > 0.0:
		return
	_refresh_t = 0.10
	var t := _sim.DebugTelemetry()
	var fps := Engine.get_frames_per_second()
	var flags_str := ""
	if bool(t["god_mode"]):
		flags_str += " [GOD]"
	if bool(t["free_build"]):
		flags_str += " [FREE]"
	if bool(t["inf_energy"]):
		flags_str += " [INF-E]"
	if bool(t["build_anywhere"]):
		flags_str += " [ANY]"

	_header_stats.text = "FPS %d · %.1fs (%s×) · 鬼%d 机%d 架%d 晶%d 魅%d%s" % [
		fps, float(t["time"]), _fmt_speed(speed_mult),
		int(t["ghosts"]), int(t["mechanisms"]), int(t.get("decks", 0)), int(t["crystals"]), int(t["enemies"]),
		flags_str,
	]
	_pill_label.text = "DBG · %dFPS%s" % [fps, flags_str]

	if _show_overlay and _overlay_box.visible:
		var htxt := "无"
		if _hover_cell.x >= 0 and _sim.grid.InField(_hover_cell):
			var pr := _sim.ProbeCell(_hover_cell)
			var ent := _sim.CellEntity(_hover_cell)
			var ename := ("%s#%d" % [String(ent.get("kind", "")), int(ent.get("id", -1))]) if not ent.is_empty() else "空"
			htxt = "(%d,%d) 场%.2f[%s] %s" % [_hover_cell.x, _hover_cell.y, float(pr.get("envelope", 0.0)), String(pr.get("zone", "")), ename]
		_overlay_label.text = "[DEBUG] 悬停:%s | 峰:%.2f 共振:%d%% | 波:%d/%d %s%s" % [
			htxt, float(t["field_peak"]), int(round(float(t["resonance_charge"]) * 100.0)),
			int(t["wave_idx"]) + 1, int(t["wave_total"]), String(t["wave_state"]), flags_str,
		]

	if _active_tab == "watch" and _telemetry_label != null:
		_telemetry_label.text = _format_telemetry(t, fps, speed_mult)


func _format_telemetry(t: Dictionary, fps: int, speed_mult: float) -> String:
	var lines: Array = []
	lines.append("=== SIM & WORLD ===")
	lines.append("Level: %s  Mod: %s  State: %s" % [
		String(_sim.level.get("id", "?")),
		String(_sim.level.get("active_modifier", {}).get("id", "standard")),
		String(t["run_state"]),
	])
	lines.append("Time: %.2fs  Speed: %s×  FPS: %d  Paused: %s" % [
		float(t["time"]), _fmt_speed(speed_mult), fps, str(t["paused"]),
	])
	lines.append("Wave: %d/%d  State: %s  CD: %.1fs  Endless: %s" % [
		int(t["wave_idx"]) + 1, int(t["wave_total"]), String(t["wave_state"]),
		float(t["wave_cd"]), str(t["endless"]),
	])
	lines.append("Budget: %d  Breaches: %d/%d  Outlaws: %d" % [
		int(t["budget"]), int(t["breaches"]), int(t["max_breaches"]), int(t["outlaws"]),
	])
	lines.append("Entities: G=%d(立正%d) M=%d(发力%d) D=%d C=%d B=%d S=%d E=%d" % [
		int(t["ghosts"]), int(t["standing"]), int(t["mechanisms"]), int(t["pushing"]),
		int(t.get("decks", 0)), int(t["crystals"]), int(t["belts"]), int(t["swappers"]), int(t["enemies"]),
	])
	lines.append("Field Peak: %.3f (Dmg %.2f / Clr %.2f)  Resonance: %.0f%%" % [
		float(t["field_peak"]), _sim.DamageLine(), _sim.ClearLine(), float(t["resonance_charge"]) * 100.0,
	])
	if not _camera_summary.is_empty():
		lines.append("Camera: " + _camera_summary)
	lines.append("")
	lines.append("=== HOVER & SELECTION ===")
	if _hover_cell.x >= 0 and _sim.grid.InField(_hover_cell):
		var w := _sim.grid.CellToWorld(_hover_cell)
		var pr := _sim.ProbeCell(_hover_cell)
		lines.append("Hover: (%d,%d) world=(%.2f, %.2f) env=%.3f [%s] build=%s" % [
			_hover_cell.x, _hover_cell.y, w.x, w.y,
			float(pr.get("envelope", 0.0)), String(pr.get("zone", "")),
			str(_sim.grid.InBuildArea(_hover_cell)),
		])
	else:
		lines.append("Hover: (out of field)")
	var inspect_cell := _selected_cell if (_selected_cell.x >= 0 and _sim.grid.InField(_selected_cell)) else _hover_cell
	if inspect_cell.x >= 0 and _sim.grid.InField(inspect_cell):
		var ent := _sim.CellEntity(inspect_cell)
		if not ent.is_empty():
			lines.append(_format_entity_detail(ent, inspect_cell))
	lines.append("")
	lines.append("=== STATS ===")
	lines.append("Pulses: %d  Killed: %d (Clear: %d)  Strikes: %d" % [
		int(_sim.stats.get("pulses", 0)), int(_sim.stats.get("killed", 0)),
		int(_sim.stats.get("cleared_killed", 0)), int(_sim.stats.get("strikes", 0)),
	])
	lines.append("Swaps: hand=%d arm=%d belt=%d  Energy: +%.1f / -%.1f" % [
		int(_sim.stats.get("auto_swaps", 0)), int(_sim.stats.get("loader_swaps", 0)),
		int(_sim.stats.get("belt_transfers", 0)),
		float(_sim.stats.get("energy_charged", 0.0)), float(_sim.stats.get("energy_spent", 0.0)),
	])
	return "\n".join(lines)


func _format_entity_detail(ent: Dictionary, cell: Vector2i) -> String:
	var kind := String(ent.get("kind", ""))
	var eid := int(ent.get("id", -1))
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = _sim.ghosts.get(eid)
			if g != null:
				return "Ghost#%d %s(%s) @(%d,%d) f=%d\n  ang=%.3f vel=%.3f stand=%s phase=%.2f\n  contacts=%d load=%d eff=(T=%.2f A=%.2f R=%.1f)" % [
					g.id, g.type_id, g.kind, cell.x, cell.y, g.facing,
					g.angle, g.angular_velocity, str(g.standing), g.phase,
					g.last_contacts, g.support_load, g.EffPeriod(), g.EffAmplitude(), g.EffRange(),
				]
		Sim.KIND_MECH:
			var m: SimMechanism = _sim.mechanisms.get(eid)
			if m != null:
				return "Mech#%d %s(%s) @(%d,%d) f=%d\n  pushing=%s crystal=#%d timer=%.2f/%.2f" % [
					m.id, m.type_id, m.effect, cell.x, cell.y, m.facing,
					str(m.pushing), m.crystal_id, m.push_timer, m.push_period,
				]
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = _sim.crystals.get(eid)
			if c != null:
				return "Crystal#%d %s @(%d,%d) charge=%.2f/%.2f slot=#%d belt=#%d" % [
					c.id, c.type_id, cell.x, cell.y, c.charge, c.capacity, c.slotted_in, c.ride_belt,
				]
		Sim.KIND_SWAPPER:
			var s: SimSwapper = _sim.swappers.get(eid)
			if s != null:
				return "Swapper#%d %s(%s) @(%d,%d) f=%d timer=%.2f/%.2f" % [
					s.id, s.type_id, s.source, cell.x, cell.y, s.facing, s.timer, s.swap_period,
				]
		Sim.KIND_BELT:
			var b: SimBelt = _sim.belts.get(eid)
			if b != null:
				return "Belt#%d %s @(%d,%d) f=%d items=%s timer=%.2f" % [
					b.id, b.type_id, cell.x, cell.y, b.facing, str(b.items), b.move_timer,
				]
	return "%s#%d @(%d,%d)" % [kind, eid, cell.x, cell.y]


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for tid in _tab_pages:
		(_tab_pages[tid] as Control).visible = (String(tid) == tab_id)
	for tid in _tab_buttons:
		var btn: Button = _tab_buttons[tid]
		var on := String(tid) == tab_id
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28) if on else Color(0.06, 0.05, 0.10, 0.90)
		sb.border_color = ACCENT if on else Color(0.28, 0.20, 0.38, 0.65)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_color_override("font_color", Color.WHITE if on else Palette.MUTED)


func _on_header_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_offset = event.global_position - _panel.position
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var vp := get_viewport_rect().size
		var np: Vector2 = event.global_position - _drag_offset
		np.x = clampf(np.x, 8.0, maxf(8.0, vp.x - _panel.size.x - 8.0))
		np.y = clampf(np.y, 8.0, maxf(8.0, vp.y - _panel.size.y - 8.0))
		_panel.anchor_left = 0.0
		_panel.anchor_top = 0.0
		_panel.anchor_right = 0.0
		_panel.anchor_bottom = 0.0
		_panel.offset_left = np.x
		_panel.offset_top = np.y
		_panel.offset_right = np.x + _panel.size.x
		_panel.offset_bottom = np.y + _panel.size.y


func _add_check(parent: Node, key: String, text: String) -> CheckButton:
	var chk := CheckButton.new()
	chk.text = text
	chk.focus_mode = Control.FOCUS_NONE
	chk.add_theme_font_size_override("font_size", 12)
	chk.toggled.connect(func(on: bool):
		if key == "overlay":
			SetOverlayEnabled(on)
		ToggleChanged.emit(key, on)
	)
	parent.add_child(chk)
	_checks[key] = chk
	return chk


func _add_btn(parent: Node, text: String, action: String, payload: Variant, col: Color = Palette.TEXT) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 29)
	b.add_theme_font_size_override("font_size", 11)
	if col != Palette.TEXT:
		b.add_theme_color_override("font_color", col)
	b.pressed.connect(func(): ActionRequested.emit(action, payload))
	parent.add_child(b)
	return b


func _grid2() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 5)
	return g


func _section_label(text: String) -> Label:
	return _lbl("▸ " + text, 11, ACCENT.lightened(0.18), true)


func _lbl(text: String, sz: int, col: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", _bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _mono_lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", _mono)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _fmt_speed(m: float) -> String:
	if absf(m - round(m)) < 0.01:
		return str(int(round(m)))
	var s := "%.2f" % m
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	return s
