class_name CodexPanel
extends Control
## 工场手记（图鉴与规律发现录）：纯 UI 表现层，数据全部来自 GameData 与 Codex。
## 四个页签：发现录（6 条物理规律）/ 怪机器（5 种鬼）/ 机关与物流 / 外敌·魅。

signal Closed

var _codex: Codex
var _bold: Font
var _panel: PanelContainer
var _tab_buttons: Dictionary = {}
var _active_tab: String = "discoveries"
var _scroll_box: VBoxContainer
var _count_label: Label


func Setup(codex_ref: Codex, bold_font: Font) -> void:
	_codex = codex_ref
	_bold = bold_font if bold_font != null else ThemeFactory.BoldFont()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func Open(tab: String = "") -> void:
	if not tab.is_empty():
		_active_tab = tab
	_fit_panel_to_viewport()
	visible = true
	Refresh()
	if _panel != null:
		UiMotion.PopIn(_panel, 0.22, 0.93, 12.0)


func _fit_panel_to_viewport() -> void:
	if _panel == null:
		return
	var vp := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1150, 647)
	var pw := minf(900.0, maxf(540.0, vp.x - 48.0))
	var ph := minf(580.0, maxf(380.0, vp.y - 44.0))
	_panel.custom_minimum_size = Vector2(pw, ph)
	_panel.size = Vector2(pw, ph)


func Close() -> void:
	visible = false
	Closed.emit()


func Refresh() -> void:
	if _scroll_box == null:
		return
	var got := _codex.Count() if _codex != null else 0
	_count_label.text = "已收录规律  %d / %d" % [got, Codex.Total()]
	for key in _tab_buttons:
		var btn: Button = _tab_buttons[key]
		btn.set_pressed_no_signal(String(key) == _active_tab)
	for child in _scroll_box.get_children():
		child.queue_free()
	match _active_tab:
		"discoveries":
			_fill_discoveries()
		"ghosts":
			_fill_catalog_kinds(["ghost"])
		"machines":
			_fill_catalog_kinds(["mechanism", "deck", "belt", "swapper", "crystal"])
		"enemies":
			_fill_enemies()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.020, 0.032, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var wrap := CenterContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wrap)

	var panel := PanelContainer.new()
	_panel = panel
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size = Vector2(880, 560)
	wrap.add_child(panel)
	resized.connect(_fit_panel_to_viewport)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var title := _label("工场手记", 26, Palette.TEXT, true)
	title.add_theme_font_override("font", ThemeFactory.DisplayFont())
	head.add_child(title)
	_count_label = _label("已收录规律  0 / %d" % Codex.Total(), 13, Palette.ACCENT, true)
	_count_label.add_theme_font_override("font", ThemeFactory.MonoFont())
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_count_label)
	var close := Button.new()
	close.text = "关闭 (J / Esc)"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(128, 34)
	close.pressed.connect(Close)
	UiMotion.AttachButtonJuice(close)
	head.add_child(close)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	var tab_specs := [
		["discoveries", "发现录 · 物理规律"],
		["ghosts", "怪机器 · 鬼 (%d)" % Codex.GhostTotal()],
		["machines", "机关 · 物流 · 容器"],
		["enemies", "外敌 · 魅"],
	]
	for spec in tab_specs:
		var tid := String(spec[0])
		var btn := Button.new()
		btn.text = String(spec[1])
		btn.toggle_mode = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 36)
		btn.pressed.connect(func():
			_active_tab = tid
			Refresh()
		)
		tabs.add_child(btn)
		_tab_buttons[tid] = btn

	var line := ColorRect.new()
	line.color = Palette.BORDER
	line.custom_minimum_size = Vector2(0, 1)
	col.add_child(line)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_scroll_box = VBoxContainer.new()
	_scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_scroll_box)


func _fill_discoveries() -> void:
	var intro := _label("在实战中亲手触发每种物理现象，即可把规律刻入本册。不靠背说明，全靠亲眼看见。", 13, Palette.MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll_box.add_child(intro)
	for entry in Codex.DISCOVERIES:
		var id := String(entry["id"])
		var found := _codex != null and _codex.IsDiscovered(id)
		var card := _card(Palette.ACCENT if found else Palette.BORDER)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		card.add_child(row)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 10)
		row.add_child(top)
		var badge := _label("✓ 已收录" if found else "○ 待发现", 12, Palette.ACCENT if found else Palette.MUTED, true)
		badge.custom_minimum_size = Vector2(74, 0)
		top.add_child(badge)
		top.add_child(_label(String(entry["title"]), 16, Palette.TEXT if found else Palette.MUTED, true))
		var body_text := String(entry["detail"]) if found else ("谜面：" + String(entry["clue"]))
		var body := _label(body_text, 13, Palette.TEXT if found else Palette.MUTED)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(body)
		_scroll_box.add_child(card)


func _fill_catalog_kinds(kinds: Array) -> void:
	for entry in GameData.Catalog():
		if not (entry is Dictionary):
			continue
		var kind := String(entry.get("kind", ""))
		if not kinds.has(kind):
			continue
		var id := String(entry.get("id", ""))
		var def := GameData.DefinitionFor(kind, id)
		if def.is_empty():
			continue
		var stripe := Palette.GHOST
		match kind:
			"mechanism":
				stripe = Palette.MECH
			"belt", "swapper":
				stripe = Color(0.47, 0.72, 0.82)
			"crystal":
				stripe = Palette.CRYSTAL
		var card := _card(stripe)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		card.add_child(v)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		v.add_child(top)
		top.add_child(_label(String(def.get("name", id)), 16, Palette.TEXT, true))
		var role := _label(String(def.get("role", "")), 12, stripe)
		role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		top.add_child(role)
		top.add_child(_label("造价 %d" % int(def.get("cost", 0)), 13, Palette.WARN, true))

		var stats := _label(_summary_stats(kind, def), 12, Palette.TEXT)
		stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(stats)
		var proverb := String(def.get("proverb", ""))
		if not proverb.is_empty():
			var p := _label("「%s」" % proverb, 12, Palette.MUTED)
			p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(p)
		_scroll_box.add_child(card)


func _fill_enemies() -> void:
	for item in Codex.ENEMY_ENTRIES:
		var card := _card(Palette.DANGER)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		v.add_child(top)
		top.add_child(_label(String(item["name"]), 16, Palette.TEXT, true))
		top.add_child(_label(String(item["tag"]), 12, Palette.WARN, true))
		var desc := _label(String(item["desc"]), 13, Palette.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(desc)
		_scroll_box.add_child(card)


func _summary_stats(kind: String, def: Dictionary) -> String:
	match kind:
		"ghost":
			var p: Dictionary = def.get("pulse", {})
			var s := "周期 %.2fs · 振幅 %.2f · 射程 %.1f · 充能 %d 颗 × %.0f" % [
				float(p.get("period", 2.0)), float(p.get("amplitude", 1.0)),
				float(p.get("range", 6.0)), int(p.get("charges_per_pulse", 1)),
				float(p.get("charge_amount", 2.0)),
			]
			var gk := String(def.get("kind", "tilt"))
			if gk == "multi":
				s += " · 需 %d 个支撑（可用长撬+顶足或底层顶升机+同层机关）" % int(def.get("tilt", {}).get("contacts_required", 2))
			elif gk == "relay":
				s += " · 被脉冲扫到后 %.2fs 中继再发" % float(def.get("relay", {}).get("delay", 0.12))
			elif gk == "topple":
				s += " · 被从背后推倒时砸向前方邻格（冲量 %.1f）" % float(def.get("link", {}).get("strike_torque", 4.0))
			elif gk == "brace":
				s += " · 站立时撑住倒向它的邻鬼（最多 %d 只），承重时才响" % int(def.get("link", {}).get("support_capacity", 2))
			elif gk == "oscillate":
				s += " · 挨砸荡起后 |ω|≥%.2f 持续发脉冲" % float(def.get("oscillate", {}).get("trigger_speed", 0.75))
			return s
		"mechanism":
			var eff := String(def.get("effect", "push"))
			var base := "每 %.1fs 耗 %.0f 鬼能" % [float(def.get("push_period", 2.0)), float(def.get("energy_per_push", 1.0))]
			match eff:
				"push":
					return base + " · 顶脚压直鬼，推背击倒锤鬼"
				"crank":
					return base + " · 沿朝向 %.1f 格线段同时顶住多只鬼" % float(def.get("reach", 2.3))
				"lift":
					return base + " · 穿透上方龙门机架垂直顶升上层鬼（计入多点支撑）"
			return base
		"deck":
			return "高架承重平台 · 叠建 L1/L2 立体机关 · 绝不阻塞底层物流与顶升机"
		"belt":
			if int(def.get("vertical", 0)) > 0:
				return "垂直向上 %.1f 格/秒 · 容量 %d · 将鬼晶直送高一层" % [float(def.get("speed", 1.4)), int(def.get("capacity", 2))]
			return "单向 %.1f 格/秒 · 容量 %d 颗 · 带面上的晶可被脉冲充能 · 按住拖拽连续铺设" % [
				float(def.get("speed", 1.4)), int(def.get("capacity", 2)),
			]
		"swapper":
			return "每 %.1fs 一次（抽 %.0f 能）· 青箭从前带取满晶塞机关，琥珀吐空晶回后带 · 换料不断电" % [
				float(def.get("swap_period", 1.0)), float(def.get("drain", 1.0)),
			]
		"crystal":
			return "容量 %.0f 单位 · 只存鬼能、外壳永久保留 · 拖到满槽机关可直接一键互换" % float(def.get("capacity", 5.0))
	return ""


func _card(stripe_color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.088, 0.122, 0.96)
	sb.border_color = Palette.BORDER
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.border_color = stripe_color
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p


func _label(text: String, size: int, color: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold and _bold != null:
		l.add_theme_font_override("font", _bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
