class_name TutorialGuide
extends Control
## 醒目、详尽的 8 步实战新手教程界面（纯 UI 表现层，不改 Sim 状态）。
##
## 组成：
##   1. 全屏非阻挡聚焦层（_SpotlightLayer）：围绕目标 HUD 控件绘制脉动金青发光框 + 跳动指向气泡；
##   2. 左上高对比主引导卡（_card）：发光琥珀金边框、8 段可点击进度条、大号雕版标题、
##      实时动态勾选的「本步任务」清单、详尽原理解析 + 按键胶囊、步进与折叠控制；
##   3. 折叠态发光胶囊（_pill）：玩家想腾出视野时可随时一键收起/展开。

signal NextRequested
signal PrevRequested
signal StepJumpRequested(step: int)
signal SkipRequested
signal GoNight1Requested

const STEP_COUNT := 8

const STEPS := [
	{
		"id": "welcome",
		"chapter": "欢迎与铁律",
		"title": "认识怪机器：鬼自己不会动",
		"lead": "用会干活的「怪机器（鬼）」发出脉冲守住中央红圈——漏进 10 只魅（或 1 只魅王）即判负。",
		"tasks": [
			"观察面前歪站的「翘脚鬼」：没有外力时它一动不动",
			"当前为「试机阶段」：物理实时运行、魅暂不刷出，零压力实验",
		],
		"why": "【第一铁律】所有鬼都是被动的，只认物理阈值。动力来自独立「机关」，电量来自可反复充能的「鬼晶」。准备好就点下方按钮开始！",
		"keys": ["WASD 移动", "右键拖动 环视", "Tab 切换视角"],
		"cta": "开始实战搭建  →",
		"manual_ok": true,
	},
	{
		"id": "view",
		"chapter": "双重视角",
		"title": "切到「上帝俯视」看清全局",
		"lead": "第一人称适合贴近观察受力脚（绿球）与身体（橙环）；搭建产线、拖曳挪位与看热力图时，俯视最清晰！",
		"tasks": [
			"按 Tab 键（或点顶部发光的「俯视布局」按钮）切换到上帝俯视",
		],
		"why": "俯视下可用 WASD 平移、Q/E 旋转镜头、滚轮缩放，还能直接按住左键拖拽机器挪位微调波场干涉；随时可再按 Tab 切回第一人称。",
		"keys": ["Tab / G 切视角", "Q/E 转镜头", "滚轮 缩放"],
		"cta": "已在俯视 · 下一步 →",
		"manual_ok": true,
	},
	{
		"id": "build_mech",
		"chapter": "动力机关",
		"title": "造一台「顶足机关」顶住翘脚",
		"lead": "翘脚鬼需要把翘起的那只脚压平才会立正。注意：顶脚 = 扶正，推到身体 = 推倒帮倒忙！",
		"tasks": [
			"点底部发光的「8 顶足机关」卡片（快捷键 8，造价 6）",
			"放到翘脚鬼右侧金色光柱格，确认「顶住脚 ✓」后左键落子",
		],
		"why": "悬停鬼旁会自动对齐朝向；按 R 可旋转，放错可左键选中后按 R 免费旋转，或按 Del 拆除返还 70% 预算。",
		"keys": ["快捷键 8 顶足机关", "R 旋转朝向", "Del 拆除返 70%"],
		"cta": "下一步 →",
		"manual_ok": false,
	},
	{
		"id": "insert_crystal",
		"chapter": "能源注入",
		"title": "把「充能鬼晶」插进机关槽",
		"lead": "机关没电不会动！地上亮青色的是已充能鬼晶（5/5），暗淡的是空晶（0/5）。",
		"tasks": [
			"左键按住青色光柱标出的「充能鬼晶」（或单击拿起）",
			"直接拖到金色光柱标出的「顶足机关」上松手插槽",
		],
		"why": "鬼晶是循环容器——用光后空壳会留下。以后换电时，拿着满晶直接点满槽机关可「一键互换」；右键机关可取出旧晶。",
		"keys": ["左键拖晶 直接入槽", "满槽直拖 一键互换", "右键 取晶"],
		"cta": "下一步 →",
		"manual_ok": false,
	},
	{
		"id": "pulse_loop",
		"chapter": "自持闭环",
		"title": "见证「立正 → 脉冲 → 自动充能」",
		"lead": "顶足发力压平翘脚，翘脚鬼立正并每 2.0 秒发出一圈脉冲波——同时完成伤害与充能！",
		"tasks": [
			"等待翘脚鬼立正并发出第一次脉冲（地面亮起橙色热力图）",
			"留意脉冲射出青色能量弧，自动给地上空鬼晶补充电量",
		],
		"why": "看右侧「共振指数」：单只鬼峰值约 1.00（橙色伤害区，持续扣血），还达不到 1.45 的「清场线」。下一步我们叠出清场线！",
		"keys": ["橙色区 持续伤魅", "青色弧 自动充能", "右侧 共振读数"],
		"cta": "明白闭环 · 下一步 →",
		"manual_ok": true,
	},
	{
		"id": "clear_line",
		"chapter": "波场干涉",
		"title": "双鬼同相叠波：烧出「金白清场线」",
		"lead": "核心爽点「一拱全爆」：两只同周期（2.0s）鬼并肩立正，脉冲相干叠加 ≥ 1.45，地面亮出金白等高线！",
		"tasks": [
			"选底部「1 翘脚鬼」（造价 10），放到第 1 只鬼附近光柱格",
			"再为它配一台「8 顶足机关」（造价 6）对准翘脚",
			"插入地上另一颗充能晶，让右侧共振指数突破 1.45 清场线！",
		],
		"why": "清场线无视血量与护甲——踏入即瞬间抹杀！后期高甲「甲魅」与「魅王」全靠它秒杀。三只同频鬼同拍还会触发全场「机器共振」！",
		"keys": ["快捷键 1 翘脚鬼", "快捷键 8 顶足机关", "拖拽鬼 微调叠加区"],
		"cta": "下一步 →",
		"manual_ok": false,
	},
	{
		"id": "automation",
		"chapter": "自动物流",
		"title": "放一台「搬运手」实现自动换晶",
		"lead": "一颗满晶只能供机关跑约 10 秒——别靠手速硬撑！放一台搬运手替你自动周转电量。",
		"tasks": [
			"选底部发光的「搬运手」卡片（造价 8）",
			"放到机关与地上鬼晶之间（蓝圈罩住机关即可自动换晶）",
		],
		"why": "搬运手会自动把地上满晶换进缺电机关，旧空晶落回地上由脉冲重新充能！清波后还将解锁「传送带」与「装卸臂」打造永动产线。",
		"keys": ["搬运手 自动换晶", "清波解锁 传送带/装卸臂"],
		"cta": "下一步 →",
		"manual_ok": false,
	},
	{
		"id": "first_wave",
		"chapter": "实战守夜",
		"title": "正式开波：击退第一波魅！",
		"lead": "工场已就绪！右侧「下一波」与场边红柱预告：第 1 波魅将从西侧涌向中央红圈。",
		"tasks": [
			"按 F（或点顶部发光的「开始守夜」按钮）结束试机、正式开波",
			"清光全部第 1 波魅，完成新手实战教程！",
		],
		"why": "战斗中按空格/P 可随时暂停并免费挪阵，按 C 切 1×/2× 倍速，按 J 查工场手记；试机期间电量耗尽可点顶部「补满试机电量」免费充满。",
		"keys": ["F 立即开波", "空格/P 暂停调阵", "C 倍速", "J 手记"],
		"cta": "完成教程",
		"manual_ok": false,
	},
]

var _bold: Font
var _display: Font
var _mono: Font

var _spotlight: _SpotlightLayer
var _card: PanelContainer
var _card_style: StyleBoxFlat
var _pill: PanelContainer
var _pill_label: Label

var _step_badge: Label
var _chapter_badge: Label
var _title_label: Label
var _lead_label: Label
var _why_label: Label
var _task_box: VBoxContainer
var _keys_row: HBoxContainer
var _progress_btns: Array = []
var _prev_btn: Button
var _next_btn: Button
var _night1_btn: Button
var _status_note: Label

var _current_step: int = -1
var _task_states: Array = []
var _collapsed: bool = false
var _active: bool = false
var _not_night1: bool = false
var _pulse_t: float = 0.0
var _highlight_ctrl: Control = null
var _highlight_text: String = ""
var _highlight_color: Color = Palette.WARN


func Setup(bold_font: Font, display_font: Font, mono_font: Font) -> void:
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	_display = display_font if display_font != null else ThemeFactory.DisplayFont()
	_mono = mono_font if mono_font != null else ThemeFactory.MonoFont()

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_spotlight = _SpotlightLayer.new()
	_spotlight.Setup(_bold)
	add_child(_spotlight)

	_build_card()
	_build_pill()


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.anchor_left = 0.0
	_card.anchor_top = 0.0
	_card.anchor_right = 0.0
	_card.anchor_bottom = 0.0
	_card.offset_left = 16.0
	_card.offset_top = 96.0
	_card.offset_right = 406.0
	_card.offset_bottom = 524.0
	_card.custom_minimum_size = Vector2(390.0, 0.0)
	_card_style = _make_card_style(Palette.WARN)
	_card.add_theme_stylebox_override("panel", _card_style)
	add_child(_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)

	# 顶部醒目徽章行：✦ 新手教程 + 步数 + 章节 + 折叠 / 跳过
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)

	var tag_pill := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.22)
	tsb.border_color = Palette.WARN
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(6)
	tsb.content_margin_left = 8
	tsb.content_margin_right = 8
	tsb.content_margin_top = 2
	tsb.content_margin_bottom = 2
	tag_pill.add_theme_stylebox_override("panel", tsb)
	var tag_lbl := _lbl("✦ 新手教程", 12, Palette.WARN, true)
	tag_pill.add_child(tag_lbl)
	head.add_child(tag_pill)

	_step_badge = _mono_lbl("1 / 8", 13, Color(1.0, 0.94, 0.76))
	head.add_child(_step_badge)

	_chapter_badge = _lbl("欢迎与铁律", 12, Palette.ACCENT, true)
	_chapter_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_chapter_badge)

	var fold_btn := Button.new()
	fold_btn.text = "收起"
	fold_btn.focus_mode = Control.FOCUS_NONE
	fold_btn.custom_minimum_size = Vector2(46, 24)
	fold_btn.add_theme_font_size_override("font_size", 11)
	fold_btn.pressed.connect(func(): SetCollapsed(true))
	UiMotion.AttachButtonJuice(fold_btn)
	head.add_child(fold_btn)

	var skip_btn := Button.new()
	skip_btn.text = "跳过"
	skip_btn.tooltip_text = "结束新手教程（随时可在顶部「教程」或 H 帮助中重开）"
	skip_btn.focus_mode = Control.FOCUS_NONE
	skip_btn.custom_minimum_size = Vector2(46, 24)
	skip_btn.add_theme_font_size_override("font_size", 11)
	skip_btn.pressed.connect(func(): SkipRequested.emit())
	UiMotion.AttachButtonJuice(skip_btn)
	head.add_child(skip_btn)

	# 8 段交互式进度条（可直接点选跳步复习）
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 4)
	col.add_child(prog_row)
	_progress_btns.clear()
	for i in STEP_COUNT:
		var seg := Button.new()
		seg.text = str(i + 1)
		seg.tooltip_text = "第 %d 步：%s" % [i + 1, String(STEPS[i]["title"])]
		seg.focus_mode = Control.FOCUS_NONE
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.custom_minimum_size = Vector2(0, 22)
		seg.add_theme_font_size_override("font_size", 11)
		seg.add_theme_font_override("font", _mono)
		var idx := i
		seg.pressed.connect(func(): StepJumpRequested.emit(idx))
		prog_row.add_child(seg)
		_progress_btns.append(seg)

	# 大号雕版标题
	_title_label = Label.new()
	_title_label.add_theme_font_override("font", _display)
	_title_label.add_theme_font_size_override("font_size", 21)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.custom_minimum_size = Vector2(360.0, 0.0)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_title_label)

	# 核心导语
	_lead_label = _lbl("", 13, Palette.TEXT)
	_lead_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lead_label.custom_minimum_size = Vector2(360.0, 0.0)
	col.add_child(_lead_label)

	# 醒目的「本步任务」行动框（左金条 + 实时动态勾选）
	var task_panel := PanelContainer.new()
	var tpsb := StyleBoxFlat.new()
	tpsb.bg_color = Color(0.065, 0.095, 0.132, 0.96)
	tpsb.border_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.72)
	tpsb.set_border_width_all(1)
	tpsb.border_width_left = 4
	tpsb.set_corner_radius_all(8)
	tpsb.content_margin_left = 10
	tpsb.content_margin_right = 10
	tpsb.content_margin_top = 7
	tpsb.content_margin_bottom = 7
	task_panel.add_theme_stylebox_override("panel", tpsb)
	col.add_child(task_panel)

	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 5)
	task_panel.add_child(tcol)
	tcol.add_child(_lbl("▸ 本步操作目标", 11, Palette.WARN, true))
	_task_box = VBoxContainer.new()
	_task_box.add_theme_constant_override("separation", 4)
	tcol.add_child(_task_box)

	# 实时反馈提示行（如方向放反、还差多少场强等）
	_status_note = _lbl("", 12, Palette.ACCENT, true)
	_status_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_note.custom_minimum_size = Vector2(360.0, 0.0)
	_status_note.visible = false
	col.add_child(_status_note)

	# 详细机制说明块
	var why_panel := PanelContainer.new()
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = Color(0.028, 0.058, 0.084, 0.92)
	wsb.border_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.35)
	wsb.set_border_width_all(1)
	wsb.border_width_left = 3
	wsb.set_corner_radius_all(7)
	wsb.content_margin_left = 9
	wsb.content_margin_right = 9
	wsb.content_margin_top = 6
	wsb.content_margin_bottom = 6
	why_panel.add_theme_stylebox_override("panel", wsb)
	col.add_child(why_panel)

	_why_label = _lbl("", 12, Color(0.76, 0.88, 0.94))
	_why_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_why_label.custom_minimum_size = Vector2(336.0, 0.0)
	why_panel.add_child(_why_label)

	# 按键胶囊行（定宽 HBox，避免 HFlowContainer 在最小尺寸计算时拉高卡片）
	_keys_row = HBoxContainer.new()
	_keys_row.add_theme_constant_override("separation", 6)
	col.add_child(_keys_row)

	# 若玩家不在第一夜打开教程，提供一键切回第一夜完整教学的快捷按钮
	_night1_btn = Button.new()
	_night1_btn.text = "前往「第一夜」体验完整教学场  →"
	_night1_btn.focus_mode = Control.FOCUS_NONE
	_night1_btn.custom_minimum_size = Vector2(0, 28)
	_night1_btn.add_theme_font_size_override("font_size", 12)
	_night1_btn.visible = false
	_night1_btn.pressed.connect(func(): GoNight1Requested.emit())
	UiMotion.AttachButtonJuice(_night1_btn)
	col.add_child(_night1_btn)

	# 底部导航按钮
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	col.add_child(nav)

	_prev_btn = Button.new()
	_prev_btn.text = "← 上一步"
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.custom_minimum_size = Vector2(92, 34)
	_prev_btn.add_theme_font_size_override("font_size", 12)
	_prev_btn.pressed.connect(func(): PrevRequested.emit())
	UiMotion.AttachButtonJuice(_prev_btn)
	nav.add_child(_prev_btn)

	_next_btn = Button.new()
	_next_btn.text = "下一步 →"
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.custom_minimum_size = Vector2(0, 34)
	_next_btn.add_theme_font_size_override("font_size", 13)
	_next_btn.add_theme_stylebox_override("normal", _cta_style(false))
	_next_btn.add_theme_stylebox_override("hover", _cta_style(true))
	_next_btn.add_theme_color_override("font_color", Color(0.04, 0.04, 0.02))
	_next_btn.add_theme_color_override("font_hover_color", Color(0.02, 0.02, 0.01))
	_next_btn.pressed.connect(func(): NextRequested.emit())
	UiMotion.AttachButtonJuice(_next_btn, 1.03)
	nav.add_child(_next_btn)


func _build_pill() -> void:
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_pill.anchor_left = 0.0
	_pill.anchor_top = 0.0
	_pill.anchor_right = 0.0
	_pill.anchor_bottom = 0.0
	_pill.offset_left = 16.0
	_pill.offset_top = 96.0
	_pill.offset_right = 376.0
	_pill.offset_bottom = 138.0
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.08, 0.11, 0.96)
	psb.border_color = Palette.WARN
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 12
	psb.content_margin_right = 8
	psb.content_margin_top = 5
	psb.content_margin_bottom = 5
	psb.shadow_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.35)
	psb.shadow_size = 10
	_pill.add_theme_stylebox_override("panel", psb)
	_pill.visible = false
	add_child(_pill)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_pill.add_child(row)
	_pill_label = _lbl("✦ 新手教程 · 1/8", 13, Palette.WARN, true)
	_pill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_pill_label)
	var exp := Button.new()
	exp.text = "展开教程"
	exp.focus_mode = Control.FOCUS_NONE
	exp.custom_minimum_size = Vector2(76, 26)
	exp.add_theme_font_size_override("font_size", 11)
	exp.pressed.connect(func(): SetCollapsed(false))
	UiMotion.AttachButtonJuice(exp)
	row.add_child(exp)


## 展示指定步骤（0..STEP_COUNT-1），支持动态勾选子目标与实时诊断提示。
func ShowStep(step: int, task_states: Array = [], status_note: String = "", not_night1: bool = false) -> void:
	if step < 0 or step >= STEPS.size():
		return
	var step_changed := (step != _current_step) or not _active
	_active = true
	_current_step = step
	_not_night1 = not_night1
	visible = true

	var data: Dictionary = STEPS[step]
	_step_badge.text = "第 %d / %d 步" % [step + 1, STEP_COUNT]
	_chapter_badge.text = "·  " + String(data.get("chapter", ""))
	_title_label.text = String(data.get("title", ""))
	_lead_label.text = String(data.get("lead", ""))
	_why_label.text = String(data.get("why", ""))
	_pill_label.text = "✦ 教程 %d/%d · %s" % [step + 1, STEP_COUNT, String(data.get("chapter", ""))]
	_night1_btn.visible = _not_night1
	_prev_btn.disabled = step <= 0
	_next_btn.text = String(data.get("cta", "下一步 →"))

	SetTaskStates(task_states, status_note)
	_rebuild_keys(data.get("keys", []))
	_refresh_progress_segments()

	_card.visible = not _collapsed
	_pill.visible = _collapsed
	_fit_card_height()

	if step_changed:
		if not _collapsed:
			UiMotion.SlideIn(_card, Vector2(-18.0, 0.0), 0.22)
		else:
			UiMotion.PopIn(_pill, 0.20, 0.94, 4.0)


## 实时更新当前步骤的子任务完成勾选态与实时反馈文案（无闪烁）。
func SetTaskStates(states: Array, status_note: String = "") -> void:
	if _current_step < 0 or _current_step >= STEPS.size():
		return
	var tasks: Array = STEPS[_current_step].get("tasks", [])
	_task_states = states.duplicate()
	for c in _task_box.get_children():
		_task_box.remove_child(c)
		c.queue_free()
	for i in tasks.size():
		var done := i < states.size() and bool(states[i])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		var mark := _lbl("✓" if done else "▶", 13, Palette.ACCENT if done else Palette.WARN, true)
		mark.custom_minimum_size = Vector2(16, 0)
		row.add_child(mark)
		var txt := _lbl(String(tasks[i]), 13, Palette.ACCENT.lightened(0.18) if done else Color(0.96, 0.98, 1.0), not done)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(310.0, 0.0)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		_task_box.add_child(row)

	_status_note.text = status_note
	_status_note.visible = not status_note.is_empty()
	_fit_card_height()


## 严格锁定宽度 390px 并贴合实际内容高度，绝不被 autowrap 文本拉宽或拉长。
func _fit_card_height() -> void:
	if _card == null:
		return
	_card.offset_left = 16.0
	_card.offset_right = 406.0
	_card.offset_top = 96.0
	_card.size.x = 390.0
	call_deferred("_apply_card_height_deferred")


func _apply_card_height_deferred() -> void:
	if _card == null or not is_instance_valid(_card):
		return
	_card.offset_left = 16.0
	_card.offset_right = 406.0
	_card.offset_top = 96.0
	var h := clampf(_card.get_combined_minimum_size().y, 320.0, 480.0)
	_card.offset_bottom = 96.0 + h
	_card.size = Vector2(390.0, h)


## 设定要围绕高亮的 HUD 控件与悬浮引导气泡文案（传 null 清除高亮）。
func HighlightControl(ctrl: Control, callout_text: String = "", accent: Color = Palette.WARN) -> void:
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
		UiMotion.SlideIn(_card, Vector2(-14.0, 0.0), 0.18)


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


## 返回主引导卡当前的底边像素坐标，便于 HUD 避让凝视卡与详情面板。
func CardBottomY() -> float:
	if not IsExpanded() or _card == null:
		return 164.0
	return maxf(460.0, _card.position.y + _card.size.y + 10.0)


func Tick(dt: float) -> void:
	if not _active or not visible:
		return
	_pulse_t += dt
	var glow := 0.5 + 0.5 * sin(_pulse_t * 4.5)
	if _card_style != null:
		_card_style.border_color = Palette.WARN.lerp(Color(1.0, 0.92, 0.62), glow * 0.65)
		_card_style.shadow_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.22 + 0.24 * glow)
	if _spotlight != null:
		_spotlight.Tick(dt, not _collapsed)


func _rebuild_keys(keys: Array) -> void:
	for c in _keys_row.get_children():
		_keys_row.remove_child(c)
		c.queue_free()
	for k in keys:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.11, 0.16, 0.94)
		sb.border_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.58)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		p.add_theme_stylebox_override("panel", sb)
		var l := _mono_lbl(String(k), 11, Palette.ACCENT.lightened(0.16))
		p.add_child(l)
		_keys_row.add_child(p)


func _refresh_progress_segments() -> void:
	for i in _progress_btns.size():
		var btn: Button = _progress_btns[i]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		if i < _current_step:
			sb.bg_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.30)
			sb.border_color = Palette.ACCENT
			sb.set_border_width_all(1)
			btn.text = "✓"
			btn.add_theme_color_override("font_color", Palette.ACCENT.lightened(0.20))
		elif i == _current_step:
			sb.bg_color = Palette.WARN
			sb.border_color = Color(1.0, 0.94, 0.72)
			sb.set_border_width_all(1)
			btn.text = str(i + 1)
			btn.add_theme_color_override("font_color", Color(0.04, 0.03, 0.01))
		else:
			sb.bg_color = Color(0.05, 0.08, 0.12, 0.85)
			sb.border_color = Color(0.18, 0.28, 0.36, 0.65)
			sb.set_border_width_all(1)
			btn.text = str(i + 1)
			btn.add_theme_color_override("font_color", Palette.MUTED)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)


func _make_card_style(accent: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.052, 0.078, 0.96)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_top = 5
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 11
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.36)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _cta_style(hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.WARN.lightened(0.14) if hovered else Palette.WARN
	sb.border_color = Color(1.0, 0.95, 0.76)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.35)
	sb.shadow_size = 8
	return sb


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


## 全屏非阻挡聚焦绘制层：在指定 HUD 控件外围画发光脉动框 + 跳动指引标签气泡。
class _SpotlightLayer:
	extends Control
	var _target: Control = null
	var _text: String = ""
	var _color: Color = Palette.WARN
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
		var grow := 4.0 + pulse * 4.5

		# 外层扩散发光框
		var outer := rect.grow(grow + 4.0)
		draw_rect(outer, Color(_color.r, _color.g, _color.b, 0.14 + 0.14 * pulse), false, 4.0)

		# 主亮框 + 微透底色
		var inner := rect.grow(grow)
		draw_rect(inner, Color(_color.r, _color.g, _color.b, 0.08 + 0.06 * pulse), true)
		draw_rect(inner, Color(_color.r, _color.g, _color.b, 0.95), false, 3.0)

		# 四角加粗准星折角
		var c_len := minf(16.0, minf(inner.size.x, inner.size.y) * 0.35)
		var bright := Color(1.0, 0.96, 0.80, 0.98)
		var p00 := inner.position
		var p10 := Vector2(inner.end.x, inner.position.y)
		var p01 := Vector2(inner.position.x, inner.end.y)
		var p11 := inner.end
		draw_line(p00, p00 + Vector2(c_len, 0), bright, 3.5)
		draw_line(p00, p00 + Vector2(0, c_len), bright, 3.5)
		draw_line(p10, p10 + Vector2(-c_len, 0), bright, 3.5)
		draw_line(p10, p10 + Vector2(0, c_len), bright, 3.5)
		draw_line(p01, p01 + Vector2(c_len, 0), bright, 3.5)
		draw_line(p01, p01 + Vector2(0, -c_len), bright, 3.5)
		draw_line(p11, p11 + Vector2(-c_len, 0), bright, 3.5)
		draw_line(p11, p11 + Vector2(0, -c_len), bright, 3.5)

		if _text.is_empty() or _font == null:
			return
		var font_sz := 14
		var text_sz := _font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz)
		var pad_x := 14.0
		var pad_y := 8.0
		var box_sz := Vector2(text_sz.x + pad_x * 2.0, text_sz.y + pad_y * 2.0)
		var bob := sin(_t * 6.0) * 5.0
		var vp := size
		var place_above := inner.position.y > vp.y * 0.52
		var place_left := inner.end.x > vp.x - 160.0 and not place_above and inner.size.y > 220.0

		var bx := clampf(inner.get_center().x - box_sz.x * 0.5, 14.0, maxf(14.0, vp.x - box_sz.x - 14.0))
		var by := 0.0
		var arrow_pts := PackedVector2Array()
		if place_left:
			bx = maxf(14.0, inner.position.x - box_sz.x - 18.0 - bob)
			by = clampf(inner.position.y + 158.0, 14.0, maxf(14.0, vp.y - box_sz.y - 14.0))
			var ay := by + box_sz.y * 0.5
			arrow_pts = PackedVector2Array([
				Vector2(bx + box_sz.x + 11.0, ay),
				Vector2(bx + box_sz.x - 1.0, ay - 7.0),
				Vector2(bx + box_sz.x - 1.0, ay + 7.0),
			])
		elif place_above:
			by = maxf(14.0, inner.position.y - box_sz.y - 16.0 - bob)
			var ax := clampf(inner.get_center().x, bx + 14.0, bx + box_sz.x - 14.0)
			arrow_pts = PackedVector2Array([
				Vector2(ax, by + box_sz.y + 11.0),
				Vector2(ax - 8.0, by + box_sz.y - 1.0),
				Vector2(ax + 8.0, by + box_sz.y - 1.0),
			])
		else:
			by = minf(vp.y - box_sz.y - 14.0, inner.end.y + 16.0 + bob)
			var ax2 := clampf(inner.get_center().x, bx + 14.0, bx + box_sz.x - 14.0)
			arrow_pts = PackedVector2Array([
				Vector2(ax2, by - 11.0),
				Vector2(ax2 - 8.0, by + 1.0),
				Vector2(ax2 + 8.0, by + 1.0),
			])

		var bubble := Rect2(Vector2(bx, by), box_sz)
		draw_rect(bubble.grow(2.0), Color(0.01, 0.02, 0.03, 0.72), true)
		draw_rect(bubble, _color, true)
		draw_rect(bubble, bright, false, 2.0)
		if arrow_pts.size() == 3:
			draw_colored_polygon(arrow_pts, _color)
		var ascent := _font.get_ascent(font_sz)
		draw_string(_font, Vector2(bx + pad_x, by + pad_y + ascent - 2.0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0.03, 0.03, 0.02))
