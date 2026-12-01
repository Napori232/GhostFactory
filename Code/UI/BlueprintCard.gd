class_name BlueprintCard
extends PanelContainer
## 底部图纸卡片：带独立徽章框的程序化矢量剪影、等宽造价胶囊、渐进式规则解析（○ ○ → ● ○ → ✦ ✦），
## 以及接入 UiMotion 的悬停抬升、点击回弹与升阶扫光动效。
##
## 点击直接发出 CardClicked(kind, type_id)，彻底杜绝 ButtonGroup 切换串台导致选空的问题。

signal CardClicked(kind: String, type_id: String)

var kind: String = ""
var type_id: String = ""
var hotkey: String = ""

var _selected: bool = false
var _hovered: bool = false
var _disabled: bool = false
var _intel_stage: int = -1   # -1 表示尚未完成首次同步；后续 0→1 / 1→2 升级时自动触发扫光
var _accent: Color = Palette.GHOST

var _bold: Font
var _mono: Font
var _key_pill: Label
var _glyph_frame: PanelContainer
var _glyph: _CardGlyph
var _icon_rect: TextureRect
var _name_label: Label
var _cost_pill: PanelContainer
var _cost_label: Label
var _line1: Label
var _line2: Label
var _status_label: Label
var _pips_label: Label


func Setup(k: String, tid: String, hk: String, bold_font: Font) -> void:
	kind = k
	type_id = tid
	hotkey = hk
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	_mono = ThemeFactory.MonoFont()
	_accent = _category_color(k)
	custom_minimum_size = Vector2(150, 108)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	add_child(col)

	# 顶行：快捷键帽 + 徽章框剪影 + 名称 + 等宽造价胶囊
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 5)
	col.add_child(head)

	_key_pill = Label.new()
	_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_pill.text = hk.to_upper() if not hk.is_empty() else ""
	_key_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_key_pill.custom_minimum_size = Vector2(18, 18)
	_key_pill.add_theme_font_size_override("font_size", 10)
	_key_pill.add_theme_font_override("font", _mono)
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.06, 0.12, 0.18, 0.94)
	ksb.border_color = Color(0.24, 0.44, 0.56, 0.80)
	ksb.set_border_width_all(1)
	ksb.set_corner_radius_all(4)
	_key_pill.add_theme_stylebox_override("normal", ksb)
	_key_pill.add_theme_color_override("font_color", Palette.ACCENT)
	_key_pill.visible = not hk.is_empty()
	head.add_child(_key_pill)

	_glyph_frame = PanelContainer.new()
	_glyph_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_frame.custom_minimum_size = Vector2(22, 22)
	_glyph_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_glyph_frame)
	var custom_icon := ArtRegistry.LoadIcon(k, tid)
	if custom_icon != null:
		_icon_rect = TextureRect.new()
		_icon_rect.texture = custom_icon
		_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon_rect.custom_minimum_size = Vector2(18, 18)
		_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glyph_frame.add_child(_icon_rect)
	else:
		_glyph = _CardGlyph.new()
		_glyph.Configure(k, tid, _accent)
		_glyph_frame.add_child(_glyph)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.add_theme_font_size_override("font_size", 12)
	_name_label.add_theme_font_override("font", _bold)
	_name_label.add_theme_color_override("font_color", Palette.TEXT)
	head.add_child(_name_label)

	_cost_pill = PanelContainer.new()
	_cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.035, 0.075, 0.105, 0.92)
	csb.border_color = Color(0.18, 0.36, 0.44, 0.65)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(5)
	csb.content_margin_left = 5
	csb.content_margin_right = 5
	csb.content_margin_top = 1
	csb.content_margin_bottom = 1
	_cost_pill.add_theme_stylebox_override("panel", csb)
	head.add_child(_cost_pill)

	_cost_label = Label.new()
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_label.add_theme_font_size_override("font_size", 11)
	_cost_label.add_theme_font_override("font", _mono)
	_cost_label.add_theme_color_override("font_color", Palette.ACCENT)
	_cost_pill.add_child(_cost_label)

	# 细分隔线
	var sep := ColorRect.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sep.color = Color(0.24, 0.40, 0.50, 0.36)
	sep.custom_minimum_size = Vector2(0, 1)
	col.add_child(sep)

	# 渐进情报第 1 行（基本物理特征 / 核心能力）
	_line1 = Label.new()
	_line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line1.max_lines_visible = 2
	_line1.add_theme_font_size_override("font_size", 11)
	_line1.add_theme_color_override("font_color", Palette.TEXT)
	col.add_child(_line1)

	# 渐进情报第 2 行（解析进度 / 规则结论）
	_line2 = Label.new()
	_line2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line2.max_lines_visible = 1
	_line2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line2.add_theme_font_size_override("font_size", 10)
	_line2.add_theme_color_override("font_color", Palette.MUTED)
	col.add_child(_line2)

	var sp := Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)

	# 底行：类别/状态徽记 + 解析进度点（○ ○ → ● ○ → ✦ ✦）
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 4)
	col.add_child(foot)

	_status_label = Label.new()
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 10)
	foot.add_child(_status_label)

	_pips_label = Label.new()
	_pips_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips_label.add_theme_font_size_override("font_size", 10)
	_pips_label.add_theme_font_override("font", _bold)
	foot.add_child(_pips_label)

	mouse_entered.connect(func():
		_hovered = true
		_refresh_style()
		if not _disabled:
			UiMotion.HoverLift(self, true, 1.045, 1.09, 0.13)
	)
	mouse_exited.connect(func():
		_hovered = false
		_refresh_style()
		UiMotion.HoverLift(self, false, 1.0, 1.0, 0.15)
	)
	_refresh_style()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _disabled:
			UiMotion.PressPunch(self, 0.94, 1.04, 0.17)
			CardClicked.emit(kind, type_id)
		else:
			UiMotion.Shake(self, 3.5, 0.18)


func SetSelected(on: bool) -> void:
	if _selected == on:
		return
	_selected = on
	_refresh_style()
	if on:
		UiMotion.PressPunch(self, 0.96, 1.04, 0.16)


func IsSelected() -> bool:
	return _selected


## 实时同步卡片上的造价、解锁态、预算可买态与渐进规则解析阶段；升阶时自动播扫光动效。
func SyncState(def: Dictionary, cost: int, unlocked: bool, can_afford: bool, lock_wave: int, intel_stage: int) -> void:
	var prev_stage := _intel_stage
	_disabled = not unlocked or not can_afford
	_intel_stage = intel_stage
	_cost_label.text = "%d" % cost
	_cost_label.add_theme_color_override("font_color", Palette.ACCENT if (unlocked and can_afford) else Palette.DANGER.lightened(0.15))

	var base_name := String(def.get("name", type_id))
	if kind == "ghost":
		match intel_stage:
			0:
				_accent = Palette.WARN
				_name_label.text = "未知鬼 · ？？？"
				_name_label.add_theme_color_override("font_color", Palette.WARN)
				_line1.text = "初观：%s" % Codex.GhostPeek(type_id)
				_line1.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78))
				_line2.text = "规律：贴近观察或试机解析"
				_line2.add_theme_color_override("font_color", Palette.WARN.darkened(0.15))
				_status_label.text = "待探索" if unlocked else ("第%d波解锁" % lock_wave)
				_status_label.add_theme_color_override("font_color", Palette.WARN)
				_pips_label.text = "○ ○"
				_pips_label.add_theme_color_override("font_color", Palette.WARN)
			1:
				_accent = Color(0.95, 0.82, 0.42)
				_name_label.text = base_name
				_name_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.74))
				_line1.text = "初析：%s" % Codex.GhostClueShort(type_id)
				_line1.add_theme_color_override("font_color", Palette.TEXT)
				_line2.text = "终阶：亲手触发一次破译"
				_line2.add_theme_color_override("font_color", Palette.WARN)
				_status_label.text = "解析中 1/2" if unlocked else ("第%d波解锁" % lock_wave)
				_status_label.add_theme_color_override("font_color", Palette.WARN)
				_pips_label.text = "● ○"
				_pips_label.add_theme_color_override("font_color", Palette.WARN)
			_:
				_accent = Palette.GHOST
				_name_label.text = base_name
				_name_label.add_theme_color_override("font_color", Palette.TEXT)
				_line1.text = Codex.GhostParsedLine(type_id)
				_line1.add_theme_color_override("font_color", Palette.ACCENT.lightened(0.18))
				_line2.text = String(def.get("role", ""))
				_line2.add_theme_color_override("font_color", Palette.MUTED)
				_status_label.text = "已破译" if unlocked else ("第%d波解锁" % lock_wave)
				_status_label.add_theme_color_override("font_color", Palette.ACCENT if unlocked else Palette.MUTED)
				_pips_label.text = "✦ ✦"
				_pips_label.add_theme_color_override("font_color", Palette.ACCENT)
		# 探索阶段实时升级（0→1 琥珀扫光，1→2 翡翠金辉扫光 + 弹跳）
		if prev_stage >= 0 and intel_stage > prev_stage:
			var sweep_col := Color(1.0, 0.82, 0.36, 0.46) if intel_stage == 1 else Color(0.45, 0.98, 0.88, 0.56)
			UiMotion.ShimmerSweep(self, sweep_col, 0.58)
			UiMotion.PressPunch(self, 0.96, 1.06, 0.22)
	else:
		_accent = _category_color(kind)
		_name_label.text = base_name
		_name_label.add_theme_color_override("font_color", Palette.TEXT if not _disabled else Palette.MUTED)
		var info := _tool_lines(kind, def)
		_line1.text = String(info[0])
		_line1.add_theme_color_override("font_color", Color(0.84, 0.90, 0.94))
		_line2.text = String(info[1])
		_line2.add_theme_color_override("font_color", Palette.MUTED)
		if not unlocked and lock_wave > 0:
			_status_label.text = "第%d波解锁" % lock_wave
			_status_label.add_theme_color_override("font_color", Palette.WARN)
		else:
			_status_label.text = _category_tag(kind)
			_status_label.add_theme_color_override("font_color", _accent)
		_pips_label.text = ""

	if _glyph != null:
		_glyph.SetColor(_accent if not _disabled else _accent.darkened(0.55))
	if _icon_rect != null:
		_icon_rect.modulate = Color.WHITE if not _disabled else Color(0.55, 0.58, 0.62, 0.72)
	_refresh_style()


func _refresh_style() -> void:
	var sb := StyleBoxFlat.new()
	if _selected:
		sb.bg_color = Color(0.068, 0.195, 0.215, 0.98)
		sb.border_color = Palette.ACCENT
		sb.set_border_width_all(2)
		sb.border_width_top = 4
		sb.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.30)
		sb.shadow_size = 9
	elif _disabled:
		sb.bg_color = Color(0.032, 0.046, 0.064, 0.78)
		sb.border_color = _accent.darkened(0.68)
		sb.set_border_width_all(1)
		sb.border_width_top = 3
	elif _hovered:
		sb.bg_color = Color(0.075, 0.128, 0.178, 0.97)
		sb.border_color = _accent.lightened(0.24)
		sb.set_border_width_all(1)
		sb.border_width_top = 4
		sb.shadow_color = Color(_accent.r, _accent.g, _accent.b, 0.22)
		sb.shadow_size = 8
	else:
		sb.bg_color = Color(0.042, 0.068, 0.100, 0.94)
		sb.border_color = _accent.darkened(0.30)
		sb.set_border_width_all(1)
		sb.border_width_top = 3
		sb.shadow_color = Color(0, 0, 0, 0.28)
		sb.shadow_size = 4
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	add_theme_stylebox_override("panel", sb)

	if _glyph_frame != null:
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = Color(0.025, 0.045, 0.068, 0.95)
		gsb.border_color = (_accent.darkened(0.25) if not _disabled else _accent.darkened(0.7))
		gsb.set_border_width_all(1)
		gsb.set_corner_radius_all(5)
		gsb.set_content_margin_all(2)
		_glyph_frame.add_theme_stylebox_override("panel", gsb)


static func _category_color(k: String) -> Color:
	match k:
		"ghost":
			return Palette.GHOST
		"mechanism":
			return Palette.MECH
		"deck":
			return Color(0.40, 0.72, 0.86)
		"belt", "swapper":
			return Color(0.42, 0.78, 0.88)
		"crystal":
			return Palette.CRYSTAL
	return Palette.ACCENT


static func _category_tag(k: String) -> String:
	match k:
		"mechanism":
			return "动力机关"
		"deck":
			return "立体机架"
		"belt":
			return "传送轨道"
		"swapper":
			return "自动物流"
		"crystal":
			return "鬼能容器"
	return "蓝图"


static func _tool_lines(k: String, def: Dictionary) -> Array:
	match k:
		"mechanism":
			var eff := String(def.get("effect", "push"))
			match eff:
				"push":
					return ["顶推 %.1f 格 · 耗 %.0f/次" % [float(def.get("reach", 1.2)), float(def.get("energy_per_push", 1.0))], "对准鬼脚扶正 / 推背击倒"]
				"crank":
					return ["长臂 %.1f 格 · 一杆双顶" % float(def.get("reach", 2.2)), "同时撑起相邻两只鬼"]
				"lift":
					return ["垂直顶升 · 耗 %.0f/次" % float(def.get("energy_per_push", 1.0)), "穿过上方机架直顶上层鬼"]
				"tune":
					return ["半径 %.1f · 改频 %.1fs" % [float(def.get("effect_radius", 2.5)), float(def.get("target_period", 2.0))], "统一异频鬼节拍以叠波"]
				"amp":
					return ["半径 %.1f · 振幅 ×%.2f" % [float(def.get("effect_radius", 2.5)), float(def.get("amp_mult", 1.35))], "放大周围鬼脉冲强度"]
				"reach":
					return ["半径 %.1f · 射程 +%.1f" % [float(def.get("effect_radius", 2.5)), float(def.get("range_bonus", 2.5))], "延伸周围鬼的覆盖范围"]
			return [String(def.get("role", "")), "插鬼晶后运转"]
		"deck":
			return ["承重钢架 · 叠建二/三层", "不占底层 · 可下藏顶升机/带子"]
		"belt":
			if int(def.get("vertical", 0)) > 0:
				return ["垂直升降 · %.1f 格/秒" % float(def.get("speed", 1.2)), "把鬼晶从本层直接送上高一层"]
			return ["速度 %.1f 格/秒 · 容 %d" % [float(def.get("speed", 1.2)), int(def.get("capacity", 2))], "俯视按住连铺 · 高空悬边下落"]
		"swapper":
			var src := String(def.get("source", "ground"))
			if src == "belt":
				return ["青箭取晶 · 抽 %.0f 单位" % float(def.get("drain", 1.0)), "带面→机关→背后吐空晶"]
			return ["半径 %.1f · 抽 %.0f 单位" % [float(def.get("service_radius", 2.6)), float(def.get("drain", 1.0))], "自动把满晶换进附近机关"]
		"crystal":
			return ["容量 %.0f 单位鬼能" % float(def.get("capacity", 5.0)), "靠立正鬼充能 · 拖入槽供电"]
	return [String(def.get("role", "")), ""]


## 程序化微型 2D 矢量剪影图标（零外部图片依赖，一眼分辨每台怪机器构型）。
class _CardGlyph:
	extends Control
	var _kind: String = ""
	var _tid: String = ""
	var _col: Color = Palette.GHOST

	func Configure(k: String, tid: String, col: Color) -> void:
		_kind = k
		_tid = tid
		_col = col
		custom_minimum_size = Vector2(18, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func SetColor(col: Color) -> void:
		if _col != col:
			_col = col
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(9.0, 9.0)
		match _kind:
			"ghost":
				match _tid:
					"relay":
						draw_arc(c, 6.8, 0.0, TAU, 18, _col, 1.6, true)
						draw_arc(c, 3.5, 0.0, TAU, 14, _col.lightened(0.25), 1.4, true)
						draw_circle(c, 1.5, _col)
					"hammer":
						draw_line(Vector2(5, 16), Vector2(12, 5), _col, 2.2, true)
						draw_rect(Rect2(8.5, 2.0, 7.5, 4.8), _col.lightened(0.2), true)
					"pendulum":
						draw_line(Vector2(9, 2), Vector2(13, 12), _col, 1.8, true)
						draw_circle(Vector2(13, 13.5), 3.4, _col.lightened(0.15))
						draw_arc(Vector2(9, 2), 11.5, 0.9, 2.2, 10, Color(_col.r, _col.g, _col.b, 0.45), 1.2, true)
					"anchor":
						draw_rect(Rect2(6.5, 4.0, 5.0, 10.0), _col, true)
						draw_circle(Vector2(4.0, 15.0), 2.2, Palette.WARN)
						draw_circle(Vector2(14.0, 15.0), 2.2, Palette.WARN)
					"prop":
						draw_line(Vector2(4, 15), Vector2(13, 4), _col, 2.6, true)
						draw_line(Vector2(4, 15), Vector2(15, 15), _col, 2.0, true)
					"toll":
						draw_arc(Vector2(9, 10), 6.0, PI, TAU, 12, _col, 2.2, true)
						draw_line(Vector2(3, 13), Vector2(15, 13), _col, 2.2, true)
						draw_circle(Vector2(9, 15.2), 1.8, _col.lightened(0.25))
					"swing":
						draw_line(Vector2(9, 15), Vector2(5, 5), _col, 1.8, true)
						draw_line(Vector2(9, 15), Vector2(14, 5), _col.lightened(0.25), 1.8, true)
						draw_circle(Vector2(9, 4), 2.2, _col)
					"lantern":
						draw_circle(c, 3.0, _col.lightened(0.3))
						draw_arc(c, 6.8, 0.0, TAU, 16, Color(_col.r, _col.g, _col.b, 0.65), 1.2, true)
					"hum":
						for r in [3.0, 5.5, 8.0]:
							draw_arc(c, float(r), -0.8, 0.8, 8, _col, 1.3, true)
							draw_arc(c, float(r), PI - 0.8, PI + 0.8, 8, _col, 1.3, true)
					_:
						draw_circle(Vector2(10.5, 4.2), 2.6, _col.lightened(0.2))
						draw_line(Vector2(10.0, 7.0), Vector2(7.5, 15.0), _col, 2.4, true)
						draw_line(Vector2(8.6, 11.0), Vector2(14.5, 12.0), Palette.ACCENT, 2.0, true)
			"mechanism":
				if _tid == "crank":
					draw_rect(Rect2(2, 11, 6, 5), _col, true)
					draw_line(Vector2(6, 12), Vector2(16, 5), _col.lightened(0.25), 2.4, true)
				elif _tid == "lifter":
					draw_rect(Rect2(4, 12, 10, 4), _col, true)
					draw_line(Vector2(9, 12), Vector2(9, 4), _col.lightened(0.3), 2.4, true)
					draw_line(Vector2(5, 4), Vector2(13, 4), Palette.ACCENT, 2.2, true)
					draw_line(Vector2(6, 7), Vector2(9, 3.5), Palette.ACCENT, 1.5, true)
					draw_line(Vector2(12, 7), Vector2(9, 3.5), Palette.ACCENT, 1.5, true)
				elif _tid in ["tuner", "amp", "reach"]:
					draw_rect(Rect2(5, 10, 8, 6), _col, true)
					draw_arc(Vector2(9, 7), 5.5, PI * 1.1, PI * 1.9, 10, Palette.ACCENT, 1.6, true)
				else:
					draw_rect(Rect2(2, 9, 8, 7), _col, true)
					draw_line(Vector2(10, 12.5), Vector2(16, 12.5), _col.lightened(0.3), 2.4, true)
					draw_line(Vector2(16, 9.5), Vector2(16, 15.5), Palette.ACCENT, 2.2, true)
			"deck":
				draw_rect(Rect2(2, 3, 14, 3.2), _col.lightened(0.25), true)
				draw_line(Vector2(3.5, 6), Vector2(3.5, 16), _col, 2.2, true)
				draw_line(Vector2(14.5, 6), Vector2(14.5, 16), _col, 2.2, true)
				draw_line(Vector2(4, 7), Vector2(14, 14.5), Color(_col.r, _col.g, _col.b, 0.55), 1.2, true)
				draw_line(Vector2(14, 7), Vector2(4, 14.5), Color(_col.r, _col.g, _col.b, 0.55), 1.2, true)
			"belt":
				if _tid == "elevator":
					draw_line(Vector2(4, 2), Vector2(4, 16), _col, 1.8, true)
					draw_line(Vector2(14, 2), Vector2(14, 16), _col, 1.8, true)
					draw_line(Vector2(6, 12.5), Vector2(9, 9.5), Palette.ACCENT, 1.8, true)
					draw_line(Vector2(12, 12.5), Vector2(9, 9.5), Palette.ACCENT, 1.8, true)
					draw_line(Vector2(6, 7.5), Vector2(9, 4.5), Palette.ACCENT, 1.8, true)
					draw_line(Vector2(12, 7.5), Vector2(9, 4.5), Palette.ACCENT, 1.8, true)
				else:
					draw_line(Vector2(2, 9), Vector2(15, 9), _col, 2.0, true)
					draw_line(Vector2(7, 5), Vector2(11, 9), _col.lightened(0.25), 1.8, true)
					draw_line(Vector2(7, 13), Vector2(11, 9), _col.lightened(0.25), 1.8, true)
					draw_line(Vector2(12, 5), Vector2(16, 9), _col.lightened(0.25), 1.8, true)
					draw_line(Vector2(12, 13), Vector2(16, 9), _col.lightened(0.25), 1.8, true)
			"swapper":
				draw_circle(Vector2(9, 13), 3.0, _col)
				draw_line(Vector2(9, 10), Vector2(14, 4), _col.lightened(0.25), 2.0, true)
				draw_line(Vector2(9, 10), Vector2(4, 5), Palette.WARN, 1.8, true)
			"crystal":
				var pts := PackedVector2Array([
					Vector2(9, 2), Vector2(14.5, 6.5), Vector2(14.5, 11.5),
					Vector2(9, 16), Vector2(3.5, 11.5), Vector2(3.5, 6.5),
				])
				draw_colored_polygon(pts, _col)
				draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.88, 1.0, 0.98, 0.9), 1.2, true)
