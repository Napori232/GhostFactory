class_name BlueprintCard
extends PanelContainer
## 底部图纸卡片（精简清晰版）：
##   - 顶行：快捷键帽 + 矢量剪影图标 + 名称 + 等宽造价胶囊；
##   - 中行：单行极简核心提示（绝不换行溢出）；
##   - 底行：类别 / 破译状态徽记 + 解析进度点（○ ○ → ● ○ → ✦ ✦）。
## 点击直接发出 CardClicked(kind, type_id)。

signal CardClicked(kind: String, type_id: String)

var kind: String = ""
var type_id: String = ""
var hotkey: String = ""

var _selected: bool = false
var _hovered: bool = false
var _disabled: bool = false
var _intel_stage: int = -1
var _accent: Color = Palette.GHOST
var _last_style_key: String = ""
var _last_sync_key: String = ""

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
var _status_label: Label
var _pips_label: Label


func Setup(k: String, tid: String, hk: String, bold_font: Font) -> void:
	kind = k
	type_id = tid
	hotkey = hk
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	_mono = ThemeFactory.MonoFont()
	_accent = _category_color(k)
	custom_minimum_size = Vector2(78, 78)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	add_child(col)

	# 顶行：快捷键帽 + 徽章框剪影 + 名称 + 等宽造价胶囊
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 3)
	col.add_child(head)

	_key_pill = Label.new()
	_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_pill.text = hk.to_upper() if not hk.is_empty() else ""
	_key_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_key_pill.custom_minimum_size = Vector2(16, 16)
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
	_glyph_frame.custom_minimum_size = Vector2(18, 18)
	_glyph_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_glyph_frame)
	var custom_icon := ArtRegistry.LoadIcon(k, tid)
	if custom_icon != null:
		_icon_rect = TextureRect.new()
		_icon_rect.texture = custom_icon
		_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon_rect.custom_minimum_size = Vector2(16, 16)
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
	csb.set_corner_radius_all(4)
	csb.content_margin_left = 4
	csb.content_margin_right = 4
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

	# 中行：单行精炼关键词（严格 1 行省略，永不溢出与底行重叠）
	_line1 = Label.new()
	_line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line1.autowrap_mode = TextServer.AUTOWRAP_OFF
	_line1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line1.add_theme_font_size_override("font_size", 11)
	_line1.add_theme_color_override("font_color", Color(0.84, 0.90, 0.94))
	col.add_child(_line1)

	var sp := Control.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)

	# 底行：紧凑类别/解锁状态 + 破译进度点
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 4)
	col.add_child(foot)

	_status_label = Label.new()
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
			UiMotion.HoverLift(self, true, 1.03, 1.08, 0.12)
	)
	mouse_exited.connect(func():
		_hovered = false
		_refresh_style()
		UiMotion.HoverLift(self, false, 1.0, 1.0, 0.14)
	)
	_refresh_style()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _disabled:
			UiMotion.PressPunch(self, 0.95, 1.03, 0.16)
			CardClicked.emit(kind, type_id)
		else:
			UiMotion.Shake(self, 3.5, 0.18)


func SetSelected(on: bool) -> void:
	if _selected == on:
		return
	_selected = on
	_refresh_style()
	if on:
		UiMotion.PressPunch(self, 0.96, 1.03, 0.15)


func IsSelected() -> bool:
	return _selected


## 实时同步造价、解锁态、预算可买态与渐进规则解析阶段；升阶时自动播扫光动效。
func SyncState(def: Dictionary, cost: int, unlocked: bool, can_afford: bool, lock_wave: int, intel_stage: int) -> void:
	var sync_key := "%d|%d|%d|%d|%d" % [cost, int(unlocked), int(can_afford), lock_wave, intel_stage]
	if sync_key == _last_sync_key:
		return
	_last_sync_key = sync_key
	var prev_stage := _intel_stage
	_disabled = not unlocked or not can_afford
	_intel_stage = intel_stage
	_cost_label.text = "%d" % cost
	_cost_label.add_theme_color_override("font_color", Palette.ACCENT if (unlocked and can_afford) else Palette.DANGER.lightened(0.15))

	var base_name := String(def.get("name", type_id))
	if kind == "ghost":
		# 单体机制完全透明：直接展示真实名称与核心物理作用，把「组合联动」留作试机探索与手记成就
		var activated := intel_stage >= 2
		_accent = Palette.GHOST if activated else Color(0.56, 0.86, 0.98)
		_name_label.text = base_name
		_name_label.add_theme_color_override("font_color", Palette.TEXT if not _disabled else Palette.MUTED)
		_line1.text = Codex.GhostParsedLine(type_id)
		_line1.add_theme_color_override("font_color", Palette.ACCENT.lightened(0.18) if activated else Color(0.84, 0.91, 0.96))
		if not unlocked and lock_wave > 0:
			_status_label.text = "第%d波解锁" % lock_wave
			_status_label.add_theme_color_override("font_color", Palette.WARN)
		else:
			_status_label.text = "已启用" if activated else "待试机"
			_status_label.add_theme_color_override("font_color", Palette.ACCENT if activated else Color(0.68, 0.82, 0.92))
		_pips_label.text = "✦" if activated else "○"
		_pips_label.add_theme_color_override("font_color", Palette.ACCENT if activated else Palette.MUTED)
		if prev_stage >= 0 and prev_stage < 2 and activated:
			UiMotion.ShimmerSweep(self, Color(0.45, 0.98, 0.88, 0.56), 0.58)
			UiMotion.PressPunch(self, 0.96, 1.05, 0.20)
	else:
		_accent = _category_color(kind)
		_name_label.text = base_name
		_name_label.add_theme_color_override("font_color", Palette.TEXT if not _disabled else Palette.MUTED)
		_line1.text = _tool_brief(kind, def)
		_line1.add_theme_color_override("font_color", Color(0.82, 0.89, 0.94) if not _disabled else Palette.MUTED)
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
	var skey := "%d|%d|%d|%s" % [int(_selected), int(_disabled), int(_hovered), _accent.to_html(false)]
	if skey == _last_style_key:
		return
	_last_style_key = skey
	var sb := StyleBoxFlat.new()
	if _selected:
		sb.bg_color = Color(0.068, 0.195, 0.215, 0.98)
		sb.border_color = Palette.ACCENT
		sb.set_border_width_all(2)
		sb.border_width_top = 4
		sb.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.30)
		sb.shadow_size = 8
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
		sb.shadow_color = Color(_accent.r, _accent.g, _accent.b, 0.20)
		sb.shadow_size = 6
	else:
		sb.bg_color = Color(0.042, 0.068, 0.100, 0.94)
		sb.border_color = _accent.darkened(0.30)
		sb.set_border_width_all(1)
		sb.border_width_top = 3
		sb.shadow_color = Color(0, 0, 0, 0.26)
		sb.shadow_size = 3
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 5
	sb.content_margin_bottom = 4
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
			return "轨道物流"
		"swapper":
			return "定向装卸"
		"crystal":
			return "鬼能容器"
	return "蓝图"


static func _tool_brief(k: String, def: Dictionary) -> String:
	match k:
		"mechanism":
			var eff := String(def.get("effect", "push"))
			match eff:
				"push":
					return "顶脚/推背"
				"crank":
					return "一杆顶两鬼"
				"lift":
					return "穿架顶上层"
			return String(def.get("role", "插晶供电"))
		"deck":
			return "架空二/三层"
		"belt":
			if int(def.get("vertical", 0)) > 0:
				return "垂直升晶"
			return "拖铺单向带"
		"swapper":
			return "前取后吐晶"
		"crystal":
			return "容%.0f能循环" % float(def.get("capacity", 5.0))
	return String(def.get("role", ""))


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
