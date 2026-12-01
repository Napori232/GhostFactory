class_name Hud
extends CanvasLayer
## HUD：波次 / 提前开波 / 倍速 / 预算 / 共振指数 / 建造栏 / 场强探针 / 手记 / 菜单 / 结算面板。
## 只读 Sim 的公开状态，所有操作通过信号交给 Main。

signal BuildRequested(kind: String, type_id: String)
signal PauseRequested
signal SpeedToggleRequested
signal SkipPrepRequested
signal PrepHoldToggled
signal LabRefillRequested
signal EndlessRequested
signal RestoreRequested
signal RestartRequested
signal TitleRequested
signal NextLevelRequested(level_id: String)
signal VariantRestartRequested
signal FirstNightRequested
signal LevelRequested(level_id: String)
signal ModifierSelected(modifier_id: String)
signal IntroDismissed
signal IntroTutorialRequested
signal TutorialSkipped
signal TutorialReplayRequested
signal TutorialNextRequested
signal TutorialPrevRequested
signal TutorialStepJumpRequested(step: int)
signal TutorialGoNight1Requested
signal DebugToggleRequested
signal DebugFlagChanged(key: String, enabled: bool)
signal DebugActionRequested(action: String, payload: Variant)
signal RemoveRequested(cell: Vector2i)
signal RotateRequested(cell: Vector2i)
signal EjectRequested(cell: Vector2i)
signal BeltPickRequested(cell: Vector2i)
signal EyeModeRequested
signal PlanModeRequested
signal LayerSelected(layer: int)
signal LayerSliceToggled
signal VolumeChanged(linear: float)
signal MuteToggled(muted: bool)
signal ShakeToggled(enabled: bool)

var sim: Sim
var _codex: Codex
var _meta: Dictionary = {}
var _root: Control
var _bold: Font
var _display: Font
var _mono: Font

var _title_label: Label
var _sub_label: Label
var _obj_label: Label
var _wave_value: Label
var _countdown_value: Label
var _wave_cd_box: Control
var _skip_prep_button: Button
var _hold_prep_button: Button
var _lab_bar: PanelContainer
var _lab_status: Label
var _lab_refill_btn: Button
var _lab_start_btn: Button
var _budget_value: Label
var _dots: Array = []
var _speed_button: Button
var _pause_button: Button
var _view_button: Button
var _plan_button: Button

var _gauge: ResonanceGauge
var _peak_value: Label
var _standing_value: Label
var _enemy_value: Label
var _wave_preview: Label
var _armor_taught: bool = false

var _buttons: Dictionary = {}
var _button_kinds: Dictionary = {}
var _level_unlock_wave: Dictionary = {}  # type_id -> wave_index (0 = initial, >0 = reward after wave i)
var _hint_label: Label
var _held_slot: HeldSlot
var _held_panel: PanelContainer
var _probe_panel: PanelContainer
var _probe_label: Label
var _territory_value: Label
var _outlaw_box: Control
var _pressure_box: Control
var _outlaw_value: Label
var _pressure_value: Label
var _build_bar: PanelContainer
var _right_panel: PanelContainer
var _hint_panel: PanelContainer
var _top_panel: PanelContainer
var _eye_bar: PanelContainer
var _layer_bar: PanelContainer
var _layer_buttons: Array = []
var _layer_slice_btn: Button
var _active_layer: int = 0
var _max_layers: int = 1
var _layer_slice: bool = false
var _selected_type_id: String = ""
var _reticle: Control
var _reticle_ticks: Array = []
var _reticle_tag: Label
var _gaze_panel: PanelContainer
var _gaze_title: Label
var _gaze_badge: Label
var _gaze_body: Label
var _gaze_foot: Label
var _gaze_cell: Vector2i = Vector2i(-999, -999)
var _gaze_layer: int = 0
var _gaze_suppressed: bool = false
var _plan_bar: PanelContainer
var _plan_preview: Label
var _inspector: PanelContainer
var _ins_name: Label
var _ins_role: Label
var _ins_stats: Label
var _ins_hint: Label
var _ins_rotate: Button
var _ins_remove: Button
var _ins_eject: Button
var _inspector_cell: Vector2i = Vector2i(-999, -999)
var _inspector_layer: int = 0

var _intro: Control
var _intro_home: Control
var _intro_select: Control
var _intro_continue: Button
var _intro_continue_sub: Label
var _intro_progress: Label
var _intro_mute_btn: Button
var _intro_cards: Dictionary = {}
var _intro_tags: Dictionary = {}
var _intro_badges: Dictionary = {}
var _intro_stats: Dictionary = {}
var _intro_actions: Dictionary = {}
var _intro_nums: Dictionary = {}
var _intro_maps: Dictionary = {}
var _intro_mod_buttons: Dictionary = {}
var _sel_diff_banner: PanelContainer
var _sel_diff_title: Label
var _sel_diff_desc: Label
var _sel_diff_progress: Label
var _sel_diff_bar: ProgressBar
var _sel_header_pill: Label
var _sel_grid: GridContainer
var _active_intro_mod: String = ""
var _eye_mode: bool = false
var _plan_mode: bool = false
var _speed_mult: float = 1.0
var _muted: bool = false
var _volume: float = 0.8
var _shake_enabled: bool = true

var _overlay: Control
var _overlay_panel: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_button: Button
var _overlay_endless_btn: Button
var _overlay_button2: Button
var _overlay_title_btn: Button
var _help: Control
var _help_panel: PanelContainer
var _codex_panel: CodexPanel
var _menu: Control
var _menu_panel: PanelContainer
var _menu_vol_slider: HSlider
var _menu_vol_label: Label
var _menu_mute_check: CheckButton
var _menu_shake_check: CheckButton
var _menu_debug_check: CheckButton
var _tut_top_btn: Button
var _debug_top_btn: Button
var _last_budget: int = -1
var _last_wave_idx: int = -1
var _last_held_vis: bool = false
var _last_gaze_anim_cell: Vector2i = Vector2i(-999, -999)

var _toast_panel: PanelContainer
var _toast: Label
var _toast_t: float = 0.0
var _last_clear_toast: float = -10.0
var _banner: Label
var _flash: ColorRect
var _boss_panel: PanelContainer
var _boss_bar: ProgressBar
var _boss_label: Label

var _tut: Control
var tutorial_guide: TutorialGuide
var debug_panel: DebugPanel
var _tut_button: Control
var _tut_t: float = 0.0
var _res_bar: ProgressBar
var _res_label: Label


func Bind(sim_ref: Sim, codex_ref: Codex = null, meta_ref: Dictionary = {}) -> void:
	sim = sim_ref
	_codex = codex_ref
	_meta = meta_ref
	layer = 10
	_bold = ThemeFactory.BoldFont()
	_display = ThemeFactory.DisplayFont()
	_mono = ThemeFactory.MonoFont()

	_compute_level_pool()

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = ThemeFactory.BuildTheme()
	add_child(_root)

	_build_top_bar()
	_build_boss_bar()
	_build_right_panel()
	_build_hint()
	_build_probe()
	_build_bottom_bar()
	_build_held_slot()
	_build_inspector()
	_build_eye_bar()
	_build_layer_bar()
	_build_reticle()
	_build_gaze_panel()
	_build_plan_bar()
	_build_lab_bar()
	_build_tutorial()
	_build_toast()
	_build_clear_fx()
	_build_intro()
	_build_overlay()
	_build_help()
	_build_codex()
	_build_menu()
	_build_debug_panel()

	sim.events.HintChanged.connect(_on_hint_changed)
	sim.events.RunFailed.connect(_on_run_failed)
	sim.events.RunCleared.connect(_on_run_cleared)
	sim.events.WaveStarted.connect(_on_wave_started)
	sim.events.WaveCleared.connect(_on_wave_cleared)
	sim.events.EndlessStarted.connect(_on_endless_started)
	sim.events.EnemyBreached.connect(_on_enemy_breached)
	sim.events.EnemyKilled.connect(_on_enemy_killed)
	sim.events.ResonanceBurst.connect(_on_resonance_burst)
	sim.events.TerritoryExpanded.connect(_on_territory_expanded)
	sim.events.OutlawRazed.connect(_on_outlaw_razed)

	_on_hint_changed(sim.CurrentHintText())


## 同步元进度与设置（由 Main 在读档或解锁发现后调用）。
func SyncMeta(meta_ref: Dictionary) -> void:
	_meta = meta_ref
	var settings: Dictionary = _meta.get("settings", {})
	_volume = float(settings.get("volume", 0.8))
	_muted = bool(settings.get("muted", false))
	_shake_enabled = bool(settings.get("shake", true))
	_sync_settings_controls()
	_refresh_intro_meta()
	if _codex_panel != null and _codex_panel.visible:
		_codex_panel.Refresh()


func SetSpeedMult(mult: float) -> void:
	_speed_mult = mult
	if _speed_button != null:
		_speed_button.text = "%s× (C)" % DebugPanel._fmt_speed(mult)
		_speed_button.set_pressed_no_signal(mult > 1.5)
	if debug_panel != null:
		debug_panel.SetSpeedHighlight(mult)


## 更新底部轻量的「场强 / 放置探针」条。传空文本则隐藏。
func SetProbeText(text: String, accent: Color = Palette.ACCENT) -> void:
	if _probe_panel == null or _probe_label == null:
		return
	var show_probe := not text.is_empty() and not IsIntroVisible() and not IsModalOpen()
	_probe_panel.visible = show_probe
	if show_probe:
		_probe_label.text = text
		_probe_label.add_theme_color_override("font_color", accent)


## 更新第一人称凝视观察目标（悬停/指针指向的实体格与楼层）。
func SetGazeTarget(cell: Vector2i, _unused_flag: bool = false, suppress_card: bool = false, layer: int = 0) -> void:
	_gaze_cell = cell
	_gaze_layer = layer
	_gaze_suppressed = suppress_card
	_refresh_gaze()


## 更新 Z 轴施工楼层指示与层切透视状态（由 Main 在切换楼层 / Z 键切透视时调用）。
func SetLayerState(active_layer: int, max_layers: int, slice_mode: bool) -> void:
	_active_layer = active_layer
	_max_layers = max_layers
	_layer_slice = slice_mode
	_refresh_layer_bar()


func Refresh(dt: float) -> void:
	if sim == null:
		return
	var total := maxi(1, sim.waves.defs.size())
	var current := clampi(sim.waves.next_index + 1, 1, total)
	if sim.IsEndless():
		_wave_value.text = "无尽 %d" % current
		_wave_value.add_theme_color_override("font_color", Palette.WARN)
		_obj_label.text = "无尽守夜 · 漏 %d 只判负 · 魅王必拦" % sim.max_breaches
	else:
		_wave_value.text = "%d / %d" % [current, total]
	var is_prep := sim.waves.state == SimWaves.PREP and sim.run_state == Sim.PLAYING
	var is_lab := sim.IsLabPrep()
	var wave_tip := ""
	if is_lab:
		_countdown_value.text = "试机中"
		_countdown_value.add_theme_color_override("font_color", Palette.WARN)
		wave_tip = "下一波预告：\n" + _next_wave_text()
	elif is_prep:
		_countdown_value.text = "%d 秒" % int(ceil(sim.waves.time_to_wave))
		_countdown_value.add_theme_color_override("font_color", Palette.TEXT)
		wave_tip = "下一波预告：\n" + _next_wave_text()
	else:
		_countdown_value.text = "交战中"
		_countdown_value.add_theme_color_override("font_color", Palette.TEXT)
		wave_tip = "当前交战中 · 场上剩余 %d 只魅" % sim.enemies.size()
	if _wave_cd_box != null:
		_wave_cd_box.tooltip_text = wave_tip
	if _wave_preview != null:
		_wave_preview.text = _next_wave_text() if (is_lab or is_prep) else "交战中"
	if _skip_prep_button != null:
		_skip_prep_button.visible = is_prep and (is_lab or sim.waves.time_to_wave > 0.5)
	if _hold_prep_button != null:
		_hold_prep_button.visible = is_prep and sim.waves.next_index > 0
		_hold_prep_button.text = "恢复倒计时" if is_lab else "锁定调机"
		_hold_prep_button.set_pressed_no_signal(is_lab)
	if _lab_bar != null:
		var show_lab := is_lab and not IsIntroVisible() and not _plan_mode
		_lab_bar.visible = show_lab
		if show_lab:
			_refresh_lab_bar()
	var new_budget := sim.economy.budget
	_budget_value.text = str(new_budget)
	if _last_budget >= 0 and new_budget != _last_budget:
		var flash := Palette.ACCENT.lightened(0.30) if new_budget > _last_budget else Palette.WARN
		UiMotion.ValuePulse(_budget_value, flash, Palette.ACCENT, 1.18, 0.28)
	_last_budget = new_budget

	if _last_wave_idx >= 0 and current != _last_wave_idx:
		UiMotion.ValuePulse(_wave_value, Palette.WARN, Palette.TEXT, 1.16, 0.30)
	_last_wave_idx = current

	for i in _dots.size():
		var dot: Panel = _dots[i]
		var on := i < sim.breaches
		dot.self_modulate = Palette.DANGER if on else Color(0.34, 0.12, 0.16)

	if _right_panel != null and _right_panel.visible:
		_gauge.SetValues(sim.ResonanceIndex(), sim.DamageLine(), sim.ClearLine())
		_peak_value.text = "%.2f" % sim.ResonanceIndex()
		var standing := 0
		for id in sim.ghosts:
			if sim.ghosts[id].standing:
				standing += 1
		_standing_value.text = "%d / %d" % [standing, sim.ghosts.size()]
		_enemy_value.text = str(sim.enemies.size())
	if _territory_value != null:
		var rect := sim.grid.build_rect
		_territory_value.text = "%d×%d" % [rect.size.x, rect.size.y]
	if _outlaw_box != null:
		_outlaw_box.visible = sim.allow_outlaw
	if _pressure_box != null:
		_pressure_box.visible = sim.allow_outlaw
	_outlaw_value.text = str(sim.OutlawCount())
	_outlaw_value.add_theme_color_override("font_color", Palette.DANGER if sim.OutlawCount() > 0 else Palette.TEXT)
	_pressure_value.text = "+%d" % sim.WavePressureBonus()
	_pressure_value.add_theme_color_override("font_color", Palette.WARN if sim.WavePressureBonus() > 0 else Palette.MUTED)

	var boss: SimEnemy = null
	for id in sim.enemies:
		var e: SimEnemy = sim.enemies[id]
		if e.IsBoss():
			boss = e
			break
	_boss_panel.visible = boss != null and not IsIntroVisible()
	if boss != null:
		_boss_bar.max_value = boss.max_hp
		_boss_bar.value = boss.hp
		_boss_label.text = "魅王  %d / %d" % [int(ceil(boss.hp)), int(boss.max_hp)]

	var pause_key := "P" if _eye_mode else "空格"
	_pause_button.text = ("继续 (%s)" if sim.paused else "暂停 (%s)") % pause_key

	for type_id in _buttons:
		var card: BlueprintCard = _buttons[type_id]
		var kind := String(_button_kinds.get(type_id, "ghost"))
		var cost := sim.CostOf(kind, type_id)
		var unlocked := sim.economy.IsUnlocked(type_id)
		var in_pool := _level_unlock_wave.has(type_id)
		var lock_wave := int(_level_unlock_wave.get(type_id, 0))
		card.visible = unlocked or in_pool
		var def := GameData.DefinitionFor(kind, type_id)
		var stage := 2
		if kind == "ghost" and _codex != null:
			stage = _codex.GhostIntelStage(type_id)
		card.SyncState(def, cost, unlocked, sim.CanAffordBuild(kind, type_id), lock_wave, stage)
		var role := String(def.get("role", ""))
		var lock_note := ("\n[第 %d 波清空后解锁]" % lock_wave) if (not unlocked and lock_wave > 0) else ""
		if kind == "ghost" and stage < 2:
			var clue_line := Codex.GhostRiddle(type_id) if stage >= 1 else ("基本表象：%s\n在第一人称下贴近观察或选中它可进一步解析。" % Codex.GhostPeek(type_id))
			var title_tip := String(def.get("name", type_id)) if stage >= 1 else "未知鬼 · ？？？"
			card.tooltip_text = "%s\n造价 %d%s\n%s" % [title_tip, cost, lock_note, clue_line]
		else:
			card.tooltip_text = "%s\n%s\n造价 %d%s\n%s\n%s" % [
				String(def.get("name", type_id)),
				role,
				cost,
				lock_note,
				_stats_line(kind, def),
				String(def.get("proverb", "")),
			]

	if _res_bar != null and _right_panel != null and _right_panel.visible:
		var charge := clampf(sim.resonance_charge, 0.0, 1.0)
		_res_bar.value = charge * 100.0
		_res_label.text = "%d%%" % int(round(charge * 100.0))
		var col := Palette.WARN if charge >= 0.999 else Palette.ACCENT
		_res_label.add_theme_color_override("font_color", col)

	if _plan_preview != null and _plan_mode:
		_plan_preview.text = "下一波：" + _next_wave_text().replace("\n", " · ")

	if sim.held_crystal >= 0 and sim.crystals.has(sim.held_crystal):
		_held_slot.SetCrystal(sim.crystals[sim.held_crystal])
	else:
		_held_slot.Clear()
	if _held_panel != null:
		var show_held := _held_slot.visible and not IsIntroVisible()
		_held_panel.visible = show_held
		if show_held and not _last_held_vis:
			UiMotion.PopIn(_held_panel, 0.20, 0.90, 8.0)
		_last_held_vis = show_held
	if _hint_panel != null:
		_hint_panel.offset_left = 312.0 if (_held_panel != null and _held_panel.visible) else 16.0

	if _inspector.visible:
		_refresh_inspector()
	if _eye_mode:
		_refresh_gaze()

	# 动态避让顶部栏（魅王血条 / 平视全景条 / 试机阶段条），彻底杜绝 Toast 重叠
	if _toast_panel != null and _toast_panel.visible:
		var top_y := 98.0
		if _plan_bar != null and _plan_bar.visible:
			top_y = 176.0
		elif _lab_bar != null and _lab_bar.visible:
			top_y = 172.0
		elif _boss_panel != null and _boss_panel.visible:
			top_y = 160.0
		_toast_panel.offset_top = top_y
		_toast_panel.offset_bottom = top_y + 38.0
	if _toast_t > 0.0:
		_toast_t -= dt
		_toast_panel.modulate.a = clampf(_toast_t / 0.4, 0.0, 1.0)
		if _toast_t <= 0.0:
			_toast_panel.visible = false

	if _tut_button != null:
		_tut_t += dt
		_tut_button.modulate = Color(1, 1, 1, 0.78 + 0.22 * (0.5 + 0.5 * sin(_tut_t * 5.0)))
	if tutorial_guide != null:
		tutorial_guide.Tick(dt)
		var tut_exp := tutorial_guide.IsExpanded()
		if _gaze_panel != null:
			var gx := 418.0 if tut_exp else 16.0
			if absf(_gaze_panel.offset_left - gx) > 1.0:
				_gaze_panel.offset_left = gx
				_gaze_panel.offset_right = gx + 350.0
		if _inspector != null:
			var ix := 418.0 if tut_exp else 16.0
			if absf(_inspector.offset_left - ix) > 1.0:
				_inspector.offset_left = ix
				_inspector.offset_right = ix + 390.0
		if _lab_bar != null:
			var lx := -382.0 if tut_exp else -420.0
			if absf(_lab_bar.offset_left - lx) > 1.0:
				_lab_bar.offset_left = lx
				_lab_bar.offset_right = lx + 840.0
	if debug_panel != null:
		debug_panel.Tick(dt, _speed_mult)


func SetSelected(type_id: String) -> void:
	_selected_type_id = type_id
	for id in _buttons:
		var card: BlueprintCard = _buttons[id]
		card.SetSelected(String(id) == type_id)


func _on_card_clicked(kind: String, type_id: String) -> void:
	if type_id == _selected_type_id:
		BuildRequested.emit("", "")
	else:
		BuildRequested.emit(kind, type_id)


func ShowToast(text: String) -> void:
	_toast.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_t = 2.8
	UiMotion.PopIn(_toast_panel, 0.20, 0.94, 8.0)


func ShowIntro() -> void:
	_intro.visible = true
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_t = 0.0
	_set_play_ui_visible(false)
	_active_intro_mod = GameSession.modifier_id
	_refresh_intro_meta()
	ShowIntroHome(false)


## 切换到极简主页面（第 1 页）。
func ShowIntroHome(animate: bool = true) -> void:
	if _intro_home == null or _intro_select == null:
		return
	_intro_select.visible = false
	_intro_home.visible = true
	if animate:
		UiMotion.SlideIn(_intro_home, Vector2(-18.0, 0.0), 0.22)
	else:
		UiMotion.PopIn(_intro_home, 0.26, 0.96, 8.0)
	if _intro_continue != null:
		UiMotion.PulseAura(_intro_continue, true, 0.88, 1.0, 1.8)


## 切换到独立的关卡与难度选择页面（第 2 页）。不同难度拥有独立的色调、规则条与通关进度。
func ShowStageSelect(mod_id: String = "__keep__") -> void:
	if _intro_home == null or _intro_select == null:
		return
	if mod_id != "__keep__":
		_active_intro_mod = mod_id
		GameSession.modifier_id = mod_id
	if _intro_continue != null:
		UiMotion.PulseAura(_intro_continue, false)
	_intro_home.visible = false
	_intro_select.visible = true
	_refresh_intro_meta()
	UiMotion.SlideIn(_intro_select, Vector2(22.0, 0.0), 0.22)
	UiMotion.StaggerReveal(_intro_cards.values(), 0.05, 0.94, 0.24)


func IsStageSelectVisible() -> bool:
	return _intro != null and _intro.visible and _intro_select != null and _intro_select.visible


## 在选关页按 Esc 返回极简主页；若已在主页返回 false。
func HandleIntroEscape() -> bool:
	if IsStageSelectVisible():
		ShowIntroHome(true)
		return true
	return false


func _diff_theme(mod_id: String) -> Dictionary:
	match mod_id:
		"tight":
			return {
				"key": "tight",
				"name": "紧箍夜",
				"short": "紧箍",
				"title": "紧箍约束 · 预算 -30%",
				"desc": "初始与清波预算压缩三成，每台机关与鬼晶都要压出清场效率。",
				"color": Palette.WARN,
				"cta": "挑战紧箍  →",
			}
		"solo":
			return {
				"key": "solo",
				"name": "孤军夜",
				"short": "孤军",
				"title": "孤军约束 · 禁用自动搬运手",
				"desc": "移除近距自动换晶手，考验亲手周转鬼晶或搭建传送带物流。",
				"color": Color(0.74, 0.56, 1.0),
				"cta": "挑战孤军  →",
			}
		"rush":
			return {
				"key": "rush",
				"name": "催命夜",
				"short": "催命",
				"title": "催命约束 · 准备时间 -40%",
				"desc": "魅群逼近速度大幅加快，考验快速搭机与临场调阵节奏。",
				"color": Palette.DANGER,
				"cta": "挑战催命  →",
			}
		_:
			return {
				"key": "standard",
				"name": "标准夜",
				"short": "标准",
				"title": "标准工场 · 完整规则",
				"desc": "标准预算与准备节奏，适合自由试机、破译怪机器与首次守夜。",
				"color": Palette.ACCENT,
				"cta": "进入本夜  →",
			}


func _cleared_bucket_for(mod_id: String) -> Dictionary:
	var key := "standard" if mod_id.is_empty() else mod_id
	var by_mod: Variant = _meta.get("cleared_by_mod", {})
	if by_mod is Dictionary and (by_mod as Dictionary).has(key):
		var b: Variant = (by_mod as Dictionary)[key]
		if b is Dictionary:
			return b as Dictionary
	# 兼容旧档尚未迁移的情况
	var legacy: Variant = _meta.get("cleared_levels", {})
	if not (legacy is Dictionary):
		return {}
	var out: Dictionary = {}
	for lid in (legacy as Dictionary).keys():
		var rec: Variant = (legacy as Dictionary)[lid]
		if not (rec is Dictionary):
			continue
		if mod_id.is_empty():
			out[String(lid)] = rec
		else:
			var mods: Array = (rec as Dictionary).get("modifiers", [])
			if mods.has(mod_id):
				out[String(lid)] = rec
	return out


func _refresh_intro_meta() -> void:
	if _intro == null or sim == null:
		return
	var current := String(sim.level.get("id", "01"))
	var mod_id := _active_intro_mod
	var dt := _diff_theme(mod_id)
	var accent: Color = dt["color"]
	var total_levels := GameData.LevelIds().size()
	var active_bucket := _cleared_bucket_for(mod_id)
	var std_bucket := _cleared_bucket_for("")

	# 刷新 4 个难度标签按钮（各自显示独立通关数，互不混淆）
	for mid in _intro_mod_buttons:
		var m_str := String(mid)
		var btn: Button = _intro_mod_buttons[mid]
		var mdt := _diff_theme(m_str)
		var m_col: Color = mdt["color"]
		var m_cnt := _cleared_bucket_for(m_str).size()
		btn.text = "%s  %d/%d" % [String(mdt["name"]), m_cnt, total_levels]
		var is_cur := m_str == mod_id
		btn.set_pressed_no_signal(is_cur)
		btn.add_theme_stylebox_override("normal", _diff_tab_style(m_col, is_cur, false))
		btn.add_theme_stylebox_override("hover", _diff_tab_style(m_col, is_cur, true))
		btn.add_theme_stylebox_override("pressed", _diff_tab_style(m_col, true, false))
		btn.add_theme_color_override("font_color", m_col.lightened(0.22) if is_cur else Palette.MUTED)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", m_col.lightened(0.28))

	# 刷新当前难度横幅与进度条
	if _sel_diff_banner != null:
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(
			lerpf(0.030, accent.r, 0.08),
			lerpf(0.048, accent.g, 0.08),
			lerpf(0.072, accent.b, 0.08),
			0.94)
		bsb.border_color = Color(accent.r, accent.g, accent.b, 0.55)
		bsb.set_border_width_all(1)
		bsb.border_width_left = 4
		bsb.set_corner_radius_all(10)
		bsb.content_margin_left = 16
		bsb.content_margin_right = 16
		bsb.content_margin_top = 10
		bsb.content_margin_bottom = 10
		_sel_diff_banner.add_theme_stylebox_override("panel", bsb)
	if _sel_diff_title != null:
		_sel_diff_title.text = String(dt["title"])
		_sel_diff_title.add_theme_color_override("font_color", accent.lightened(0.18))
	if _sel_diff_desc != null:
		_sel_diff_desc.text = String(dt["desc"])
	if _sel_diff_progress != null:
		_sel_diff_progress.text = "%d / %d 夜" % [active_bucket.size(), total_levels]
		_sel_diff_progress.add_theme_color_override("font_color", accent)
	if _sel_diff_bar != null:
		_sel_diff_bar.max_value = maxi(1, total_levels)
		_sel_diff_bar.value = active_bucket.size()
		var pfill := StyleBoxFlat.new()
		pfill.bg_color = accent
		pfill.set_corner_radius_all(3)
		_sel_diff_bar.add_theme_stylebox_override("fill", pfill)
	if _sel_header_pill != null:
		_sel_header_pill.text = "%s · 已守住 %d / %d" % [String(dt["name"]), active_bucket.size(), total_levels]
		_sel_header_pill.add_theme_color_override("font_color", accent)

	# 刷新 4 张关卡卡：只展示「当前难度」的生效参数与独立通关态！
	var mod_def := GameData.Modifier(mod_id)
	for id in _intro_cards:
		var sid := String(id)
		var card: Panel = _intro_cards[id]
		var cleared_here := active_bucket.has(sid)
		var is_current := sid == current and mod_id == String(sim.level.get("active_modifier", {}).get("id", ""))
		card.add_theme_stylebox_override("panel", _card_style(false, is_current or cleared_here, accent))
		var num_lbl: Label = _intro_nums.get(id)
		if num_lbl != null:
			num_lbl.add_theme_color_override("font_color", accent if (cleared_here or is_current) else accent.darkened(0.28))
		var tag: Label = _intro_tags.get(id)
		if tag != null:
			if cleared_here:
				tag.text = "✓ 本难度已守住"
				tag.add_theme_color_override("font_color", accent)
			elif not mod_id.is_empty() and std_bucket.has(sid):
				tag.text = "标准已通 · 待挑战"
				tag.add_theme_color_override("font_color", Palette.MUTED)
			elif is_current:
				tag.text = "当前进度"
				tag.add_theme_color_override("font_color", Palette.WARN)
			else:
				tag.text = "未通关"
				tag.add_theme_color_override("font_color", Palette.MUTED.darkened(0.2))
			tag.visible = true
		var badge: Label = _intro_badges.get(id)
		if badge != null:
			if cleared_here and active_bucket[sid] is Dictionary:
				var rec: Dictionary = active_bucket[sid]
				var tags: Array = rec.get("tags", [])
				var best_b := int(rec.get("best_breaches", 0))
				var parts: Array = []
				if best_b == 0 and not tags.has("零漏"):
					parts.append("零漏")
				if not tags.is_empty():
					parts.append(" · ".join(tags.slice(0, 2)))
				badge.text = "✦ " + (" | ".join(parts) if not parts.is_empty() else "已通关")
				badge.add_theme_color_override("font_color", accent.lightened(0.15))
				badge.visible = true
			else:
				badge.visible = false
		var map_sketch = _intro_maps.get(id)
		if map_sketch != null:
			map_sketch.SetAccent(accent)
		var stat_lbl: Label = _intro_stats.get(id)
		if stat_lbl != null:
			var base_lvl := GameData.Level(sid)
			var eff_lvl := LevelModifier.Apply(base_lvl, mod_def) if not mod_def.is_empty() else base_lvl
			var waves: Array = eff_lvl.get("waves", [])
			var eff_budget := int(eff_lvl.get("budget", 0))
			var base_budget := int(base_lvl.get("budget", eff_budget))
			var extra_note := ""
			if mod_id == "tight" and eff_budget < base_budget:
				extra_note = "（-30%）"
			elif mod_id == "solo":
				extra_note = "  ·  禁用搬运手"
			elif mod_id == "rush":
				extra_note = "  ·  准备 -40%"
			stat_lbl.text = "%d 波  ·  预算 %d%s  ·  漏 %d 判负" % [
				waves.size(), eff_budget, extra_note, int(eff_lvl.get("max_breaches", 10)),
			]
			stat_lbl.add_theme_color_override("font_color", accent.lightened(0.25) if not mod_id.is_empty() else Palette.TEXT)
		var act_lbl: Label = _intro_actions.get(id)
		if act_lbl != null:
			act_lbl.text = String(dt["cta"])
			act_lbl.add_theme_color_override("font_color", accent)

	# 刷新极简主页按钮与底行档案
	if _intro_continue != null:
		var lvl_name := String(sim.level.get("name", "第一夜"))
		_intro_continue.text = "继续守夜  ·  %s" % lvl_name
	if _intro_continue_sub != null:
		var cur_mod_name := String(_diff_theme(GameSession.modifier_id)["name"])
		_intro_continue_sub.text = "当前：%s" % cur_mod_name
	if _intro_progress != null:
		var disc_cnt := _codex.Count() if _codex != null else (_meta.get("discoveries", []) as Array).size()
		var endless_best := int(_meta.get("best_endless_wave", 0))
		var txt := "标准夜已守住 %d / %d  ·  工场手记 %d / %d" % [
			std_bucket.size(), total_levels, disc_cnt, Codex.Total(),
		]
		if endless_best > 0:
			txt += "  ·  无尽第 %d 波" % endless_best
		_intro_progress.text = txt
	if _intro_mute_btn != null:
		_intro_mute_btn.text = "音效：关" if _muted else "音效：开"


func _set_play_ui_visible(on: bool) -> void:
	for panel in [_top_panel, _hint_panel, _build_bar, _inspector, _held_panel, _boss_panel, _plan_bar, _lab_bar, _probe_panel, _eye_bar, _layer_bar]:
		if panel != null:
			panel.visible = on and (panel != _inspector or _inspector_cell.x >= 0) \
				and (panel != _held_panel or sim.held_crystal >= 0) \
				and (panel != _plan_bar or _plan_mode) \
				and (panel != _eye_bar or _eye_mode) \
				and (panel != _layer_bar or _max_layers > 1) \
				and (panel != _lab_bar or (sim != null and sim.IsLabPrep() and not _plan_mode)) \
				and (panel != _probe_panel)
	if _right_panel != null:
		_right_panel.visible = false
	if _reticle != null:
		_reticle.visible = on and _eye_mode and not IsModalOpen()
	if _reticle_tag != null and not on:
		_reticle_tag.visible = false
	if _gaze_panel != null and not on:
		_gaze_panel.visible = false
	if not on and tutorial_guide != null:
		tutorial_guide.visible = false
	if on:
		_refresh_layer_bar()


func HideIntro() -> void:
	_intro.visible = false
	if _intro_continue != null:
		UiMotion.PulseAura(_intro_continue, false)
	_set_play_ui_visible(true)
	if _eye_mode:
		_refresh_gaze()
	# 进场组合动效：顶栏微滑、底部图纸卡牌交错级联浮现
	UiMotion.SlideIn(_top_panel, Vector2(0.0, -14.0), 0.24)
	var cards: Array = []
	for tid in _buttons:
		var c: Control = _buttons[tid]
		if c != null and c.visible:
			cards.append(c)
	if not cards.is_empty():
		UiMotion.StaggerReveal(cards, 0.032, 0.90, 0.24)
	if _lab_start_btn != null and _lab_bar != null and _lab_bar.visible:
		UiMotion.PulseAura(_lab_start_btn, true, 0.86, 1.0, 1.6)


func IsIntroVisible() -> bool:
	return _intro != null and _intro.visible


func IsModalOpen() -> bool:
	return (_help != null and _help.visible) \
		or (_codex_panel != null and _codex_panel.visible) \
		or (_menu != null and _menu.visible) \
		or (_overlay != null and _overlay.visible)


## 关闭当前最顶层弹窗（Help / Codex / Menu），若关闭了任意弹窗返回 true。
func CloseTopModal() -> bool:
	if _help != null and _help.visible:
		_help.visible = false
		return true
	if _codex_panel != null and _codex_panel.visible:
		_codex_panel.Close()
		return true
	if _menu != null and _menu.visible:
		_menu.visible = false
		return true
	return false


func HideOverlay() -> void:
	_overlay.visible = false


## 当前是否正处于通关/失败结算面板（且未被菜单/帮助/手记盖住）。
func IsOverlayOpen() -> bool:
	return _overlay != null and _overlay.visible


## 键盘快捷键（Enter）触发当前结算面板的主按钮（下一夜 / 再守一夜 / 回溯到上一波）。
func TriggerOverlayPrimary() -> bool:
	if not IsOverlayOpen() or _overlay_button == null or not _overlay_button.visible or _overlay_button.disabled:
		return false
	if (_help != null and _help.visible) or (_codex_panel != null and _codex_panel.visible) or (_menu != null and _menu.visible):
		return false
	_overlay_button.pressed.emit()
	return true


func ToggleHelp() -> void:
	if _codex_panel != null:
		_codex_panel.visible = false
	if _menu != null:
		_menu.visible = false
	_help.visible = not _help.visible
	if _help.visible and _help_panel != null:
		UiMotion.PopIn(_help_panel, 0.22, 0.92, 12.0)


func ToggleCodex(tab: String = "") -> void:
	if _codex_panel == null:
		return
	if _help != null:
		_help.visible = false
	if _menu != null:
		_menu.visible = false
	if _codex_panel.visible:
		_codex_panel.Close()
	else:
		_codex_panel.Open(tab)


func ToggleMenu() -> void:
	if _menu == null or IsIntroVisible():
		return
	if _help != null:
		_help.visible = false
	if _codex_panel != null:
		_codex_panel.visible = false
	_menu.visible = not _menu.visible
	if _menu.visible:
		_sync_settings_controls()
		if _menu_panel != null:
			UiMotion.PopIn(_menu_panel, 0.20, 0.92, 10.0)


func SetEyeMode(eye: bool) -> void:
	_eye_mode = eye
	_plan_mode = false
	if _plan_bar != null:
		_plan_bar.visible = false
	if _plan_button != null:
		_plan_button.text = "全景 (G)"
	if _view_button != null:
		_view_button.text = "俯视布局 (Tab)" if eye else "第一人称 (Tab)"
	if _eye_bar != null:
		_eye_bar.visible = eye and not IsIntroVisible()
	if _reticle != null:
		_reticle.visible = eye and not IsIntroVisible() and not IsModalOpen()
	if _reticle_tag != null and not eye:
		_reticle_tag.visible = false
	if _gaze_panel != null and not eye:
		_gaze_panel.visible = false
	if _build_bar != null:
		_build_bar.visible = not IsIntroVisible()
	if _right_panel != null:
		_right_panel.visible = false
	if _hint_panel != null:
		_hint_panel.visible = not IsIntroVisible()
		_hint_panel.offset_right = -16.0
	if _inspector != null:
		_inspector.visible = _inspector_cell.x >= 0 and not IsIntroVisible()
	_refresh_layer_bar()
	if eye:
		_refresh_gaze()


func ShowInspector(cell: Vector2i, layer: int = 0) -> void:
	var was_same := _inspector.visible and _inspector_cell == cell and _inspector_layer == layer
	_inspector_cell = cell
	_inspector_layer = layer
	_inspector.visible = not IsIntroVisible()
	_refresh_inspector()
	if _inspector.visible and not was_same:
		UiMotion.SlideIn(_inspector, Vector2(-22.0, 0.0), 0.18)
	if _eye_mode:
		_refresh_gaze()


func HideInspector() -> void:
	_inspector_cell = Vector2i(-999, -999)
	_inspector_layer = 0
	if _inspector != null:
		_inspector.visible = false
	if _eye_mode:
		_refresh_gaze()


func InspectorCell() -> Vector2i:
	return _inspector_cell


func _compute_level_pool() -> void:
	_level_unlock_wave.clear()
	if sim == null:
		return
	for uid in sim.level.get("unlocks", []):
		_level_unlock_wave[String(uid)] = 0
	var rewards: Array = sim.level.get("rewards", [])
	for i in rewards.size():
		if rewards[i] is Dictionary and rewards[i].has("unlock"):
			var rid := String(rewards[i]["unlock"])
			if not _level_unlock_wave.has(rid):
				_level_unlock_wave[rid] = i + 1


func _refresh_inspector() -> void:
	var entry := sim.CellEntity(_inspector_cell, _inspector_layer)
	if entry.is_empty():
		var dk := sim.DeckAt(_inspector_cell, _inspector_layer) if _inspector_layer >= 1 else null
		if dk == null:
			HideInspector()
			return
		var blocked_ent := sim.HasEntityAt(_inspector_cell, _inspector_layer)
		var blocked_up := (_inspector_layer + 1 < sim.grid.max_layers) and (sim.DeckAt(_inspector_cell, _inspector_layer + 1) != null)
		var dk_removable := not blocked_ent and not blocked_up
		_ins_name.text = "%s [L%d]" % [String(dk.def.get("name", dk.type_id)), dk.layer]
		_ins_role.text = String(dk.def.get("role", "高架承重机架"))
		var dstats := "层高 L%d（离地 %.2fm） · 承重台面 · 下方仍可布置顶升机与传送带" % [dk.layer, sim.grid.LayerY(dk.layer)]
		if blocked_ent:
			dstats += "\n状态：台面上有造物，先拆上层建筑才可拆机架。"
		elif blocked_up:
			dstats += "\n状态：正上方有 L%d 机架，需从顶层往下拆。" % (dk.layer + 1)
		else:
			dstats += "\n状态：台面空闲，可切至 L%d 直接建造任意鬼/机关/传送带。" % dk.layer
		_ins_stats.text = dstats
		_ins_hint.text = "「%s」" % String(dk.def.get("proverb", "叠一层钢架，就多一层鬼工。"))
		_ins_rotate.visible = false
		_ins_eject.visible = false
		_ins_remove.disabled = not dk_removable
		_ins_remove.text = "先拆上方造物" if not dk_removable else "拆除机架 (Del) 退 %d/%d" % [
			int(floor(float(dk.cost) * sim.config.salvage_ratio + 0.0001)), dk.cost,
		]
		_ins_remove.visible = true
		return
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))
	var layer_badge := (" [L%d]" % _inspector_layer) if _inspector_layer > 0 else ""
	var name := ""
	var role := ""
	var stats := ""
	var hint := ""
	var cost := 0
	var can_eject := false
	var can_rotate := false
	var removable := true

	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(id)
			if g == null:
				HideInspector()
				return
			cost = g.cost
			can_rotate = true
			if _is_mystery_ghost(g.type_id):
				name = "未知怪机器 · ？？？" + layer_badge
				role = "规律待破译 · 试机中亲手触发它"
				stats = "朝向 %s · 当前倾角 %.2f · 角速度 %.2f · 接触支撑 %d\n\n观察线索：\n%s" % [
					_facing_label(g.facing), g.angle, g.angular_velocity, g.last_contacts,
					Codex.GhostRiddle(g.type_id),
				]
				hint = "「在试机阶段零压力试验：改变推力方向、邻鬼摆位或脉冲覆盖，一旦触发便会破译全部规律。」"
			else:
				name = String(g.def.get("name", g.type_id)) + layer_badge
				role = String(g.def.get("role", ""))
				var state := "立正" if g.standing else "翘脚"
				if g.IsTopple():
					state = "待砸" if g.topple_armed else "已扣下"
				elif g.IsOscillate():
					state = "摆动中" if absf(g.angular_velocity) > 0.2 else "静止"
				elif g.IsBrace():
					state = ("撑着 %d 只" % g.support_load) if g.standing else "翘脚"
				elif g.IsRelay():
					state = "中继活跃" if g.relay_active > 0.0 else "待机监听"
				var kind_name: String = String({"tilt": "倾角", "multi": "双支撑", "relay": "脉冲触发", "topple": "倾倒触发", "brace": "承重触发", "oscillate": "速度阈值"}.get(g.kind, "倾角"))
				stats = "阈值 %s · 朝向 %s · 周期 %.2fs · 振幅 %.2f · 射程 %.1f\n每次脉冲：%d 颗晶 × %.0f 单位　·　当前 %s" % [
					kind_name, _facing_label(g.facing), g.EffPeriod(), g.EffAmplitude(), g.EffRange(),
					g.charges_per_pulse, g.charge_amount, state,
				]
				var buffs: Array = []
				if g.layer > 0:
					buffs.append("L%d 高层俯射 +%d%%" % [g.layer, int(round(float(g.layer) * g.elevation_range_bonus * 100.0))])
				if g.period_override > 0.0:
					buffs.append("节拍=%.1fs" % g.period_override)
				if g.amp_mult > 1.01:
					buffs.append("振幅×%.2f" % g.amp_mult)
				if g.range_mult > 1.01:
					buffs.append("射程×%.2f" % g.range_mult)
				if not buffs.is_empty():
					stats += "\n增益：" + " · ".join(buffs)
				if g.IsMultiContact():
					stats += "\n当前支撑：%d / %d（同层机关/撑鬼或正下方顶升机均可）" % [g.last_contacts, g.contacts_required]
				if g.IsRelay():
					stats += "\n被脉冲扫到后 %.2fs 再发一次 · 冷却 %.2fs" % [g.relay_delay, g.relay_cooldown_time]
				if g.IsTopple():
					var drop_note := "（若邻格悬空则高空俯砸 L%d，×%.2f 重击！）" % [g.layer - 1, sim.config.vertical_strike_bonus] if g.layer > 0 else ""
					stats += "\n角度 ≥ %.2f 时倒下砸邻格 · 冲量 %.1f%s" % [g.topple_angle, g.strike_torque, drop_note]
				if g.IsBrace():
					stats += "\n最多撑 %d 只 · 每撑一只多受 %.1f 倾覆力矩 · 当前 %d 只" % [g.support_capacity, g.support_weight, g.support_load]
				if g.IsOscillate():
					stats += "\n|角速度| ≥ %.2f 时发一次 · 需挨锤荡起" % g.trigger_speed
				if g.strike_torque > 0.0 and not g.IsRelay():
					stats += "\n倒下会砸向 %s 侧邻格（冲量 %.1f）" % [_facing_label(g.facing), g.strike_torque]
				hint = "「%s」" % String(g.def.get("proverb", ""))
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(id)
			if m == null:
				HideInspector()
				return
			name = String(m.def.get("name", m.type_id)) + layer_badge
			role = String(m.def.get("role", ""))
			cost = m.cost
			can_rotate = not m.ModifiesGhosts() and not m.IsVerticalLift()
			var eff: String = String({"push": "顶脚 / 推身", "crank": "沿线段同时顶多只", "lift": "垂直穿过机架顶升上层鬼", "tune": "改写鬼的周期", "amp": "放大脉冲振幅", "reach": "延长脉冲射程"}.get(m.effect, m.effect))
			stats = "作用：%s · 朝向 %s · 每 %.1fs 耗 %.0f 鬼能\n" % [eff, ("向上 L%d" % (m.layer + 1)) if m.IsVerticalLift() else _facing_label(m.facing), m.push_period, m.energy_per_push]
			if m.effect == "lift":
				stats += "力矩 %.1f · 直接顶正正上方 (%d,%d,L%d) 的鬼（计入多点支撑）" % [m.push_torque, m.cell.x, m.cell.y, m.layer + 1]
			elif m.effect == "tune":
				stats += "把 3D 半径 %.1f 格内的鬼改成 %.2fs 周期" % [m.effect_radius, m.target_period]
			elif m.effect == "amp":
				stats += "3D 半径 %.1f 格内振幅 ×%.2f（封顶 ×%.1f）" % [m.effect_radius, m.amplitude_mult, sim.config.effect_amp_cap]
			elif m.effect == "reach":
				stats += "3D 半径 %.1f 格内射程 ×%.2f（封顶 ×%.1f）" % [m.effect_radius, m.range_mult, sim.config.effect_range_cap]
			else:
				stats += "力矩 %.1f · 判定半径 %.2f · 伸出 %.1f 格" % [m.push_torque, m.head_radius, m.reach]
			stats += "\n插槽：%s" % _slot_text(m)
			can_eject = m.crystal_id >= 0
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(id)
			if c == null:
				HideInspector()
				return
			name = String(c.def.get("name", c.type_id)) + layer_badge
			role = "鬼能容器"
			cost = c.cost
			var where := "台面上" if c.layer > 0 else "地上"
			if c.slotted_in >= 0:
				where = "机关槽里"
			elif c.ride_belt >= 0:
				where = "传送带上"
			stats = "存量 %.0f / %.0f　·　位置：%s\n可为机关供能 %.0f 次（拖到满槽机关可一键互换）" % [
				c.charge, c.capacity, where, floor(c.charge / 1.0),
			]
			if c.charge > 0.0001:
				stats += "\n注意：有电的鬼晶不能直接拆；先插进机关用掉或挪走。"
				removable = false
			hint = "「%s」" % String(c.def.get("proverb", ""))
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(id)
			if b == null:
				HideInspector()
				return
			name = String(b.def.get("name", b.type_id)) + layer_badge
			role = "物流 · 垂直升降梯" if b.IsElevator() else "物流 · 单向搬运"
			cost = b.cost
			can_rotate = not b.IsElevator()
			var front := "空" if b.items.is_empty() else "有货"
			if b.IsElevator():
				stats = "垂直向上 → L%d · %.1f 格/秒 · 容量 %d\n梯内：%d / %d 颗（%s） · 自动送进上方带子/机关/机架" % [
					b.layer + 1, b.speed, b.capacity, b.items.size(), b.capacity, front,
				]
			else:
				var drop_tip := " · 悬边自动重力直落低层" if b.layer > 0 else ""
				stats = "朝向 %s · %.1f 格/秒 · 容量 %d%s\n带面：%d / %d 颗（%s）　·　理论吞吐 ≈ %.1f 颗/秒" % [
					_facing_label(b.facing), b.speed, b.capacity, drop_tip, b.items.size(), b.capacity, front, b.speed,
				]
			can_eject = not b.items.is_empty()
			hint = "「%s」" % String(b.def.get("proverb", ""))
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(id)
			if s == null:
				HideInspector()
				return
			name = String(s.def.get("name", s.type_id)) + layer_badge
			role = "物流 · " + ("带面 / 机关 / 地面（跨±1层）" if s.source == "belt" else "自动换晶（跨±1层）")
			cost = s.cost
			can_rotate = s.source == "belt"
			stats = "每 %.1fs 一次动作 · 每次抽 %.0f 鬼能\n机关半径 %.1f · 地面 %.1f · 带面 %.1f（可照看上下相邻层）" % [
				s.swap_period, s.drain, s.service_radius, s.crystal_radius, s.belt_radius,
			]
			if s.source == "belt":
				stats += "\n朝向 %s：青箭正前取料，琥珀背后吐空" % _facing_label(s.facing)
			hint = "「%s」" % String(s.def.get("proverb", ""))
		_:
			HideInspector()
			return

	_ins_name.text = name
	_ins_role.text = role
	_ins_stats.text = stats
	_ins_hint.text = hint
	_ins_rotate.visible = can_rotate
	_ins_remove.disabled = not removable
	_ins_remove.text = "有电：先用电 / 挪走" if not removable else "拆除 (Del) 退 %d/%d" % [
		int(floor(float(cost) * sim.config.salvage_ratio + 0.0001)), cost,
	]
	_ins_remove.visible = true
	_ins_eject.visible = can_eject
	_ins_eject.text = "拿带面晶" if kind == Sim.KIND_BELT else "取晶"


func _slot_text(m: SimMechanism) -> String:
	if m.crystal_id < 0:
		return "空（插一颗充能鬼晶才会工作）"
	var c: SimCrystal = sim.crystals.get(m.crystal_id)
	if c == null:
		return "空"
	var pushes := int(floor(c.charge / maxf(0.01, m.energy_per_push)))
	return "%d / %d 单位 · 还能发力 %d 次 ≈ %.1f 秒" % [
		int(c.charge), int(c.capacity), pushes, float(pushes) * m.push_period,
	]


func _stats_line(kind: String, def: Dictionary) -> String:
	match kind:
		"ghost":
			var pulse: Dictionary = def.get("pulse", {})
			var line := "周期 %.2fs · 振幅 %.2f · 射程 %.1f · 每次 %d 颗 × %.0f" % [
				float(pulse.get("period", 2.0)), float(pulse.get("amplitude", 1.0)),
				float(pulse.get("range", 6.0)), int(pulse.get("charges_per_pulse", 1)),
				float(pulse.get("charge_amount", 2.0)),
			]
			if String(def.get("kind", "tilt")) == "multi":
				line += " · 需 %d 个支撑" % int(def.get("tilt", {}).get("contacts_required", 2))
			elif String(def.get("kind", "tilt")) == "relay":
				line += " · 被扫到后 %.2fs 再响" % float(def.get("relay", {}).get("delay", 0.12))
			elif String(def.get("kind", "tilt")) == "topple":
				line += " · 倾角过 %.2f 才砸 · 冲量 %.1f" % [
					float(def.get("topple", {}).get("topple_angle", 0.92)),
					float(def.get("link", {}).get("strike_torque", 1.0)),
				]
			elif String(def.get("kind", "tilt")) == "brace":
				line += " · 撑 %d 只 · 有人靠才响" % int(def.get("link", {}).get("support_capacity", 2))
			elif String(def.get("kind", "tilt")) == "oscillate":
				line += " · |角速度|≥%.2f 触发" % float(def.get("oscillate", {}).get("trigger_speed", 0.75))
			return line
		"mechanism":
			var eff := String(def.get("effect", "push"))
			var line2 := "每 %.1fs 耗 %.0f 鬼能" % [float(def.get("push_period", 2.0)), float(def.get("energy_per_push", 1.0))]
			if eff == "push" or eff == "crank":
				line2 += " · 力矩 %.1f · 判定 %.2f" % [float(def.get("force", 8.0)) * float(def.get("lever", 0.45)), float(def.get("head_radius", 0.22))]
			elif eff == "lift":
				line2 += " · 垂直顶升上层鬼 · 力矩 %.1f" % (float(def.get("force", 13.0)) * float(def.get("lever", 0.48)))
			elif eff == "tune":
				line2 += " · 把 %.2fs 周期给半径 %.1f 的鬼" % [float(def.get("target_period", 2.0)), float(def.get("effect_radius", 5.0))]
			elif eff == "amp":
				line2 += " · 半径 %.1f 振幅 ×%.2f" % [float(def.get("effect_radius", 4.5)), float(def.get("amplitude_mult", 1.4))]
			elif eff == "reach":
				line2 += " · 半径 %.1f 射程 ×%.2f" % [float(def.get("effect_radius", 5.0)), float(def.get("range_mult", 1.5))]
			return line2
		"deck":
			return "高架承重平台 · 叠建 L1/L2 立体机关 · 不阻塞底层物流"
		"belt":
			if int(def.get("vertical", 0)) > 0:
				return "垂直升降 · %.1f 格/秒 · 容量 %d · 将鬼晶直送高一层" % [float(def.get("speed", 1.2)), int(def.get("capacity", 1))]
			return "%.1f 格/秒 · 容量 %d · 单向 · 高空悬边自动重力直落" % [float(def.get("speed", 1.0)), int(def.get("capacity", 1))]
		"swapper":
			var src := String(def.get("source", "ground"))
			var line3 := "每 %.1fs 一次 · 抽 %.0f" % [float(def.get("swap_period", 2.5)), float(def.get("drain", 1.0))]
			if src == "belt":
				line3 += " · 青箭来料 / 琥珀回程"
			return line3
		"crystal":
			return "容量 %.0f 单位 · 拖到满槽机关可一键互换" % float(def.get("capacity", 3.0))
	return ""


func _facing_label(facing: int) -> String:
	match posmod(facing, 4):
		0:
			return "东"
		1:
			return "南"
		2:
			return "西"
	return "北"


# ---------------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := _panel()
	_top_panel = bar
	_place(bar, 0, 0, 1, 0, 16, 14, -16, 86)
	_root.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	title_box.custom_minimum_size = Vector2(215, 0)
	var title_text := String(sim.level.get("name", "鬼工厂"))
	var sub_text := String(sim.level.get("subtitle", "魅从四面来 · 守住中央"))
	var mod: Dictionary = sim.level.get("active_modifier", {})
	if not mod.is_empty():
		title_text += " · " + String(mod.get("name", ""))
		sub_text = String(mod.get("desc", "")) + " · " + sub_text
	_title_label = _display_label(title_text, 20, Palette.TEXT)
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_label.custom_minimum_size = Vector2(215, 0)
	_sub_label = _label(sub_text, 11, Palette.MUTED)
	_sub_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sub_label.custom_minimum_size = Vector2(215, 0)
	_obj_label = _label("目标：守住 %d 波 · 漏 %d 只判负" % [sim.waves.defs.size(), sim.max_breaches], 11, Palette.WARN)
	title_box.add_child(_title_label)
	title_box.add_child(_sub_label)
	title_box.add_child(_obj_label)
	row.add_child(title_box)
	row.add_child(_spacer())

	_wave_value = _mono_label("1 / 4", 17, Palette.TEXT)
	_countdown_value = _mono_label("30 秒", 17, Palette.TEXT)
	_budget_value = _mono_label("80", 18, Palette.ACCENT)
	_territory_value = _mono_label("13×13", 17, Palette.TEXT)
	_outlaw_value = _mono_label("0", 17, Palette.TEXT)
	_pressure_value = _mono_label("+0", 17, Palette.MUTED)
	row.add_child(_stat_box("波次", _wave_value))
	row.add_child(_vline())

	var cd_wrap := HBoxContainer.new()
	cd_wrap.add_theme_constant_override("separation", 6)
	_wave_cd_box = _stat_box("下一波", _countdown_value)
	_wave_cd_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_wave_cd_box.tooltip_text = "悬停查看下一波来向与威胁"
	cd_wrap.add_child(_wave_cd_box)
	_skip_prep_button = Button.new()
	_skip_prep_button.text = "开波 (F)"
	_skip_prep_button.tooltip_text = "跳过准备倒计时 / 结束试机，立刻开启本波（快捷键 F）"
	_skip_prep_button.focus_mode = Control.FOCUS_NONE
	_skip_prep_button.custom_minimum_size = Vector2(68, 34)
	_skip_prep_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_skip_prep_button.add_theme_font_size_override("font_size", 12)
	_skip_prep_button.pressed.connect(func(): SkipPrepRequested.emit())
	UiMotion.AttachButtonJuice(_skip_prep_button)
	cd_wrap.add_child(_skip_prep_button)

	_hold_prep_button = Button.new()
	_hold_prep_button.text = "锁定调机"
	_hold_prep_button.tooltip_text = "暂停波次倒计时，保持物理与自动化实时运转以便安心调机"
	_hold_prep_button.toggle_mode = true
	_hold_prep_button.focus_mode = Control.FOCUS_NONE
	_hold_prep_button.custom_minimum_size = Vector2(72, 34)
	_hold_prep_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hold_prep_button.add_theme_font_size_override("font_size", 11)
	_hold_prep_button.visible = false
	_hold_prep_button.pressed.connect(func(): PrepHoldToggled.emit())
	UiMotion.AttachButtonJuice(_hold_prep_button)
	cd_wrap.add_child(_hold_prep_button)
	row.add_child(cd_wrap)
	row.add_child(_vline())

	row.add_child(_stat_box("预算", _budget_value))
	row.add_child(_vline())
	row.add_child(_stat_box("领地", _territory_value))
	_outlaw_box = _stat_box("越界", _outlaw_value)
	_pressure_box = _stat_box("鬼屋激增", _pressure_value)
	_outlaw_box.visible = sim.allow_outlaw
	_pressure_box.visible = sim.allow_outlaw
	row.add_child(_outlaw_box)
	row.add_child(_pressure_box)
	row.add_child(_vline())
	row.add_child(_breach_box())
	row.add_child(_spacer())

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5)
	row.add_child(btn_row)

	_speed_button = Button.new()
	_speed_button.text = "1× (C)"
	_speed_button.tooltip_text = "切换 1× / 2× 模拟速度（快捷键 C）"
	_speed_button.toggle_mode = true
	_speed_button.focus_mode = Control.FOCUS_NONE
	_speed_button.custom_minimum_size = Vector2(64, 36)
	_speed_button.add_theme_font_size_override("font_size", 12)
	_speed_button.pressed.connect(func(): SpeedToggleRequested.emit())
	UiMotion.AttachButtonJuice(_speed_button)
	btn_row.add_child(_speed_button)

	_pause_button = Button.new()
	_pause_button.text = "暂停 (P)"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(88, 36)
	_pause_button.add_theme_font_size_override("font_size", 12)
	_pause_button.pressed.connect(func(): PauseRequested.emit())
	UiMotion.AttachButtonJuice(_pause_button)
	btn_row.add_child(_pause_button)

	_plan_button = Button.new()
	_plan_button.text = "全景 (G)"
	_plan_button.tooltip_text = "切换第一人称 / 俯视布局（快捷键 Tab / G）"
	_plan_button.focus_mode = Control.FOCUS_NONE
	_plan_button.custom_minimum_size = Vector2(78, 36)
	_plan_button.add_theme_font_size_override("font_size", 12)
	_plan_button.visible = false
	_plan_button.pressed.connect(func(): PlanModeRequested.emit())
	btn_row.add_child(_plan_button)

	_view_button = Button.new()
	_view_button.text = "俯视布局 (Tab)"
	_view_button.tooltip_text = "在「第一人称近距观察」与「上帝俯视全局布局」之间切换（Tab / G）"
	_view_button.focus_mode = Control.FOCUS_NONE
	_view_button.custom_minimum_size = Vector2(110, 36)
	_view_button.add_theme_font_size_override("font_size", 12)
	_view_button.pressed.connect(func(): EyeModeRequested.emit())
	UiMotion.AttachButtonJuice(_view_button)
	btn_row.add_child(_view_button)

	var journal := Button.new()
	journal.text = "手记 (J)"
	journal.tooltip_text = "打开工场手记与图鉴（J）"
	journal.focus_mode = Control.FOCUS_NONE
	journal.custom_minimum_size = Vector2(68, 36)
	journal.add_theme_font_size_override("font_size", 12)
	journal.pressed.connect(func(): ToggleCodex())
	UiMotion.AttachButtonJuice(journal)
	btn_row.add_child(journal)

	_tut_top_btn = Button.new()
	_tut_top_btn.text = "✦ 教程"
	_tut_top_btn.tooltip_text = "打开 / 重播详尽的新手实战教程"
	_tut_top_btn.focus_mode = Control.FOCUS_NONE
	_tut_top_btn.custom_minimum_size = Vector2(64, 36)
	_tut_top_btn.add_theme_font_size_override("font_size", 12)
	_tut_top_btn.add_theme_color_override("font_color", Palette.WARN)
	_tut_top_btn.pressed.connect(func(): TutorialReplayRequested.emit())
	UiMotion.AttachButtonJuice(_tut_top_btn)
	btn_row.add_child(_tut_top_btn)

	_debug_top_btn = Button.new()
	_debug_top_btn.text = "DBG"
	_debug_top_btn.tooltip_text = "开关 Debug 调试控制台（快捷键 F1 或 ` ）"
	_debug_top_btn.focus_mode = Control.FOCUS_NONE
	_debug_top_btn.custom_minimum_size = Vector2(46, 36)
	_debug_top_btn.add_theme_font_size_override("font_size", 11)
	_debug_top_btn.add_theme_color_override("font_color", DebugPanel.ACCENT.lightened(0.15))
	_debug_top_btn.pressed.connect(func(): DebugToggleRequested.emit())
	UiMotion.AttachButtonJuice(_debug_top_btn)
	btn_row.add_child(_debug_top_btn)

	var menu_btn := Button.new()
	menu_btn.text = "菜单"
	menu_btn.tooltip_text = "设置、帮助、重开与返回选夜（Esc）"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.custom_minimum_size = Vector2(54, 36)
	menu_btn.add_theme_font_size_override("font_size", 12)
	menu_btn.pressed.connect(func(): ToggleMenu())
	UiMotion.AttachButtonJuice(menu_btn)
	btn_row.add_child(menu_btn)


func _build_boss_bar() -> void:
	_boss_panel = _panel()
	_place(_boss_panel, 0.5, 0, 0.5, 0, -230, 96, 230, 152)
	_boss_panel.visible = false
	_root.add_child(_boss_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(col)
	_boss_label = _label("魅王", 13, Palette.WARN, true)
	col.add_child(_boss_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0, 12)
	_boss_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.05, 0.06)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Palette.DANGER
	fill.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("background", bg)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	col.add_child(_boss_bar)


func _build_right_panel() -> void:
	var panel := _panel()
	_right_panel = panel
	_place(panel, 1, 0, 1, 1, -258, 86, -16, -142)
	panel.visible = false
	_root.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	col.add_child(_label("共振指数", 12, Palette.MUTED, true))
	_peak_value = _mono_label("0.00", 26, Palette.ACCENT)
	col.add_child(_peak_value)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_gauge = ResonanceGauge.new()
	_gauge.custom_minimum_size = Vector2(24, 114)
	row.add_child(_gauge)
	var ticks := VBoxContainer.new()
	ticks.add_theme_constant_override("separation", 3)
	var top := _label("清场线", 11, Palette.DANGER, true)
	var top_v := _mono_label("%.2f" % sim.ClearLine(), 13, Palette.TEXT)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 48)
	var mid := _label("伤害线", 11, Palette.WARN, true)
	var mid_v := _mono_label("%.2f" % sim.DamageLine(), 13, Palette.TEXT)
	ticks.add_child(top)
	ticks.add_child(top_v)
	ticks.add_child(gap)
	ticks.add_child(mid)
	ticks.add_child(mid_v)
	row.add_child(ticks)

	col.add_child(_hline())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_child(_label("立正的鬼", 12, Palette.MUTED))
	_standing_value = _mono_label("0 / 0", 14, Palette.TEXT)
	_standing_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_standing_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_standing_value)
	grid.add_child(_label("场上的魅", 12, Palette.MUTED))
	_enemy_value = _mono_label("0", 14, Palette.TEXT)
	_enemy_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_enemy_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(_enemy_value)
	col.add_child(grid)

	col.add_child(_hline())
	col.add_child(_label("机器共振", 12, Palette.MUTED, true))
	_res_bar = ProgressBar.new()
	_res_bar.min_value = 0
	_res_bar.max_value = 100
	_res_bar.value = 0
	_res_bar.show_percentage = false
	_res_bar.custom_minimum_size = Vector2(0, 8)
	var rbg := StyleBoxFlat.new()
	rbg.bg_color = Color(0.05, 0.08, 0.12)
	rbg.set_corner_radius_all(4)
	var rfill := StyleBoxFlat.new()
	rfill.bg_color = Palette.ACCENT
	rfill.set_corner_radius_all(4)
	_res_bar.add_theme_stylebox_override("background", rbg)
	_res_bar.add_theme_stylebox_override("fill", rfill)
	col.add_child(_res_bar)
	_res_label = _mono_label("0%", 12, Palette.ACCENT)
	col.add_child(_res_label)
	col.add_child(_label("多只同频鬼一起脉冲", 11, Palette.MUTED))

	col.add_child(_hline())
	col.add_child(_label("下一波", 11, Palette.MUTED, true))
	_wave_preview = _label("—", 12, Palette.TEXT)
	_wave_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_wave_preview)


func _build_hint() -> void:
	var panel := _panel()
	_hint_panel = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.052, 0.078, 0.88)
	sb.border_color = Color(0.16, 0.30, 0.40, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", sb)
	_place(panel, 0, 1, 1, 1, 312, -178, -16, -140)
	_root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var who := _label("秘书鬼", 11, Palette.ACCENT, true)
	who.custom_minimum_size = Vector2(48, 0)
	row.add_child(who)
	_hint_label = _label("", 12, Palette.TEXT)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.max_lines_visible = 2
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hint_label)
	var tip := _label("[ / ] 切楼层 · Z 层切 · T 机架 · R 旋转 · F 开波 · H 帮助", 11, Palette.MUTED)
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tip)


func _build_probe() -> void:
	_probe_panel = PanelContainer.new()
	_probe_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.056, 0.080, 0.90)
	sb.border_color = Palette.BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_probe_panel.add_theme_stylebox_override("panel", sb)
	_place(_probe_panel, 0, 1, 0, 1, 16, -214, 570, -184)
	_probe_panel.visible = false
	_root.add_child(_probe_panel)
	_probe_label = _label("", 12, Palette.ACCENT, true)
	_probe_panel.add_child(_probe_label)


func _build_bottom_bar() -> void:
	var panel := _panel()
	_build_bar = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.024, 0.040, 0.062, 0.93)
	sb.border_color = Color(0.18, 0.34, 0.46, 0.80)
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	_place(panel, 0, 1, 1, 1, 16, -134, -16, -10)
	_root.add_child(panel)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(sc)

	var deck := HBoxContainer.new()
	deck.add_theme_constant_override("separation", 8)
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck.alignment = BoxContainer.ALIGNMENT_CENTER
	sc.add_child(deck)

	for entry in GameData.Catalog():
		if not (entry is Dictionary):
			continue
		var kind := String(entry.get("kind", ""))
		var id := String(entry.get("id", ""))
		var hotkey := String(entry.get("hotkey", ""))
		var card := BlueprintCard.new()
		card.Setup(kind, id, hotkey, _bold)
		card.CardClicked.connect(_on_card_clicked)
		deck.add_child(card)
		_buttons[id] = card
		_button_kinds[id] = kind


func _build_held_slot() -> void:
	_held_panel = _panel()
	_place(_held_panel, 0, 1, 0, 1, 16, -186, 302, -140)
	_held_panel.visible = false
	_root.add_child(_held_panel)
	_held_slot = HeldSlot.new()
	_held_panel.add_child(_held_slot)
	_held_slot.visible = false


func _build_inspector() -> void:
	_inspector = _panel()
	_place(_inspector, 0, 0, 0, 0, 16, 164, 406, 514)
	_inspector.visible = false
	_root.add_child(_inspector)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_inspector.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	_ins_name = _display_label("", 22, Palette.TEXT)
	_ins_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_ins_name)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(28, 26)
	close.pressed.connect(func(): HideInspector())
	head.add_child(close)

	_ins_role = _label("", 12, Palette.ACCENT)
	_ins_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_role.custom_minimum_size = Vector2(356.0, 0.0)
	col.add_child(_ins_role)

	col.add_child(_hline())
	_ins_stats = _label("", 13, Palette.TEXT)
	_ins_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_stats.custom_minimum_size = Vector2(356.0, 0.0)
	col.add_child(_ins_stats)
	col.add_child(_spacer())

	_ins_hint = _label("", 12, Palette.MUTED)
	_ins_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_hint.custom_minimum_size = Vector2(356.0, 0.0)
	col.add_child(_ins_hint)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	_ins_rotate = Button.new()
	_ins_rotate.text = "旋转 (R)"
	_ins_rotate.focus_mode = Control.FOCUS_NONE
	_ins_rotate.custom_minimum_size = Vector2(88, 34)
	_ins_rotate.add_theme_font_size_override("font_size", 13)
	_ins_rotate.pressed.connect(func():
		if _inspector_cell.x >= 0:
			RotateRequested.emit(_inspector_cell)
	)
	row.add_child(_ins_rotate)

	_ins_remove = Button.new()
	_ins_remove.text = "拆除 (Delete)"
	_ins_remove.focus_mode = Control.FOCUS_NONE
	_ins_remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ins_remove.custom_minimum_size = Vector2(0, 34)
	_ins_remove.add_theme_font_size_override("font_size", 13)
	_ins_remove.pressed.connect(func():
		if _inspector_cell.x >= 0:
			RemoveRequested.emit(_inspector_cell)
	)
	row.add_child(_ins_remove)

	_ins_eject = Button.new()
	_ins_eject.text = "取晶"
	_ins_eject.focus_mode = Control.FOCUS_NONE
	_ins_eject.custom_minimum_size = Vector2(80, 34)
	_ins_eject.add_theme_font_size_override("font_size", 13)
	_ins_eject.pressed.connect(func():
		if _inspector_cell.x < 0:
			return
		var e := sim.CellEntity(_inspector_cell, _inspector_layer)
		if String(e.get("kind", "")) == Sim.KIND_BELT:
			BeltPickRequested.emit(_inspector_cell)
		else:
			EjectRequested.emit(_inspector_cell)
	)
	row.add_child(_ins_eject)


func _build_eye_bar() -> void:
	_eye_bar = _panel()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.052, 0.078, 0.88)
	sb.border_color = Palette.ACCENT.darkened(0.32)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_eye_bar.add_theme_stylebox_override("panel", sb)
	_place(_eye_bar, 1, 1, 1, 1, -476, -214, -16, -184)
	_eye_bar.visible = false
	_root.add_child(_eye_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_eye_bar.add_child(row)
	row.add_child(_label("第一人称", 12, Palette.ACCENT, true))
	var tip := _label("WASD 移 · Space/Shift 升降 · 右键环视 · 滚轮凑近", 11, Palette.MUTED)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tip)
	var back := Button.new()
	back.text = "切俯视 (Tab)"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(88, 22)
	back.add_theme_font_size_override("font_size", 11)
	back.pressed.connect(func(): EyeModeRequested.emit())
	row.add_child(back)


func _build_layer_bar() -> void:
	_layer_bar = PanelContainer.new()
	_layer_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.050, 0.076, 0.92)
	sb.border_color = Color(0.28, 0.58, 0.72, 0.85)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.36)
	sb.shadow_size = 6
	_layer_bar.add_theme_stylebox_override("panel", sb)
	_place(_layer_bar, 1, 1, 1, 1, -342, -216, -16, -182)
	_layer_bar.visible = false
	_root.add_child(_layer_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_layer_bar.add_child(row)

	var cap := _label("楼层", 11, Color(0.55, 0.84, 0.96), true)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)

	_layer_buttons.clear()
	var names := ["L0 地面", "L1 二层", "L2 三层"]
	for i in 3:
		var btn := Button.new()
		btn.text = names[i]
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(56, 24)
		btn.add_theme_font_size_override("font_size", 11)
		btn.tooltip_text = "切换 Z 轴施工楼层至 %s（快捷键 [ / ] 或 PageUp / PageDown）" % names[i]
		var idx := i
		btn.pressed.connect(func(): LayerSelected.emit(idx))
		row.add_child(btn)
		_layer_buttons.append(btn)

	_layer_slice_btn = Button.new()
	_layer_slice_btn.text = "透视(Z)"
	_layer_slice_btn.toggle_mode = true
	_layer_slice_btn.focus_mode = Control.FOCUS_NONE
	_layer_slice_btn.custom_minimum_size = Vector2(58, 24)
	_layer_slice_btn.add_theme_font_size_override("font_size", 11)
	_layer_slice_btn.tooltip_text = "隐藏当前施工层以上的楼层，方便查看底层物流与顶升机（快捷键 Z）"
	_layer_slice_btn.pressed.connect(func(): LayerSliceToggled.emit())
	row.add_child(_layer_slice_btn)


func _refresh_layer_bar() -> void:
	if _layer_bar == null:
		return
	var show_bar := _max_layers > 1 and not IsIntroVisible()
	_layer_bar.visible = show_bar
	if not show_bar:
		return
	# 第一人称下自动上移避开右下角第一人称提示条
	if _eye_mode:
		_layer_bar.offset_top = -254.0
		_layer_bar.offset_bottom = -220.0
	else:
		_layer_bar.offset_top = -216.0
		_layer_bar.offset_bottom = -182.0
	for i in _layer_buttons.size():
		var btn: Button = _layer_buttons[i]
		btn.visible = i < _max_layers
		var on := i == _active_layer
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.10, 0.34, 0.42, 0.96) if on else Color(0.05, 0.08, 0.12, 0.85)
		bsb.border_color = Palette.ACCENT if on else Color(0.20, 0.34, 0.44, 0.55)
		bsb.set_border_width_all(1)
		bsb.set_corner_radius_all(5)
		bsb.content_margin_left = 5
		bsb.content_margin_right = 5
		bsb.content_margin_top = 1
		bsb.content_margin_bottom = 1
		btn.add_theme_stylebox_override("normal", bsb)
		btn.add_theme_stylebox_override("hover", bsb)
		btn.add_theme_color_override("font_color", Color.WHITE if on else Palette.MUTED)
	if _layer_slice_btn != null:
		_layer_slice_btn.set_pressed_no_signal(_layer_slice)
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.32, 0.22, 0.08, 0.96) if _layer_slice else Color(0.05, 0.08, 0.12, 0.85)
		ssb.border_color = Palette.WARN if _layer_slice else Color(0.20, 0.34, 0.44, 0.55)
		ssb.set_border_width_all(1)
		ssb.set_corner_radius_all(5)
		ssb.content_margin_left = 5
		ssb.content_margin_right = 5
		ssb.content_margin_top = 1
		ssb.content_margin_bottom = 1
		_layer_slice_btn.add_theme_stylebox_override("normal", ssb)
		_layer_slice_btn.add_theme_stylebox_override("hover", ssb)
		_layer_slice_btn.add_theme_stylebox_override("pressed", ssb)
		_layer_slice_btn.add_theme_color_override("font_color", Palette.WARN.lightened(0.2) if _layer_slice else Palette.MUTED)


func _build_reticle() -> void:
	_reticle = Control.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_reticle, 0.5, 0.5, 0.5, 0.5, -16, -16, 16, 16)
	_reticle.visible = false
	_root.add_child(_reticle)
	_reticle_ticks.clear()
	var specs := [
		Rect2(15, 2, 2, 7),   # 上
		Rect2(15, 23, 2, 7),  # 下
		Rect2(2, 15, 7, 2),   # 左
		Rect2(23, 15, 7, 2),  # 右
		Rect2(15, 15, 2, 2),  # 中心点
	]
	for r in specs:
		var tick := ColorRect.new()
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.position = r.position
		tick.size = r.size
		tick.color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.72)
		_reticle.add_child(tick)
		_reticle_ticks.append(tick)

	_reticle_tag = _label("", 12, Palette.TEXT, true)
	_reticle_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reticle_tag.add_theme_color_override("font_outline_color", Color(0.01, 0.025, 0.04, 0.94))
	_reticle_tag.add_theme_constant_override("outline_size", 5)
	_place(_reticle_tag, 0.5, 0.5, 0.5, 0.5, -160, 22, 160, 44)
	_reticle_tag.visible = false
	_root.add_child(_reticle_tag)


func _build_gaze_panel() -> void:
	_gaze_panel = PanelContainer.new()
	_gaze_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.052, 0.078, 0.88)
	sb.border_color = Palette.ACCENT.darkened(0.22)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_gaze_panel.add_theme_stylebox_override("panel", sb)
	# 放在画面左侧观察槽，把中央 3D 视野 100% 留给鬼与机关本体，彻底不挡准星观察！
	_place(_gaze_panel, 0, 0, 0, 0, 16, 166, 366, 336)
	_gaze_panel.visible = false
	_root.add_child(_gaze_panel)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	_gaze_panel.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	_gaze_title = _display_label("", 17, Palette.TEXT)
	_gaze_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_gaze_title)
	_gaze_badge = _label("", 11, Palette.ACCENT, true)
	head.add_child(_gaze_badge)

	_gaze_body = _label("", 12, Palette.TEXT)
	_gaze_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gaze_body.custom_minimum_size = Vector2(320.0, 0.0)
	_gaze_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_gaze_body)

	_gaze_foot = _label("", 11, Palette.MUTED)
	col.add_child(_gaze_foot)


func _refresh_gaze() -> void:
	if _reticle == null or _gaze_panel == null or sim == null:
		return
	var active_fp := _eye_mode and not IsIntroVisible() and not IsModalOpen()
	_reticle.visible = active_fp
	if not active_fp:
		_gaze_panel.visible = false
		if _reticle_tag != null:
			_reticle_tag.visible = false
		return
	var entry := sim.CellEntity(_gaze_cell, _gaze_layer) if _gaze_cell.x >= 0 else {}
	var has_target := not entry.is_empty()
	var tick_col := Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.72) if has_target else Color(0.75, 0.88, 0.94, 0.28)
	for tick in _reticle_ticks:
		(tick as ColorRect).color = tick_col

	if not has_target or _gaze_suppressed:
		_gaze_panel.visible = false
		if _reticle_tag != null:
			_reticle_tag.visible = false
		return

	var kind := String(entry.get("kind", ""))
	var eid := int(entry.get("id", -1))
	var g_lbadge := (" [L%d]" % _gaze_layer) if _gaze_layer > 0 else ""
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(eid)
			if g == null:
				_gaze_panel.visible = false
				return
			if _is_mystery_ghost(g.type_id):
				_gaze_title.text = "未知怪机器 · ？？？" + g_lbadge
				_gaze_badge.text = "待破译"
				_gaze_badge.add_theme_color_override("font_color", Palette.WARN)
				_gaze_body.text = "倾角 %.2f · 角速度 %.2f · 支撑 %d\n%s" % [
					g.angle, g.angular_velocity, g.last_contacts, Codex.GhostRiddle(g.type_id),
				]
				_gaze_foot.text = "[左键] 锁定详情 · [R] 旋转朝向 · 绿球=脚 / 橙环=身"
			else:
				_gaze_title.text = String(g.def.get("name", g.type_id)) + g_lbadge
				var st := "✓ 立正脉冲中" if g.standing else "翘脚待顶"
				var scol := Palette.ACCENT if g.standing else Palette.MUTED
				if g.IsTopple():
					st = "待推倒砸击" if g.topple_armed else "已扣下回弹"
					scol = Palette.WARN
				elif g.IsOscillate():
					st = "高速摆动中" if absf(g.angular_velocity) >= g.trigger_speed * 0.7 else "静止（待砸）"
					scol = Palette.ACCENT if absf(g.angular_velocity) >= g.trigger_speed * 0.7 else Palette.MUTED
				elif g.IsBrace():
					st = ("承重 %d 只 · 发波" % g.support_load) if g.support_load > 0 else ("立正（无人靠）" if g.standing else "翘脚待顶")
					scol = Palette.ACCENT if g.support_load > 0 else Palette.WARN
				elif g.IsRelay():
					st = "中继发波中" if g.relay_active > 0.0 else "待机监听脉冲"
					scol = Palette.ACCENT if g.relay_active > 0.0 else Palette.MUTED
				_gaze_badge.text = st
				_gaze_badge.add_theme_color_override("font_color", scol)
				var extra := ""
				if g.IsMultiContact():
					extra = " · 支撑 %d/%d" % [g.last_contacts, g.contacts_required]
				elif g.IsTopple():
					extra = " · 砸向 %s 格" % _facing_label(g.facing)
				_gaze_body.text = "朝向 %s · 周期 %.2fs · 振幅 %.2f · 射程 %.1f%s\n实时倾角 %.2f · 角速度 %.2f" % [
					_facing_label(g.facing), g.EffPeriod(), g.EffAmplitude(), g.EffRange(), extra,
					g.angle, g.angular_velocity,
				]
				_gaze_foot.text = "[左键] 锁定详情 · [R] 旋转 · [Del] 拆除 · 绿球=受力脚"
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(eid)
			if m == null:
				_gaze_panel.visible = false
				return
			_gaze_title.text = String(m.def.get("name", m.type_id)) + g_lbadge
			_gaze_badge.text = "● 发力中" if m.pushing else "○ 缺电停摆"
			_gaze_badge.add_theme_color_override("font_color", Palette.ACCENT if m.pushing else Palette.WARN)
			var pv := sim.PreviewPlacement(Sim.KIND_MECH, m.type_id, m.cell, m.facing, m.layer)
			var diag := String(pv.get("summary", ""))
			_gaze_body.text = "作用诊断：%s\n插槽：%s" % [diag, _slot_text(m)]
			_gaze_foot.text = "[左键] 选中 / 插换鬼晶 · [右键] 取晶 · [R] 旋转"
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(eid)
			if c == null:
				_gaze_panel.visible = false
				return
			_gaze_title.text = String(c.def.get("name", c.type_id)) + g_lbadge
			_gaze_badge.text = "%.0f / %.0f" % [c.charge, c.capacity]
			_gaze_badge.add_theme_color_override("font_color", Palette.CRYSTAL if c.charge >= 1.0 else Palette.MUTED)
			_gaze_body.text = "可供机关发力 %.0f 次 · 靠近立正鬼会自动充能。" % floor(c.charge)
			_gaze_foot.text = "[左键] 拿起鬼晶（再点机关插槽可一键插/换）"
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(eid)
			if b == null:
				_gaze_panel.visible = false
				return
			_gaze_title.text = String(b.def.get("name", b.type_id)) + g_lbadge
			_gaze_badge.text = ("升运 → L%d" % (b.layer + 1)) if b.IsElevator() else ("朝向 " + _facing_label(b.facing))
			_gaze_badge.add_theme_color_override("font_color", Palette.ACCENT)
			_gaze_body.text = "速度 %.1f 格/秒 · 带面 %d / %d 颗鬼晶" % [b.speed, b.items.size(), b.capacity]
			_gaze_foot.text = "[左键] 选中 / 放晶 · [右键] 拿带面晶 · [R] 旋转"
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(eid)
			if s == null:
				_gaze_panel.visible = false
				return
			_gaze_title.text = String(s.def.get("name", s.type_id)) + g_lbadge
			_gaze_badge.text = ("青箭来料 · " + _facing_label(s.facing)) if s.source == "belt" else "自动换晶"
			_gaze_badge.add_theme_color_override("font_color", Palette.CRYSTAL)
			_gaze_body.text = "每 %.1fs 换料一次 · 每次抽 %.0f 单位 · 照看半径 %.1f 格（跨±1层）" % [s.swap_period, s.drain, s.service_radius]
			_gaze_foot.text = "[左键] 选中 · [R] 旋转方向 · [Del] 拆除"
		_:
			_gaze_panel.visible = false
			if _reticle_tag != null:
				_reticle_tag.visible = false
			return
	var should_show := not (_inspector != null and _inspector.visible)
	var was_vis := _gaze_panel.visible
	_gaze_panel.visible = should_show
	if should_show and (not was_vis or _last_gaze_anim_cell != _gaze_cell):
		_last_gaze_anim_cell = _gaze_cell
		UiMotion.SlideIn(_gaze_panel, Vector2(-14.0, 0.0), 0.16)
	if _reticle_tag != null:
		_reticle_tag.text = "%s · %s" % [_gaze_title.text, _gaze_badge.text]
		_reticle_tag.visible = true


func _build_plan_bar() -> void:
	_plan_bar = _panel()
	_place(_plan_bar, 0.5, 0, 0.5, 0, -430, 96, 430, 166)
	_plan_bar.visible = false
	_root.add_child(_plan_bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_plan_bar.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var title := _label("平视全景", 15, Palette.ACCENT, true)
	row.add_child(title)
	var tip := _label("WASD 走位（可走出领地、穿过机关）· 鼠标仍可建造/选中 · Tab 幽灵视角 · G / Esc 返回", 13, Palette.TEXT)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tip)
	var back := Button.new()
	back.text = "返回 (G)"
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func(): PlanModeRequested.emit())
	row.add_child(back)
	_plan_preview = _label("下一波：—", 11, Palette.MUTED)
	_plan_preview.autowrap_mode = TextServer.AUTOWRAP_OFF
	_plan_preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_plan_preview)


func SetPlanMode(on: bool) -> void:
	_plan_mode = on
	_eye_mode = false
	if _plan_bar != null:
		_plan_bar.visible = on
	if _plan_button != null:
		_plan_button.text = "退出全景 (G)" if on else "全景 (G)"
	if _view_button != null:
		_view_button.text = "幽灵 (Tab)"
	if _eye_bar != null:
		_eye_bar.visible = false
	if _build_bar != null:
		_build_bar.visible = not IsIntroVisible()
	if _right_panel != null:
		_right_panel.visible = false
	if _hint_panel != null:
		_hint_panel.visible = not IsIntroVisible()
		_hint_panel.offset_right = -16.0
	if not on:
		_inspector.visible = _inspector_cell.x >= 0 and not IsIntroVisible()
	elif _inspector_cell.x >= 0:
		_inspector.visible = true
	_refresh_layer_bar()


func _build_lab_bar() -> void:
	_lab_bar = _panel()
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.036, 0.056, 0.080, 0.93)
	lsb.border_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.55)
	lsb.set_border_width_all(1)
	lsb.border_width_left = 4
	lsb.set_corner_radius_all(10)
	lsb.content_margin_left = 14
	lsb.content_margin_right = 12
	lsb.content_margin_top = 8
	lsb.content_margin_bottom = 8
	lsb.shadow_color = Color(0, 0, 0, 0.42)
	lsb.shadow_size = 10
	_lab_bar.add_theme_stylebox_override("panel", lsb)
	_place(_lab_bar, 0.5, 0, 0.5, 0, -420, 96, 420, 162)
	_lab_bar.visible = false
	_root.add_child(_lab_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_lab_bar.add_child(row)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var title := _label("试机实验阶段 · 物理实时运行，魅暂不刷出", 14, Palette.WARN, true)
	col.add_child(title)
	_lab_status = _label("自由摆放机关与鬼晶摸索规律，搭好自动化产线后再开波。", 12, Palette.TEXT)
	_lab_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_lab_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_lab_status)

	_lab_refill_btn = Button.new()
	_lab_refill_btn.text = "补满试机电量"
	_lab_refill_btn.tooltip_text = "试机期间免费补满初始鬼晶电量，放心反复测试"
	_lab_refill_btn.focus_mode = Control.FOCUS_NONE
	_lab_refill_btn.custom_minimum_size = Vector2(106, 36)
	_lab_refill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lab_refill_btn.add_theme_font_size_override("font_size", 12)
	_lab_refill_btn.pressed.connect(func(): LabRefillRequested.emit())
	UiMotion.AttachButtonJuice(_lab_refill_btn)
	row.add_child(_lab_refill_btn)

	_lab_start_btn = Button.new()
	_lab_start_btn.text = "开始守夜 (F)"
	_lab_start_btn.focus_mode = Control.FOCUS_NONE
	_lab_start_btn.custom_minimum_size = Vector2(118, 36)
	_lab_start_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_lab_start_btn.add_theme_font_size_override("font_size", 13)
	_lab_start_btn.add_theme_stylebox_override("normal", _accent_button_style(false))
	_lab_start_btn.add_theme_stylebox_override("hover", _accent_button_style(true))
	_lab_start_btn.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_lab_start_btn.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	_lab_start_btn.pressed.connect(func(): SkipPrepRequested.emit())
	UiMotion.AttachButtonJuice(_lab_start_btn, 1.05)
	row.add_child(_lab_start_btn)


func _refresh_lab_bar() -> void:
	if _lab_status == null or sim == null:
		return
	if _lab_refill_btn != null:
		_lab_refill_btn.visible = sim.waves.next_index == 0
	var featured: Array = sim.level.get("featured_ghosts", [])
	var pending: int = 0
	var solved_names: Array = []
	for tid in featured:
		var s := String(tid)
		if _is_mystery_ghost(s):
			pending += 1
		else:
			solved_names.append(String(GameData.Ghost(s).get("name", s)))
	if sim.waves.next_index > 0:
		_lab_status.text = "波次倒计时已暂停（调机模式）：调整完产线后按 F 立刻开波。"
		_lab_status.add_theme_color_override("font_color", Palette.TEXT)
	elif pending > 0:
		_lab_status.text = "场上还有 %d 种未知怪机器（头顶 ？）待破译——点击看线索，亲手触发它！" % pending
		_lab_status.add_theme_color_override("font_color", Palette.TEXT)
	elif not solved_names.is_empty():
		_lab_status.text = "✓ 已破译「%s」！搭好自动化产线后，随时按 F 开始守夜。" % "、".join(solved_names)
		_lab_status.add_theme_color_override("font_color", Palette.ACCENT)
	else:
		_lab_status.text = "物理实时运行中：自由实验与搭建产线，准备好按 F 开波。"
		_lab_status.add_theme_color_override("font_color", Palette.TEXT)


func _is_mystery_ghost(type_id: String) -> bool:
	if _codex == null or sim == null:
		return false
	var featured: Array = sim.level.get("featured_ghosts", [])
	return featured.has(type_id) and not _codex.IsGhostDiscovered(type_id)


## 首次破译一只怪机器规律时播放柔光闪屏与结论提示。
func PlayDiscoveryBanner(ghost_name: String, summary: String) -> void:
	_play_screen_flash(Color(1.0, 0.90, 0.52), 0.16, 0.38)
	ShowToast("✦ 已破译「%s」：%s" % [ghost_name, summary])
	UiMotion.ShimmerSweep(_toast_panel, Color(1.0, 0.85, 0.42, 0.55), 0.65)
	if _inspector != null and _inspector.visible:
		_refresh_inspector()


func _build_tutorial() -> void:
	tutorial_guide = TutorialGuide.new()
	tutorial_guide.Setup(_bold, _display, _mono)
	tutorial_guide.NextRequested.connect(func(): TutorialNextRequested.emit())
	tutorial_guide.PrevRequested.connect(func(): TutorialPrevRequested.emit())
	tutorial_guide.StepJumpRequested.connect(func(step: int): TutorialStepJumpRequested.emit(step))
	tutorial_guide.SkipRequested.connect(func(): TutorialSkipped.emit())
	tutorial_guide.GoNight1Requested.connect(func(): TutorialGoNight1Requested.emit())
	_root.add_child(tutorial_guide)
	_tut = tutorial_guide


func _build_debug_panel() -> void:
	debug_panel = DebugPanel.new()
	debug_panel.Setup(sim, _bold, _mono)
	debug_panel.Closed.connect(func(): DebugToggleRequested.emit())
	debug_panel.ToggleChanged.connect(func(key: String, on: bool): DebugFlagChanged.emit(key, on))
	debug_panel.ActionRequested.connect(func(action: String, payload: Variant): DebugActionRequested.emit(action, payload))
	_root.add_child(debug_panel)


## 展示新手教程指定步骤（0..7），附带动态勾选子目标与诊断提示。
func ShowTutorialStep(step: int, task_states: Array = [], status_note: String = "", not_night1: bool = false) -> void:
	if tutorial_guide == null:
		return
	tutorial_guide.ShowStep(step, task_states, status_note, not_night1)


## 刷新当前步骤的子任务勾选与提示，不重新播切步入场动画。
func UpdateTutorialTasks(task_states: Array, status_note: String = "") -> void:
	if tutorial_guide != null and tutorial_guide.IsActive():
		tutorial_guide.SetTaskStates(task_states, status_note)


func HideTutorial() -> void:
	if tutorial_guide != null:
		tutorial_guide.HideGuide()
	ClearBuildHighlight()


func HighlightBuild(type_id: String, callout_text: String = "") -> void:
	ClearBuildHighlight()
	var card: Control = _buttons.get(type_id)
	if card == null:
		return
	_tut_button = card
	if tutorial_guide != null:
		var tip := callout_text if not callout_text.is_empty() else ("▼ 点这里选「%s」" % GameData.DisplayName(type_id))
		tutorial_guide.HighlightControl(card, tip, Palette.WARN)


## 高亮任意命名 HUD 目标（"view_button" / "lab_start" / "lab_refill" / "right_panel" / "build:<id>"）。
func HighlightTarget(target_name: String, callout_text: String = "", accent: Color = Palette.WARN) -> void:
	ClearBuildHighlight()
	if target_name.is_empty():
		return
	if target_name.begins_with("build:"):
		HighlightBuild(target_name.substr("build:".length()), callout_text)
		return
	var ctrl: Control = null
	match target_name:
		"view_button":
			ctrl = _view_button
		"lab_start":
			ctrl = _lab_start_btn if (_lab_bar != null and _lab_bar.visible and _lab_start_btn != null) else _skip_prep_button
		"lab_refill":
			ctrl = _lab_refill_btn if (_lab_bar != null and _lab_bar.visible and _lab_refill_btn != null and _lab_refill_btn.visible) else null
		"right_panel":
			ctrl = _right_panel
	if ctrl != null and tutorial_guide != null:
		tutorial_guide.HighlightControl(ctrl, callout_text, accent)


func ClearBuildHighlight() -> void:
	if _tut_button != null:
		_tut_button.modulate = Color.WHITE
		_tut_button = null
	if tutorial_guide != null:
		tutorial_guide.ClearHighlight()


## 新手教程全部通关时的祝贺提示。
func PlayTutorialCompleteBanner() -> void:
	_play_screen_flash(Color(0.55, 0.98, 0.88), 0.20, 0.42)
	ShowToast("✦ 新手教程完成！继续守完本夜，探索更多怪机器吧！")
	UiMotion.ShimmerSweep(_toast_panel, Color(1.0, 0.85, 0.42, 0.60), 0.70)


## 开关 Debug 调试面板并同步顶栏与菜单按钮状态。
func SetDebugOpen(on: bool) -> void:
	if debug_panel != null:
		debug_panel.SetOpen(on)
	if _menu_debug_check != null:
		_menu_debug_check.set_pressed_no_signal(on)
	if _debug_top_btn != null:
		_debug_top_btn.text = "DBG●" if on else "DBG"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(DebugPanel.ACCENT.r, DebugPanel.ACCENT.g, DebugPanel.ACCENT.b, 0.30 if on else 0.10)
		sb.border_color = DebugPanel.ACCENT if on else Color(DebugPanel.ACCENT.r, DebugPanel.ACCENT.g, DebugPanel.ACCENT.b, 0.42)
		sb.set_border_width_all(2 if on else 1)
		sb.set_corner_radius_all(8)
		_debug_top_btn.add_theme_stylebox_override("normal", sb)
		_debug_top_btn.add_theme_stylebox_override("hover", sb)


func IsDebugOpen() -> bool:
	return debug_panel != null and debug_panel.IsOpen()


func SyncDebugState(hover_cell: Vector2i, selected_cell: Vector2i, cam_summary: String) -> void:
	if debug_panel != null:
		debug_panel.UpdateContext(hover_cell, selected_cell, cam_summary)
		debug_panel.SyncFlags()


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.050, 0.074, 0.92)
	sb.border_color = Palette.WARN.darkened(0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_toast_panel.add_theme_stylebox_override("panel", sb)
	_toast_panel.visible = false
	_place(_toast_panel, 0.5, 0, 0.5, 0, -280, 98, 280, 136)
	_root.add_child(_toast_panel)

	_toast = _label("", 15, Palette.WARN, true)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast)


func _build_clear_fx() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.95, 0.8, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	# 保留隐藏节点兼容引用；战斗清场 / 共振绝不弹出文字横幅，只走纯视觉闪屏 + 3D 特效 + 镜头抖动。
	_banner = _display_label("", 68, Palette.WARN)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_banner.visible = false
	_place(_banner, 0.0, 0.30, 1.0, 0.30, 0, 0, 0, 96)
	_root.add_child(_banner)


var _flash_tween: Tween = null


## 纯视觉全屏瞬间光晕（不弹文字横幅），配合 3D 冲击波与镜头震动呈现爆发手感。
func _play_screen_flash(color: Color, alpha: float = 0.26, duration: float = 0.40) -> void:
	if _flash == null:
		return
	if _flash_tween != null and is_instance_valid(_flash_tween):
		_flash_tween.kill()
		_flash_tween = null
	_flash.color = Color(color.r, color.g, color.b, alpha)
	if DisplayServer.get_name() != "headless":
		_flash_tween = create_tween()
		_flash_tween.tween_property(_flash, "color:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_flash.color.a = 0.0


func _build_intro() -> void:
	_intro = Control.new()
	_intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro.visible = false
	_root.add_child(_intro)

	var backdrop := IntroBackdrop.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro.add_child(backdrop)

	# =====================================================================
	# 第 1 页：极简主页面（留白、氛围、核心入口，零冗长策划文案）
	# =====================================================================
	_intro_home = Control.new()
	_intro_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(_intro_home)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 12)
	_place(center, 0.5, 0.5, 0.5, 0.5, -240, -268, 240, 268)
	_intro_home.add_child(center)

	var title := _display_label("鬼  工  厂", 76, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.05, 0.85))
	center.add_child(title)

	var english := _mono_label("G H O S T   F A C T O R Y", 13, Palette.MUTED)
	english.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(english)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.color = Palette.ACCENT
	rule.custom_minimum_size = Vector2(200, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(rule)
	center.add_child(rule_wrap)

	var gap_hero := Control.new()
	gap_hero.custom_minimum_size = Vector2(0, 30)
	gap_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(gap_hero)

	var menu_col := VBoxContainer.new()
	menu_col.add_theme_constant_override("separation", 10)
	menu_col.custom_minimum_size = Vector2(330, 0)
	menu_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(menu_col)

	_intro_continue = Button.new()
	_intro_continue.text = "继续守夜"
	_intro_continue.focus_mode = Control.FOCUS_NONE
	_intro_continue.custom_minimum_size = Vector2(330, 52)
	_intro_continue.add_theme_font_size_override("font_size", 16)
	_intro_continue.add_theme_stylebox_override("normal", _accent_button_style(false))
	_intro_continue.add_theme_stylebox_override("hover", _accent_button_style(true))
	_intro_continue.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_intro_continue.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	_intro_continue.pressed.connect(_on_intro_start)
	UiMotion.AttachButtonJuice(_intro_continue, 1.03)
	menu_col.add_child(_intro_continue)

	var select_btn := Button.new()
	select_btn.text = "选择关卡与难度  →"
	select_btn.focus_mode = Control.FOCUS_NONE
	select_btn.custom_minimum_size = Vector2(330, 46)
	select_btn.add_theme_font_size_override("font_size", 15)
	select_btn.pressed.connect(func(): ShowStageSelect())
	UiMotion.AttachButtonJuice(select_btn, 1.03)
	menu_col.add_child(select_btn)

	var intro_tut_btn := Button.new()
	intro_tut_btn.text = "✦ 新手教程（8 步详尽实战）"
	intro_tut_btn.focus_mode = Control.FOCUS_NONE
	intro_tut_btn.custom_minimum_size = Vector2(330, 44)
	intro_tut_btn.add_theme_font_size_override("font_size", 14)
	var itsb := StyleBoxFlat.new()
	itsb.bg_color = Color(0.16, 0.11, 0.04, 0.94)
	itsb.border_color = Palette.WARN
	itsb.set_border_width_all(2)
	itsb.set_corner_radius_all(8)
	itsb.shadow_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.28)
	itsb.shadow_size = 8
	var itsb_h := itsb.duplicate() as StyleBoxFlat
	itsb_h.bg_color = Color(0.24, 0.16, 0.05, 0.98)
	intro_tut_btn.add_theme_stylebox_override("normal", itsb)
	intro_tut_btn.add_theme_stylebox_override("hover", itsb_h)
	intro_tut_btn.add_theme_color_override("font_color", Palette.WARN.lightened(0.18))
	intro_tut_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.88))
	intro_tut_btn.pressed.connect(func(): IntroTutorialRequested.emit())
	UiMotion.AttachButtonJuice(intro_tut_btn, 1.03)
	menu_col.add_child(intro_tut_btn)

	var sub_btns := HBoxContainer.new()
	sub_btns.add_theme_constant_override("separation", 10)
	menu_col.add_child(sub_btns)

	var journal_btn := Button.new()
	journal_btn.text = "工场手记 (J)"
	journal_btn.focus_mode = Control.FOCUS_NONE
	journal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_btn.custom_minimum_size = Vector2(0, 42)
	journal_btn.add_theme_font_size_override("font_size", 13)
	journal_btn.pressed.connect(func(): ToggleCodex())
	UiMotion.AttachButtonJuice(journal_btn)
	sub_btns.add_child(journal_btn)

	var help_btn := Button.new()
	help_btn.text = "操作说明 (H)"
	help_btn.focus_mode = Control.FOCUS_NONE
	help_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_btn.custom_minimum_size = Vector2(0, 42)
	help_btn.add_theme_font_size_override("font_size", 13)
	help_btn.pressed.connect(func(): ToggleHelp())
	UiMotion.AttachButtonJuice(help_btn)
	sub_btns.add_child(help_btn)

	_intro_continue_sub = _mono_label("", 11, Palette.MUTED)
	_intro_continue_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_col.add_child(_intro_continue_sub)

	# 极简底栏：左侧档案计数 + 右侧静音切换
	_intro_progress = _mono_label("标准夜已守住 0 / 4  ·  工场手记 0 / 8", 12, Palette.MUTED)
	_place(_intro_progress, 0, 1, 0, 1, 28, -42, 540, -18)
	_intro_home.add_child(_intro_progress)

	var intro_dbg_btn := Button.new()
	intro_dbg_btn.text = "⚙ 调试模式 (F1)"
	intro_dbg_btn.focus_mode = Control.FOCUS_NONE
	intro_dbg_btn.add_theme_font_size_override("font_size", 12)
	intro_dbg_btn.add_theme_color_override("font_color", DebugPanel.ACCENT.lightened(0.18))
	_place(intro_dbg_btn, 1, 1, 1, 1, -264, -48, -134, -14)
	intro_dbg_btn.pressed.connect(func(): DebugToggleRequested.emit())
	UiMotion.AttachButtonJuice(intro_dbg_btn)
	_intro_home.add_child(intro_dbg_btn)

	_intro_mute_btn = Button.new()
	_intro_mute_btn.text = "音效：开"
	_intro_mute_btn.focus_mode = Control.FOCUS_NONE
	_intro_mute_btn.add_theme_font_size_override("font_size", 12)
	_place(_intro_mute_btn, 1, 1, 1, 1, -124, -48, -24, -14)
	_intro_mute_btn.pressed.connect(func():
		_muted = not _muted
		_intro_mute_btn.text = "音效：关" if _muted else "音效：开"
		MuteToggled.emit(_muted)
	)
	UiMotion.AttachButtonJuice(_intro_mute_btn)
	_intro_home.add_child(_intro_mute_btn)

	# =====================================================================
	# 第 2 页：独立关卡与难度选择页（每种难度独立主题色、生效参数与通关记录）
	# =====================================================================
	_intro_select = Control.new()
	_intro_select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_select.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_select.visible = false
	_intro.add_child(_intro_select)

	var sel_wrap := VBoxContainer.new()
	sel_wrap.add_theme_constant_override("separation", 14)
	_place(sel_wrap, 0, 0, 1, 1, 56, 26, -56, -24)
	_intro_select.add_child(sel_wrap)

	# 顶部导航栏：返回主页 + 标题 + 当前难度通关徽章
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	sel_wrap.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "←  返回主页"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.custom_minimum_size = Vector2(132, 38)
	back_btn.add_theme_font_size_override("font_size", 13)
	back_btn.pressed.connect(func(): ShowIntroHome(true))
	UiMotion.AttachButtonJuice(back_btn)
	nav.add_child(back_btn)

	var sel_title := _display_label("选择夜幕", 28, Palette.TEXT)
	sel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(sel_title)

	var pill_box := PanelContainer.new()
	pill_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.036, 0.058, 0.086, 0.90)
	psb.border_color = Color(0.20, 0.36, 0.46, 0.70)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(8)
	psb.content_margin_left = 12
	psb.content_margin_right = 12
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	pill_box.add_theme_stylebox_override("panel", psb)
	_sel_header_pill = _mono_label("标准夜 · 已守住 0 / 4", 12, Palette.ACCENT)
	pill_box.add_child(_sel_header_pill)
	nav.add_child(pill_box)

	# 4 个独立难度分页标签（标准夜 / 紧箍夜 / 孤军夜 / 催命夜）
	var mod_row := HBoxContainer.new()
	mod_row.add_theme_constant_override("separation", 10)
	sel_wrap.add_child(mod_row)
	var mod_choices: Array = [{"id": "", "name": "标准夜", "desc": "无额外约束"}]
	mod_choices.append_array(GameData.Modifiers())
	for m in mod_choices:
		var mid := String(m.get("id", ""))
		var mb := Button.new()
		mb.text = String(m.get("name", mid))
		mb.tooltip_text = String(m.get("desc", ""))
		mb.toggle_mode = true
		mb.focus_mode = Control.FOCUS_NONE
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 42)
		mb.add_theme_font_size_override("font_size", 14)
		mb.pressed.connect(func():
			_switch_difficulty_tab(mid)
		)
		UiMotion.AttachButtonJuice(mb, 1.02)
		mod_row.add_child(mb)
		_intro_mod_buttons[mid] = mb

	# 当前难度独立横幅（随难度变色、展示该难度规则与通关进度条）
	_sel_diff_banner = _panel()
	sel_wrap.add_child(_sel_diff_banner)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 16)
	_sel_diff_banner.add_child(brow)
	var bcol := VBoxContainer.new()
	bcol.add_theme_constant_override("separation", 2)
	bcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(bcol)
	_sel_diff_title = _display_label("标准工场 · 完整规则", 19, Palette.ACCENT)
	bcol.add_child(_sel_diff_title)
	_sel_diff_desc = _label("标准预算与准备节奏，适合自由试机、破译怪机器与首次守夜。", 12, Palette.MUTED)
	bcol.add_child(_sel_diff_desc)

	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 4)
	pbox.custom_minimum_size = Vector2(180, 0)
	pbox.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_child(pbox)
	var pline := HBoxContainer.new()
	pline.add_child(_label("本难度进度", 11, Palette.MUTED))
	var psp := Control.new()
	psp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pline.add_child(psp)
	_sel_diff_progress = _mono_label("0 / 4 夜", 12, Palette.ACCENT)
	pline.add_child(_sel_diff_progress)
	pbox.add_child(pline)
	_sel_diff_bar = ProgressBar.new()
	_sel_diff_bar.min_value = 0
	_sel_diff_bar.max_value = 4
	_sel_diff_bar.value = 0
	_sel_diff_bar.show_percentage = false
	_sel_diff_bar.custom_minimum_size = Vector2(0, 7)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.05, 0.08, 0.12)
	pbg.set_corner_radius_all(3)
	_sel_diff_bar.add_theme_stylebox_override("background", pbg)
	pbox.add_child(_sel_diff_bar)

	# 可滚动的双列关卡卡画廊（适配 5 夜及未来更多夜幕，每张卡动态反映当前难度的生效预算与独立通关记录）
	var sel_scroll := ScrollContainer.new()
	sel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sel_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sel_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sel_wrap.add_child(sel_scroll)

	_sel_grid = GridContainer.new()
	_sel_grid.columns = 2
	_sel_grid.add_theme_constant_override("h_separation", 14)
	_sel_grid.add_theme_constant_override("v_separation", 14)
	_sel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sel_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sel_scroll.add_child(_sel_grid)

	for level_id in GameData.LevelIds():
		var id := String(level_id)
		if GameData.Level(id).is_empty():
			continue
		_sel_grid.add_child(_make_night_card(id))


func _switch_difficulty_tab(mod_id: String) -> void:
	var changed := _active_intro_mod != mod_id
	_active_intro_mod = mod_id
	GameSession.modifier_id = mod_id
	ModifierSelected.emit(mod_id)
	_refresh_intro_meta()
	if changed:
		var accent: Color = _diff_theme(mod_id)["color"]
		if _sel_diff_banner != null:
			UiMotion.ShimmerSweep(_sel_diff_banner, Color(accent.r, accent.g, accent.b, 0.35), 0.48)
		UiMotion.StaggerReveal(_intro_cards.values(), 0.045, 0.94, 0.22)


func _diff_tab_style(accent: Color, active: bool, hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(
			lerpf(0.045, accent.r, 0.16),
			lerpf(0.072, accent.g, 0.16),
			lerpf(0.100, accent.b, 0.16),
			0.96)
		sb.border_color = accent
		sb.set_border_width_all(2)
		sb.border_width_top = 3
		sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.24)
		sb.shadow_size = 8
	elif hovered:
		sb.bg_color = Color(0.075, 0.118, 0.162, 0.95)
		sb.border_color = accent.darkened(0.15)
		sb.set_border_width_all(1)
	else:
		sb.bg_color = Color(0.036, 0.056, 0.082, 0.88)
		sb.border_color = Color(0.16, 0.28, 0.38, 0.65)
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _accent_button_style(hovered: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.ACCENT.lightened(0.10) if hovered else Palette.ACCENT
	sb.border_color = Palette.ACCENT.lightened(0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.24)
	sb.shadow_size = 10
	return sb


func _make_night_card(level_id: String) -> Panel:
	var level := GameData.Level(level_id)
	var level_name := String(level.get("name", level_id))
	var card := Panel.new()
	card.custom_minimum_size = Vector2(460, 154)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_style(false, false, Palette.ACCENT))

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -20
	row.offset_top = 16
	row.offset_bottom = -16
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var num := _display_label(_roman(GameData.LevelIds().find(level_id) + 1), 42, Palette.ACCENT)
	num.custom_minimum_size = Vector2(54, 0)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(num)
	_intro_nums[level_id] = num

	var sep := ColorRect.new()
	sep.color = Color(0.20, 0.34, 0.44, 0.45)
	sep.custom_minimum_size = Vector2(1, 0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sep)

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_lbl := _display_label(level_name, 24, Palette.TEXT)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_lbl)
	var tag := _label("未通关", 11, Palette.MUTED, true)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(tag)
	_intro_tags[level_id] = tag
	mid.add_child(top_row)

	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 8)
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme_badge := String(level.get("badge", ""))
	if not theme_badge.is_empty():
		var pill := PanelContainer.new()
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.06, 0.11, 0.15, 0.92)
		psb.border_color = Color(0.22, 0.40, 0.50, 0.65)
		psb.set_border_width_all(1)
		psb.set_corner_radius_all(6)
		psb.content_margin_left = 8
		psb.content_margin_right = 8
		psb.content_margin_top = 2
		psb.content_margin_bottom = 2
		pill.add_theme_stylebox_override("panel", psb)
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(_label(theme_badge, 11, Palette.TEXT))
		pill_row.add_child(pill)
	var badge := _label("", 11, Palette.ACCENT, true)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.visible = false
	pill_row.add_child(badge)
	_intro_badges[level_id] = badge
	mid.add_child(pill_row)

	# 中部微缩蓝图场地示意 + 场地尺度 / 焦点怪机器标牌（直观区分四夜地图格局，零冗余长文案）
	var body_row := HBoxContainer.new()
	body_row.add_theme_constant_override("separation", 14)
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(body_row)

	var sketch := _NightMapSketch.new()
	sketch.Configure(level, Palette.ACCENT)
	body_row.add_child(sketch)
	_intro_maps[level_id] = sketch

	var meta_col := VBoxContainer.new()
	meta_col.add_theme_constant_override("separation", 5)
	meta_col.alignment = BoxContainer.ALIGNMENT_CENTER
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_row.add_child(meta_col)

	var gdict: Dictionary = level.get("grid", {})
	var bdict: Dictionary = level.get("buildable", {})
	var allow_out := bool(level.get("allow_outlaw", false))
	var dim_line := "场地 %d×%d  ·  初始领地 %d×%d%s" % [
		int(gdict.get("w", 13)), int(gdict.get("h", 13)),
		int(bdict.get("w", 11)), int(bdict.get("h", 11)),
		"  ·  可越界扩地" if allow_out else "",
	]
	meta_col.add_child(_mono_label(dim_line, 11, Palette.MUTED))

	var feat_names: Array = []
	for ftid in level.get("featured_ghosts", []):
		feat_names.append(GameData.DisplayName(String(ftid)))
	if not feat_names.is_empty():
		meta_col.add_child(_label("核心怪机器：" + " / ".join(feat_names), 12, Palette.TEXT))

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	foot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats := _mono_label("", 12, Palette.TEXT)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_row.add_child(stats)
	_intro_stats[level_id] = stats
	var action := _label("进入本夜  →", 13, Palette.ACCENT, true)
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot_row.add_child(action)
	_intro_actions[level_id] = action
	mid.add_child(foot_row)

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.mouse_entered.connect(func():
		var ac: Color = _diff_theme(_active_intro_mod)["color"]
		var hi := _cleared_bucket_for(_active_intro_mod).has(level_id)
		card.add_theme_stylebox_override("panel", _card_style(true, hi, ac))
		UiMotion.HoverLift(card, true, 1.022, 1.06, 0.13)
	)
	hit.mouse_exited.connect(func():
		var ac: Color = _diff_theme(_active_intro_mod)["color"]
		var hi := _cleared_bucket_for(_active_intro_mod).has(level_id)
		card.add_theme_stylebox_override("panel", _card_style(false, hi, ac))
		UiMotion.HoverLift(card, false, 1.0, 1.0, 0.15)
	)
	hit.pressed.connect(func():
		UiMotion.PressPunch(card, 0.98, 1.01, 0.14)
		GameSession.modifier_id = _active_intro_mod
		LevelRequested.emit(level_id)
	)
	card.add_child(hit)

	_intro_cards[level_id] = card
	return card


func _card_style(hovered: bool, highlighted: bool, accent: Color = Palette.ACCENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if hovered:
		sb.bg_color = Color(
			lerpf(0.070, accent.r, 0.13),
			lerpf(0.105, accent.g, 0.13),
			lerpf(0.145, accent.b, 0.13),
			0.97)
	elif highlighted:
		sb.bg_color = Color(
			lerpf(0.042, accent.r, 0.08),
			lerpf(0.068, accent.g, 0.08),
			lerpf(0.098, accent.b, 0.08),
			0.96)
	else:
		sb.bg_color = Color(0.036, 0.058, 0.084, 0.94)
	sb.border_color = accent if hovered else (Color(accent.r, accent.g, accent.b, 0.72) if highlighted else Color(0.18, 0.30, 0.40, 0.75))
	sb.set_border_width_all(2 if hovered else 1)
	sb.border_width_left = 4 if (highlighted or hovered) else 2
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.22) if hovered else Color(0, 0, 0, 0.38)
	sb.shadow_size = 14 if hovered else 8
	sb.set_content_margin_all(0)
	return sb


func _roman(n: int) -> String:
	match n:
		1:
			return "Ⅰ"
		2:
			return "Ⅱ"
		3:
			return "Ⅲ"
		4:
			return "Ⅳ"
		5:
			return "Ⅴ"
	return str(n)


func _build_codex() -> void:
	_codex_panel = CodexPanel.new()
	_codex_panel.Setup(_codex, _bold)
	_root.add_child(_codex_panel)


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.visible = false
	_root.add_child(_menu)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.025, 0.04, 0.80)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)

	var panel := _panel()
	_menu_panel = panel
	_place(panel, 0.5, 0.5, 0.5, 0.5, -240, -280, 240, 280)
	_menu.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(_display_label("工场菜单", 26, Palette.TEXT))
	col.add_child(_hline())

	# 音量滑块
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 10)
	vrow.add_child(_label("主音量", 14, Palette.TEXT))
	_menu_vol_slider = HSlider.new()
	_menu_vol_slider.focus_mode = Control.FOCUS_NONE
	_menu_vol_slider.min_value = 0.0
	_menu_vol_slider.max_value = 100.0
	_menu_vol_slider.step = 5.0
	_menu_vol_slider.value = _volume * 100.0
	_menu_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_vol_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_vol_slider.value_changed.connect(func(val: float):
		_volume = val / 100.0
		if _menu_vol_label != null:
			_menu_vol_label.text = "%d%%" % int(round(val))
		VolumeChanged.emit(_volume)
	)
	vrow.add_child(_menu_vol_slider)
	_menu_vol_label = _label("%d%%" % int(round(_volume * 100.0)), 13, Palette.ACCENT, true)
	_menu_vol_label.custom_minimum_size = Vector2(44, 0)
	_menu_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vrow.add_child(_menu_vol_label)
	col.add_child(vrow)

	_menu_mute_check = CheckButton.new()
	_menu_mute_check.text = "静音"
	_menu_mute_check.focus_mode = Control.FOCUS_NONE
	_menu_mute_check.toggled.connect(func(on: bool):
		_muted = on
		MuteToggled.emit(on)
	)
	col.add_child(_menu_mute_check)

	_menu_shake_check = CheckButton.new()
	_menu_shake_check.text = "镜头震动"
	_menu_shake_check.focus_mode = Control.FOCUS_NONE
	_menu_shake_check.toggled.connect(func(on: bool):
		_shake_enabled = on
		ShakeToggled.emit(on)
	)
	col.add_child(_menu_shake_check)

	_menu_debug_check = CheckButton.new()
	_menu_debug_check.text = "调试模式 · Debug 控制台 (F1 / `)"
	_menu_debug_check.focus_mode = Control.FOCUS_NONE
	_menu_debug_check.add_theme_color_override("font_color", DebugPanel.ACCENT.lightened(0.18))
	_menu_debug_check.toggled.connect(func(_on: bool):
		DebugToggleRequested.emit()
	)
	col.add_child(_menu_debug_check)

	col.add_child(_hline())

	var btn_resume := Button.new()
	btn_resume.text = "继续守夜"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.custom_minimum_size = Vector2(0, 40)
	btn_resume.add_theme_stylebox_override("normal", _accent_button_style(false))
	btn_resume.add_theme_stylebox_override("hover", _accent_button_style(true))
	btn_resume.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	btn_resume.pressed.connect(func(): _menu.visible = false)
	col.add_child(btn_resume)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	col.add_child(row1)
	var btn_help := Button.new()
	btn_help.text = "操作说明 (H)"
	btn_help.focus_mode = Control.FOCUS_NONE
	btn_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_help.custom_minimum_size = Vector2(0, 36)
	btn_help.pressed.connect(func(): ToggleHelp())
	row1.add_child(btn_help)
	var btn_codex := Button.new()
	btn_codex.text = "工场手记 (J)"
	btn_codex.focus_mode = Control.FOCUS_NONE
	btn_codex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_codex.custom_minimum_size = Vector2(0, 36)
	btn_codex.pressed.connect(func(): ToggleCodex())
	row1.add_child(btn_codex)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	col.add_child(row2)
	var btn_rollback := Button.new()
	btn_rollback.text = "回溯本波开始"
	btn_rollback.focus_mode = Control.FOCUS_NONE
	btn_rollback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rollback.custom_minimum_size = Vector2(0, 36)
	btn_rollback.pressed.connect(func():
		_menu.visible = false
		RestoreRequested.emit()
	)
	row2.add_child(btn_rollback)
	var btn_restart := Button.new()
	btn_restart.text = "重开本夜"
	btn_restart.focus_mode = Control.FOCUS_NONE
	btn_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_restart.custom_minimum_size = Vector2(0, 36)
	btn_restart.pressed.connect(func():
		_menu.visible = false
		RestartRequested.emit()
	)
	row2.add_child(btn_restart)

	var btn_tut_menu := Button.new()
	btn_tut_menu.text = "✦ 重看详尽新手教程"
	btn_tut_menu.focus_mode = Control.FOCUS_NONE
	btn_tut_menu.custom_minimum_size = Vector2(0, 36)
	btn_tut_menu.add_theme_color_override("font_color", Palette.WARN)
	btn_tut_menu.pressed.connect(func():
		_menu.visible = false
		TutorialReplayRequested.emit()
	)
	col.add_child(btn_tut_menu)

	var btn_title := Button.new()
	btn_title.text = "返回选夜界面"
	btn_title.focus_mode = Control.FOCUS_NONE
	btn_title.custom_minimum_size = Vector2(0, 38)
	btn_title.pressed.connect(func():
		_menu.visible = false
		TitleRequested.emit()
	)
	col.add_child(btn_title)


func _sync_settings_controls() -> void:
	if _menu_vol_slider != null:
		_menu_vol_slider.set_value_no_signal(_volume * 100.0)
	if _menu_vol_label != null:
		_menu_vol_label.text = "%d%%" % int(round(_volume * 100.0))
	if _menu_mute_check != null:
		_menu_mute_check.set_pressed_no_signal(_muted)
	if _menu_shake_check != null:
		_menu_shake_check.set_pressed_no_signal(_shake_enabled)
	if _menu_debug_check != null:
		_menu_debug_check.set_pressed_no_signal(IsDebugOpen())


func _build_help() -> void:
	_help = Control.new()
	_help.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help.mouse_filter = Control.MOUSE_FILTER_STOP
	_help.visible = false
	_root.add_child(_help)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.025, 0.04, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_help.add_child(dim)

	var panel := _panel()
	_help_panel = panel
	_place(panel, 0.5, 0.5, 0.5, 0.5, -350, -340, 350, 340)
	_help.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	col.add_child(_display_label("玩法与操作", 24, Palette.TEXT))
	var loop := _label("循环：机关顶鬼 → 鬼立正 → 脉冲 → 充能 / 伤害 → 再建造。金白色等高线即清场线，越线瞬杀一切魅。", 13, Palette.ACCENT)
	loop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loop.custom_minimum_size = Vector2(640.0, 0.0)
	col.add_child(loop)
	var advanced := _label("联动与物流：倒下的鬼会砸邻格（锤→摆锤）；撑鬼可撑住锚鬼；按住传送带可连铺，装卸臂青箭来料、琥珀回程。", 12, Palette.WARN)
	advanced.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	advanced.custom_minimum_size = Vector2(640.0, 0.0)
	col.add_child(advanced)
	col.add_child(_hline())
	var rows := [
		["第一人称搭建", "选好卡片后直接指向地板或指向鬼自动吸附到其脚边；左键单点即造，左键点任意实体直接切换选中"],
		["上帝俯视搭建", "按 Tab 切俯视后，可按住左键拖拽连铺传送带、拖拽挪动任意机器微调干涉、拖晶入槽"],
		["Space / Shift", "第一人称下 Space 升空、Shift 下降；俯视下空格暂停（P 键在任意视角暂停）"],
		["右键", "第一人称按住右键流畅 360° 环视；短按右键取晶 / 取消建造或选择"],
		["R / Delete", "R 旋转朝向（选中实体可原地免费旋转）；Delete 拆除返还 70% 预算"],
		["[ / ] / Z / T", "切换 L0/L1/L2 立体施工层 · Z 一键层切透视底层 · T 搭龙门机架叠建多层机关"],
		["F / C / Tab", "F 提前开波 · C 切换 1×/2× 倍速 · Tab / G 随时互切第一人称与上帝俯视"],
		["1-9 B N 0", "快捷选中底部图纸卡 · WASD 走动/平移 · Q/E 转向/旋转 · 滚轮凑近/缩放 · Home 复位"],
		["J / H / Esc", "J 打开工场手记 · H 打开本说明 · Esc 返回 / 打开工场菜单"],
		["F1 / `", "开关 Debug 调试模式（无敌 / 无限资源 / 刷怪 / 切关 / 倍速 / 实时监视）"],
	]
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var key := _label(row[0], 13, Palette.ACCENT, true)
		key.custom_minimum_size = Vector2(108, 0)
		line.add_child(key)
		var desc := _label(row[1], 13, Palette.TEXT)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(510.0, 0.0)
		line.add_child(desc)
		col.add_child(line)
	col.add_child(_spacer())
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	var replay := Button.new()
	replay.text = "重看新手引导"
	replay.focus_mode = Control.FOCUS_NONE
	replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay.pressed.connect(func():
		_help.visible = false
		TutorialReplayRequested.emit()
	)
	buttons.add_child(replay)
	var close := Button.new()
	close.text = "关闭"
	close.focus_mode = Control.FOCUS_NONE
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(func(): _help.visible = false)
	buttons.add_child(close)
	col.add_child(buttons)


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_root.add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)

	var panel := _panel()
	_overlay_panel = panel
	panel.custom_minimum_size = Vector2(680.0, 460.0)
	_place(panel, 0.5, 0.5, 0.5, 0.5, -340, -240, 340, 240)
	_overlay.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_overlay_title = _display_label("", 32, Palette.TEXT)
	col.add_child(_overlay_title)

	# 正文放进 ScrollContainer 并给足明确宽度，彻底防止 autowrap 在未布局前算出超高最小高度把按钮顶出屏幕！
	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(body_scroll)

	_overlay_body = _label("", 15, Palette.MUTED)
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_body.custom_minimum_size = Vector2(620.0, 0.0)
	body_scroll.add_child(_overlay_body)

	_overlay_button = Button.new()
	_overlay_button.focus_mode = Control.FOCUS_NONE
	_overlay_button.custom_minimum_size = Vector2(0, 46)
	_overlay_button.add_theme_stylebox_override("normal", _accent_button_style(false))
	_overlay_button.add_theme_stylebox_override("hover", _accent_button_style(true))
	_overlay_button.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_overlay_button.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	UiMotion.AttachButtonJuice(_overlay_button, 1.02)
	col.add_child(_overlay_button)

	_overlay_endless_btn = Button.new()
	_overlay_endless_btn.text = "继续无尽守夜（保留当前机器）"
	_overlay_endless_btn.focus_mode = Control.FOCUS_NONE
	_overlay_endless_btn.custom_minimum_size = Vector2(0, 40)
	_overlay_endless_btn.visible = false
	_overlay_endless_btn.pressed.connect(func():
		_overlay.visible = false
		EndlessRequested.emit()
	)
	UiMotion.AttachButtonJuice(_overlay_endless_btn)
	col.add_child(_overlay_endless_btn)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	col.add_child(sub_row)
	_overlay_button2 = Button.new()
	_overlay_button2.focus_mode = Control.FOCUS_NONE
	_overlay_button2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_button2.custom_minimum_size = Vector2(0, 38)
	_overlay_button2.visible = false
	UiMotion.AttachButtonJuice(_overlay_button2)
	sub_row.add_child(_overlay_button2)

	_overlay_title_btn = Button.new()
	_overlay_title_btn.text = "返回选夜"
	_overlay_title_btn.focus_mode = Control.FOCUS_NONE
	_overlay_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title_btn.custom_minimum_size = Vector2(0, 38)
	_overlay_title_btn.pressed.connect(func():
		_overlay.visible = false
		TitleRequested.emit()
	)
	UiMotion.AttachButtonJuice(_overlay_title_btn)
	sub_row.add_child(_overlay_title_btn)


# ---------------------------------------------------------------------------

func _on_intro_start() -> void:
	_intro.visible = false
	IntroDismissed.emit()


func _on_hint_changed(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


func _wave_has_armor(index: int) -> bool:
	var waves: Array = sim.waves.defs
	if index < 0 or index >= waves.size():
		return false
	for grp in waves[index].get("groups", []):
		if float(grp.get("armor", 1.0)) < 0.8:
			return true
	return false


func _next_wave_text() -> String:
	var wave := sim.NextWave()
	var groups: Array = wave.get("groups", [])
	var lines: Array = []
	var bonus := sim.WavePressureBonus()
	for grp in groups:
		var count := maxi(1, int(grp.get("count", 1))) + bonus
		var dir := _direction_label(float(grp.get("center_deg", 90.0)), float(grp.get("arc_deg", 0.0)))
		var label := _enemy_label(grp)
		lines.append("%s · %s ×%d" % [dir, label, count])
	var total_count := WaveMath.Count(wave, bonus)
	var effective_hp := WaveMath.Threat(wave, bonus)
	var armored := WaveMath.ArmoredCount(wave, bonus)
	if lines.is_empty():
		return "—"
	var text := "\n".join(lines)
	text += "\n合计 %d 只 · 有效 HP %d%s" % [total_count, int(round(effective_hp)), (" · 甲 %d" % armored) if armored > 0 else ""]
	if bonus > 0:
		text += "\n鬼屋激增：每组 +%d 只（越界 %d）" % [bonus, sim.OutlawCount()]
	var rewards: Array = sim.level.get("rewards", [])
	var index := sim.waves.next_index
	if index >= 0 and index < rewards.size():
		var r: Dictionary = rewards[index]
		text += "\n清空奖励：+%d 预算" % int(r.get("budget", 0))
	elif sim.IsEndless():
		var tier := maxi(1, index - rewards.size() + 1)
		text += "\n无尽奖励：+%d 预算" % (32 + mini(tier * 4, 40))
	return text


func _direction_label(center_deg: float, arc_deg: float) -> String:
	if arc_deg >= 359.0:
		return "四面"
	var deg := fposmod(center_deg, 360.0)
	if deg < 22.5 or deg >= 337.5:
		return "东"
	if deg < 67.5:
		return "东南"
	if deg < 112.5:
		return "南"
	if deg < 157.5:
		return "西南"
	if deg < 202.5:
		return "西"
	if deg < 247.5:
		return "西北"
	if deg < 292.5:
		return "北"
	return "东北"


func _enemy_label(grp: Dictionary) -> String:
	if bool(grp.get("boss", false)):
		return "魅王"
	if float(grp.get("armor", 1.0)) < 0.8:
		return "甲魅"
	if float(grp.get("speed", 0.5)) > 0.8:
		return "疾魅"
	if float(grp.get("hp", 50.0)) > 120.0:
		return "厚魅"
	return "魅"


func _on_wave_started(index: int) -> void:
	if not _armor_taught and _wave_has_armor(index):
		_armor_taught = true
		ShowToast("第 %d 波 · 甲魅：普通脉冲磨得慢，清场线才能直接抹掉" % (index + 1))
	else:
		ShowToast(("无尽第 %d 波来袭" if sim.IsEndless() else "第 %d 波来袭") % (index + 1))


func _on_wave_cleared(index: int) -> void:
	var reward := 0
	var unlock_name := ""
	var rewards: Array = sim.level.get("rewards", [])
	if index >= 0 and index < rewards.size():
		var r: Dictionary = rewards[index]
		reward = int(r.get("budget", 0))
		if r.has("unlock"):
			unlock_name = GameData.DisplayName(String(r["unlock"]))
	elif sim.IsEndless():
		var tier := maxi(1, index - rewards.size() + 1)
		reward = 32 + mini(tier * 4, 40)
	var text := ("无尽第 %d 波清空" if sim.IsEndless() else "第 %d 波清空") % (index + 1)
	if reward > 0:
		text += " · 预算 +%d" % reward
	if not unlock_name.is_empty():
		text += " · 新图纸：%s" % unlock_name
	var rect := sim.grid.build_rect
	if sim.expand_per_wave > 0 and rect.size.x > 5:
		text += " · 领地 %d×%d" % [rect.size.x, rect.size.y]
	ShowToast(text)


func _on_endless_started(wave_index: int) -> void:
	ShowToast("无尽守夜开启 · 保留当前工场，迎战第 %d 波！" % (wave_index + 1))


func _on_enemy_killed(_id: int, _pos: Vector2, by_clear: bool) -> void:
	if not by_clear:
		return
	if sim.time - _last_clear_toast < 0.65:
		return
	_last_clear_toast = sim.time
	_play_screen_flash(Color(1.0, 0.94, 0.72), 0.24, 0.36)


func _on_resonance_burst(_pos: Vector2, _amplitude: float, _radius: float) -> void:
	_play_screen_flash(Color(1.0, 0.86, 0.48), 0.34, 0.50)


func _on_enemy_breached(_id: int, total: int) -> void:
	ShowToast("漏了一只 · %d / %d" % [total, sim.max_breaches])
	if _top_panel != null:
		UiMotion.Shake(_top_panel, 5.0, 0.24)


func _on_territory_expanded(rect: Rect2i, annexed: int) -> void:
	var text := "领地扩张 · %d × %d" % [rect.size.x, rect.size.y]
	if annexed > 0:
		text += " · 收编 %d 处越界造物" % annexed
	ShowToast(text)


func _on_outlaw_razed(_cell: Vector2i, kind: String) -> void:
	var label := "造物"
	match kind:
		Sim.KIND_GHOST:
			label = "鬼"
		Sim.KIND_MECH:
			label = "机关"
		Sim.KIND_BELT:
			label = "传送带"
		Sim.KIND_SWAPPER:
			label = "装卸装置"
	ShowToast("一处越界%s被魅拆了" % label)


func _on_run_failed(reason: String) -> void:
	_overlay_title.add_theme_color_override("font_color", Palette.DANGER)
	var endless_line := ""
	if sim.IsEndless():
		endless_line = "你在无尽守夜坚持到了第 %d 波。\n\n" % (sim.waves.next_index + 1)
	if reason == "boss":
		_overlay_title.text = "魅王踏进了核心"
		_overlay_body.text = "%s魅王抵达了中央——这一夜结束了。\n\n回溯到上一波刚打完的时刻：布局、鬼、机关、鬼能全部回滚，已解锁的东西保留。\n\n本次脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只" % [
			endless_line,
			int(sim.stats.get("pulses", 0)),
			int(sim.stats.get("killed", 0)),
			int(sim.stats.get("cleared_killed", 0)),
		]
	else:
		_overlay_title.text = "装置被拆穿了"
		_overlay_body.text = "%s抵达中央的魅满了 %d 只。\n\n回溯到上一波刚打完的时刻：布局、鬼、机关、鬼能全部回滚，已解锁的东西保留。\n\n本次脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只" % [
			endless_line,
			sim.max_breaches,
			int(sim.stats.get("pulses", 0)),
			int(sim.stats.get("killed", 0)),
			int(sim.stats.get("cleared_killed", 0)),
		]
	var starved := 0
	for mid in sim.mechanisms:
		if not sim.mechanisms[mid].pushing:
			starved += 1
	var hint := ""
	if starved > 0:
		hint = "\n\n诊断：失败时有 %d 台机关断电停摆——多备一颗周转晶，或把充能晶直接拖到满槽机关一键互换。" % starved
	elif int(sim.stats.get("cleared_killed", 0)) == 0:
		hint = "\n\n提示：两只同频鬼摆成一条线，热力图叠出金白色清场线就能一拱全灭。"
	elif sim.economy.budget >= 30:
		hint = "\n\n提示：你还有 %d 预算没花，下一波前可以再补一只鬼或一台机关。" % sim.economy.budget
	else:
		hint = "\n\n提示：回溯后先看场边红柱的来向（鼠标悬停顶栏「下一波」可看详情），把鬼和机关整体拖到那条路上（选中后按 R 免费旋转）。"
	_overlay_body.text += hint

	_overlay_button.text = "回溯到上一波 (Enter)"
	_reset_overlay_primary()
	_reset_overlay_secondary()
	_overlay_button.pressed.connect(_on_overlay_restore)
	_overlay_endless_btn.visible = false
	_overlay_button2.text = "重开本夜"
	_overlay_button2.pressed.connect(_on_overlay_restart)
	_overlay_button2.visible = true
	_overlay_title_btn.visible = true
	_present_overlay()


func _on_run_cleared() -> void:
	_overlay_title.text = "这一夜守住了"
	_overlay_title.add_theme_color_override("font_color", Palette.ACCENT)
	var tags: Array = NightReport.Tags(sim.stats, sim.breaches)
	var tag_line := ""
	for i in tags.size():
		if i > 0:
			tag_line += " · "
		tag_line += String(tags[i])
	var summary := NightReport.Summary(sim.stats, sim.breaches)
	var mod: Dictionary = sim.level.get("active_modifier", {})
	var prefix := ""
	if not mod.is_empty():
		prefix = "约束：%s\n" % String(mod.get("desc", ""))
	var disc_note := ""
	if _codex != null:
		disc_note = " · 手记 %d/%d" % [_codex.Count(), Codex.Total()]
	_overlay_body.text = "%s夜间报告 · %s\n%s\n\n脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只 · 剩余预算 %d%s" % [
		prefix,
		tag_line,
		summary,
		int(sim.stats.get("pulses", 0)),
		int(sim.stats.get("killed", 0)),
		int(sim.stats.get("cleared_killed", 0)),
		sim.economy.budget,
		disc_note,
	]
	var next_id := String(sim.level.get("next_level", ""))
	var has_next := not next_id.is_empty() and not GameData.Level(next_id).is_empty()
	_reset_overlay_primary()
	if has_next:
		var next_name := String(GameData.Level(next_id).get("name", next_id))
		_overlay_button.text = "下一夜 · %s (Enter)" % next_name
		_overlay_button.pressed.connect(_on_overlay_next)
	else:
		_overlay_button.text = "再守一夜 (Enter)"
		_overlay_button.pressed.connect(_on_overlay_restart)

	_overlay_endless_btn.visible = true

	_reset_overlay_secondary()
	if GameData.Modifiers().is_empty():
		_overlay_button2.text = "重打本夜"
		_overlay_button2.pressed.connect(_on_overlay_restart)
	else:
		_overlay_button2.text = "换约束重打"
		_overlay_button2.pressed.connect(_on_overlay_variant)
	_overlay_button2.visible = true
	_overlay_title_btn.visible = true
	_present_overlay()


## 统一弹出结算面板：关掉可能残留的其它弹窗、自动折叠调试面板防遮挡、锁定居中尺寸并居中弹性入场。
func _present_overlay() -> void:
	if _help != null:
		_help.visible = false
	if _codex_panel != null and _codex_panel.visible:
		_codex_panel.Close()
	if _menu != null:
		_menu.visible = false
	ClearBuildHighlight()
	if debug_panel != null and debug_panel.IsOpen():
		debug_panel.SetCollapsed(true)
	_overlay.visible = true
	if _overlay_panel != null:
		UiMotion.Stop(_overlay_panel, "pop")
		if _overlay_panel.has_meta("_uim_base_pos"):
			_overlay_panel.remove_meta("_uim_base_pos")
		_place(_overlay_panel, 0.5, 0.5, 0.5, 0.5, -340, -240, 340, 240)
		_overlay_panel.size = Vector2(680.0, 480.0)
		UiMotion.PopIn(_overlay_panel, 0.24, 0.92, 12.0)


func _reset_overlay_primary() -> void:
	for cb in [_on_overlay_restore, _on_overlay_restart, _on_overlay_next]:
		if _overlay_button.pressed.is_connected(cb):
			_overlay_button.pressed.disconnect(cb)


func _reset_overlay_secondary() -> void:
	for cb in [_on_overlay_restart, _on_overlay_variant]:
		if _overlay_button2.pressed.is_connected(cb):
			_overlay_button2.pressed.disconnect(cb)


func _on_overlay_variant() -> void:
	VariantRestartRequested.emit()


func _on_overlay_next() -> void:
	NextLevelRequested.emit(String(sim.level.get("next_level", "")))


func _on_overlay_restore() -> void:
	_overlay.visible = false
	RestoreRequested.emit()


func _on_overlay_restart() -> void:
	RestartRequested.emit()


# ---------------------------------------------------------------------------

func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p


func _label(text: String, size: int, color: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", _bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 东方志怪雕版大标题字体（主标 / 夜名 / 弹窗头 / 破译横幅）。
func _display_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", _display)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 工业等宽数字字体（预算 / 波次 / 领地 / 共振读数）。
func _mono_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", _mono)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _vline() -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(0.20, 0.36, 0.46, 0.38)
	line.custom_minimum_size = Vector2(1, 30)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _stat_box(caption: String, value: Label) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(_label(caption, 11, Palette.MUTED))
	box.add_child(value)
	return box


func _breach_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(_label("抵达中央", 11, Palette.MUTED))
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 3)
	for i in sim.max_breaches:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(9, 9)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Palette.DANGER
		sb.set_corner_radius_all(3)
		dot.add_theme_stylebox_override("panel", sb)
		dot.self_modulate = Palette.BORDER
		dots.add_child(dot)
		_dots.append(dot)
	box.add_child(dots)
	return box


func _hline() -> ColorRect:
	var line := ColorRect.new()
	line.color = Palette.BORDER
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = or_
	c.offset_bottom = ob


## 选关夜卡内的程序化微缩蓝图场地示意图（实时按关卡 JSON 的网格、初始领地与预置鬼位绘制）。
class _NightMapSketch:
	extends Control
	var _gw: int = 13
	var _gh: int = 13
	var _bx: int = 1
	var _by: int = 1
	var _bw: int = 11
	var _bh: int = 11
	var _ghost_cells: Array = []
	var _deck_cells: Array = []
	var _accent: Color = Palette.ACCENT

	func Configure(level: Dictionary, col: Color) -> void:
		var g: Dictionary = level.get("grid", {})
		var b: Dictionary = level.get("buildable", {})
		_gw = maxi(3, int(g.get("w", 13)))
		_gh = maxi(3, int(g.get("h", 13)))
		_bx = int(b.get("x", 0))
		_by = int(b.get("y", 0))
		_bw = maxi(1, int(b.get("w", _gw)))
		_bh = maxi(1, int(b.get("h", _gh)))
		_accent = col
		_ghost_cells.clear()
		_deck_cells.clear()
		for item in level.get("initial", []):
			if item is Dictionary and String((item as Dictionary).get("kind", "")) == "ghost":
				var pos: Array = (item as Dictionary).get("cell", [])
				if pos.size() >= 2:
					_ghost_cells.append(Vector2(float(pos[0]) + 0.5, float(pos[1]) + 0.5))
		for dk in level.get("initial_decks", []):
			if dk is Dictionary:
				var dpos: Array = (dk as Dictionary).get("cell", [])
				if dpos.size() >= 2:
					_deck_cells.append(Vector2(float(dpos[0]), float(dpos[1])))
		custom_minimum_size = Vector2(118, 78)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func SetAccent(col: Color) -> void:
		if _accent != col:
			_accent = col
			queue_redraw()

	func _draw() -> void:
		var pad := 6.0
		var avail := Vector2(maxf(8.0, size.x - pad * 2.0), maxf(8.0, size.y - pad * 2.0))
		var cell_px := minf(avail.x / float(_gw), avail.y / float(_gh))
		var map_sz := Vector2(float(_gw) * cell_px, float(_gh) * cell_px)
		var origin := (size - map_sz) * 0.5
		# 底框背景
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.032, 0.050, 0.85), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(_accent.r, _accent.g, _accent.b, 0.24), false, 1.0)
		# 全场地外框与稀疏网格
		var map_rect := Rect2(origin, map_sz)
		draw_rect(map_rect, Color(0.04, 0.07, 0.10, 0.92), true)
		var step := maxi(1, int(ceil(float(maxi(_gw, _gh)) / 8.0)))
		for gx in range(step, _gw, step):
			var lx := origin.x + float(gx) * cell_px
			draw_line(Vector2(lx, origin.y), Vector2(lx, origin.y + map_sz.y), Color(0.18, 0.30, 0.40, 0.20), 1.0)
		for gy in range(step, _gh, step):
			var ly := origin.y + float(gy) * cell_px
			draw_line(Vector2(origin.x, ly), Vector2(origin.x + map_sz.x, ly), Color(0.18, 0.30, 0.40, 0.20), 1.0)
		draw_rect(map_rect, Color(0.24, 0.38, 0.48, 0.55), false, 1.0)
		# 初始领地亮框
		var build_rect := Rect2(
			origin + Vector2(float(_bx) * cell_px, float(_by) * cell_px),
			Vector2(float(_bw) * cell_px, float(_bh) * cell_px))
		draw_rect(build_rect, Color(_accent.r, _accent.g, _accent.b, 0.14), true)
		draw_rect(build_rect, Color(_accent.r, _accent.g, _accent.b, 0.85), false, 1.4)
		# 中央圣域红圈
		var ctr := origin + map_sz * 0.5
		draw_arc(ctr, maxf(3.0, cell_px * 1.15), 0.0, TAU, 18, Color(Palette.DANGER.r, Palette.DANGER.g, Palette.DANGER.b, 0.85), 1.4, true)
		# 预置高架机架（青蓝叠构方块）
		for dp in _deck_cells:
			var dr := Rect2(origin + (dp as Vector2) * cell_px, Vector2(cell_px, cell_px))
			draw_rect(dr, Color(0.40, 0.78, 0.94, 0.35), true)
			draw_rect(dr, Color(0.55, 0.90, 1.0, 0.85), false, 1.0)
		# 预置鬼高亮光点
		for gp in _ghost_cells:
			var p := origin + (gp as Vector2) * cell_px
			draw_circle(p, maxf(2.2, cell_px * 0.42), Palette.GHOST)
			draw_arc(p, maxf(3.6, cell_px * 0.72), 0.0, TAU, 12, Color(_accent.r, _accent.g, _accent.b, 0.55), 1.0, true)
