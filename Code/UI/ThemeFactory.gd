class_name ThemeFactory
extends RefCounted
## 界面主题与三字体层级系统：
##   - BodyFont()    ：主力无衬线（Noto Sans SC → PingFang SC → DengXian → 微软雅黑），高清晰读感；
##   - BoldFont()    ：粗体无衬线（卡片名称、按钮、重点状态）；
##   - DisplayFont() ：东方志怪雕版体（Source Han Serif / 仿宋 / 宋体 + 字距微扩 + 轻描粗），
##                     专用于主标题、夜名、破译横幅与结算标题，拉开强烈氛围辨识度；
##   - MonoFont()    ：工业等宽数字体（Cascadia Mono / Bahnschrift / Consolas），
##                     专用于预算、波次、共振指数与实时物理倾角，跳数不抖动。
##
## 所有字体通过 SystemFont 跨平台匹配，不打包体积庞大的外部字库；退出时调用 ClearCache 释放缓存。

static var _body_font: Font
static var _bold_font: Font
static var _display_font: Font
static var _mono_font: Font


static func BodyFont() -> Font:
	if _body_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray([
			"Noto Sans SC", "Source Han Sans SC", "PingFang SC",
			"DengXian", "Microsoft YaHei UI", "Microsoft YaHei",
			"WenQuanYi Micro Hei", "sans-serif",
		])
		sf.font_weight = 450
		sf.hinting = TextServer.HINTING_LIGHT
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		sf.allow_system_fallback = true
		_body_font = sf
	return _body_font


static func BoldFont() -> Font:
	if _bold_font == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray([
			"Noto Sans SC", "Source Han Sans SC", "PingFang SC",
			"DengXian", "Microsoft YaHei UI", "Microsoft YaHei",
			"SimHei", "sans-serif",
		])
		sf.font_weight = 700
		sf.hinting = TextServer.HINTING_LIGHT
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		sf.allow_system_fallback = true
		_bold_font = sf
	return _bold_font


static func DisplayFont() -> Font:
	if _display_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Source Han Serif SC", "Noto Serif SC", "Songti SC",
			"STZhongsong", "FangSong", "SimSun", "KaiTi", "serif",
		])
		base.font_weight = 700
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.24
		fv.spacing_glyph = 1
		_display_font = fv
	return _display_font


static func MonoFont() -> Font:
	if _mono_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Cascadia Mono", "Cascadia Code", "JetBrains Mono",
			"Bahnschrift", "Consolas", "Noto Sans SC", "monospace",
		])
		base.font_weight = 600
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = 0
		_mono_font = fv
	return _mono_font


## 场景退出时清理静态字体引用。
static func ClearCache() -> void:
	_body_font = null
	_bold_font = null
	_display_font = null
	_mono_font = null


static func BuildTheme() -> Theme:
	var theme := Theme.new()
	theme.default_font = BodyFont()
	theme.default_font_size = 15

	# 主面板：深渊蓝图玻璃质感 + 顶部发光细线 + 柔和投影
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.028, 0.046, 0.072, 0.92)
	panel.border_color = Color(0.18, 0.34, 0.45, 0.76)
	panel.set_border_width_all(1)
	panel.border_width_top = 2
	panel.set_corner_radius_all(11)
	panel.set_content_margin_all(12)
	panel.shadow_color = Color(0.0, 0.01, 0.02, 0.48)
	panel.shadow_size = 12
	panel.shadow_offset = Vector2(0, 3)
	theme.set_stylebox("panel", "PanelContainer", panel)

	# 按钮：精致冷钢底色 + 发光悬停边 + 翡翠激活态
	var button := _flat(Color(0.068, 0.112, 0.160, 0.95), Color(0.19, 0.34, 0.45, 0.85), 1, 8)
	button.border_width_top = 2
	var hover := _flat(Color(0.105, 0.175, 0.240, 0.98), Palette.ACCENT.darkened(0.10), 1, 8)
	hover.border_width_top = 2
	hover.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.18)
	hover.shadow_size = 6
	var pressed := _flat(Color(0.065, 0.245, 0.235, 0.98), Palette.ACCENT, 2, 8)
	var disabled := _flat(Color(0.042, 0.060, 0.084, 0.80), Color(0.11, 0.16, 0.21), 1, 8)
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", _flat(Color(0, 0, 0, 0), Palette.ACCENT, 1, 8))
	theme.set_color("font_color", "Button", Palette.TEXT)
	theme.set_color("font_hover_color", "Button", Color(0.96, 1.0, 0.99))
	theme.set_color("font_pressed_color", "Button", Palette.ACCENT)
	theme.set_color("font_disabled_color", "Button", Palette.MUTED.darkened(0.35))
	theme.set_font("font", "Button", BoldFont())
	theme.set_font_size("font_size", "Button", 14)

	theme.set_color("font_color", "Label", Palette.TEXT)
	theme.set_font_size("font_size", "Label", 15)
	theme.set_color("font_color", "RichTextLabel", Palette.TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", 15)

	# 极细蓝图滚动条（替代默认厚重灰条）
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.02, 0.035, 0.055, 0.55)
	sb_track.set_corner_radius_all(3)
	sb_track.content_margin_top = 3
	sb_track.content_margin_bottom = 3
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.24, 0.50, 0.58, 0.65)
	sb_grab.set_corner_radius_all(3)
	var sb_grab_hl := StyleBoxFlat.new()
	sb_grab_hl.bg_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.88)
	sb_grab_hl.set_corner_radius_all(3)
	for sb_type in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", sb_type, sb_track)
		theme.set_stylebox("grabber", sb_type, sb_grab)
		theme.set_stylebox("grabber_highlight", sb_type, sb_grab_hl)
		theme.set_stylebox("grabber_pressed", sb_type, sb_grab_hl)

	# 浮层提示卡：左青发光边
	theme.set_stylebox("panel", "PopupPanel", panel)
	theme.set_color("font_color", "TooltipLabel", Palette.TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 13)
	var tip := _flat(Color(0.022, 0.038, 0.058, 0.97), Color(0.22, 0.44, 0.52, 0.85), 1, 7)
	tip.border_width_left = 3
	tip.shadow_color = Color(0, 0, 0, 0.50)
	tip.shadow_size = 8
	theme.set_stylebox("panel", "TooltipPanel", tip)

	return theme


static func _flat(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb
