class_name Hud
extends CanvasLayer
## HUD（精简无重叠版）：
##   - 极简首页（大号标题 + 主视觉留白 + 右上角可交互矢量音效图标，无冗余进度条）
##   - 3 夜直选页（去掉繁琐难度标签与重复规则文案，三张清晰夜卡一屏尽览）
##   - 单一紧凑顶栏（合并试机/开波/补电/暂停/倍速，1150px 窄窗零裁切零重叠）
##   - 右上角设置/提示抽屉（收纳操作提示、手记完成度进度条与音效控制，不再浮窗挡视野）
##   - 悬停绝不自动弹左侧详情栏（仅显轻量标签，左键点击才打开检查面板）
##   - 满宽简洁底栏（铺满两侧、单行精炼卡牌、零文字重叠）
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
signal DismantleModeRequested
signal LayerSelected(layer: int)
signal LayerSliceToggled
signal VolumeChanged(linear: float)
signal MuteToggled(muted: bool)
signal ShakeToggled(enabled: bool)
signal InspectorClosed

var sim: Sim
var _codex: Codex
var _meta: Dictionary = {}
var _root: Control
var _bold: Font
var _display: Font
var _mono: Font

var _title_label: Label
var _wave_value: Label
var _countdown_value: Label
var _wave_cd_box: Control
var _skip_prep_button: Button
var _lab_refill_btn: Button
var _budget_value: Label
var _res_top_value: Label
var _res_top_box: Control
var _dots: Array = []
var _speed_button: Button
var _pause_button: Button
var _dismantle_button: Button
var _dismantle_mode: bool = false
var _view_button: Button
var _menu_button: Button

var _outlaw_box: Control
var _outlaw_value: Label
var _wave_preview_panel: PanelContainer
var _wave_preview_label: Label
var _wave_preview_style: StyleBoxFlat

var _buttons: Dictionary = {}
var _button_kinds: Dictionary = {}
var _level_unlock_wave: Dictionary = {}
var _hint_label: Label
var _held_slot: HeldSlot
var _held_panel: PanelContainer
var _probe_panel: PanelContainer
var _probe_label: Label
var _build_bar: PanelContainer
var _right_panel: PanelContainer
var _hint_panel: PanelContainer
var _top_panel: PanelContainer
var _eye_bar: PanelContainer
var _lab_bar: PanelContainer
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
var _intro_mute_btn: Button
var _intro_mute_icon: _AudioIcon
var _intro_cards: Dictionary = {}
var _intro_tags: Dictionary = {}
var _intro_badges: Dictionary = {}
var _intro_stats: Dictionary = {}
var _intro_actions: Dictionary = {}
var _intro_nums: Dictionary = {}
var _intro_maps: Dictionary = {}
var _sel_header_pill: Label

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
var _menu_codex_label: Label
var _menu_codex_bar: ProgressBar
var _menu_vol_slider: HSlider
var _menu_vol_label: Label
var _menu_mute_check: CheckButton
var _menu_shake_check: CheckButton

var _last_budget: int = -1
var _last_wave_idx: int = -1
var _last_held_vis: bool = false
var _armor_taught: bool = false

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
	_build_wave_preview()
	_build_hidden_compat_stubs()
	_build_hint()
	_build_probe()
	_build_bottom_bar()
	_build_held_slot()
	_build_inspector()
	_build_layer_bar()
	_build_reticle()
	_build_plan_bar()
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
	_refresh_menu_codex()
	if _codex_panel != null and _codex_panel.visible:
		_codex_panel.Refresh()


func SetSpeedMult(mult: float) -> void:
	_speed_mult = mult
	if _speed_button != null:
		_speed_button.text = "%s×" % DebugPanel._fmt_speed(mult)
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


## 更新第一人称凝视目标：只刷新中心准星轻量名称标签，绝不自动弹出左侧大侧边栏！
func SetGazeTarget(cell: Vector2i, _unused_flag: bool = false, suppress_card: bool = false, layer: int = 0) -> void:
	_gaze_cell = cell
	_gaze_layer = layer
	_gaze_suppressed = suppress_card
	_refresh_gaze()


## 更新 Z 轴施工楼层指示与层切透视状态。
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
	else:
		_wave_value.text = "%d/%d" % [current, total]

	var is_prep := sim.waves.state == SimWaves.PREP and sim.run_state == Sim.PLAYING
	var is_lab := sim.IsLabPrep()
	var wave_tip := ""
	if is_lab:
		_countdown_value.text = "试机中"
		_countdown_value.add_theme_color_override("font_color", Palette.WARN)
		wave_tip = "试机实验阶段（物理实时运转，魅暂不刷出）\n下一波预告：\n" + _next_wave_text()
	elif is_prep:
		_countdown_value.text = "%ds" % int(ceil(sim.waves.time_to_wave))
		_countdown_value.add_theme_color_override("font_color", Palette.TEXT)
		wave_tip = "下一波预告：\n" + _next_wave_text()
	else:
		_countdown_value.text = "交战 %d" % sim.enemies.size()
		_countdown_value.add_theme_color_override("font_color", Palette.DANGER.lightened(0.15))
		wave_tip = "交战中 · 场上剩余 %d 只魅" % sim.enemies.size()
	if _wave_cd_box != null:
		_wave_cd_box.tooltip_text = wave_tip
	if _skip_prep_button != null:
		_skip_prep_button.visible = is_prep and (is_lab or sim.waves.time_to_wave > 0.5)
		_skip_prep_button.text = "开始守夜 (F)" if (is_lab and sim.waves.next_index == 0) else "开波 (F)"
	if _lab_refill_btn != null:
		_lab_refill_btn.visible = is_lab and sim.waves.next_index == 0

	var new_budget := sim.economy.budget
	_budget_value.text = str(new_budget)
	if _last_budget >= 0 and new_budget != _last_budget:
		var flash := Palette.ACCENT.lightened(0.30) if new_budget > _last_budget else Palette.WARN
		UiMotion.ValuePulse(_budget_value, flash, Palette.ACCENT, 1.16, 0.26)
	_last_budget = new_budget

	if _last_wave_idx >= 0 and current != _last_wave_idx:
		UiMotion.ValuePulse(_wave_value, Palette.WARN, Palette.TEXT, 1.15, 0.28)
	_last_wave_idx = current

	# 顶栏紧凑场强读数（替代旧版 250px 右栏，零遮挡）
	if _res_top_value != null:
		var peak := sim.ResonanceIndex()
		_res_top_value.text = "%.2f" % peak
		var rcol := Palette.MUTED
		if peak >= sim.ClearLine():
			rcol = Color(1.0, 0.94, 0.65)
		elif peak >= sim.DamageLine():
			rcol = Palette.WARN
		_res_top_value.add_theme_color_override("font_color", rcol)
		if _res_top_box != null:
			_res_top_box.tooltip_text = "当前最高场强 %.2f\n伤害线 %.2f · 清场线 %.2f（越线瞬杀一切魅）\n机器共振蓄能 %d%%" % [
				peak, sim.DamageLine(), sim.ClearLine(), int(round(clampf(sim.resonance_charge, 0.0, 1.0) * 100.0)),
			]

	for i in _dots.size():
		var dot: Panel = _dots[i]
		var on := i < sim.breaches
		dot.self_modulate = Palette.DANGER if on else Color(0.34, 0.12, 0.16)

	if _outlaw_box != null:
		_outlaw_box.visible = sim.allow_outlaw
	if _outlaw_value != null:
		_outlaw_value.text = str(sim.OutlawCount())
		_outlaw_value.add_theme_color_override("font_color", Palette.DANGER if sim.OutlawCount() > 0 else Palette.TEXT)

	var boss: SimEnemy = null
	for id in sim.enemies:
		var e: SimEnemy = sim.enemies[id]
		if e.IsBoss():
			boss = e
			break
	if _boss_panel != null:
		_boss_panel.visible = boss != null and not IsIntroVisible()
	if boss != null:
		_boss_bar.max_value = boss.max_hp
		_boss_bar.value = boss.hp
		_boss_label.text = "魅王  %d / %d" % [int(ceil(boss.hp)), int(boss.max_hp)]
	if _wave_preview_panel != null and _wave_preview_label != null:
		var show_wp := is_prep and not IsIntroVisible() and not IsModalOpen() and not _plan_mode \
			and not _boss_panel.visible and (debug_panel == null or not debug_panel.IsOpen())
		_wave_preview_panel.visible = show_wp
		if show_wp:
			var wp_info := _next_wave_compact()
			_wave_preview_label.text = String(wp_info["text"])
			var wcol: Color = wp_info["color"]
			_wave_preview_label.add_theme_color_override("font_color", wcol.lightened(0.22))
			if _wave_preview_style != null:
				_wave_preview_style.border_color = wcol

	_pause_button.text = "继续" if sim.paused else "暂停"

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
		var lock_note := (" · 第%d波解锁" % lock_wave) if (not unlocked and lock_wave > 0) else ""
		card.tooltip_text = "%s（造价 %d%s）\n%s" % [
			String(def.get("name", type_id)), cost, lock_note, _stats_line(kind, def),
		]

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
		_hint_panel.offset_left = 304.0 if (_held_panel != null and _held_panel.visible) else 8.0

	if _inspector.visible:
		_refresh_inspector()
	if _eye_mode:
		_refresh_gaze()

	if _toast_panel != null and _toast_panel.visible:
		var top_y := 74.0
		if _plan_bar != null and _plan_bar.visible:
			top_y = 148.0
		elif _boss_panel != null and _boss_panel.visible:
			top_y = 132.0
		elif _wave_preview_panel != null and _wave_preview_panel.visible:
			top_y = 96.0
		_toast_panel.offset_top = top_y
		_toast_panel.offset_bottom = top_y + 36.0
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
		if _inspector != null:
			var ix := 390.0 if tut_exp else 12.0
			if absf(_inspector.offset_left - ix) > 1.0:
				_inspector.offset_left = ix
				_inspector.offset_right = ix + 356.0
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
	if IsIntroVisible():
		return
	_toast.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_t = 2.6
	UiMotion.PopIn(_toast_panel, 0.18, 0.94, 6.0)


func ShowIntro() -> void:
	_intro.visible = true
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_t = 0.0
	_set_play_ui_visible(false)
	_refresh_intro_meta()
	ShowIntroHome(false)


## 切换到极简主页面（第 1 页）。
func ShowIntroHome(animate: bool = true) -> void:
	if _intro_home == null or _intro_select == null:
		return
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_t = 0.0
	_intro_select.visible = false
	_intro_home.visible = true
	if animate:
		UiMotion.SlideIn(_intro_home, Vector2(-18.0, 0.0), 0.22)
	else:
		UiMotion.PopIn(_intro_home, 0.24, 0.97, 6.0)
	if _intro_continue != null:
		UiMotion.PulseAura(_intro_continue, true, 0.90, 1.0, 1.8)


## 切换到精简 3 夜选关页面（第 2 页，无冗余难度页签与重复规则文案）。
func ShowStageSelect(_mod_id: String = "__keep__") -> void:
	if _intro_home == null or _intro_select == null:
		return
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_t = 0.0
	GameSession.modifier_id = ""
	if _intro_continue != null:
		UiMotion.PulseAura(_intro_continue, false)
	_intro_home.visible = false
	_intro_select.visible = true
	_refresh_intro_meta()
	UiMotion.SlideIn(_intro_select, Vector2(20.0, 0.0), 0.22)
	UiMotion.StaggerReveal(_intro_cards.values(), 0.05, 0.95, 0.22)


func IsStageSelectVisible() -> bool:
	return _intro != null and _intro.visible and _intro_select != null and _intro_select.visible


func HandleIntroEscape() -> bool:
	if IsStageSelectVisible():
		ShowIntroHome(true)
		return true
	return false


func _cleared_bucket_for(mod_id: String) -> Dictionary:
	var key := "standard" if mod_id.is_empty() else mod_id
	var by_mod: Variant = _meta.get("cleared_by_mod", {})
	if by_mod is Dictionary and (by_mod as Dictionary).has(key):
		var b: Variant = (by_mod as Dictionary)[key]
		if b is Dictionary:
			return b as Dictionary
	var legacy: Variant = _meta.get("cleared_levels", {})
	if not (legacy is Dictionary):
		return {}
	var out: Dictionary = {}
	for lid in (legacy as Dictionary).keys():
		var rec: Variant = (legacy as Dictionary)[lid]
		if rec is Dictionary:
			out[String(lid)] = rec
	return out


func _refresh_intro_meta() -> void:
	if _intro == null or sim == null:
		return
	var current := String(sim.level.get("id", "01"))
	var level_ids := GameData.LevelIds()
	var total_levels := level_ids.size()
	var std_bucket := _cleared_bucket_for("")
	var cleared_in_pool := 0
	for lid in level_ids:
		if std_bucket.has(String(lid)):
			cleared_in_pool += 1

	if _sel_header_pill != null:
		_sel_header_pill.text = "已守住 %d / %d 夜" % [cleared_in_pool, total_levels]

	for id in _intro_cards:
		var sid := String(id)
		var card: Panel = _intro_cards[id]
		var cleared_here := std_bucket.has(sid)
		var is_current := sid == current
		card.add_theme_stylebox_override("panel", _card_style(false, is_current or cleared_here, Palette.ACCENT))
		var num_lbl: Label = _intro_nums.get(id)
		if num_lbl != null:
			num_lbl.add_theme_color_override("font_color", Palette.ACCENT if (cleared_here or is_current) else Palette.ACCENT.darkened(0.28))
		var tag: Label = _intro_tags.get(id)
		if tag != null:
			if cleared_here:
				tag.text = "✓ 已守住"
				tag.add_theme_color_override("font_color", Palette.ACCENT)
			elif is_current:
				tag.text = "当前进度"
				tag.add_theme_color_override("font_color", Palette.WARN)
			else:
				tag.text = "未通关"
				tag.add_theme_color_override("font_color", Palette.MUTED.darkened(0.15))
		var badge: Label = _intro_badges.get(id)
		if badge != null:
			if cleared_here and std_bucket[sid] is Dictionary:
				var rec: Dictionary = std_bucket[sid]
				var tags: Array = rec.get("tags", [])
				var best_b := int(rec.get("best_breaches", 0))
				var parts: Array = []
				if best_b == 0 and not tags.has("零漏"):
					parts.append("零漏")
				if not tags.is_empty():
					parts.append(" · ".join(tags.slice(0, 2)))
				badge.text = "✦ " + (" | ".join(parts) if not parts.is_empty() else "已通关")
				badge.visible = true
			else:
				badge.visible = false
		var stat_lbl: Label = _intro_stats.get(id)
		if stat_lbl != null:
			var base_lvl := GameData.Level(sid)
			var waves: Array = base_lvl.get("waves", [])
			var eff_budget := int(base_lvl.get("budget", 0))
			stat_lbl.text = "%d 波  ·  初始预算 %d" % [waves.size(), eff_budget]

	if _intro_continue != null:
		var cur_id := String(_meta.get("current_level", String(sim.level.get("id", "01"))))
		var cur_lvl := GameData.Level(cur_id)
		var lvl_name := String(cur_lvl.get("name", String(sim.level.get("name", "第一夜"))))
		_intro_continue.text = "继续守夜  ·  %s" % lvl_name
	_sync_audio_icon()


func _sync_audio_icon() -> void:
	if _intro_mute_icon != null:
		_intro_mute_icon.SetMuted(_muted)
	if _intro_mute_btn != null:
		_intro_mute_btn.tooltip_text = "音效已关闭（点击开启）" if _muted else "音效已开启（点击静音）"


func _set_play_ui_visible(on: bool) -> void:
	for panel in [_top_panel, _hint_panel, _build_bar, _inspector, _held_panel, _boss_panel, _wave_preview_panel, _plan_bar, _probe_panel, _layer_bar]:
		if panel != null:
			panel.visible = on and (panel != _inspector or _inspector_cell.x >= 0) \
				and (panel != _held_panel or sim.held_crystal >= 0) \
				and (panel != _plan_bar or _plan_mode) \
				and (panel != _layer_bar or _max_layers > 1) \
				and (panel != _probe_panel) \
				and (panel != _wave_preview_panel)
	if _right_panel != null:
		_right_panel.visible = false
	if _lab_bar != null:
		_lab_bar.visible = false
	if _eye_bar != null:
		_eye_bar.visible = false
	if _gaze_panel != null:
		_gaze_panel.visible = false
	if _reticle != null:
		_reticle.visible = on and _eye_mode and not IsModalOpen()
	if _reticle_tag != null and not on:
		_reticle_tag.visible = false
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
	UiMotion.SlideIn(_top_panel, Vector2(0.0, -10.0), 0.22)
	var cards: Array = []
	for tid in _buttons:
		var c: Control = _buttons[tid]
		if c != null and c.visible:
			cards.append(c)
	if not cards.is_empty():
		UiMotion.StaggerReveal(cards, 0.03, 0.92, 0.22)


func IsIntroVisible() -> bool:
	return _intro != null and _intro.visible


func IsModalOpen() -> bool:
	return (_help != null and _help.visible) \
		or (_codex_panel != null and _codex_panel.visible) \
		or (_menu != null and _menu.visible) \
		or (_overlay != null and _overlay.visible)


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


func IsOverlayOpen() -> bool:
	return _overlay != null and _overlay.visible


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
		UiMotion.PopIn(_help_panel, 0.20, 0.93, 8.0)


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
		_refresh_menu_codex()
		if _menu_panel != null:
			UiMotion.PopIn(_menu_panel, 0.18, 0.94, 8.0)


func SetDismantleMode(on: bool) -> void:
	_dismantle_mode = on
	if _dismantle_button == null:
		return
	_dismantle_button.set_pressed_no_signal(on)
	_dismantle_button.text = "拆除中 (X)" if on else "拆除 (X)"
	if on:
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(Palette.DANGER.r, Palette.DANGER.g, Palette.DANGER.b, 0.88)
		dsb.border_color = Color(1.0, 0.78, 0.78)
		dsb.set_border_width_all(1)
		dsb.set_corner_radius_all(7)
		dsb.content_margin_left = 8
		dsb.content_margin_right = 8
		dsb.content_margin_top = 4
		dsb.content_margin_bottom = 4
		_dismantle_button.add_theme_stylebox_override("normal", dsb)
		_dismantle_button.add_theme_stylebox_override("hover", dsb)
		_dismantle_button.add_theme_stylebox_override("pressed", dsb)
		_dismantle_button.add_theme_color_override("font_color", Color(0.05, 0.01, 0.01))
		_dismantle_button.add_theme_color_override("font_hover_color", Color(0.03, 0.01, 0.01))
		_dismantle_button.add_theme_color_override("font_pressed_color", Color(0.03, 0.01, 0.01))
	else:
		_dismantle_button.remove_theme_stylebox_override("normal")
		_dismantle_button.remove_theme_stylebox_override("hover")
		_dismantle_button.remove_theme_stylebox_override("pressed")
		_dismantle_button.remove_theme_color_override("font_color")
		_dismantle_button.remove_theme_color_override("font_hover_color")
		_dismantle_button.remove_theme_color_override("font_pressed_color")


func SetEyeMode(eye: bool) -> void:
	_eye_mode = eye
	_plan_mode = false
	if _plan_bar != null:
		_plan_bar.visible = false
	if _view_button != null:
		_view_button.text = "俯视 (Tab)" if eye else "自由视角 (Tab)"
	if _eye_bar != null:
		_eye_bar.visible = false
	# 自由指针漫游模式：始终由真实鼠标指针所指即所选，不显示误导性的屏幕中心准星
	if _reticle != null:
		_reticle.visible = false
	if _reticle_tag != null and not eye:
		_reticle_tag.visible = false
	if _gaze_panel != null:
		_gaze_panel.visible = false
	if _build_bar != null:
		_build_bar.visible = not IsIntroVisible()
	if _right_panel != null:
		_right_panel.visible = false
	if _hint_panel != null:
		_hint_panel.visible = not IsIntroVisible()
		_hint_panel.offset_right = -8.0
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
		UiMotion.SlideIn(_inspector, Vector2(-18.0, 0.0), 0.16)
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
		var dstats := "层高 L%d（离地 %.2fm） · 不阻塞底层物流与顶升" % [dk.layer, sim.grid.LayerY(dk.layer)]
		if blocked_ent:
			dstats += "\n状态：台面上有造物，先拆上层建筑。"
		elif blocked_up:
			dstats += "\n状态：上方有 L%d 机架，需自顶向下拆。" % (dk.layer + 1)
		else:
			dstats += "\n状态：台面空闲，切至 L%d 即可叠放机器。" % dk.layer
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
			name = String(g.def.get("name", g.type_id)) + layer_badge
			role = String(g.def.get("role", ""))
			var state := "立正" if g.standing else "翘脚"
			if g.IsTopple():
				state = "待砸" if g.topple_armed else "已扣下"
			elif g.IsOscillate():
				state = "摆动中" if absf(g.angular_velocity) > 0.2 else "静止"
			elif g.IsRelay():
				state = "中继活跃" if g.relay_active > 0.0 else "待机监听"
			var kind_name: String = String({"tilt": "倾角", "multi": "双支撑", "relay": "脉冲触发", "topple": "倾倒触发", "oscillate": "速度阈值"}.get(g.kind, "倾角"))
			stats = "阈值 %s · 朝向 %s · 周期 %.1fs · 振幅 %.2f · 射程 %.1f\n当前：%s" % [
				kind_name, _facing_label(g.facing), g.EffPeriod(), g.EffAmplitude(), g.EffRange(), state,
			]
			if g.layer > 0:
				stats += " · L%d 俯射 +%d%%" % [g.layer, int(round(float(g.layer) * g.elevation_range_bonus * 100.0))]
			if g.IsMultiContact():
				stats += "\n当前支撑：%d / %d（同层双机关或底层顶升+同层机关）" % [g.last_contacts, g.contacts_required]
			elif g.IsRelay():
				stats += "\n免机关 · 被脉冲扫到后 %.2fs 自动接力再发" % g.relay_delay
			elif g.IsTopple():
				var drop_note := "（悬边高空俯砸 L%d ×%.2f！）" % [g.layer - 1, sim.config.vertical_strike_bonus] if g.layer > 0 else ""
				stats += "\n从背后推倒砸向 %s 侧邻格 · 冲量 %.1f%s" % [_facing_label(g.facing), g.strike_torque, drop_note]
			elif g.IsOscillate():
				stats += "\n需挨锤鬼重砸荡出 |ω|≥%.2f 后连发脉冲" % g.trigger_speed
			else:
				stats += "\n顶起绿色翘脚即可立正发波；推身体会倒下"
			if _is_mystery_ghost(g.type_id):
				stats += "\n○ 待试机启用：亲手触发一次即收录进手记"
			hint = "「%s」" % String(g.def.get("proverb", ""))
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(id)
			if m == null:
				HideInspector()
				return
			name = String(m.def.get("name", m.type_id)) + layer_badge
			role = String(m.def.get("role", ""))
			cost = m.cost
			can_rotate = not m.IsVerticalLift()
			var eff: String = String({"push": "顶脚 / 推背", "crank": "长撬同时顶两鬼", "lift": "穿架垂直顶升上层鬼"}.get(m.effect, m.effect))
			stats = "作用：%s · 朝向 %s · 每 %.1fs 耗 %.0f 鬼能\n" % [eff, ("向上 L%d" % (m.layer + 1)) if m.IsVerticalLift() else _facing_label(m.facing), m.push_period, m.energy_per_push]
			if m.effect == "lift":
				stats += "力矩 %.1f · 直接顶正上方 (%d,%d,L%d) 的鬼" % [m.push_torque, m.cell.x, m.cell.y, m.layer + 1]
			else:
				stats += "力矩 %.1f · 伸出 %.1f 格" % [m.push_torque, m.reach]
			stats += "\n插槽：%s" % _slot_text(m)
			can_eject = m.crystal_id >= 0
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(id)
			if c == null:
				HideInspector()
				return
			name = String(c.def.get("name", c.type_id)) + layer_badge
			role = "循环鬼能容器"
			cost = c.cost
			var where := "台面上" if c.layer > 0 else "地上"
			if c.slotted_in >= 0:
				where = "机关槽里"
			elif c.ride_belt >= 0:
				where = "传送带上"
			stats = "电量 %.0f / %.0f · 位置：%s\n可为机关供能 %.0f 次（拖至满槽可一键互换）" % [
				c.charge, c.capacity, where, floor(c.charge),
			]
			if c.charge > 0.0001:
				stats += "\n有电鬼晶不可拆，先插机关用掉或挪走。"
				removable = false
			hint = "「%s」" % String(c.def.get("proverb", ""))
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(id)
			if b == null:
				HideInspector()
				return
			name = String(b.def.get("name", b.type_id)) + layer_badge
			role = "垂直升降梯" if b.IsElevator() else "单向传送轨道"
			cost = b.cost
			can_rotate = not b.IsElevator()
			if b.IsElevator():
				stats = "垂直向上 → L%d · %.1f 格/秒 · 梯内 %d/%d 颗" % [b.layer + 1, b.speed, b.items.size(), b.capacity]
			else:
				var drop_tip := " · 悬边重力下落" if b.layer > 0 else ""
				stats = "朝向 %s · %.1f 格/秒 · 带面 %d/%d 颗%s\n带面上的空晶经过脉冲区会自动充能" % [
					_facing_label(b.facing), b.speed, b.items.size(), b.capacity, drop_tip,
				]
			can_eject = not b.items.is_empty()
			hint = "「%s」" % String(b.def.get("proverb", ""))
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(id)
			if s == null:
				HideInspector()
				return
			name = String(s.def.get("name", s.type_id)) + layer_badge
			role = "定向机械装卸臂（跨±1层）"
			cost = s.cost
			can_rotate = true
			stats = "朝向 %s · 每 %.1fs 动作一次（抽 %.0f 鬼能）\n青箭正前取满晶塞机关 · 琥珀背后吐空晶回轨道" % [
				_facing_label(s.facing), s.swap_period, s.drain,
			]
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
	_ins_remove.text = "有电：先用掉/挪走" if not removable else "拆除 (Del) 退 %d/%d" % [
		int(floor(float(cost) * sim.config.salvage_ratio + 0.0001)), cost,
	]
	_ins_remove.visible = true
	_ins_eject.visible = can_eject
	_ins_eject.text = "拿带面晶" if kind == Sim.KIND_BELT else "取晶"


func _slot_text(m: SimMechanism) -> String:
	if m.crystal_id < 0:
		return "空（插充能鬼晶才会发力）"
	var c: SimCrystal = sim.crystals.get(m.crystal_id)
	if c == null:
		return "空"
	var pushes := int(floor(c.charge / maxf(0.01, m.energy_per_push)))
	return "%d / %d · 还可发力 %d 次 ≈ %.1fs" % [
		int(c.charge), int(c.capacity), pushes, float(pushes) * m.push_period,
	]


func _stats_line(kind: String, def: Dictionary) -> String:
	match kind:
		"ghost":
			var pulse: Dictionary = def.get("pulse", {})
			var line := "周期 %.1fs · 振幅 %.2f · 射程 %.1f" % [
				float(pulse.get("period", 2.0)), float(pulse.get("amplitude", 1.0)), float(pulse.get("range", 6.0)),
			]
			var gk := String(def.get("kind", "tilt"))
			if gk == "multi":
				line += " · 需双支撑"
			elif gk == "relay":
				line += " · 免机关接力"
			elif gk == "topple":
				line += " · 推倒砸邻格"
			elif gk == "oscillate":
				line += " · 受砸荡起连发"
			return line
		"mechanism":
			var eff := String(def.get("effect", "push"))
			var base := "每 %.1fs 耗 %.0f 鬼能" % [float(def.get("push_period", 2.0)), float(def.get("energy_per_push", 1.0))]
			if eff == "lift":
				return base + " · 垂直穿架顶升上层鬼"
			if eff == "crank":
				return base + " · 长臂一杆同时顶两鬼"
			return base + " · 顶脚扶正 / 推背击倒"
		"deck":
			return "架空承重台面 · 叠建 L1/L2 立体机关"
		"belt":
			if int(def.get("vertical", 0)) > 0:
				return "垂直向上 %.1f 格/秒 · 容量 %d" % [float(def.get("speed", 1.4)), int(def.get("capacity", 2))]
			return "%.1f 格/秒 · 容量 %d · 悬边重力下落" % [float(def.get("speed", 1.4)), int(def.get("capacity", 2))]
		"swapper":
			return "每 %.1fs 一次 · 青箭前带取满晶，琥珀背后吐空晶" % float(def.get("swap_period", 1.0))
		"crystal":
			return "容量 %.0f 单位 · 靠立正鬼充能 · 拖至满槽一键互换" % float(def.get("capacity", 5.0))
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
# 1. 统一精简顶栏（合并试机/开波/补电/暂停/倍速 + 右上角设置提示抽屉，1150px 零裁切）
# ---------------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := _panel()
	_top_panel = bar
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.026, 0.044, 0.068, 0.92)
	bsb.border_color = Color(0.18, 0.34, 0.44, 0.78)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(9)
	bsb.content_margin_left = 12
	bsb.content_margin_right = 10
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 6
	bar.add_theme_stylebox_override("panel", bsb)
	_place(bar, 0, 0, 1, 0, 8, 8, -8, 62)
	_root.add_child(bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)

	var title_text := String(sim.level.get("name", "鬼工厂"))
	_title_label = _display_label(title_text, 16, Palette.TEXT)
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_title_label)
	row.add_child(_vline())

	_wave_value = _mono_label("1/4", 15, Palette.TEXT)
	_budget_value = _mono_label("54", 16, Palette.ACCENT)
	_res_top_value = _mono_label("0.00", 15, Palette.MUTED)
	_outlaw_value = _mono_label("0", 15, Palette.TEXT)

	row.add_child(_stat_box("波次", _wave_value))
	row.add_child(_stat_box("预算", _budget_value))
	_res_top_box = _stat_box("场强", _res_top_value)
	_res_top_box.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_res_top_box)

	_outlaw_box = _stat_box("越界", _outlaw_value)
	_outlaw_box.visible = sim.allow_outlaw
	row.add_child(_outlaw_box)

	row.add_child(_vline())
	row.add_child(_breach_box())
	row.add_child(_spacer())

	# 统一波次与节拍控制组（合并了原试机横幅的补电/开始守夜，与暂停/倍速放在一起不分散）
	var ctrl_pill := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.042, 0.070, 0.102, 0.88)
	csb.border_color = Color(0.22, 0.40, 0.50, 0.55)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(7)
	csb.content_margin_left = 8
	csb.content_margin_right = 6
	csb.content_margin_top = 3
	csb.content_margin_bottom = 3
	ctrl_pill.add_theme_stylebox_override("panel", csb)
	ctrl_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctrl_pill)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 5)
	ctrl_pill.add_child(crow)

	_countdown_value = _mono_label("试机中", 13, Palette.WARN)
	_wave_cd_box = PanelContainer.new()
	_wave_cd_box.mouse_filter = Control.MOUSE_FILTER_PASS
	var wsb := StyleBoxEmpty.new()
	wsb.content_margin_left = 2
	wsb.content_margin_right = 4
	_wave_cd_box.add_theme_stylebox_override("panel", wsb)
	_wave_cd_box.add_child(_countdown_value)
	crow.add_child(_wave_cd_box)

	_lab_refill_btn = Button.new()
	_lab_refill_btn.text = "补电"
	_lab_refill_btn.tooltip_text = "试机期间免费补满初始鬼晶电量"
	_lab_refill_btn.focus_mode = Control.FOCUS_NONE
	_lab_refill_btn.custom_minimum_size = Vector2(46, 30)
	_lab_refill_btn.add_theme_font_size_override("font_size", 11)
	_lab_refill_btn.pressed.connect(func(): LabRefillRequested.emit())
	UiMotion.AttachButtonJuice(_lab_refill_btn)
	crow.add_child(_lab_refill_btn)

	_skip_prep_button = Button.new()
	_skip_prep_button.text = "开始守夜 (F)"
	_skip_prep_button.tooltip_text = "结束试机或提前开波（快捷键 F）"
	_skip_prep_button.focus_mode = Control.FOCUS_NONE
	_skip_prep_button.custom_minimum_size = Vector2(88, 30)
	_skip_prep_button.add_theme_font_size_override("font_size", 12)
	_skip_prep_button.add_theme_stylebox_override("normal", _accent_button_style(false, true))
	_skip_prep_button.add_theme_stylebox_override("hover", _accent_button_style(true, true))
	_skip_prep_button.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_skip_prep_button.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	_skip_prep_button.pressed.connect(func(): SkipPrepRequested.emit())
	UiMotion.AttachButtonJuice(_skip_prep_button, 1.04)
	crow.add_child(_skip_prep_button)

	_pause_button = Button.new()
	_pause_button.text = "暂停"
	_pause_button.tooltip_text = "暂停 / 继续模拟（空格 / P，暂停时仍可建造调阵）"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.custom_minimum_size = Vector2(52, 30)
	_pause_button.add_theme_font_size_override("font_size", 11)
	_pause_button.pressed.connect(func(): PauseRequested.emit())
	UiMotion.AttachButtonJuice(_pause_button)
	crow.add_child(_pause_button)

	_speed_button = Button.new()
	_speed_button.text = "1×"
	_speed_button.tooltip_text = "切换 1× / 2× 倍速（快捷键 C）"
	_speed_button.toggle_mode = true
	_speed_button.focus_mode = Control.FOCUS_NONE
	_speed_button.custom_minimum_size = Vector2(40, 30)
	_speed_button.add_theme_font_size_override("font_size", 11)
	_speed_button.pressed.connect(func(): SpeedToggleRequested.emit())
	UiMotion.AttachButtonJuice(_speed_button)
	crow.add_child(_speed_button)

	_dismantle_button = Button.new()
	_dismantle_button.text = "拆除 (X)"
	_dismantle_button.tooltip_text = "开关拆除模式（快捷键 X，左键点拆或按住扫过连拆；也可悬停按 Del 或 Shift+右键秒拆）"
	_dismantle_button.toggle_mode = true
	_dismantle_button.focus_mode = Control.FOCUS_NONE
	_dismantle_button.custom_minimum_size = Vector2(72, 32)
	_dismantle_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dismantle_button.add_theme_font_size_override("font_size", 11)
	_dismantle_button.pressed.connect(func(): DismantleModeRequested.emit())
	UiMotion.AttachButtonJuice(_dismantle_button)
	row.add_child(_dismantle_button)

	_view_button = Button.new()
	_view_button.text = "自由视角 (Tab)"
	_view_button.tooltip_text = "切换上帝俯视 / 自由视角漫游（Tab；WASD 移 · Space/Ctrl 升降 · Shift 加速 · 右/中键环视）"
	_view_button.focus_mode = Control.FOCUS_NONE
	_view_button.custom_minimum_size = Vector2(88, 32)
	_view_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_view_button.add_theme_font_size_override("font_size", 11)
	_view_button.pressed.connect(func(): EyeModeRequested.emit())
	UiMotion.AttachButtonJuice(_view_button)
	row.add_child(_view_button)

	# 右上角设置与提示抽屉入口（点开查看操作提示、手记完成度、音效设置、教程重播）
	_menu_button = Button.new()
	_menu_button.text = "⚙ 设置"
	_menu_button.tooltip_text = "打开操作提示、手记完成度与设置（Esc）"
	_menu_button.focus_mode = Control.FOCUS_NONE
	_menu_button.custom_minimum_size = Vector2(64, 32)
	_menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_menu_button.add_theme_font_size_override("font_size", 12)
	_menu_button.pressed.connect(func(): ToggleMenu())
	UiMotion.AttachButtonJuice(_menu_button)
	row.add_child(_menu_button)


func _build_hidden_compat_stubs() -> void:
	# 保留隐藏占位节点，防止外部/旧测试引用报错；视觉上永久隐藏不挡画面。
	_right_panel = PanelContainer.new()
	_right_panel.visible = false
	_root.add_child(_right_panel)
	_lab_bar = PanelContainer.new()
	_lab_bar.visible = false
	_root.add_child(_lab_bar)
	_eye_bar = PanelContainer.new()
	_eye_bar.visible = false
	_root.add_child(_eye_bar)
	_gaze_panel = PanelContainer.new()
	_gaze_panel.visible = false
	_root.add_child(_gaze_panel)


func _build_boss_bar() -> void:
	_boss_panel = _panel()
	_place(_boss_panel, 0.5, 0, 0.5, 0, -210, 72, 210, 124)
	_boss_panel.visible = false
	_root.add_child(_boss_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(col)
	_boss_label = _label("魅王", 13, Palette.WARN, true)
	col.add_child(_boss_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0, 11)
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


func _build_wave_preview() -> void:
	_wave_preview_panel = PanelContainer.new()
	_wave_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_preview_style = StyleBoxFlat.new()
	_wave_preview_style.bg_color = Color(0.024, 0.044, 0.068, 0.88)
	_wave_preview_style.border_color = Palette.ACCENT
	_wave_preview_style.set_border_width_all(1)
	_wave_preview_style.border_width_left = 3
	_wave_preview_style.set_corner_radius_all(7)
	_wave_preview_style.content_margin_left = 10
	_wave_preview_style.content_margin_right = 10
	_wave_preview_style.content_margin_top = 3
	_wave_preview_style.content_margin_bottom = 3
	_wave_preview_panel.add_theme_stylebox_override("panel", _wave_preview_style)
	_place(_wave_preview_panel, 1, 0, 1, 0, -356, 62, -10, 88)
	_wave_preview_panel.visible = false
	_root.add_child(_wave_preview_panel)
	_wave_preview_label = _label("", 12, Palette.ACCENT, true)
	_wave_preview_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wave_preview_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_wave_preview_panel.add_child(_wave_preview_label)


func _build_hint() -> void:
	var panel := _panel()
	_hint_panel = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.048, 0.072, 0.86)
	sb.border_color = Color(0.16, 0.30, 0.40, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", sb)
	_place(panel, 0, 1, 1, 1, 8, -126, -8, -98)
	_root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var who := _label("提示", 11, Palette.ACCENT, true)
	who.custom_minimum_size = Vector2(32, 0)
	row.add_child(who)
	_hint_label = _label("", 12, Palette.TEXT)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hint_label)


func _build_probe() -> void:
	_probe_panel = PanelContainer.new()
	_probe_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.052, 0.076, 0.90)
	sb.border_color = Palette.BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	_probe_panel.add_theme_stylebox_override("panel", sb)
	_place(_probe_panel, 0, 1, 0, 1, 8, -168, 536, -142)
	_probe_panel.visible = false
	_root.add_child(_probe_panel)
	_probe_label = _label("", 12, Palette.ACCENT, true)
	_probe_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_probe_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_probe_panel.add_child(_probe_label)


func _build_bottom_bar() -> void:
	var panel := _panel()
	_build_bar = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.022, 0.038, 0.060, 0.94)
	sb.border_color = Color(0.18, 0.34, 0.46, 0.78)
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)
	# 直接填充至左右两侧，高度压缩到 88px，把更多 3D 视野还给玩家
	_place(panel, 0, 1, 1, 1, 8, -94, -8, -6)
	_root.add_child(panel)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(sc)

	var deck := HBoxContainer.new()
	deck.add_theme_constant_override("separation", 4)
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	_place(_held_panel, 0, 1, 0, 1, 8, -138, 294, -98)
	_held_panel.visible = false
	_root.add_child(_held_panel)
	_held_slot = HeldSlot.new()
	_held_panel.add_child(_held_slot)
	_held_slot.visible = false


func _build_inspector() -> void:
	_inspector = _panel()
	_place(_inspector, 0, 0, 0, 0, 12, 74, 368, 378)
	_inspector.visible = false
	_root.add_child(_inspector)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_inspector.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	_ins_name = _display_label("", 20, Palette.TEXT)
	_ins_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_ins_name)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(26, 24)
	close.pressed.connect(func():
		HideInspector()
		InspectorClosed.emit()
	)
	head.add_child(close)

	_ins_role = _label("", 12, Palette.ACCENT)
	_ins_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_role.custom_minimum_size = Vector2(322.0, 0.0)
	col.add_child(_ins_role)

	col.add_child(_hline())
	_ins_stats = _label("", 12, Palette.TEXT)
	_ins_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_stats.custom_minimum_size = Vector2(322.0, 0.0)
	col.add_child(_ins_stats)
	col.add_child(_spacer())

	_ins_hint = _label("", 11, Palette.MUTED)
	_ins_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ins_hint.custom_minimum_size = Vector2(322.0, 0.0)
	col.add_child(_ins_hint)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	_ins_rotate = Button.new()
	_ins_rotate.text = "旋转 (R)"
	_ins_rotate.focus_mode = Control.FOCUS_NONE
	_ins_rotate.custom_minimum_size = Vector2(80, 32)
	_ins_rotate.add_theme_font_size_override("font_size", 12)
	_ins_rotate.pressed.connect(func():
		if _inspector_cell.x >= 0:
			RotateRequested.emit(_inspector_cell)
	)
	row.add_child(_ins_rotate)

	_ins_remove = Button.new()
	_ins_remove.text = "拆除 (Del)"
	_ins_remove.focus_mode = Control.FOCUS_NONE
	_ins_remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ins_remove.custom_minimum_size = Vector2(0, 32)
	_ins_remove.add_theme_font_size_override("font_size", 12)
	_ins_remove.pressed.connect(func():
		if _inspector_cell.x >= 0:
			RemoveRequested.emit(_inspector_cell)
	)
	row.add_child(_ins_remove)

	_ins_eject = Button.new()
	_ins_eject.text = "取晶"
	_ins_eject.focus_mode = Control.FOCUS_NONE
	_ins_eject.custom_minimum_size = Vector2(72, 32)
	_ins_eject.add_theme_font_size_override("font_size", 12)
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


func _build_layer_bar() -> void:
	_layer_bar = PanelContainer.new()
	_layer_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.050, 0.076, 0.92)
	sb.border_color = Color(0.28, 0.58, 0.72, 0.85)
	sb.set_border_width_all(1)
	sb.border_width_left = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_layer_bar.add_theme_stylebox_override("panel", sb)
	_place(_layer_bar, 1, 1, 1, 1, -330, -162, -8, -130)
	_layer_bar.visible = false
	_root.add_child(_layer_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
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
		btn.custom_minimum_size = Vector2(54, 24)
		btn.add_theme_font_size_override("font_size", 11)
		btn.tooltip_text = "切换 Z 轴施工楼层（快捷键 [ / ]）"
		var idx := i
		btn.pressed.connect(func(): LayerSelected.emit(idx))
		row.add_child(btn)
		_layer_buttons.append(btn)

	_layer_slice_btn = Button.new()
	_layer_slice_btn.text = "透视(Z)"
	_layer_slice_btn.toggle_mode = true
	_layer_slice_btn.focus_mode = Control.FOCUS_NONE
	_layer_slice_btn.custom_minimum_size = Vector2(56, 24)
	_layer_slice_btn.add_theme_font_size_override("font_size", 11)
	_layer_slice_btn.tooltip_text = "隐藏上层透视底层物流与顶升机（Z）"
	_layer_slice_btn.pressed.connect(func(): LayerSliceToggled.emit())
	row.add_child(_layer_slice_btn)


func _refresh_layer_bar() -> void:
	if _layer_bar == null:
		return
	var show_bar := _max_layers > 1 and not IsIntroVisible()
	_layer_bar.visible = show_bar
	if not show_bar:
		return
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
		Rect2(15, 2, 2, 7),
		Rect2(15, 23, 2, 7),
		Rect2(2, 15, 7, 2),
		Rect2(23, 15, 7, 2),
		Rect2(15, 15, 2, 2),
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
	_place(_reticle_tag, 0.5, 0.5, 0.5, 0.5, -180, 22, 180, 44)
	_reticle_tag.visible = false
	_root.add_child(_reticle_tag)


## 自由指针漫游下：不显示误导性的屏幕中心准星，仅在指针旁显一行轻量状态标签（左键点选才打开详情栏）。
func _refresh_gaze() -> void:
	if _reticle == null or sim == null:
		return
	_reticle.visible = false
	if _gaze_panel != null:
		_gaze_panel.visible = false
	var active_fp := _eye_mode and not IsIntroVisible() and not IsModalOpen()
	if not active_fp:
		if _reticle_tag != null:
			_reticle_tag.visible = false
		return
	var entry := sim.CellEntity(_gaze_cell, _gaze_layer) if _gaze_cell.x >= 0 else {}
	var has_target := not entry.is_empty()
	if not has_target or _gaze_suppressed or (_inspector != null and _inspector.visible):
		if _reticle_tag != null:
			_reticle_tag.visible = false
		return
	var kind := String(entry.get("kind", ""))
	var eid := int(entry.get("id", -1))
	var tag_txt := ""
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(eid)
			if g != null:
				var st := "立正脉冲" if g.standing else "顶脚扶正"
				if g.IsRelay():
					st = "中继活跃" if g.relay_active > 0.0 else "脉冲扫过即发"
				elif g.IsTopple():
					st = "推背前砸"
				elif g.IsOscillate():
					st = "高速摆动" if absf(g.angular_velocity) >= g.trigger_speed * 0.7 else "需锤鬼砸动"
				elif g.IsMultiContact():
					st = "双支撑立正" if g.standing else "支撑 %d/%d" % [g.last_contacts, g.contacts_required]
				tag_txt = "%s · %s（左键详情）" % [String(g.def.get("name", g.type_id)), st]
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(eid)
			if m != null:
				tag_txt = "%s · %s" % [String(m.def.get("name", m.type_id)), "发力中" if m.pushing else "待插晶"]
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(eid)
			if c != null:
				tag_txt = "鬼晶 %.0f/%.0f（左键拿/拖入槽）" % [c.charge, c.capacity]
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(eid)
			if b != null:
				tag_txt = "%s · %d/%d 颗" % [String(b.def.get("name", b.type_id)), b.items.size(), b.capacity]
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(eid)
			if s != null:
				tag_txt = "%s · 朝向%s（前带取/后带吐）" % [String(s.def.get("name", s.type_id)), _facing_label(s.facing)]
	if _reticle_tag != null:
		_reticle_tag.text = tag_txt
		_reticle_tag.visible = not tag_txt.is_empty()
		if _reticle_tag.visible and get_viewport() != null:
			var mp := get_viewport().get_mouse_position()
			var vp := get_viewport().get_visible_rect().size
			var tw := 280.0
			var tx := clampf(mp.x - tw * 0.5, 10.0, maxf(10.0, vp.x - tw - 10.0))
			var ty := clampf(mp.y + 22.0, 66.0, maxf(66.0, vp.y - 140.0))
			_reticle_tag.anchor_left = 0.0
			_reticle_tag.anchor_top = 0.0
			_reticle_tag.anchor_right = 0.0
			_reticle_tag.anchor_bottom = 0.0
			_reticle_tag.offset_left = tx
			_reticle_tag.offset_top = ty
			_reticle_tag.offset_right = tx + tw
			_reticle_tag.offset_bottom = ty + 24.0


func _build_plan_bar() -> void:
	_plan_bar = _panel()
	_place(_plan_bar, 0.5, 0, 0.5, 0, -380, 72, 380, 134)
	_plan_bar.visible = false
	_root.add_child(_plan_bar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_plan_bar.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	row.add_child(_label("平视全景", 14, Palette.ACCENT, true))
	var tip := _label("WASD 走位 · 鼠标可建造/选中 · G / Esc 返回", 12, Palette.TEXT)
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
	if _view_button != null:
		_view_button.text = "平视 (Tab)"
	if _build_bar != null:
		_build_bar.visible = not IsIntroVisible()
	if _hint_panel != null:
		_hint_panel.visible = not IsIntroVisible()
	if not on:
		_inspector.visible = _inspector_cell.x >= 0 and not IsIntroVisible()
	elif _inspector_cell.x >= 0:
		_inspector.visible = true
	_refresh_layer_bar()


func _is_mystery_ghost(type_id: String) -> bool:
	if _codex == null or sim == null:
		return false
	var featured: Array = sim.level.get("featured_ghosts", [])
	return featured.has(type_id) and not _codex.IsGhostDiscovered(type_id)


func PlayDiscoveryBanner(ghost_name: String, summary: String) -> void:
	_play_screen_flash(Color(1.0, 0.90, 0.52), 0.16, 0.36)
	ShowToast("✦ 已破译「%s」：%s" % [ghost_name, summary])
	UiMotion.ShimmerSweep(_toast_panel, Color(1.0, 0.85, 0.42, 0.55), 0.62)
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


func ShowTutorialStep(step: int, task_states: Array = [], status_note: String = "", not_night1: bool = false) -> void:
	if tutorial_guide == null:
		return
	tutorial_guide.ShowStep(step, task_states, status_note, not_night1)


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
			ctrl = _skip_prep_button
		"lab_refill":
			ctrl = _lab_refill_btn if (_lab_refill_btn != null and _lab_refill_btn.visible) else null
		"menu_button":
			ctrl = _menu_button
	if ctrl != null and tutorial_guide != null:
		tutorial_guide.HighlightControl(ctrl, callout_text, accent)


func ClearBuildHighlight() -> void:
	if _tut_button != null:
		_tut_button.modulate = Color.WHITE
		_tut_button = null
	if tutorial_guide != null:
		tutorial_guide.ClearHighlight()


func PlayTutorialCompleteBanner() -> void:
	_play_screen_flash(Color(0.55, 0.98, 0.88), 0.20, 0.42)
	ShowToast("✦ 新手教程完成！继续守完本夜吧！")
	UiMotion.ShimmerSweep(_toast_panel, Color(1.0, 0.85, 0.42, 0.60), 0.70)


func SetDebugOpen(on: bool) -> void:
	if debug_panel != null:
		debug_panel.SetOpen(on)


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
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	_toast_panel.add_theme_stylebox_override("panel", sb)
	_toast_panel.visible = false
	_place(_toast_panel, 0.5, 0, 0.5, 0, -260, 74, 260, 110)
	_root.add_child(_toast_panel)

	_toast = _label("", 14, Palette.WARN, true)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast)


func _build_clear_fx() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.95, 0.8, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	_banner = _display_label("", 64, Palette.WARN)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_banner.visible = false
	_place(_banner, 0.0, 0.30, 1.0, 0.30, 0, 0, 0, 96)
	_root.add_child(_banner)


var _flash_tween: Tween = null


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


# ---------------------------------------------------------------------------
# 2. 极简首页 + 3 夜精简选关页
# ---------------------------------------------------------------------------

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
	# 第 1 页：极简首页（大号标题 + 主视觉留白 + 核心入口，无底部进度文字）
	# =====================================================================
	_intro_home = Control.new()
	_intro_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(_intro_home)

	var home_center := CenterContainer.new()
	home_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_home.add_child(home_center)

	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 12)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_center.add_child(center)

	var title := _display_label("鬼  工  厂", 112, Palette.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.05, 0.88))
	center.add_child(title)

	var english := _mono_label("G H O S T   F A C T O R Y", 15, Palette.MUTED)
	english.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(english)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.color = Palette.ACCENT
	rule.custom_minimum_size = Vector2(240, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(rule)
	center.add_child(rule_wrap)

	var gap_hero := Control.new()
	gap_hero.custom_minimum_size = Vector2(0, 26)
	gap_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(gap_hero)

	var menu_col := VBoxContainer.new()
	menu_col.add_theme_constant_override("separation", 10)
	menu_col.custom_minimum_size = Vector2(336, 0)
	menu_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(menu_col)

	_intro_continue = Button.new()
	_intro_continue.text = "继续守夜"
	_intro_continue.focus_mode = Control.FOCUS_NONE
	_intro_continue.custom_minimum_size = Vector2(336, 54)
	_intro_continue.add_theme_font_size_override("font_size", 16)
	_intro_continue.add_theme_stylebox_override("normal", _accent_button_style(false))
	_intro_continue.add_theme_stylebox_override("hover", _accent_button_style(true))
	_intro_continue.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_intro_continue.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	_intro_continue.pressed.connect(_on_intro_start)
	UiMotion.AttachButtonJuice(_intro_continue, 1.03)
	menu_col.add_child(_intro_continue)

	var select_btn := Button.new()
	select_btn.text = "选择夜幕  →"
	select_btn.focus_mode = Control.FOCUS_NONE
	select_btn.custom_minimum_size = Vector2(336, 46)
	select_btn.add_theme_font_size_override("font_size", 15)
	select_btn.pressed.connect(func(): ShowStageSelect())
	UiMotion.AttachButtonJuice(select_btn, 1.03)
	menu_col.add_child(select_btn)

	var intro_tut_btn := Button.new()
	intro_tut_btn.text = "✦ 新手教程（实战搭建指南）"
	intro_tut_btn.focus_mode = Control.FOCUS_NONE
	intro_tut_btn.custom_minimum_size = Vector2(336, 44)
	intro_tut_btn.add_theme_font_size_override("font_size", 14)
	var itsb := StyleBoxFlat.new()
	itsb.bg_color = Color(0.16, 0.11, 0.04, 0.94)
	itsb.border_color = Palette.WARN
	itsb.set_border_width_all(2)
	itsb.set_corner_radius_all(8)
	itsb.shadow_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.25)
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

	# =====================================================================
	# 第 2 页：精简 3 夜直选页（去掉多余难度页签与重复规则文案）
	# =====================================================================
	_intro_select = Control.new()
	_intro_select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_select.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_select.visible = false
	_intro.add_child(_intro_select)

	var sel_wrap := VBoxContainer.new()
	sel_wrap.add_theme_constant_override("separation", 16)
	_place(sel_wrap, 0.5, 0.0, 0.5, 1.0, -470, 28, 470, -24)
	_intro_select.add_child(sel_wrap)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 16)
	sel_wrap.add_child(nav)

	var back_btn := Button.new()
	back_btn.text = "←  返回主页"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.custom_minimum_size = Vector2(124, 38)
	back_btn.add_theme_font_size_override("font_size", 13)
	back_btn.pressed.connect(func(): ShowIntroHome(true))
	UiMotion.AttachButtonJuice(back_btn)
	nav.add_child(back_btn)

	var sel_title := _display_label("选择夜幕", 30, Palette.TEXT)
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
	_sel_header_pill = _mono_label("已守住 0 / 3 夜", 12, Palette.ACCENT)
	pill_box.add_child(_sel_header_pill)
	nav.add_child(pill_box)

	var cards_col := VBoxContainer.new()
	cards_col.add_theme_constant_override("separation", 14)
	cards_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sel_wrap.add_child(cards_col)

	for level_id in GameData.LevelIds():
		var id := String(level_id)
		if GameData.Level(id).is_empty():
			continue
		cards_col.add_child(_make_night_card(id))

	# 首页 & 选关页共用的右上角可交互矢量音效图标按钮
	_intro_mute_btn = Button.new()
	_intro_mute_btn.text = ""
	_intro_mute_btn.focus_mode = Control.FOCUS_NONE
	_intro_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.035, 0.060, 0.088, 0.92)
	msb.border_color = Color(0.24, 0.46, 0.56, 0.80)
	msb.set_border_width_all(1)
	msb.set_corner_radius_all(10)
	var msb_h := msb.duplicate() as StyleBoxFlat
	msb_h.bg_color = Color(0.075, 0.130, 0.180, 0.96)
	msb_h.border_color = Palette.ACCENT
	_intro_mute_btn.add_theme_stylebox_override("normal", msb)
	_intro_mute_btn.add_theme_stylebox_override("hover", msb_h)
	_intro_mute_btn.add_theme_stylebox_override("pressed", msb_h)
	_place(_intro_mute_btn, 1, 0, 1, 0, -64, 18, -18, 64)
	_intro_mute_btn.pressed.connect(func():
		_muted = not _muted
		_sync_audio_icon()
		MuteToggled.emit(_muted)
	)
	UiMotion.AttachButtonJuice(_intro_mute_btn, 1.06)
	_intro.add_child(_intro_mute_btn)

	_intro_mute_icon = _AudioIcon.new()
	_intro_mute_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_mute_btn.add_child(_intro_mute_icon)


func _accent_button_style(hovered: bool, compact: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Palette.ACCENT.lightened(0.10) if hovered else Palette.ACCENT
	sb.border_color = Palette.ACCENT.lightened(0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7 if compact else 8)
	sb.content_margin_left = 10 if compact else 16
	sb.content_margin_right = 10 if compact else 16
	sb.content_margin_top = 4 if compact else 10
	sb.content_margin_bottom = 4 if compact else 10
	sb.shadow_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.22)
	sb.shadow_size = 6 if compact else 10
	return sb


func _make_night_card(level_id: String) -> Panel:
	var level := GameData.Level(level_id)
	var level_name := String(level.get("name", level_id))
	var card := Panel.new()
	card.custom_minimum_size = Vector2(0, 146)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_style(false, false, Palette.ACCENT))

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 20
	row.offset_right = -20
	row.offset_top = 14
	row.offset_bottom = -14
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var num := _display_label(_roman(GameData.LevelIds().find(level_id) + 1), 44, Palette.ACCENT)
	num.custom_minimum_size = Vector2(52, 0)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(num)
	_intro_nums[level_id] = num

	var sketch := _NightMapSketch.new()
	sketch.Configure(level, Palette.ACCENT)
	row.add_child(sketch)
	_intro_maps[level_id] = sketch

	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 7)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_lbl := _display_label(level_name, 25, Palette.TEXT)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_lbl)
	var tag := _label("未通关", 12, Palette.MUTED, true)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(tag)
	_intro_tags[level_id] = tag
	mid.add_child(top_row)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		pill.add_child(_label(theme_badge, 12, Palette.TEXT))
		sub_row.add_child(pill)
	var badge := _label("", 12, Palette.ACCENT, true)
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.visible = false
	sub_row.add_child(badge)
	_intro_badges[level_id] = badge
	mid.add_child(sub_row)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	foot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stats := _mono_label("", 12, Palette.MUTED)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_row.add_child(stats)
	_intro_stats[level_id] = stats
	var action := _label("进入本夜  →", 14, Palette.ACCENT, true)
	action.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot_row.add_child(action)
	_intro_actions[level_id] = action
	mid.add_child(foot_row)

	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.mouse_entered.connect(func():
		var hi := _cleared_bucket_for("").has(level_id)
		card.add_theme_stylebox_override("panel", _card_style(true, hi, Palette.ACCENT))
		UiMotion.HoverLift(card, true, 1.018, 1.05, 0.12)
	)
	hit.mouse_exited.connect(func():
		var hi := _cleared_bucket_for("").has(level_id)
		card.add_theme_stylebox_override("panel", _card_style(false, hi, Palette.ACCENT))
		UiMotion.HoverLift(card, false, 1.0, 1.0, 0.14)
	)
	hit.pressed.connect(func():
		UiMotion.PressPunch(card, 0.985, 1.01, 0.13)
		GameSession.modifier_id = ""
		LevelRequested.emit(level_id)
	)
	card.add_child(hit)

	_intro_cards[level_id] = card
	return card


func _card_style(hovered: bool, highlighted: bool, accent: Color = Palette.ACCENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if hovered:
		sb.bg_color = Color(lerpf(0.070, accent.r, 0.13), lerpf(0.105, accent.g, 0.13), lerpf(0.145, accent.b, 0.13), 0.97)
	elif highlighted:
		sb.bg_color = Color(lerpf(0.042, accent.r, 0.08), lerpf(0.068, accent.g, 0.08), lerpf(0.098, accent.b, 0.08), 0.96)
	else:
		sb.bg_color = Color(0.036, 0.058, 0.084, 0.94)
	sb.border_color = accent if hovered else (Color(accent.r, accent.g, accent.b, 0.72) if highlighted else Color(0.18, 0.30, 0.40, 0.75))
	sb.set_border_width_all(2 if hovered else 1)
	sb.border_width_left = 4 if (highlighted or hovered) else 2
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.20) if hovered else Color(0, 0, 0, 0.36)
	sb.shadow_size = 12 if hovered else 8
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
	return str(n)


func _build_codex() -> void:
	_codex_panel = CodexPanel.new()
	_codex_panel.Setup(_codex, _bold)
	_root.add_child(_codex_panel)


# ---------------------------------------------------------------------------
# 3. 右上角设置与提示抽屉（含操作提示 + 手记完成度 + 音效 + 快捷控制）
# ---------------------------------------------------------------------------

func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.visible = false
	_root.add_child(_menu)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.025, 0.04, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)

	var wrap := CenterContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(wrap)

	var panel := _panel()
	_menu_panel = panel
	panel.custom_minimum_size = Vector2(540, 0)
	wrap.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var mtitle := _display_label("工场设置与操作提示", 24, Palette.TEXT)
	mtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(mtitle)
	var xbtn := Button.new()
	xbtn.text = "×"
	xbtn.focus_mode = Control.FOCUS_NONE
	xbtn.custom_minimum_size = Vector2(30, 28)
	xbtn.pressed.connect(func(): _menu.visible = false)
	head.add_child(xbtn)

	col.add_child(_hline())

	# 手记完成度区块（按用户截图标注收纳到右上角设置面板中）
	var codex_box := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.032, 0.060, 0.088, 0.92)
	csb.border_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.45)
	csb.set_border_width_all(1)
	csb.border_width_left = 3
	csb.set_corner_radius_all(8)
	csb.content_margin_left = 12
	csb.content_margin_right = 12
	csb.content_margin_top = 8
	csb.content_margin_bottom = 8
	codex_box.add_theme_stylebox_override("panel", csb)
	col.add_child(codex_box)

	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 6)
	codex_box.add_child(ccol)
	var crow := HBoxContainer.new()
	ccol.add_child(crow)
	_menu_codex_label = _mono_label("手记完成度 · 怪机器 0/5 · 规律 0/6", 12, Palette.ACCENT)
	_menu_codex_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(_menu_codex_label)
	var open_codex := Button.new()
	open_codex.text = "打开手记 (J)"
	open_codex.focus_mode = Control.FOCUS_NONE
	open_codex.custom_minimum_size = Vector2(98, 26)
	open_codex.add_theme_font_size_override("font_size", 11)
	open_codex.pressed.connect(func(): ToggleCodex())
	crow.add_child(open_codex)

	_menu_codex_bar = ProgressBar.new()
	_menu_codex_bar.min_value = 0
	_menu_codex_bar.max_value = 11
	_menu_codex_bar.value = 0
	_menu_codex_bar.show_percentage = false
	_menu_codex_bar.custom_minimum_size = Vector2(0, 6)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.05, 0.08, 0.12)
	pbg.set_corner_radius_all(3)
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = Palette.ACCENT
	pfill.set_corner_radius_all(3)
	_menu_codex_bar.add_theme_stylebox_override("background", pbg)
	_menu_codex_bar.add_theme_stylebox_override("fill", pfill)
	ccol.add_child(_menu_codex_bar)

	# 精简操作提示区块（替代原第一人称悬浮条与底部长热键条）
	var tips_box := PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.030, 0.050, 0.074, 0.88)
	tsb.border_color = Palette.BORDER
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(8)
	tsb.content_margin_left = 12
	tsb.content_margin_right = 12
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	tips_box.add_theme_stylebox_override("panel", tsb)
	col.add_child(tips_box)

	var tcol := VBoxContainer.new()
	tcol.add_theme_constant_override("separation", 4)
	tips_box.add_child(tcol)
	tcol.add_child(_label("操作提示", 12, Palette.WARN, true))
	var quick_tips := [
		["建造 / 调阵", "选底部卡牌左键放置 · 拖曳挪位/连铺传送带 · 左键实体查看详情"],
		["鬼晶 / 机关", "拖充能晶入槽供电（满槽直拖可一键互换）· 右键取晶/取消"],
		["拆除 / 旋转", "X 键开关拆除模式（按住扫过连拆）· 悬停按 Del 或 Shift+右键秒拆 · R 旋转"],
		["自由视角", "Tab 切换 · WASD 移 · Space/Ctrl 升降 · Shift 加速 · 右/中键环视 · 滚轮推拉 · [ ] 切层"],
	]
	for qt in quick_tips:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var kl := _label(String(qt[0]), 11, Palette.ACCENT, true)
		kl.custom_minimum_size = Vector2(76, 0)
		line.add_child(kl)
		var dl := _label(String(qt[1]), 11, Palette.TEXT)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(400, 0)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(dl)
		tcol.add_child(line)

	# 音效与镜头震动
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 10)
	vrow.add_child(_label("主音量", 13, Palette.TEXT))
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
	_menu_vol_label = _label("%d%%" % int(round(_volume * 100.0)), 12, Palette.ACCENT, true)
	_menu_vol_label.custom_minimum_size = Vector2(40, 0)
	_menu_vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vrow.add_child(_menu_vol_label)
	col.add_child(vrow)

	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 18)
	_menu_mute_check = CheckButton.new()
	_menu_mute_check.text = "静音"
	_menu_mute_check.focus_mode = Control.FOCUS_NONE
	_menu_mute_check.toggled.connect(func(on: bool):
		_muted = on
		_sync_audio_icon()
		MuteToggled.emit(on)
	)
	toggles.add_child(_menu_mute_check)

	_menu_shake_check = CheckButton.new()
	_menu_shake_check.text = "镜头震动"
	_menu_shake_check.focus_mode = Control.FOCUS_NONE
	_menu_shake_check.toggled.connect(func(on: bool):
		_shake_enabled = on
		ShakeToggled.emit(on)
	)
	toggles.add_child(_menu_shake_check)
	col.add_child(toggles)

	col.add_child(_hline())

	var btn_resume := Button.new()
	btn_resume.text = "继续守夜"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.custom_minimum_size = Vector2(0, 38)
	btn_resume.add_theme_stylebox_override("normal", _accent_button_style(false, true))
	btn_resume.add_theme_stylebox_override("hover", _accent_button_style(true, true))
	btn_resume.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	btn_resume.pressed.connect(func(): _menu.visible = false)
	col.add_child(btn_resume)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	col.add_child(row1)
	var btn_tut := Button.new()
	btn_tut.text = "✦ 重看新手教程"
	btn_tut.focus_mode = Control.FOCUS_NONE
	btn_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_tut.custom_minimum_size = Vector2(0, 34)
	btn_tut.add_theme_color_override("font_color", Palette.WARN)
	btn_tut.pressed.connect(func():
		_menu.visible = false
		TutorialReplayRequested.emit()
	)
	row1.add_child(btn_tut)

	var btn_rollback := Button.new()
	btn_rollback.text = "回溯本波"
	btn_rollback.focus_mode = Control.FOCUS_NONE
	btn_rollback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rollback.custom_minimum_size = Vector2(0, 34)
	btn_rollback.pressed.connect(func():
		_menu.visible = false
		RestoreRequested.emit()
	)
	row1.add_child(btn_rollback)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	col.add_child(row2)
	var btn_restart := Button.new()
	btn_restart.text = "重开本夜"
	btn_restart.focus_mode = Control.FOCUS_NONE
	btn_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_restart.custom_minimum_size = Vector2(0, 34)
	btn_restart.pressed.connect(func():
		_menu.visible = false
		RestartRequested.emit()
	)
	row2.add_child(btn_restart)

	var btn_title := Button.new()
	btn_title.text = "返回主菜单"
	btn_title.focus_mode = Control.FOCUS_NONE
	btn_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_title.custom_minimum_size = Vector2(0, 34)
	btn_title.pressed.connect(func():
		_menu.visible = false
		TitleRequested.emit()
	)
	row2.add_child(btn_title)


func _refresh_menu_codex() -> void:
	if _menu_codex_label == null or _menu_codex_bar == null:
		return
	var g_got := _codex.GhostDiscoveredCount() if _codex != null else 0
	var g_tot := Codex.GhostTotal()
	var d_got := _codex.Count() if _codex != null else 0
	var d_tot := Codex.Total()
	_menu_codex_label.text = "手记完成度  ·  怪机器 %d/%d  ·  规律 %d/%d" % [g_got, g_tot, d_got, d_tot]
	_menu_codex_bar.max_value = maxi(1, g_tot + d_tot)
	_menu_codex_bar.value = g_got + d_got


func _sync_settings_controls() -> void:
	if _menu_vol_slider != null:
		_menu_vol_slider.set_value_no_signal(_volume * 100.0)
	if _menu_vol_label != null:
		_menu_vol_label.text = "%d%%" % int(round(_volume * 100.0))
	if _menu_mute_check != null:
		_menu_mute_check.set_pressed_no_signal(_muted)
	if _menu_shake_check != null:
		_menu_shake_check.set_pressed_no_signal(_shake_enabled)
	_sync_audio_icon()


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

	var wrap := CenterContainer.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help.add_child(wrap)

	var panel := _panel()
	_help_panel = panel
	panel.custom_minimum_size = Vector2(640, 0)
	wrap.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	panel.add_child(col)
	col.add_child(_display_label("玩法与操作", 24, Palette.TEXT))
	var loop := _label("循环：机关顶鬼 → 鬼立正 → 脉冲充能/伤魅 → 传送带 + 装卸臂自转闭环。两只同频鬼叠出金白清场线，越线瞬杀一切魅。", 13, Palette.ACCENT)
	loop.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loop.custom_minimum_size = Vector2(580.0, 0.0)
	col.add_child(loop)
	col.add_child(_hline())
	var rows := [
		["建造与挪位", "选底部卡牌左键落子；按住传送带拖拽连铺，按住机器拖拽挪位微调波场"],
		["拿晶与插槽", "左键拖充能鬼晶进机关槽（拖到满槽可一键互换）；右键机关取晶或取消"],
		["旋转与拆除", "X 开关拆除模式（左键点拆 / 按住扫过连拆）；悬停按 Del 或 Shift+右键秒拆；R 旋转"],
		["自由与俯视", "Tab 切自由视角：WASD 移 · Space/Ctrl 升降 · Shift 加速 · 右/中键环视 · 滚轮推拉"],
		["战斗与工具", "F 提前开波 · 空格/P 暂停 · C 切 1×/2× 倍速 · [ / ] 切层 · Z 透视 · J 手记"],
	]
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var key := _label(row[0], 13, Palette.ACCENT, true)
		key.custom_minimum_size = Vector2(96, 0)
		line.add_child(key)
		var desc := _label(row[1], 12, Palette.TEXT)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(468.0, 0.0)
		line.add_child(desc)
		col.add_child(line)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	var replay := Button.new()
	replay.text = "重看新手教程"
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


# ---------------------------------------------------------------------------
# 4. 胜负结算弹窗（CenterContainer 绝对居中兜底，1150×647 下绝不卡屏/顶出按钮）
# ---------------------------------------------------------------------------

func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_root.add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.018, 0.024, 0.036, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)

	var center_wrap := CenterContainer.new()
	center_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center_wrap)

	var panel := _panel()
	_overlay_panel = panel
	panel.custom_minimum_size = Vector2(580.0, 390.0)
	center_wrap.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	_overlay_title = _display_label("", 30, Palette.TEXT)
	col.add_child(_overlay_title)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.custom_minimum_size = Vector2(520.0, 140.0)
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(body_scroll)

	_overlay_body = _label("", 14, Palette.MUTED)
	_overlay_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_body.custom_minimum_size = Vector2(510.0, 0.0)
	body_scroll.add_child(_overlay_body)

	_overlay_button = Button.new()
	_overlay_button.focus_mode = Control.FOCUS_NONE
	_overlay_button.custom_minimum_size = Vector2(0, 44)
	_overlay_button.add_theme_stylebox_override("normal", _accent_button_style(false))
	_overlay_button.add_theme_stylebox_override("hover", _accent_button_style(true))
	_overlay_button.add_theme_color_override("font_color", Color(0.02, 0.05, 0.06))
	_overlay_button.add_theme_color_override("font_hover_color", Color(0.01, 0.03, 0.04))
	UiMotion.AttachButtonJuice(_overlay_button, 1.02)
	col.add_child(_overlay_button)

	_overlay_endless_btn = Button.new()
	_overlay_endless_btn.text = "继续无尽守夜（保留当前机器）"
	_overlay_endless_btn.focus_mode = Control.FOCUS_NONE
	_overlay_endless_btn.custom_minimum_size = Vector2(0, 38)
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
	_overlay_button2.custom_minimum_size = Vector2(0, 36)
	_overlay_button2.visible = false
	UiMotion.AttachButtonJuice(_overlay_button2)
	sub_row.add_child(_overlay_button2)

	_overlay_title_btn = Button.new()
	_overlay_title_btn.text = "返回主菜单"
	_overlay_title_btn.focus_mode = Control.FOCUS_NONE
	_overlay_title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title_btn.custom_minimum_size = Vector2(0, 36)
	_overlay_title_btn.pressed.connect(func():
		_overlay.visible = false
		TitleRequested.emit()
	)
	UiMotion.AttachButtonJuice(_overlay_title_btn)
	sub_row.add_child(_overlay_title_btn)


# ---------------------------------------------------------------------------
# 事件回调
# ---------------------------------------------------------------------------

## 首页「继续守夜」点击回调：必须同步调用 HideIntro() 恢复全部局内操作界面！
func _on_intro_start() -> void:
	HideIntro()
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
		var count := WaveMath.GroupCount(grp, bonus)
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
		text += "\n越界激增：每组 +%d 只" % bonus
	var rewards: Array = sim.level.get("rewards", [])
	var index := sim.waves.next_index
	if index >= 0 and index < rewards.size():
		var r: Dictionary = rewards[index]
		text += "\n清空奖励：+%d 预算" % int(r.get("budget", 0))
	elif sim.IsEndless():
		var tier := maxi(1, index - rewards.size() + 1)
		text += "\n无尽奖励：+%d 预算" % (32 + mini(tier * 4, 40))
	return text


func _next_wave_compact() -> Dictionary:
	var wave := sim.NextWave()
	var groups: Array = wave.get("groups", [])
	if groups.is_empty():
		return {"text": "第 %d 波预告 · 待命" % (sim.waves.next_index + 1), "color": Palette.ACCENT}
	var bonus := sim.WavePressureBonus()
	var parts: Array = []
	var has_boss := false
	var has_armor := false
	var has_fast := false
	for grp in groups:
		var count := WaveMath.GroupCount(grp, bonus)
		var dir := _direction_label(float(grp.get("center_deg", 90.0)), float(grp.get("arc_deg", 0.0)))
		var lbl := _enemy_label(grp)
		if bool(grp.get("boss", false)):
			has_boss = true
			parts.append("★%s %s×%d" % [dir, lbl, count])
		else:
			if float(grp.get("armor", 1.0)) < 0.8:
				has_armor = true
			if float(grp.get("speed", 0.5)) > 0.8:
				has_fast = true
			parts.append("%s %s×%d" % [dir, lbl, count])
	var prefix := ("无尽第%d波" if sim.IsEndless() else "第%d波预告") % (sim.waves.next_index + 1)
	var suffix := (" (越界+%d)" % bonus) if bonus > 0 else ""
	var col := Palette.DANGER if has_boss else (Palette.WARN if (has_armor or has_fast) else Palette.ACCENT)
	return {"text": "%s · %s%s" % [prefix, " + ".join(parts), suffix], "color": col}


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
		ShowToast("第 %d 波 · 甲魅：普通脉冲磨得慢，金白清场线可瞬杀" % (index + 1))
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
		text += " · 解锁：%s" % unlock_name
	var rect := sim.grid.build_rect
	if sim.expand_per_wave > 0 and rect.size.x > 5:
		text += " · 领地 %d×%d" % [rect.size.x, rect.size.y]
	ShowToast(text)


func _on_endless_started(wave_index: int) -> void:
	ShowToast("无尽守夜开启 · 迎战第 %d 波！" % (wave_index + 1))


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
		UiMotion.Shake(_top_panel, 4.0, 0.22)


func _on_territory_expanded(rect: Rect2i, annexed: int) -> void:
	var text := "领地扩张 · %d×%d" % [rect.size.x, rect.size.y]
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
			label = "装卸臂"
		Sim.KIND_DECK:
			label = "龙门机架"
	ShowToast("一处越界%s被魅拆了" % label)


func _on_run_failed(reason: String) -> void:
	_overlay_title.add_theme_color_override("font_color", Palette.DANGER)
	var endless_line := ""
	if sim.IsEndless():
		endless_line = "你在无尽守夜坚持到了第 %d 波。\n\n" % (sim.waves.next_index + 1)
	if reason == "boss":
		_overlay_title.text = "魅王踏进了核心"
		_overlay_body.text = "%s魅王抵达中央——这一夜结束了。\n回溯到上一波刚打完的时刻即可微调重来。\n\n脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只" % [
			endless_line,
			int(sim.stats.get("pulses", 0)),
			int(sim.stats.get("killed", 0)),
			int(sim.stats.get("cleared_killed", 0)),
		]
	else:
		_overlay_title.text = "装置被拆穿了"
		_overlay_body.text = "%s抵达中央的魅满了 %d 只。\n回溯到上一波刚打完的时刻即可微调重来。\n\n脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只" % [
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
		hint = "\n\n诊断：有 %d 台机关断电停摆——用传送带 + 装卸臂搭闭环，或拖满晶一键互换。" % starved
	elif int(sim.stats.get("cleared_killed", 0)) == 0:
		hint = "\n\n提示：两只同频鬼并肩立正，叠出金白色清场线就能一拱全灭。"
	else:
		hint = "\n\n提示：沿着地面红色流光路线把清场泡盖在魅必经之路上。"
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
	var tag_line := " · ".join(tags)
	var summary := NightReport.Summary(sim.stats, sim.breaches)
	var disc_note := ""
	if _codex != null:
		disc_note = " · 手记 %d/%d" % [_codex.Count(), Codex.Total()]
	_overlay_body.text = "夜间报告 · %s\n%s\n\n脉冲 %d 次 · 消灭 %d 只 · 越线抹杀 %d 只 · 剩余预算 %d%s" % [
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
		_overlay_endless_btn.visible = true
	else:
		_overlay_button.text = "继续无尽守夜 (Enter)"
		_overlay_button.pressed.connect(_on_overlay_endless)
		_overlay_endless_btn.visible = false

	_reset_overlay_secondary()
	_overlay_button2.text = "重打本夜"
	_overlay_button2.pressed.connect(_on_overlay_restart)
	_overlay_button2.visible = true
	_overlay_title_btn.visible = true
	_present_overlay()


## CenterContainer 居中弹出：绝不改写 position，杜绝任何窗口尺寸下按钮偏移或卡死。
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
		_overlay_panel.scale = Vector2.ONE
		_overlay_panel.modulate.a = 1.0
		UiMotion.PressPunch(_overlay_panel, 0.94, 1.01, 0.22)


func _reset_overlay_primary() -> void:
	for cb in [_on_overlay_restore, _on_overlay_restart, _on_overlay_next, _on_overlay_endless]:
		if _overlay_button.pressed.is_connected(cb):
			_overlay_button.pressed.disconnect(cb)


func _on_overlay_endless() -> void:
	_overlay.visible = false
	EndlessRequested.emit()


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
# 内部构建工具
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


func _display_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", _display)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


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
	line.color = Color(0.20, 0.36, 0.46, 0.36)
	line.custom_minimum_size = Vector2(1, 24)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _stat_box(caption: String, value: Label) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_label(caption, 10, Palette.MUTED))
	box.add_child(value)
	return box


func _breach_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = "魅抵达中央保护区满 %d 只即判负（魅王踏入直接判负）" % sim.max_breaches
	box.add_child(_label("漏怪", 10, Palette.MUTED))
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 3)
	for i in sim.max_breaches:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(7, 7)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Palette.DANGER
		sb.set_corner_radius_all(2)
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


## 右上角可交互矢量音效图标（扬声器 + 声波弧 / 静音斜杠）。
class _AudioIcon:
	extends Control
	var _muted: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func SetMuted(m: bool) -> void:
		if _muted != m:
			_muted = m
			queue_redraw()

	func _draw() -> void:
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		var col := Palette.MUTED if _muted else Palette.ACCENT
		# 扬声器主体多边形
		var body := PackedVector2Array([
			Vector2(cx - 10.0, cy - 4.0),
			Vector2(cx - 5.0, cy - 4.0),
			Vector2(cx + 1.0, cy - 9.5),
			Vector2(cx + 1.0, cy + 9.5),
			Vector2(cx - 5.0, cy + 4.0),
			Vector2(cx - 10.0, cy + 4.0),
		])
		draw_colored_polygon(body, col)
		if _muted:
			draw_line(Vector2(cx + 4.0, cy - 5.0), Vector2(cx + 12.0, cy + 5.0), Palette.DANGER, 2.2, true)
			draw_line(Vector2(cx + 12.0, cy - 5.0), Vector2(cx + 4.0, cy + 5.0), Palette.DANGER, 2.2, true)
		else:
			draw_arc(Vector2(cx + 1.5, cy), 5.5, -0.78, 0.78, 12, col, 2.0, true)
			draw_arc(Vector2(cx + 1.5, cy), 9.5, -0.82, 0.82, 14, Color(col.r, col.g, col.b, 0.70), 1.8, true)


## 选关夜卡内的程序化微缩蓝图场地示意图。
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
		custom_minimum_size = Vector2(132, 92)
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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.018, 0.032, 0.050, 0.85), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(_accent.r, _accent.g, _accent.b, 0.24), false, 1.0)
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
		var build_rect := Rect2(
			origin + Vector2(float(_bx) * cell_px, float(_by) * cell_px),
			Vector2(float(_bw) * cell_px, float(_bh) * cell_px))
		draw_rect(build_rect, Color(_accent.r, _accent.g, _accent.b, 0.14), true)
		draw_rect(build_rect, Color(_accent.r, _accent.g, _accent.b, 0.85), false, 1.4)
		var ctr := origin + map_sz * 0.5
		draw_arc(ctr, maxf(3.0, cell_px * 1.15), 0.0, TAU, 18, Color(Palette.DANGER.r, Palette.DANGER.g, Palette.DANGER.b, 0.85), 1.4, true)
		for dp in _deck_cells:
			var dr := Rect2(origin + (dp as Vector2) * cell_px, Vector2(cell_px, cell_px))
			draw_rect(dr, Color(0.40, 0.78, 0.94, 0.35), true)
			draw_rect(dr, Color(0.55, 0.90, 1.0, 0.85), false, 1.0)
		for gp in _ghost_cells:
			var p := origin + (gp as Vector2) * cell_px
			draw_circle(p, maxf(2.4, cell_px * 0.44), Palette.GHOST)
			draw_arc(p, maxf(3.8, cell_px * 0.74), 0.0, TAU, 12, Color(_accent.r, _accent.g, _accent.b, 0.55), 1.0, true)
