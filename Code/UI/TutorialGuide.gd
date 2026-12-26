class_name TutorialGuide
extends Control
## 哥特剧场「极简对话气泡框」新手引导（Neon 审美重构）：
##   - 彻底告别几大段说明文！底部居中优雅悬浮，不挡中央画面与右侧升级栏；
##   - 左侧立着活泼漂浮的萌萌「幽灵工头」2.5D 立绘头像；
##   - 正文只用 1 句超大清晰人话（19px 楷体对话体），直说你现在只需要点什么/拖什么；
##   - 右下角带「✦ 帮我做」一键示范兜底，绝不卡死。

signal NextRequested
signal PrevRequested
signal StepJumpRequested(step: int)
signal SkipRequested
signal AutoAssistRequested
signal GoNight1Requested

const STEP_COUNT := 7

const STEPS := [
	{
		"id": "insert_crystal",
		"chapter": "1 · 通电开工",
		"title": "拖入发光鬼晶",
		"line": "把发光【鬼晶】(4格电)按住，拖进右边顶足机槽里！",
	},
	{
		"id": "first_kill",
		"chapter": "2 · 炸怪爆币",
		"title": "看光波赚魂币",
		"line": "看！小魅撞进光圈就会炸碎并爆出【魂币】～",
	},
	{
		"id": "automation",
		"chapter": "3 · 自动物流",
		"title": "一笔拖出传送带闭环",
		"line": "按住左键紧贴顶足机一笔拖一圈【传送带】闭环，轨道亮金青流光就永动啦！",
	},
	{
		"id": "first_upgrade",
		"chapter": "4 · 增量升级",
		"title": "买一次轨道超频",
		"line": "点亮起的【轨道超频】，看看黄铜滚轴传送带直接飙车！",
	},
	{
		"id": "expand_city",
		"chapter": "5 · 城邦扩张",
		"title": "扩建工场地盘",
		"line": "买【扩建厂区】，把地盘变大并解锁高塔建造！",
	},
	{
		"id": "stack_tower",
		"chapter": "6 · 立体叠塔",
		"title": "切二层盖高塔",
		"line": "点右下【▶】切二层盖高塔，切回一层会自动隐藏上层不挡视线！",
	},
	{
		"id": "summon_boss",
		"chapter": "7 · 挑翻魅王",
		"title": "召唤第 1 阶魅王",
		"line": "点左上角金色【⚔ 魅王】按钮召唤魅王！打爆它解锁新伙伴～",
	},
]

var _bold: Font
var _display: Font
var _dialogue: Font
var _mono: Font

var _spotlight: _SpotlightLayer
var _card: PanelContainer
var _card_style: StyleBoxFlat
var _pill: PanelContainer
var _pill_label: Label
var _portrait: TextureRect
var _portrait_wrap: Control
var _name_tag: Label
var _step_badge: Label
var _line_label: Label
var _note_label: Label
var _assist_btn: Button
var _next_btn: Button
var _prev_btn: Button

var _current_step: int = -1
var _task_states: Array = []
var _collapsed: bool = false
var _active: bool = false
var _pulse_t: float = 0.0
var _type_t: float = 0.0
var _full_line: String = ""
var _highlight_ctrl: Control = null
var _highlight_text: String = ""
var _highlight_color: Color = Palette.ACCENT


func Setup(bold_font: Font, display_font: Font, mono_font: Font) -> void:
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	_display = display_font if display_font != null else ThemeFactory.DisplayFont()
	_dialogue = ThemeFactory.DialogueFont()
	_mono = mono_font if mono_font != null else ThemeFactory.MonoFont()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_spotlight = _SpotlightLayer.new()
	_spotlight.Setup(_bold)
	add_child(_spotlight)

	_build_dialogue_box()
	_build_pill()


func _build_dialogue_box() -> void:
	# 底部居中哥特对话框（稳稳悬在底部建造栏正上方，绝不遮挡舞台中心与右侧升级栏）
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = -336.0
	_card.offset_right = 336.0
	_card.offset_top = -256.0
	_card.offset_bottom = -134.0
	_card_style = ThemeFactory.GothicPanelStyle(Palette.BORDER_BRIGHT, Color(0.095, 0.070, 0.125, 0.96), 14, 10, 6)
	_card_style.border_width_top = 3
	_card_style.border_width_bottom = 3
	_card.add_theme_stylebox_override("panel", _card_style)
	add_child(_card)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	_card.add_child(hbox)

	# 左侧：哥特黄铜画框里的「幽灵工头」活态头像
	_portrait_wrap = PanelContainer.new()
	_portrait_wrap.custom_minimum_size = Vector2(90, 94)
	_portrait_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.045, 0.085, 0.95)
	psb.border_color = Palette.BORDER_BRIGHT
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(5)
	psb.set_content_margin_all(4)
	_portrait_wrap.add_theme_stylebox_override("panel", psb)
	hbox.add_child(_portrait_wrap)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.custom_minimum_size = Vector2(78, 82)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://Assets/Art/sprites/avatar/player_ghost.png"):
		_portrait.texture = ResourceLoader.load("res://Assets/Art/sprites/avatar/player_ghost.png") as Texture2D
	_portrait_wrap.add_child(_portrait)

	# 右侧：角色名牌 + 1 句大字台词 + 简洁操作按钮
	var vcol := VBoxContainer.new()
	vcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vcol.add_theme_constant_override("separation", 6)
	hbox.add_child(vcol)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vcol.add_child(top)

	_name_tag = Label.new()
	_name_tag.text = "✦ 幽灵工头"
	_name_tag.add_theme_font_override("font", _display)
	_name_tag.add_theme_font_size_override("font_size", 15)
	_name_tag.add_theme_color_override("font_color", Palette.ACCENT)
	top.add_child(_name_tag)

	_step_badge = Label.new()
	_step_badge.text = "1 / 7"
	_step_badge.add_theme_font_override("font", _mono)
	_step_badge.add_theme_font_size_override("font_size", 13)
	_step_badge.add_theme_color_override("font_color", Palette.MUTED)
	_step_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_step_badge)

	var fold_btn := Button.new()
	fold_btn.text = "收起"
	fold_btn.focus_mode = Control.FOCUS_NONE
	fold_btn.custom_minimum_size = Vector2(48, 24)
	fold_btn.add_theme_font_size_override("font_size", 12)
	fold_btn.pressed.connect(func(): SetCollapsed(true))
	top.add_child(fold_btn)

	var skip_btn := Button.new()
	skip_btn.text = "跳过"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.custom_minimum_size = Vector2(48, 24)
	skip_btn.add_theme_font_size_override("font_size", 12)
	skip_btn.pressed.connect(func(): SkipRequested.emit())
	top.add_child(skip_btn)

	# 唯一主台词（20px 温润哥特对话楷体，一眼看完）
	_line_label = Label.new()
	_line_label.text = ""
	_line_label.add_theme_font_override("font", _dialogue)
	_line_label.add_theme_font_size_override("font_size", 20)
	_line_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vcol.add_child(_line_label)

	# 底部动作条（动态小提示 + 帮我做 + 下一步）
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vcol.add_child(foot)

	_note_label = Label.new()
	_note_label.text = ""
	_note_label.add_theme_font_size_override("font_size", 12)
	_note_label.add_theme_color_override("font_color", Palette.SPIRIT)
	_note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(_note_label)

	_prev_btn = Button.new()
	_prev_btn.visible = false
	_prev_btn.pressed.connect(func(): PrevRequested.emit())
	foot.add_child(_prev_btn)

	_assist_btn = Button.new()
	_assist_btn.text = "✦ 帮我做"
	_assist_btn.tooltip_text = "点我直接演示并帮你完成这一步"
	_assist_btn.focus_mode = Control.FOCUS_NONE
	_assist_btn.custom_minimum_size = Vector2(96, 28)
	_assist_btn.add_theme_font_size_override("font_size", 13)
	_assist_btn.add_theme_stylebox_override("normal", ThemeFactory.GothicButtonStyle("spirit", false, true))
	_assist_btn.add_theme_stylebox_override("hover", ThemeFactory.GothicButtonStyle("spirit", true, true))
	_assist_btn.add_theme_color_override("font_color", Palette.SPIRIT.lightened(0.25))
	_assist_btn.pressed.connect(func(): AutoAssistRequested.emit())
	UiMotion.AttachButtonJuice(_assist_btn, 1.04)
	foot.add_child(_assist_btn)

	_next_btn = Button.new()
	_next_btn.text = "下一步 →"
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.custom_minimum_size = Vector2(92, 28)
	_next_btn.add_theme_font_size_override("font_size", 13)
	_next_btn.add_theme_stylebox_override("normal", ThemeFactory.GothicButtonStyle("gold", false, true))
	_next_btn.add_theme_stylebox_override("hover", ThemeFactory.GothicButtonStyle("gold", true, true))
	_next_btn.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02))
	_next_btn.add_theme_color_override("font_hover_color", Color(0.05, 0.03, 0.01))
	_next_btn.pressed.connect(func(): NextRequested.emit())
	UiMotion.AttachButtonJuice(_next_btn, 1.04)
	foot.add_child(_next_btn)


func _build_pill() -> void:
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_pill.anchor_left = 0.5
	_pill.anchor_right = 0.5
	_pill.anchor_top = 1.0
	_pill.anchor_bottom = 1.0
	_pill.offset_left = -165.0
	_pill.offset_right = 165.0
	_pill.offset_top = -176.0
	_pill.offset_bottom = -136.0
	_pill.add_theme_stylebox_override("panel", ThemeFactory.GothicPanelStyle(Palette.BORDER_BRIGHT, Color(0.10, 0.075, 0.13, 0.96), 10, 5, 5))
	_pill.visible = false
	add_child(_pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_pill.add_child(row)
	_pill_label = Label.new()
	_pill_label.text = "✦ 幽灵工头 · 1/7"
	_pill_label.add_theme_font_override("font", _display)
	_pill_label.add_theme_font_size_override("font_size", 14)
	_pill_label.add_theme_color_override("font_color", Palette.ACCENT)
	_pill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pill_label)
	var exp := Button.new()
	exp.text = "展开对话"
	exp.focus_mode = Control.FOCUS_NONE
	exp.custom_minimum_size = Vector2(78, 26)
	exp.add_theme_font_size_override("font_size", 12)
	exp.pressed.connect(func(): SetCollapsed(false))
	row.add_child(exp)


func ShowStep(step: int, task_states: Array = [], status_note: String = "", _not_night1: bool = false) -> void:
	if step < 0 or step >= STEPS.size():
		return
	var step_changed := (step != _current_step) or not _active
	_active = true
	_current_step = step
	visible = true

	var data: Dictionary = STEPS[step]
	_step_badge.text = "第 %d / %d 步  ·  %s" % [step + 1, STEP_COUNT, String(data.get("chapter", ""))]
	_pill_label.text = "✦ 幽灵工头  %d/%d" % [step + 1, STEP_COUNT]
	_full_line = String(data.get("line", ""))
	_next_btn.text = "完成！" if step == STEP_COUNT - 1 else "跳过本步 →"
	SetTaskStates(task_states, status_note)

	_card.visible = not _collapsed
	_pill.visible = _collapsed

	if step_changed:
		_type_t = 0.0
		_line_label.text = _full_line
		_line_label.visible_ratio = 0.0
		if not _collapsed:
			UiMotion.PopIn(_card, 0.20, 0.96, 8.0)
		else:
			UiMotion.PopIn(_pill, 0.18, 0.94, 4.0)


func SetTaskStates(states: Array, status_note: String = "") -> void:
	_task_states = states.duplicate()
	if _note_label != null:
		_note_label.text = status_note


func HighlightControl(ctrl: Control, callout_text: String = "", accent: Color = Palette.ACCENT) -> void:
	_highlight_ctrl = ctrl
	_highlight_text = callout_text
	_highlight_color = accent
	if _spotlight != null:
		_spotlight.SetTarget(ctrl, callout_text, accent)


func ClearHighlight() -> void:
	HighlightControl(null, "")


func SetCollapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	if not _active:
		return
	_card.visible = not _collapsed
	_pill.visible = _collapsed
	if _collapsed:
		UiMotion.PopIn(_pill, 0.18, 0.92, 4.0)
	else:
		UiMotion.PopIn(_card, 0.18, 0.96, 6.0)


func HideGuide() -> void:
	_active = false
	_current_step = -1
	visible = false
	ClearHighlight()


func IsActive() -> bool:
	return _active and visible


func IsExpanded() -> bool:
	return _active and visible and not _collapsed


func CurrentStep() -> int:
	return _current_step


func CardBottomY() -> float:
	return 112.0


func Tick(dt: float) -> void:
	if not _active or not visible:
		return
	_pulse_t += dt
	# 活泼打字机效果（0.45 秒快速吐字完毕，不让人等）
	if _line_label != null and _line_label.visible_ratio < 1.0:
		_type_t += dt
		_line_label.visible_ratio = clampf(_type_t / 0.42, 0.0, 1.0)
	# 幽灵工头头像轻轻呼吸晃动
	if _portrait != null:
		_portrait.pivot_offset = _portrait.size * 0.5
		_portrait.rotation = sin(_pulse_t * 3.2) * 0.055
	var glow := 0.5 + 0.5 * sin(_pulse_t * 4.0)
	if _card_style != null:
		_card_style.border_color = Palette.BORDER_BRIGHT.lerp(Color(1.0, 0.94, 0.72), glow * 0.55)
	if _spotlight != null:
		_spotlight.Tick(dt, not _collapsed)


## 全屏非阻挡聚焦绘制层：在目标 HUD 按钮外画哥特鎏金发光框 + 简洁指向气泡。
class _SpotlightLayer:
	extends Control
	var _target: Control = null
	var _text: String = ""
	var _color: Color = Palette.ACCENT
	var _font: Font
	var _t: float = 0.0
	var _enabled: bool = true

	func Setup(bold_font: Font) -> void:
		_font = bold_font
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func SetTarget(ctrl: Control, text: String, col: Color) -> void:
		_target = ctrl
		_text = text
		_color = col
		queue_redraw()

	func Tick(dt: float, enabled: bool) -> void:
		_enabled = enabled
		if _target != null and is_instance_valid(_target) and _target.is_visible_in_tree():
			_t += dt
			queue_redraw()
		elif _target != null:
			queue_redraw()

	func _draw() -> void:
		if not _enabled or _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree():
			return
		var rect := _target.get_global_rect()
		if rect.size.x < 4.0 or rect.size.y < 4.0:
			return
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		var grow := 4.0 + pulse * 4.0

		var outer := rect.grow(grow + 4.0)
		draw_rect(outer, Color(_color.r, _color.g, _color.b, 0.18 + 0.14 * pulse), false, 4.0)
		var inner := rect.grow(grow)
		draw_rect(inner, Color(_color.r, _color.g, _color.b, 0.09 + 0.06 * pulse), true)
		draw_rect(inner, Color(_color.r, _color.g, _color.b, 0.96), false, 3.0)

		if _text.is_empty() or _font == null:
			return
		var font_sz := 14
		var text_sz := _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var pad_x := 14.0
		var pad_y := 8.0
		var box_sz := Vector2(text_sz.x + pad_x * 2.0, text_sz.y + pad_y * 2.0)
		var bob := sin(_t * 6.0) * 4.0
		var vp := size
		var place_left := inner.position.x > vp.x * 0.68 and inner.position.y > 70.0 and inner.end.y < vp.y - 120.0
		var place_above := inner.position.y > vp.y * 0.52

		var bx := 0.0
		var by := 0.0
		var arrow_pts := PackedVector2Array()
		if place_left:
			bx = maxf(14.0, inner.position.x - box_sz.x - 16.0 - bob)
			by = clampf(inner.get_center().y - box_sz.y * 0.5, 72.0, maxf(72.0, vp.y - box_sz.y - 134.0))
			var ay := clampf(inner.get_center().y, by + 12.0, by + box_sz.y - 12.0)
			arrow_pts = PackedVector2Array([
				Vector2(bx + box_sz.x + 10.0, ay),
				Vector2(bx + box_sz.x - 1.0, ay - 7.0),
				Vector2(bx + box_sz.x - 1.0, ay + 7.0),
			])
		elif place_above:
			bx = clampf(inner.get_center().x - box_sz.x * 0.5, 14.0, maxf(14.0, vp.x - box_sz.x - 14.0))
			by = maxf(14.0, inner.position.y - box_sz.y - 16.0 - bob)
			var ax := clampf(inner.get_center().x, bx + 14.0, bx + box_sz.x - 14.0)
			arrow_pts = PackedVector2Array([
				Vector2(ax, by + box_sz.y + 10.0),
				Vector2(ax - 7.0, by + box_sz.y - 1.0),
				Vector2(ax + 7.0, by + box_sz.y - 1.0),
			])
		else:
			bx = clampf(inner.get_center().x - box_sz.x * 0.5, 14.0, maxf(14.0, vp.x - box_sz.x - 14.0))
			by = minf(vp.y - box_sz.y - 14.0, inner.end.y + 16.0 + bob)
			var ax2 := clampf(inner.get_center().x, bx + 14.0, bx + box_sz.x - 14.0)
			arrow_pts = PackedVector2Array([
				Vector2(ax2, by - 10.0),
				Vector2(ax2 - 7.0, by + 1.0),
				Vector2(ax2 + 7.0, by + 1.0),
			])

		var bubble := Rect2(Vector2(bx, by), box_sz)
		draw_rect(bubble.grow(2.0), Color(0.03, 0.015, 0.05, 0.85), true)
		draw_rect(bubble, _color, true)
		draw_rect(bubble, Color(1.0, 0.96, 0.82, 0.96), false, 2.0)
		if arrow_pts.size() == 3:
			draw_colored_polygon(arrow_pts, _color)
		var ascent := _font.get_ascent(font_sz)
		draw_string(_font, Vector2(bx + pad_x, by + pad_y + ascent - 2.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0.08, 0.04, 0.02))
