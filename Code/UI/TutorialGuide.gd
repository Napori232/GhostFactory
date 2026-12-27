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

## 工场来历：幽灵工头在「工场手札」与教程开场讲述的世界观。
const STORY_TITLE := "阴间工场 · 幽灵工头的契约"
const STORY_LINES := [
	"冥府的锅炉早就熄了，只剩这座悬在暗红余烬之上的哥特工场还在空转。这里没有钟表，只有被役使的「鬼」——翘脚的瓷偶、抡锤的石像、悬而不落的摆钟、靠脉冲接力的孤魂——每一只都守着一条不肯妥协的怪脾气。",
	"你是被临时雇来守厂的幽灵。你推不动笨重的机器，却握得住唯一会自己回充能量的「鬼晶」。外头的「魅」正顺着雾气围拢，为首的魅王要拆掉这座城邦最后一根烟囱。",
	"这里没有配方表，只有脾气。看懂它，把力、电与轨道摆成一台会自己呼吸的机器，就能让它替你干活。",
]

## 键位总表：在教程「键位速查」与帮助面板中共享口径。
const KEY_REFERENCE := [
	["Tab / G", "第一人称观察 ↔ 上帝俯视布局"],
	["WASD", "第一人称飘移 / 俯视平移镜头"],
	["Space / Shift", "第一人称升空 / 下降"],
	["右键拖动 / 短按", "360° 环视 / 取晶或取消"],
	["滚轮 · Q / E · Home", "凑近缩放 · 俯视旋转 · 复位镜头"],
	["1–9 / B / N / T / U / 0", "选蓝图卡：鬼 / 机关 / 传送带 / 装卸臂 / 机架 / 升降梯 / 鬼晶"],
	["左键 · R", "放置与拖铺轨道 · 旋转朝向（选中可免费原地旋转）"],
	["X · Del · Shift+右键", "拆除模式（按住连拆）· 秒拆"],
	["F · C · P", "结束试机 / 提前开波 · 倍速 · 暂停"],
	["[ / ] · Z", "切换施工层 L0/L1/L2 · 层切透视"],
	["J · H · F1 · Esc", "工场手记 · 帮助 · Debug 面板 · 菜单"],
]

const STEPS := [
	{
		"id": "insert_crystal",
		"chapter": "1 · 通电开工",
		"title": "拖入发光鬼晶",
		"line": "把发光【鬼晶】(4格电)按住，拖进右边顶足机槽里！",
		"detail": "鬼晶是工场唯一的供能容器：机关每推一次耗 1 格电，耗尽后会把空晶吐回地上；附近发波的鬼会给空晶重新充能。空手时短按右键或按 Del 可取下鬼晶。",
		"keys": "左键拖晶入槽 · 右键短按取晶 · R 旋转",
	},
	{
		"id": "first_kill",
		"chapter": "2 · 炸怪爆币",
		"title": "看光波赚魂币",
		"line": "看！小魅撞进光圈就会炸碎并爆出【魂币】～",
		"detail": "单只鬼的脉冲只能慢慢磨血；把多只同频鬼排进同一片场强，叠过清场线就能一拱全爆。击碎魅掉落魂币，用来买升级、扩建厂区与召唤魅王。按 F 可结束试机或提前开波。",
		"keys": "F 开波 · C 倍速 · P 暂停",
	},
	{
		"id": "automation",
		"chapter": "3 · 自动物流",
		"title": "一笔拖出传送带闭环",
		"line": "按住左键紧贴顶足机一笔拖一圈【传送带】闭环，轨道亮金青流光就永动啦！",
		"detail": "紧贴机关画一个 2×2 闭合环，放 1～2 颗备用鬼晶上带，轨道亮起金青流光即接通：空晶被带出 → 经过鬼的脉冲充满 → 自动吸回机关槽。按 B 选传送带，按 R 旋转，拖晶时左键直入槽位。",
		"keys": "B 传送带 · N 装卸臂 · 左键拖铺 · R 旋转",
	},
	{
		"id": "first_upgrade",
		"chapter": "4 · 增量升级",
		"title": "买一次轨道超频",
		"line": "点亮起的【轨道超频】，看看黄铜滚轴传送带直接飙车！",
		"detail": "魂币不只是用来铺更多机器，投入右侧升级栏可以提升轨道转速、鬼晶容量与脉冲强度。升级是永久增量的，越早投资回流越快；悬停右侧条目可查看具体增益。",
		"keys": "J 工场手记 · H 帮助速查",
	},
	{
		"id": "expand_city",
		"chapter": "5 · 城邦扩张",
		"title": "扩建工场地盘",
		"line": "买【扩建厂区】，把地盘变大并解锁高塔建造！",
		"detail": "厂区从中央 5×5 起步，每买一次【扩建厂区】向外扩一圈，同时解锁更高楼层的机架与更多鬼位。地方不够时优先向上叠层，而不是把机器摊得太远——链路越长越容易断供。",
		"keys": "Tab / G 切俯视全局规划 · WASD 平移 · 滚轮缩放",
	},
	{
		"id": "stack_tower",
		"chapter": "6 · 立体叠塔",
		"title": "切二层盖高塔",
		"line": "点右下【▶】切二层盖高塔，切回一层会自动隐藏上层不挡视线！",
		"detail": "先用 T 放龙门机架承重，再切到 L1/L2 在机架上摆鬼；机架不阻塞底层，顶升机可以从下方穿架直顶上层鬼，升降梯把满晶送上高塔，装卸臂支持跨 ±1 层换晶。切回底层自动隐藏上层，按 Z 可自由开关全塔透视。",
		"keys": "T 龙门机架 · U 升降梯 · [ / ] 切层 · Z 层切透视",
	},
	{
		"id": "summon_boss",
		"chapter": "7 · 挑翻魅王",
		"title": "召唤第 1 阶魅王",
		"line": "点左上角金色【⚔ 魅王】按钮召唤魅王！打爆它解锁新伙伴～",
		"detail": "自虐式压测：主动召唤阶位魅王检验城邦的清场火力，打爆后解锁新鬼与更高阶挑战。想拆掉布局重来时按 X 进入连续拆除模式，按住左键扫过即可批量拆并返回全额魂币。",
		"keys": "⚔ 魅王按钮 · X 连拆 · Del 秒拆 · Esc 菜单",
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
var _detail_label: Label
var _keys_label: Label
var _note_label: Label
var _assist_btn: Button
var _next_btn: Button
var _prev_btn: Button
var _journal: Control = null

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
	_build_journal()


func _build_dialogue_box() -> void:
	# 底部居中哥特对话框（稳稳悬在底部建造栏正上方，绝不遮挡舞台中心与右侧升级栏）
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 1.0
	_card.anchor_bottom = 1.0
	_card.offset_left = -356.0
	_card.offset_right = 356.0
	_card.offset_top = -332.0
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

	var journal_btn := Button.new()
	journal_btn.text = "📖 故事/键位"
	journal_btn.focus_mode = Control.FOCUS_NONE
	journal_btn.custom_minimum_size = Vector2(90, 24)
	journal_btn.add_theme_font_size_override("font_size", 12)
	journal_btn.pressed.connect(func(): _toggle_journal())
	top.add_child(journal_btn)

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
	_line_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vcol.add_child(_line_label)

	# 详细规则与力学说明：把「为什么这么摆」讲透，不靠死记硬背
	_detail_label = Label.new()
	_detail_label.text = ""
	_detail_label.add_theme_font_size_override("font_size", 12)
	_detail_label.add_theme_color_override("font_color", Color(0.84, 0.80, 0.88))
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vcol.add_child(_detail_label)

	# 本步相关快捷键：一行青色速记，随步骤切换
	_keys_label = Label.new()
	_keys_label.text = ""
	_keys_label.add_theme_font_size_override("font_size", 12)
	_keys_label.add_theme_color_override("font_color", Palette.SPIRIT)
	_keys_label.clip_text = true
	vcol.add_child(_keys_label)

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


## 工场手札：故事背景 + 完整键盘快捷键速查（教学途中随时可开，不打断流程）。
func _build_journal() -> void:
	_journal = Control.new()
	_journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_journal.mouse_filter = Control.MOUSE_FILTER_STOP
	_journal.visible = false
	add_child(_journal)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.015, 0.045, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_journal.add_child(dim)

	var wrap := CenterContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal.add_child(wrap)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(740, 0)
	panel.add_theme_stylebox_override("panel", ThemeFactory.GothicPanelStyle(Palette.BORDER_BRIGHT, Color(0.088, 0.064, 0.120, 0.98), 18, 14, 6))
	wrap.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "✦ " + STORY_TITLE
	title.add_theme_font_override("font", _display)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Palette.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(30, 28)
	close_btn.pressed.connect(func(): _journal.visible = false)
	head.add_child(close_btn)

	for line in STORY_LINES:
		var lbl := Label.new()
		lbl.text = String(line)
		lbl.add_theme_font_override("font", _dialogue)
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(0.97, 0.93, 0.86))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(lbl)

	var sep := ColorRect.new()
	sep.color = Palette.BORDER_BRIGHT
	sep.custom_minimum_size = Vector2(0, 2)
	col.add_child(sep)

	var ktitle := Label.new()
	ktitle.text = "⌨ 键盘快捷键速查"
	ktitle.add_theme_font_override("font", _display)
	ktitle.add_theme_font_size_override("font_size", 16)
	ktitle.add_theme_color_override("font_color", Palette.SPIRIT)
	col.add_child(ktitle)

	for row in KEY_REFERENCE:
		var line_box := HBoxContainer.new()
		line_box.add_theme_constant_override("separation", 10)
		var k := Label.new()
		k.text = String(row[0])
		k.add_theme_font_override("font", _mono)
		k.add_theme_font_size_override("font_size", 12)
		k.add_theme_color_override("font_color", Palette.ACCENT)
		k.custom_minimum_size = Vector2(210, 0)
		line_box.add_child(k)
		var d := Label.new()
		d.text = String(row[1])
		d.add_theme_font_size_override("font_size", 12)
		d.add_theme_color_override("font_color", Palette.TEXT)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line_box.add_child(d)
		col.add_child(line_box)

	var foot := Button.new()
	foot.text = "明白了，回到工场 (点此关闭)"
	foot.focus_mode = Control.FOCUS_NONE
	foot.custom_minimum_size = Vector2(0, 32)
	foot.add_theme_stylebox_override("normal", ThemeFactory.GothicButtonStyle("gold", false, true))
	foot.add_theme_stylebox_override("hover", ThemeFactory.GothicButtonStyle("gold", true, true))
	foot.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02))
	foot.pressed.connect(func(): _journal.visible = false)
	col.add_child(foot)


func _toggle_journal() -> void:
	if _journal != null:
		_journal.visible = not _journal.visible
		if _journal.visible:
			UiMotion.PopIn(_journal.get_child(1).get_child(0), 0.18, 0.96, 8.0)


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
	if _detail_label != null:
		_detail_label.text = String(data.get("detail", ""))
	if _keys_label != null:
		_keys_label.text = "⌨  " + String(data.get("keys", ""))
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
