class_name BlueprintCard
extends PanelContainer
## 哥特鎏金塔罗牌风建造卡片（Neon 审美重构）：
##   - 大尺寸、高可读（120×108px），拒绝蚂蚁字；
##   - 顶角清晰热键徽章 + 鎏金造价印章；
##   - 中央超大 50×50px 手绘 2.5D 小鬼/机关圆框立绘；
##   - 底部 15px 清晰名称 + 4 字极简标签；
##   - 四角自定义绘制哥特菱形黄铜饰角。

signal CardClicked(kind: String, type_id: String)
signal CardHovered(kind: String, type_id: String)
signal CardUnhovered

var kind: String = ""
var type_id: String = ""
var hotkey: String = ""

var _selected: bool = false
var _hovered: bool = false
var _disabled: bool = false
var _compact: bool = false
var _intel_stage: int = -1
var _accent: Color = Palette.ACCENT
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
	custom_minimum_size = Vector2(118, 106)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(col)

	# 顶行：左热键徽章 + 右鎏金造价印章
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 4)
	col.add_child(top_row)

	_key_pill = Label.new()
	_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_pill.text = hk.to_upper() if not hk.is_empty() else ""
	_key_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_key_pill.custom_minimum_size = Vector2(20, 18)
	_key_pill.add_theme_font_size_override("font_size", 11)
	_key_pill.add_theme_font_override("font", _mono)
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.18, 0.13, 0.21, 0.96)
	ksb.border_color = Palette.BORDER_BRIGHT
	ksb.set_border_width_all(1)
	ksb.set_corner_radius_all(3)
	_key_pill.add_theme_stylebox_override("normal", ksb)
	_key_pill.add_theme_color_override("font_color", Palette.ACCENT)
	_key_pill.visible = not hk.is_empty()
	top_row.add_child(_key_pill)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_sp)

	_cost_pill = PanelContainer.new()
	_cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.16, 0.11, 0.06, 0.94)
	csb.border_color = Palette.BORDER_BRIGHT
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(3)
	csb.content_margin_left = 4
	csb.content_margin_right = 4
	csb.content_margin_top = 0
	csb.content_margin_bottom = 0
	_cost_pill.add_theme_stylebox_override("panel", csb)
	top_row.add_child(_cost_pill)

	_cost_label = Label.new()
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cost_label.add_theme_font_size_override("font_size", 13)
	_cost_label.add_theme_font_override("font", _mono)
	_cost_label.add_theme_color_override("font_color", Palette.ACCENT)
	_cost_pill.add_child(_cost_label)

	# 中央大号手绘图标框（50×50px，一眼认出可爱小鬼与机关）
	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(icon_center)

	_glyph_frame = PanelContainer.new()
	_glyph_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_frame.custom_minimum_size = Vector2(50, 48)
	icon_center.add_child(_glyph_frame)

	var custom_icon := ArtRegistry.LoadIcon(k, tid)
	if custom_icon != null:
		_icon_rect = TextureRect.new()
		_icon_rect.texture = custom_icon
		_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon_rect.custom_minimum_size = Vector2(46, 44)
		_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glyph_frame.add_child(_icon_rect)
	else:
		_glyph = _CardGlyph.new()
		_glyph.Configure(k, tid, _accent)
		_glyph_frame.add_child(_glyph)

	# 名称（15px 清晰大字）
	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_font_override("font", ThemeFactory.DisplayFont())
	_name_label.add_theme_color_override("font_color", Palette.TEXT)
	col.add_child(_name_label)

	# 极简 1 行短标签（11px 暖羊皮纸色）
	_line1 = Label.new()
	_line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line1.autowrap_mode = TextServer.AUTOWRAP_OFF
	_line1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_line1.add_theme_font_size_override("font_size", 11)
	_line1.add_theme_color_override("font_color", Palette.MUTED)
	col.add_child(_line1)

	# 兼容隐藏标签节点（保留供旧引用/测试不报错）
	_status_label = Label.new()
	_status_label.visible = false
	add_child(_status_label)
	_pips_label = Label.new()
	_pips_label.visible = false
	add_child(_pips_label)

	mouse_entered.connect(func():
		_hovered = true
		_refresh_style()
		CardHovered.emit(kind, type_id)
		if not _disabled:
			UiMotion.HoverLift(self, true, 1.05, 1.08, 0.12)
	)
	mouse_exited.connect(func():
		_hovered = false
		_refresh_style()
		CardUnhovered.emit()
		UiMotion.HoverLift(self, false, 1.0, 1.0, 0.14)
	)
	_refresh_style()


func _draw() -> void:
	# 哥特四角黄铜菱形雕花铆钉
	var c := Palette.SPIRIT if _selected else (Palette.BORDER_BRIGHT if _hovered else Palette.BORDER)
	var d := 4.5
	for pt in [Vector2(6, 6), Vector2(size.x - 6, 6), Vector2(6, size.y - 6), Vector2(size.x - 6, size.y - 6)]:
		var poly := PackedVector2Array([
			pt + Vector2(0, -d),
			pt + Vector2(d, 0),
			pt + Vector2(0, d),
			pt + Vector2(-d, 0),
		])
		draw_colored_polygon(poly, Color(c.r, c.g, c.b, 0.72 if (_selected or _hovered) else 0.42))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _disabled:
			UiMotion.PressPunch(self, 0.95, 1.04, 0.16)
			CardClicked.emit(kind, type_id)
		else:
			UiMotion.Shake(self, 3.5, 0.18)


func SetSelected(on: bool) -> void:
	if _selected == on:
		return
	_selected = on
	_refresh_style()
	queue_redraw()
	if on:
		UiMotion.PressPunch(self, 0.96, 1.04, 0.15)


func IsSelected() -> bool:
	return _selected


## 当底栏同时展示 10+ 张卡牌时自动微调宽度（90px），保证全部 13 张蓝图在 1280px 屏宽内零裁切。
func SetCompact(compact: bool) -> void:
	if _compact == compact:
		return
	_compact = compact
	custom_minimum_size = Vector2(90, 104) if compact else Vector2(118, 106)
	if _glyph_frame != null:
		_glyph_frame.custom_minimum_size = Vector2(42, 42) if compact else Vector2(50, 48)
	if _icon_rect != null:
		_icon_rect.custom_minimum_size = Vector2(38, 38) if compact else Vector2(46, 44)
	if _name_label != null:
		_name_label.add_theme_font_size_override("font_size", 13 if compact else 15)
	if _cost_label != null:
		_cost_label.add_theme_font_size_override("font_size", 11 if compact else 13)
	if _line1 != null:
		_line1.add_theme_font_size_override("font_size", 10 if compact else 11)
	queue_redraw()


## 实时同步造价、解锁态、预算可买态与渐进规则解析阶段。
func SyncState(def: Dictionary, cost: int, unlocked: bool, can_afford: bool, lock_wave: int, intel_stage: int, lock_unit: String = "波", cap_bonus: float = 0.0) -> void:
	var cap_i := int(round(float(def.get("capacity", 5.0)) + cap_bonus)) if kind == "crystal" else 0
	var sync_key := "%d|%d|%d|%d|%d|%s|%d" % [cost, int(unlocked), int(can_afford), lock_wave, intel_stage, lock_unit, cap_i]
	if sync_key == _last_sync_key:
		return
	_last_sync_key = sync_key
	var prev_stage := _intel_stage
	_disabled = not unlocked or not can_afford
	_intel_stage = intel_stage
	_cost_label.text = "◆%d" % cost
	_cost_label.add_theme_color_override("font_color", Palette.ACCENT if (unlocked and can_afford) else Palette.DANGER.lightened(0.18))

	var base_name := String(def.get("name", type_id))
	_accent = _category_color(kind)
	_name_label.text = base_name
	_name_label.add_theme_color_override("font_color", Palette.TEXT if not _disabled else Palette.MUTED)

	if kind == "ghost":
		var activated := intel_stage >= 2
		_line1.text = _ghost_short_tag(type_id)
		_line1.add_theme_color_override("font_color", Palette.SPIRIT.lerp(Palette.TEXT, 0.35) if not _disabled else Palette.MUTED)
		_status_label.text = ("第%d%s解锁" % [lock_wave, lock_unit]) if (not unlocked and lock_wave > 0) else ("已启用" if activated else "待试机")
		_pips_label.text = "✦" if activated else "○"
		if prev_stage >= 0 and prev_stage < 2 and activated:
			UiMotion.ShimmerSweep(self, Color(0.95, 0.80, 0.45, 0.48), 0.55)
	else:
		_line1.text = ("容%d能" % cap_i) if kind == "crystal" else _tool_brief(kind, def)
		_line1.add_theme_color_override("font_color", Palette.MUTED.lightened(0.12) if not _disabled else Palette.MUTED.darkened(0.15))
		_status_label.text = ("第%d%s解锁" % [lock_wave, lock_unit]) if (not unlocked and lock_wave > 0) else _category_tag(kind)
		_pips_label.text = ""

	if _glyph != null:
		_glyph.SetColor(_accent if not _disabled else _accent.darkened(0.55))
	if _icon_rect != null:
		_icon_rect.modulate = Color.WHITE if not _disabled else Color(0.50, 0.46, 0.54, 0.72)
	_refresh_style()
	queue_redraw()


func _refresh_style() -> void:
	var skey := "%d|%d|%d|%s" % [int(_selected), int(_disabled), int(_hovered), _accent.to_html(false)]
	if skey == _last_style_key:
		return
	_last_style_key = skey
	var sb := StyleBoxFlat.new()
	if _selected:
		sb.bg_color = Color(0.16, 0.24, 0.24, 0.98)
		sb.border_color = Palette.SPIRIT
		sb.set_border_width_all(2)
		sb.border_width_top = 4
		sb.shadow_color = Color(Palette.SPIRIT.r, Palette.SPIRIT.g, Palette.SPIRIT.b, 0.36)
		sb.shadow_size = 10
	elif _disabled:
		sb.bg_color = Color(0.085, 0.068, 0.100, 0.80)
		sb.border_color = Palette.BORDER.darkened(0.45)
		sb.set_border_width_all(1)
		sb.border_width_top = 2
	elif _hovered:
		sb.bg_color = Color(0.20, 0.145, 0.225, 0.98)
		sb.border_color = Color(1.0, 0.88, 0.56)
		sb.set_border_width_all(2)
		sb.border_width_top = 4
		sb.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.28)
		sb.shadow_size = 9
	else:
		sb.bg_color = Color(0.125, 0.092, 0.148, 0.96)
		sb.border_color = Palette.BORDER_BRIGHT.darkened(0.18)
		sb.set_border_width_all(1)
		sb.border_width_top = 3
		sb.shadow_color = Color(0.01, 0.005, 0.02, 0.45)
		sb.shadow_size = 6
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	add_theme_stylebox_override("panel", sb)

	if _glyph_frame != null:
		var gsb := StyleBoxFlat.new()
		gsb.bg_color = Color(0.065, 0.048, 0.082, 0.92)
		gsb.border_color = Palette.SPIRIT if _selected else (Palette.BORDER_BRIGHT if not _disabled else Palette.BORDER.darkened(0.5))
		gsb.set_border_width_all(1)
		gsb.set_corner_radius_all(5)
		gsb.set_content_margin_all(2)
		_glyph_frame.add_theme_stylebox_override("panel", gsb)


static func _ghost_short_tag(tid: String) -> String:
	match tid:
		"waver":
			return "顶脚发波"
		"relay":
			return "接力传波"
		"hammer":
			return "推背砸邻"
		"pendulum":
			return "挨砸连发"
		"anchor":
			return "双撑强波"
	return "被动发波"


static func _category_color(k: String) -> Color:
	match k:
		"ghost":
			return Palette.SPIRIT
		"mechanism":
			return Palette.MECH
		"deck":
			return Palette.ACCENT
		"belt", "swapper":
			return Color(0.45, 0.84, 0.82)
		"crystal":
			return Palette.CRYSTAL
	return Palette.ACCENT


static func _category_tag(k: String) -> String:
	match k:
		"mechanism":
			return "动力机关"
		"deck":
			return "立体高塔"
		"belt":
			return "轨道物流"
		"swapper":
			return "定向装卸"
		"crystal":
			return "魂能容器"
	return "蓝图"


static func _tool_brief(k: String, def: Dictionary) -> String:
	match k:
		"mechanism":
			var eff := String(def.get("effect", "push"))
			match eff:
				"push":
					return "顶脚推鬼"
				"crank":
					return "一杆顶俩"
				"lift":
					return "穿架顶上"
			return "动力机关"
		"deck":
			return "搭二/三层"
		"belt":
			return "垂直升晶" if int(def.get("vertical", 0)) > 0 else "单向运晶"
		"swapper":
			return "自动换晶"
		"crystal":
			return "容%d能" % int(round(float(def.get("capacity", 5.0))))
	return String(def.get("role", ""))


class _CardGlyph:
	extends Control
	var _kind: String = ""
	var _id: String = ""
	var _col: Color = Palette.ACCENT

	func Configure(k: String, tid: String, col: Color) -> void:
		_kind = k
		_id = tid
		_col = col
		custom_minimum_size = Vector2(36, 36)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func SetColor(col: Color) -> void:
		if _col == col:
			return
		_col = col
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		var brass := Color(0.84, 0.66, 0.34)
		var iron := Color(0.20, 0.16, 0.24)
		var cyan := Palette.SPIRIT
		match _kind:
			"belt":
				if _id == "elevator":
					# 哥特蒸汽垂直升降井架 + 上升发光鬼晶 + 鎏金箭头
					draw_rect(Rect2(c.x - r * 0.58, c.y - r * 0.92, r * 1.16, r * 1.84), iron, true)
					draw_rect(Rect2(c.x - r * 0.58, c.y - r * 0.92, r * 1.16, r * 1.84), brass, false, 2.0)
					for ry in [-0.55, 0.0, 0.55]:
						draw_line(Vector2(c.x - r * 0.52, c.y + r * ry), Vector2(c.x + r * 0.52, c.y + r * ry), Color(0.55, 0.42, 0.22), 1.5)
					# 上升双箭头 + 幽青魂晶
					draw_polyline(PackedVector2Array([
						c + Vector2(-r * 0.34, -r * 0.26), c + Vector2(0, -r * 0.70), c + Vector2(r * 0.34, -r * 0.26),
					]), brass.lightened(0.25), 2.8, true)
					draw_circle(c + Vector2(0, r * 0.30), r * 0.32, Color(cyan.r, cyan.g, cyan.b, 0.30))
					var gem := PackedVector2Array([
						c + Vector2(0, r * 0.02), c + Vector2(r * 0.22, r * 0.30),
						c + Vector2(0, r * 0.58), c + Vector2(-r * 0.22, r * 0.30),
					])
					draw_colored_polygon(gem, cyan)
				else:
					# 哥特黄铜滚轴传送轨道 + 中央幽青魂纹流道 + 鎏金镶钻方向标
					var track := Rect2(c.x - r * 0.96, c.y - r * 0.40, r * 1.92, r * 0.80)
					draw_rect(track, iron, true)
					draw_line(Vector2(track.position.x + 2, c.y), Vector2(track.end.x - 2, c.y), Color(cyan.r, cyan.g, cyan.b, 0.55), 3.0)
					draw_rect(track, brass, false, 2.2)
					for rx in [-0.64, 0.0, 0.64]:
						draw_circle(Vector2(c.x + r * rx, c.y + r * 0.48), 3.2, brass)
						draw_circle(Vector2(c.x + r * rx, c.y - r * 0.48), 2.4, brass.darkened(0.15))
					for ax in [-0.30, 0.30]:
						draw_polyline(PackedVector2Array([
							c + Vector2(r * (ax - 0.18), -r * 0.22),
							c + Vector2(r * (ax + 0.16), 0.0),
							c + Vector2(r * (ax - 0.18), r * 0.22),
						]), brass.lightened(0.22), 2.4, true)
						draw_circle(c + Vector2(r * (ax + 0.16), 0.0), 2.2, cyan)
			_:
				draw_circle(c, r * 0.65, Color(_col.r, _col.g, _col.b, 0.25))
				draw_arc(c, r * 0.65, 0.0, TAU, 24, _col.lightened(0.35), 2.2, true)
