class_name ThemeFactory
extends RefCounted
## 哥特蒸汽重工界面主题与古籍字体层级系统（Neon 审美重构）：
##   - DisplayFont()  ：哥特典籍标题体（Georgia / Constantia 衬线西文 + 楷体 KaiTi 轻描粗微扩字距），
##                      温润古典、无锯齿，兼具东方志怪与哥特剧场氛围；
##   - DialogueFont() ：剧场对话框体（楷体 KaiTi + 柔润描粗），像精致哥特视觉小说对白；
##   - BodyFont()     ：高可读正文体（Constantia 西文数字 + 思源黑/微软雅黑温润中重），久看不累；
##   - BoldFont()     ：粗体标题与按钮体；
##   - MonoFont()     ：古典雕版数字体（Cambria / Georgia 等宽衬线感 + Cascadia 兜底），数字自带古铜机械感。

static var _body_font: Font
static var _bold_font: Font
static var _display_font: Font
static var _dialogue_font: Font
static var _mono_font: Font


static func BodyFont() -> Font:
	if _body_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Constantia", "Georgia", "Noto Sans SC", "Source Han Sans SC",
			"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "sans-serif",
		])
		base.font_weight = 480
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = 0
		_body_font = fv
	return _body_font


static func BoldFont() -> Font:
	if _bold_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Constantia", "Georgia", "Noto Sans SC", "Source Han Sans SC",
			"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "sans-serif",
		])
		base.font_weight = 700
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = 1
		_bold_font = fv
	return _bold_font


static func DisplayFont() -> Font:
	if _display_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Georgia", "Constantia", "Cambria",
			"KaiTi", "STKaiti", "Source Han Serif SC", "Noto Serif SC",
			"FangSong", "serif",
		])
		base.font_weight = 650
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.22
		fv.spacing_glyph = 2
		_display_font = fv
	return _display_font


static func DialogueFont() -> Font:
	if _dialogue_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"KaiTi", "STKaiti", "Source Han Serif SC", "Noto Serif SC",
			"Georgia", "Microsoft YaHei UI", "serif",
		])
		base.font_weight = 600
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.variation_embolden = 0.14
		fv.spacing_glyph = 1
		_dialogue_font = fv
	return _dialogue_font


static func MonoFont() -> Font:
	if _mono_font == null:
		var base := SystemFont.new()
		base.font_names = PackedStringArray([
			"Cambria", "Georgia", "Constantia",
			"Cascadia Mono", "Consolas", "Noto Sans SC", "serif",
		])
		base.font_weight = 700
		base.hinting = TextServer.HINTING_LIGHT
		base.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		base.allow_system_fallback = true
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = 1
		_mono_font = fv
	return _mono_font


## 场景退出时清理静态字体引用。
static func ClearCache() -> void:
	_body_font = null
	_bold_font = null
	_display_font = null
	_dialogue_font = null
	_mono_font = null


## 统一的哥特锻铁鎏金面板样式（双层粗细描边 + 深紫黑天鹅绒底 + 厚重投影）。
static func GothicPanelStyle(
	border_col: Color = Palette.BORDER_BRIGHT,
	bg_col: Color = Palette.PANEL,
	pad_x: int = 14,
	pad_y: int = 10,
	radius: int = 5
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 3
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.015, 0.008, 0.024, 0.68)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 4)
	return sb


## 统一的哥特按钮样式（kind: "iron" / "gold" / "crimson" / "spirit"）。
static func GothicButtonStyle(kind: String = "iron", hovered: bool = false, compact: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	match kind:
		"gold":
			sb.bg_color = Color(0.95, 0.80, 0.46, 0.98) if hovered else Color(0.84, 0.66, 0.33, 0.96)
			sb.border_color = Color(1.0, 0.95, 0.78) if hovered else Color(0.98, 0.86, 0.56)
			sb.shadow_color = Color(0.92, 0.70, 0.28, 0.34 if hovered else 0.20)
		"crimson":
			sb.bg_color = Color(0.56, 0.13, 0.19, 0.98) if hovered else Color(0.40, 0.09, 0.14, 0.96)
			sb.border_color = Color(1.0, 0.80, 0.52) if hovered else Color(0.86, 0.56, 0.34)
			sb.shadow_color = Color(0.84, 0.18, 0.26, 0.32 if hovered else 0.18)
		"spirit":
			sb.bg_color = Color(0.11, 0.34, 0.34, 0.98) if hovered else Color(0.07, 0.22, 0.24, 0.95)
			sb.border_color = Palette.SPIRIT if hovered else Color(0.32, 0.74, 0.68)
			sb.shadow_color = Color(0.30, 0.92, 0.82, 0.28 if hovered else 0.14)
		_:
			sb.bg_color = Color(0.20, 0.145, 0.225, 0.98) if hovered else Color(0.135, 0.098, 0.158, 0.95)
			sb.border_color = Palette.BORDER_BRIGHT if hovered else Palette.BORDER
			sb.shadow_color = Color(0.01, 0.005, 0.02, 0.45)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10 if compact else 16
	sb.content_margin_right = 10 if compact else 16
	sb.content_margin_top = 5 if compact else 10
	sb.content_margin_bottom = 5 if compact else 10
	sb.shadow_size = 8 if hovered else 5
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func BuildTheme() -> Theme:
	var theme := Theme.new()
	theme.default_font = BodyFont()
	theme.default_font_size = 15

	var panel := GothicPanelStyle(Palette.BORDER, Palette.PANEL, 12, 10, 5)
	theme.set_stylebox("panel", "PanelContainer", panel)

	var button := GothicButtonStyle("iron", false, true)
	var hover := GothicButtonStyle("iron", true, true)
	var pressed := GothicButtonStyle("gold", false, true)
	var disabled := _flat(Color(0.085, 0.068, 0.098, 0.78), Color(0.26, 0.20, 0.16, 0.65), 1, 4)
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_stylebox("focus", "Button", _flat(Color(0, 0, 0, 0), Palette.BORDER_BRIGHT, 1, 4))
	theme.set_color("font_color", "Button", Palette.TEXT)
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.96, 0.86))
	theme.set_color("font_pressed_color", "Button", Color(0.08, 0.05, 0.02))
	theme.set_color("font_disabled_color", "Button", Palette.MUTED.darkened(0.35))
	theme.set_font("font", "Button", BoldFont())
	theme.set_font_size("font_size", "Button", 14)

	theme.set_color("font_color", "Label", Palette.TEXT)
	theme.set_font_size("font_size", "Label", 15)
	theme.set_color("font_color", "RichTextLabel", Palette.TEXT)
	theme.set_font_size("normal_font_size", "RichTextLabel", 15)

	# 细古铜卷轴滚动条
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.06, 0.045, 0.075, 0.65)
	sb_track.set_corner_radius_all(3)
	sb_track.content_margin_top = 3
	sb_track.content_margin_bottom = 3
	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.58, 0.44, 0.24, 0.75)
	sb_grab.set_corner_radius_all(3)
	var sb_grab_hl := StyleBoxFlat.new()
	sb_grab_hl.bg_color = Color(0.88, 0.70, 0.38, 0.95)
	sb_grab_hl.set_corner_radius_all(3)
	for sb_type in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", sb_type, sb_track)
		theme.set_stylebox("grabber", sb_type, sb_grab)
		theme.set_stylebox("grabber_highlight", sb_type, sb_grab_hl)
		theme.set_stylebox("grabber_pressed", sb_type, sb_grab_hl)

	# 哥特羊皮纸悬浮提示
	theme.set_stylebox("panel", "PopupPanel", panel)
	theme.set_color("font_color", "TooltipLabel", Palette.TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 14)
	var tip := GothicPanelStyle(Palette.BORDER_BRIGHT, Color(0.09, 0.068, 0.115, 0.98), 12, 8, 5)
	tip.border_width_left = 3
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
