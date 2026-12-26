extends Node3D
## 游戏入口：装配数据、模拟、场景、HUD 与输入。
## 它只做「接线」和交互判定，不放玩法规则——规则全在 Sim 里。

const INVALID_CELL := Vector2i(-999, -999)
const DRAG_THRESHOLD_PX := 8.0

var sim: Sim
@onready var rig: CameraRig = $CameraRig
@onready var world: WorldView = $World
@onready var hud: Hud = $HUD
@onready var sfx: Sfx = $Sfx

var pending_kind: String = ""
var pending_type: String = ""
var pending_facing: int = 0
var active_layer: int = 0
var layer_slice: bool = false
var _manual_facing_cell: Vector2i = INVALID_CELL
var hover_cell: Vector2i = INVALID_CELL
var hover_layer: int = 0
var _drag_from: Vector2i = INVALID_CELL
var _drag_from_layer: int = 0
var _drag_press_pos: Vector2 = Vector2.ZERO
var _drag_active: bool = false
var _crystal_drag_from: Vector2i = INVALID_CELL
var _crystal_drag_layer: int = 0
var _belt_drag_last: Vector2i = INVALID_CELL
var _belt_drag_layer: int = 0
var _belt_drag_combo: int = 0
var _rmb_down: bool = false
var _rmb_dragging: bool = false
var _rmb_drag_dist: float = 0.0
var _rmb_press_pos: Vector2 = Vector2.ZERO
var _mmb_looking: bool = false
var _dismantle_mode: bool = false
var _dismantle_dragging: bool = false
var _dismantle_drag_count: int = 0
var _dismantle_drag_refund: int = 0
var _dismantle_last_key: Vector3i = Vector3i(-999, -999, -1)
var _gaze_observe_tid: String = ""
var _gaze_observe_t: float = 0.0
var _hotkeys: Dictionary = {}   # keycode -> [kind, type_id]
var _selected_cell: Vector2i = INVALID_CELL
var _selected_layer: int = 0
var _dev_hover_cell: Vector2i = INVALID_CELL

var _accum: float = 0.0
var _slowmo: float = 0.0
var _speed_mult: float = 1.0
var _shake_enabled: bool = true
var _codex: Codex
var _save: SaveService
var _meta: Dictionary = {}
var _counted_waves: Dictionary = {}
var _tut_active := false
var _tut_step := -1
var _tut_pulse_seen := false
var _tut_practice_spawned := false
var _tut_respawn_t := 0.0
var _tut_last_sig := ""
var _tut_last_tasks_sig := ""


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	CursorFactory.Apply(CursorFactory.Kind.NORMAL)
	_save = SaveService.new()
	_meta = _save.LoadMeta()
	var requested := ""
	# 始终以「inc 增量立体城邦工场」为唯一默认入口；仅在显式传 --level=XX 且数据存在时允许切换。
	if GameSession.autostart:
		if GameSession.current_level.is_empty() or GameData.Level(GameSession.current_level).is_empty():
			GameSession.current_level = "inc"
	else:
		requested = _requested_level()
		if not requested.is_empty() and not GameData.Level(requested).is_empty():
			GameSession.current_level = requested
		else:
			GameSession.current_level = "inc"
	if GameData.Level(GameSession.current_level).is_empty():
		GameSession.current_level = "inc"
	var requested_mod := _requested_modifier()
	if not requested_mod.is_empty():
		GameSession.modifier_id = requested_mod

	var validation := GameData.Validate()
	if not bool(validation.get("ok", false)):
		push_error("Main: 内容数据不自洽 " + str(validation.get("errors", [])))
	var level := GameData.Level(GameSession.current_level)
	if level.is_empty():
		push_error("Main: 关卡数据缺失 " + GameSession.current_level)
		return
	level = LevelModifier.Apply(level, GameData.Modifier(GameSession.modifier_id))
	var cfg := SimConfig.FromDictionary(GameData.Game())
	sim = Sim.new()
	sim.Setup(level, cfg)
	sim.events.Built.connect(_on_tut_built)
	sim.events.CrystalInserted.connect(_on_tut_inserted)
	sim.events.GhostPulse.connect(_on_tut_pulse)
	sim.events.WaveCleared.connect(_on_tut_wave_cleared)
	sim.events.EnemyKilled.connect(_on_tut_enemy_killed)
	sim.events.UpgradePurchased.connect(_on_tut_upgrade_purchased)
	sim.events.TierBossSummoned.connect(_on_tut_boss_summoned)
	sim.events.TierAdvanced.connect(_on_tut_tier_advanced)
	sim.events.BlueprintsUnlocked.connect(func(_ids: Array): sfx.Play("discover", -5.0))
	sim.events.Built.connect(_on_structure_changed)
	sim.events.Removed.connect(_on_structure_changed_removed)
	sim.events.Moved.connect(_on_structure_moved)
	sim.events.Rotated.connect(_on_structure_rotated)

	_codex = Codex.new()
	_codex.LoadList(_meta.get("discoveries", []))
	_codex.LoadGhostList(_meta.get("discovered_ghosts", []))
	_codex.LoadGhostIntel(_meta.get("ghost_intel", {}))
	_codex.Bind(sim)
	_codex.DiscoveryUnlocked.connect(_on_discovery_unlocked)
	_codex.GhostDiscovered.connect(_on_ghost_discovered)
	_codex.GhostIntelAdvanced.connect(_on_ghost_intel_advanced)

	rig.Bind(sim.grid, int(level.get("start_zoom", 1)))
	world.Bind(sim, rig.camera)
	world.SetCodex(_codex)
	hud.Bind(sim, _codex, _meta)
	_set_active_layer(0, false)
	_apply_saved_settings()
	_connect_hud()
	_setup_hotkeys()
	sim.events.TerritoryExpanded.connect(func(_rect: Rect2i, _n: int): rig.RebindLimits(sim.grid))
	sim.events.LayersExpanded.connect(_on_layers_expanded)
	sim.events.TierAdvanced.connect(_on_tier_advanced)
	sfx.Bind(sim)

	# 常规玩家游玩时：经典夜默认进入「试机实验阶段」；增量城邦模式直接流动刷魅启动循环。
	if not _has_dev_arg() and not sim.incremental:
		sim.SetPrepHold(true)

	sim.SetPaused(true)
	var cli_debug := OS.get_cmdline_user_args().has("--debug")
	if cli_debug:
		GameSession.debug_mode = true
		GameSession.autostart = true
	if GameSession.force_tutorial:
		GameSession.force_tutorial = false
		GameSession.autostart = false
		sim.SetPaused(false)
		hud.HideIntro()
		_start_tutorial(0)
	elif GameSession.autostart:
		GameSession.autostart = false
		sim.SetPaused(false)
		hud.HideIntro()
		if not _has_dev_arg() and not cli_debug and not GameSession.debug_mode and not bool(_meta.get("tutorial_done", false)):
			_start_tutorial(0)
	else:
		hud.ShowIntro()
	if GameSession.debug_mode:
		hud.SetDebugOpen(true)
	_setup_progress()
	_run_dev_args()


func _exit_tree() -> void:
	CursorFactory.ClearCache()
	ThemeFactory.ClearCache()
	ArtRegistry.ClearCache()


func _process(delta: float) -> void:
	if sim == null:
		return
	var real_dt := minf(delta, 0.1)
	if _slowmo > 0.0:
		_slowmo = maxf(0.0, _slowmo - real_dt)
	var dt := real_dt * (0.3 if _slowmo > 0.0 else _speed_mult)
	if not sim.paused and sim.run_state == Sim.PLAYING:
		_accum += dt
		var step := sim.config.tick_step
		var guard := 0
		while _accum >= step and guard < 16:
			sim.Step(step)
			_accum -= step
			guard += 1
	else:
		_accum = 0.0

	world.Sync(real_dt)
	world.SetAvatar(rig.plan_pos, sim != null and rig.IsPlan(), rig.plan_facing)
	if not hud.IsIntroVisible() and not hud.IsModalOpen():
		rig.Update(real_dt)
	hud.Refresh(real_dt)
	# 鼠标在 HUD 上松开时，release 会被 Control 吃掉；下一帧发现键已松开就取消拖拽。
	if _drag_from != INVALID_CELL and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_drag_from = INVALID_CELL
		_drag_active = false
		world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	if _crystal_drag_from != INVALID_CELL and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_crystal_drag_from = INVALID_CELL
	if _belt_drag_last != INVALID_CELL and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_belt_drag_last = INVALID_CELL
		_belt_drag_combo = 0
	if _dismantle_dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_dismantle_drag()
	if (_rmb_down or _rmb_dragging) and (not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or hud.IsIntroVisible() or hud.IsModalOpen() or not rig.IsEye()):
		_end_rmb_look()
	if _mmb_looking and (not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) or hud.IsIntroVisible() or hud.IsModalOpen() or not rig.IsEye()):
		_end_rmb_look()
	_update_hover()
	_tick_gaze_observe(real_dt)
	if _tut_active:
		_sync_tutorial(real_dt)
	if hud.IsDebugOpen():
		_sync_debug_context()
	_flush_requested_restore()


# ---------------------------------------------------------------------------
# 输入
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if sim == null:
		return
	if event is InputEventMouseMotion:
		if rig.IsEye() and _mmb_looking:
			rig.Look(event.relative.x, event.relative.y)
		elif rig.IsEye() and _rmb_down:
			_rmb_drag_dist += event.relative.length()
			if not _rmb_dragging and _rmb_drag_dist >= 4.0:
				_rmb_dragging = true
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			if _rmb_dragging:
				rig.Look(event.relative.x, event.relative.y)
		elif _dismantle_dragging and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_continue_dismantle_drag(event.position)
		elif _belt_drag_last != INVALID_CELL and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_continue_belt_drag(event.position)
		elif not rig.IsEye() and _drag_from != INVALID_CELL and not _drag_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			if event.position.distance_to(_drag_press_pos) >= DRAG_THRESHOLD_PX:
				_drag_active = true
		return
	if event is InputEventMouseButton:
		var aim_pos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_primary_press(aim_pos)
			else:
				_on_primary_release(aim_pos)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if rig.IsEye() and not hud.IsIntroVisible() and not hud.IsModalOpen():
				if event.pressed:
					_mmb_looking = true
					_rmb_press_pos = event.position
					Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				else:
					_end_rmb_look()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and event.shift_pressed and not hud.IsIntroVisible() and not hud.IsModalOpen():
				var qp := _pick_3d(aim_pos)
				if not _try_dismantle_at(qp["cell"], int(qp["layer"]), false):
					hud.ShowToast("鼠标下没有可拆除的造物")
				return
			if rig.IsEye():
				if event.pressed:
					_rmb_down = true
					_rmb_dragging = false
					_rmb_drag_dist = 0.0
					_rmb_press_pos = event.position
				else:
					var was_drag := _rmb_dragging or _rmb_drag_dist >= 4.0
					_end_rmb_look()
					if not was_drag:
						_secondary_click()
			elif event.pressed:
				_secondary_click()
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					if rig.IsEye():
						rig.StepEyeZoom(-1)
					else:
						rig.Zoom(-1)
				MOUSE_BUTTON_WHEEL_DOWN:
					if rig.IsEye():
						rig.StepEyeZoom(1)
					else:
						rig.Zoom(1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1, KEY_QUOTELEFT:
				_toggle_debug()
				return
			KEY_ENTER, KEY_KP_ENTER:
				if hud.IsOverlayOpen() and hud.TriggerOverlayPrimary():
					return
			KEY_J:
				_end_rmb_look()
				hud.ToggleCodex()
			KEY_TAB, KEY_V, KEY_G:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_toggle_eye()
			KEY_P:
				if not hud.IsModalOpen():
					_toggle_pause()
			KEY_SPACE:
				# 自由视角下 Space 为垂直升空键（Ctrl 为下降、Shift 加速）；上帝俯视下空格照常暂停
				if not rig.IsEye() and not hud.IsModalOpen():
					_toggle_pause()
			KEY_X:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_set_dismantle_mode(not _dismantle_mode)
			KEY_C:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_toggle_speed()
			KEY_F:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					if sim.incremental:
						_on_summon_boss()
					else:
						_skip_prep()
			KEY_K:
				if sim.incremental and not hud.IsIntroVisible() and not hud.IsModalOpen():
					hud.ToggleUpgradePanel()
			KEY_R:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					if _drag_from != INVALID_CELL:
						sim.RotateEntity(_drag_from, 1, _drag_from_layer)
						sfx.Play("rotate", -9.0)
					elif pending_kind != "":
						pending_facing = posmod(pending_facing + 1, 4)
						_manual_facing_cell = hover_cell
						sfx.Play("rotate", -9.0)
					elif _selected_cell.x >= 0:
						_rotate_selected()
					elif hover_cell.x >= 0 and not sim.CellEntity(hover_cell, hover_layer).is_empty():
						var rr := sim.RotateEntity(hover_cell, 1, hover_layer)
						if bool(rr.get("ok", false)):
							hud.ShowToast("已旋转朝向")
					else:
						pending_facing = posmod(pending_facing + 1, 4)
			KEY_BRACKETLEFT, KEY_PAGEDOWN:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_step_layer(-1)
			KEY_BRACKETRIGHT, KEY_PAGEUP:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_step_layer(1)
			KEY_Z:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					_toggle_layer_slice()
			KEY_ESCAPE:
				if _rmb_dragging or _mmb_looking:
					_end_rmb_look()
					return
				if hud.CloseTopModal():
					return
				if hud.IsIntroVisible():
					hud.HandleIntroEscape()
					return
				if hud.IsOverlayOpen():
					hud.ToggleMenu()
					return
				if rig.IsPlan():
					_exit_plan()
				elif _dismantle_mode or pending_kind != "" or sim.held_crystal >= 0 or _selected_cell.x >= 0 or _drag_from != INVALID_CELL:
					_cancel()
				elif rig.IsEye():
					_exit_eye()
				elif not hud.IsIntroVisible():
					hud.ToggleMenu()
			KEY_DELETE, KEY_BACKSPACE:
				if not hud.IsIntroVisible() and not hud.IsModalOpen():
					if _selected_cell.x >= 0:
						_remove_selected()
					elif hover_cell.x >= 0 and _try_dismantle_at(hover_cell, hover_layer, false):
						pass
					else:
						hud.ShowToast("将鼠标悬停（或选中）造物后按 Del，或按 X 开启连续拆除模式")
			KEY_H:
				_end_rmb_look()
				hud.ToggleHelp()
			KEY_Q:
				if not rig.IsEye() and not rig.IsPlan() and not hud.IsModalOpen():
					rig.Rotate(-1)
			KEY_E:
				if not rig.IsEye() and not rig.IsPlan() and not hud.IsModalOpen():
					rig.Rotate(1)
			KEY_HOME:
				if rig.IsEye():
					_enter_eye_smart(false)
				else:
					if rig.IsPlan():
						_exit_plan()
					rig.Reset()
			_:
				if not hud.IsIntroVisible() and not hud.IsModalOpen() and _hotkeys.has(event.keycode):
					var entry: Array = _hotkeys[event.keycode]
					var hk_kind := String(entry[0])
					var hk_id := String(entry[1])
					if not sim.economy.IsUnlocked(hk_id):
						hud.ShowToast("「%s」尚未解锁" % GameData.DisplayName(hk_id))
					elif pending_type == hk_id and pending_kind == hk_kind:
						_clear_build()
					else:
						_select_build(hk_kind, hk_id)


## 按下左键：两套视角使用各自顺手的搭建逻辑，支持拆除模式按住连拆与 Z 轴多层拾取。
func _on_primary_press(screen_pos: Vector2) -> void:
	if _dismantle_mode:
		_start_dismantle_drag(screen_pos)
		return
	if rig.IsEye():
		_on_eye_primary_press(screen_pos)
		return
	var pick := _pick_3d(screen_pos)
	var cell: Vector2i = pick["cell"]
	var layer: int = int(pick["layer"])
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		return
	if sim.held_crystal >= 0 or pending_kind != "":
		_click_at(cell, layer)
		if pending_kind == Sim.KIND_BELT:
			var bdef := GameData.Belt(pending_type)
			if int(bdef.get("vertical", 0)) == 0:
				_belt_drag_last = cell
				_belt_drag_layer = layer
				_belt_drag_combo = 1
		return
	var entry := sim.CellEntity(cell, layer)
	if entry.is_empty():
		if layer >= 1 and sim.DeckAt(cell, layer) != null:
			_select_cell(cell, layer)
			return
		_clear_selection()
		return
	var kind := String(entry.get("kind", ""))
	if kind == Sim.KIND_CRYSTAL:
		if bool(sim.PickCrystal(cell, layer).get("ok", false)):
			_crystal_drag_from = cell
			_crystal_drag_layer = layer
			return
		_click_at(cell, layer)
		return
	if kind == Sim.KIND_GHOST or kind == Sim.KIND_MECH or kind == Sim.KIND_BELT or kind == Sim.KIND_SWAPPER:
		_drag_from = cell
		_drag_from_layer = layer
		_drag_press_pos = screen_pos
		_drag_active = false
	else:
		_click_at(cell, layer)


## 自由指针漫游视角左键交互：所指即所选、近距吸附搭建、支持传送带连铺与鬼晶拖拽入槽。
func _on_eye_primary_press(screen_pos: Vector2) -> void:
	if pending_kind != "":
		var build_pick := _resolve_eye_build_pick(screen_pos)
		var build_cell: Vector2i = build_pick["cell"]
		var build_layer: int = int(build_pick["layer"])
		if build_cell == INVALID_CELL or not sim.grid.InField(build_cell):
			return
		if build_cell != _manual_facing_cell:
			_apply_smart_facing(pending_kind, pending_type, build_cell, build_layer)
		_click_at(build_cell, build_layer)
		if pending_kind == Sim.KIND_BELT:
			var bdef := GameData.Belt(pending_type)
			if int(bdef.get("vertical", 0)) == 0:
				_belt_drag_last = build_cell
				_belt_drag_layer = build_layer
				_belt_drag_combo = 1
		return
	var pick := _pick_3d(screen_pos)
	var cell: Vector2i = pick["cell"]
	var layer: int = int(pick["layer"])
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		if sim.held_crystal < 0:
			_clear_selection()
		return
	if sim.held_crystal >= 0:
		_click_at(cell, layer)
		return
	var entry := sim.CellEntity(cell, layer)
	if entry.is_empty():
		if layer >= 1 and sim.DeckAt(cell, layer) != null:
			_select_cell(cell, layer)
			return
		_clear_selection()
		return
	var kind := String(entry.get("kind", ""))
	if kind == Sim.KIND_CRYSTAL:
		if bool(sim.PickCrystal(cell, layer).get("ok", false)):
			_crystal_drag_from = cell
			_crystal_drag_layer = layer
			return
		_report(sim.PickCrystal(cell, layer), "拿不起来")
		return
	_select_cell(cell, layer)


## 松开左键：结束拆除连拆 / 拖带 / 拖晶 / 挪位；未达到拖动阈值一律视为点击切换选中。
func _on_primary_release(screen_pos: Vector2) -> void:
	if _dismantle_dragging:
		_finish_dismantle_drag()
		return
	if _belt_drag_last != INVALID_CELL:
		_belt_drag_last = INVALID_CELL
		_belt_drag_combo = 0
		return
	if _crystal_drag_from != INVALID_CELL:
		var from_c := _crystal_drag_from
		var from_cl := _crystal_drag_layer
		_crystal_drag_from = INVALID_CELL
		var pick_c := _pick_3d(screen_pos)
		var target_c: Vector2i = pick_c["cell"]
		var target_cl: int = int(pick_c["layer"])
		if target_c == INVALID_CELL or (target_c == from_c and target_cl == from_cl):
			return
		if _place_held(target_c, target_cl):
			return
		return
	if _drag_from == INVALID_CELL:
		return
	var from := _drag_from
	var from_l := _drag_from_layer
	var was_drag := _drag_active or screen_pos.distance_to(_drag_press_pos) >= DRAG_THRESHOLD_PX
	_drag_from = INVALID_CELL
	_drag_active = false
	world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	var pick_d := _pick_3d(screen_pos, from_l)
	var cell: Vector2i = pick_d["cell"]
	var dst_l: int = from_l
	if not was_drag or cell == INVALID_CELL or (cell == from and dst_l == from_l):
		_click_at(from, from_l)
		return
	var result := sim.MoveEntity(from, cell, from_l, dst_l)
	if not bool(result.get("ok", false)):
		hud.ShowToast(_reason(String(result.get("reason", ""))))
	else:
		hud.ShowToast("挪好了")


func _click_at(cell: Vector2i, layer: int = 0) -> void:
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		return

	if sim.held_crystal >= 0:
		var entry := sim.CellEntity(cell, layer)
		var kind_held := String(entry.get("kind", ""))
		if entry.is_empty() or kind_held == Sim.KIND_BELT:
			var dr := sim.DropHeld(cell, layer)
			if bool(dr.get("ok", false)):
				sfx.Play("drop", -9.0)
				if kind_held == Sim.KIND_BELT:
					var binfo := sim.BeltLoopInfo(int(entry.get("id", -1)))
					if bool(binfo.get("closed", false)) and int(binfo.get("mech_count", 0)) > 0:
						world.PlayLoopClosedFx(binfo["ids"], int(binfo["layer"]))
						sfx.Play("loop_closed", -6.0, 1.08)
						hud.ShowToast("✦ 鬼晶入轨！永动闭环全速运转")
			else:
				_report(dr, "这里放不下")
		elif kind_held == Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(int(entry.get("id", -1)))
			if m != null and m.crystal_id >= 0:
				var sr := sim.SwapHeld(cell, layer)
				if bool(sr.get("ok", false)):
					hud.ShowToast("换晶完成 · 旧晶已拿到手上")
				else:
					_report(sr, "换不进去")
			else:
				_report(sim.InsertHeld(cell, layer), "插不进去")
		else:
			hud.ShowToast("鬼晶只能放在空地、传送带或机关插槽")
		return

	if pending_kind != "":
		var build_layer := _effective_build_layer() if pending_kind == Sim.KIND_DECK else layer
		var auto_deck := _needs_auto_deck(pending_kind, pending_type, cell, build_layer)
		if auto_deck:
			var dr_dk := sim.Build(Sim.KIND_DECK, "gantry", cell, 0, build_layer)
			if not bool(dr_dk.get("ok", false)):
				hud.ShowToast(_reason(String(dr_dk.get("reason", ""))))
				return
		var result := sim.Build(pending_kind, pending_type, cell, pending_facing, build_layer)
		if bool(result.get("ok", false)):
			var built_l := int(result.get("layer", build_layer))
			if pending_kind == Sim.KIND_BELT:
				var built_id := int(result.get("id", -1))
				if not _check_belt_loop_celebration(built_id) and auto_deck:
					hud.ShowToast("L%d 自动垫架铺带" % built_l)
			elif pending_kind == Sim.KIND_DECK:
				hud.ShowToast("L%d 龙门机架就位" % built_l)
			elif auto_deck:
				hud.ShowToast("L%d 自动垫架 · %s" % [built_l, GameData.DisplayName(pending_type)])
			if pending_kind == Sim.KIND_GHOST and _codex != null:
				_codex.ObserveGhost(pending_type)
		else:
			if auto_deck:
				sim.RemoveDeckAt(cell, build_layer, 1.0)
			hud.ShowToast(_reason(String(result.get("reason", ""))))
		return

	var entry2 := sim.CellEntity(cell, layer)
	if entry2.is_empty():
		if layer >= 1 and sim.DeckAt(cell, layer) != null:
			_select_cell(cell, layer)
			return
		_clear_selection()
		return
	if String(entry2.get("kind", "")) == Sim.KIND_CRYSTAL:
		_report(sim.PickCrystal(cell, layer), "拿不起来")
		return
	_select_cell(cell, layer)


## 选中某个格子（含楼层）上的实体或空机架：世界里打选中环，HUD 显示数值与拆除/取出。
func _select_cell(cell: Vector2i, layer: int = 0) -> void:
	var entry := sim.CellEntity(cell, layer)
	var dk := sim.DeckAt(cell, layer) if layer >= 1 else null
	if entry.is_empty() and dk == null:
		_clear_selection()
		return
	_selected_cell = cell
	_selected_layer = layer
	world.SetSelection(cell, layer)
	if not entry.is_empty() and String(entry.get("kind", "")) == Sim.KIND_GHOST and _codex != null:
		var g: SimGhost = sim.ghosts.get(int(entry.get("id", -1)))
		if g != null:
			_codex.ObserveGhost(g.type_id)
	hud.ShowInspector(cell, layer)


func _clear_selection() -> void:
	_selected_cell = INVALID_CELL
	_selected_layer = 0
	world.ClearSelection()
	hud.HideInspector()


## 开关独立拆除模式（X 键或顶栏按钮）：进入后左键点拆、按住扫过连拆，悬停显红框与返还额。
func _set_dismantle_mode(on: bool, show_toast: bool = true) -> void:
	var changed := _dismantle_mode != on
	_dismantle_mode = on
	_dismantle_dragging = false
	_dismantle_last_key = Vector3i(-999, -999, -1)
	if on:
		_clear_build()
		_clear_selection()
	hud.SetDismantleMode(on)
	if changed and show_toast:
		sfx.Play("ui_click", -8.0)
		if on:
			hud.ShowToast("拆除模式已开启 · 左键点拆 / 按住扫过连拆（X 或右键退出）")
		else:
			hud.ShowToast("已退出拆除模式")


func _start_dismantle_drag(screen_pos: Vector2) -> void:
	_dismantle_dragging = true
	_dismantle_drag_count = 0
	_dismantle_drag_refund = 0
	_dismantle_last_key = Vector3i(-999, -999, -1)
	var pick := _pick_3d(screen_pos)
	_try_dismantle_at(pick["cell"], int(pick["layer"]), true)


func _continue_dismantle_drag(screen_pos: Vector2) -> void:
	if not _dismantle_mode or not _dismantle_dragging:
		return
	var pick := _pick_3d(screen_pos)
	var cell: Vector2i = pick["cell"]
	var layer: int = int(pick["layer"])
	var key := Vector3i(cell.x, cell.y, layer)
	if key == _dismantle_last_key:
		return
	_try_dismantle_at(cell, layer, true)


func _finish_dismantle_drag() -> void:
	_dismantle_dragging = false
	_dismantle_last_key = Vector3i(-999, -999, -1)
	if _dismantle_drag_count >= 2:
		hud.ShowToast("批量拆除 %d 项 · 共返还 +%d 预算" % [_dismantle_drag_count, _dismantle_drag_refund])
	_dismantle_drag_count = 0
	_dismantle_drag_refund = 0


## 计算拆除模式悬停预演（判断可拆性、返还预算与提示文案，绝不改动 Sim 状态）。
func _dismantle_preview(cell: Vector2i, layer: int) -> Dictionary:
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		return {"has_target": false}
	var entry := sim.CellEntity(cell, layer)
	if not entry.is_empty():
		var kind := String(entry.get("kind", ""))
		var id := int(entry.get("id", -1))
		var ename := _entity_name(kind, id)
		var cost := _entity_cost(kind, id)
		var refund := int(floor(float(cost) * sim.EffectiveSalvageRatio() + 0.0001))
		if kind == Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(id)
			if c != null and c.charge > 0.0001:
				return {
					"has_target": true, "ok": false, "name": ename, "refund": 0, "cost": cost,
					"label": "有电鬼晶 · 先拿起或用完",
					"probe": "拆除受阻 · 有电鬼晶不能直接拆（退回常规模式左键拿起或插槽用掉）",
				}
		return {
			"has_target": true, "ok": true, "name": ename, "refund": refund, "cost": cost,
			"label": "✕ 拆除「%s」 +%d" % [ename, refund],
			"probe": "拆除模式 · 点击拆除「%s」返还 +%d/%d（按住左键可扫过连拆）" % [ename, refund, cost],
		}
	var deck_l := layer
	var dk := sim.DeckAt(cell, deck_l) if deck_l >= 1 else null
	if dk == null and active_layer >= 1:
		deck_l = active_layer
		dk = sim.DeckAt(cell, deck_l)
	if dk != null:
		var blocked := sim.HasEntityAt(cell, deck_l) or (deck_l + 1 < sim.grid.max_layers and sim.DeckAt(cell, deck_l + 1) != null)
		var dref := int(floor(float(dk.cost) * sim.EffectiveSalvageRatio() + 0.0001))
		if blocked:
			return {
				"has_target": true, "ok": false, "name": "L%d 龙门机架" % deck_l, "refund": 0, "cost": dk.cost,
				"label": "先拆上方造物",
				"probe": "拆除受阻 · L%d 龙门机架上方仍有造物，请先拆顶层" % deck_l,
			}
		return {
			"has_target": true, "ok": true, "name": "L%d 龙门机架" % deck_l, "refund": dref, "cost": dk.cost,
			"label": "✕ 拆除「L%d 机架」 +%d" % [deck_l, dref],
			"probe": "拆除模式 · 点击拆除「L%d 龙门机架」返还 +%d/%d" % [deck_l, dref, dk.cost],
		}
	return {"has_target": false}


## 在指定格（含楼层）尝试拆除实体或空龙门机架；支持单拆与扫过连拆。
func _try_dismantle_at(cell: Vector2i, layer: int, from_sweep: bool = false) -> bool:
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		return false
	_dismantle_last_key = Vector3i(cell.x, cell.y, layer)
	var entry := sim.CellEntity(cell, layer)
	if not entry.is_empty():
		var kind := String(entry.get("kind", ""))
		var id := int(entry.get("id", -1))
		var ename := _entity_name(kind, id)
		var cost := _entity_cost(kind, id)
		var res := sim.RemoveAt(cell, false, layer)
		if bool(res.get("ok", false)):
			var refund := int(res.get("refund", 0))
			if from_sweep:
				_dismantle_drag_count += 1
				_dismantle_drag_refund += refund
			if not from_sweep or _dismantle_drag_count == 1:
				hud.ShowToast("拆了「%s」· 返还 +%d / %d" % [ename, refund, cost])
			if _selected_cell == cell and _selected_layer == layer:
				_clear_selection()
			return true
		hud.ShowToast(_reason(String(res.get("reason", ""))))
		return false
	var deck_l := layer
	var dk := sim.DeckAt(cell, deck_l) if deck_l >= 1 else null
	if dk == null and active_layer >= 1:
		deck_l = active_layer
		dk = sim.DeckAt(cell, deck_l)
	if dk != null:
		var dr := sim.RemoveDeckAt(cell, deck_l)
		if bool(dr.get("ok", false)):
			var dref := int(dr.get("refund", 0))
			if from_sweep:
				_dismantle_drag_count += 1
				_dismantle_drag_refund += dref
			if not from_sweep or _dismantle_drag_count == 1:
				hud.ShowToast("拆了「L%d 龙门机架」· 返还 +%d / %d" % [deck_l, dref, dk.cost])
			if _selected_cell == cell and _selected_layer == deck_l:
				_clear_selection()
			return true
		hud.ShowToast(_reason(String(dr.get("reason", ""))))
		return false
	return false


## 拆除选中的东西（返还 70%，30% 记拆解损耗）。支持拆除上层实体或空龙门机架。
func _remove_selected() -> void:
	if _selected_cell.x < 0:
		hud.ShowToast("先左键选中一样东西，再按 Delete")
		return
	var entry := sim.CellEntity(_selected_cell, _selected_layer)
	if entry.is_empty():
		var dk := sim.DeckAt(_selected_cell, _selected_layer) if _selected_layer >= 1 else null
		if dk == null:
			_clear_selection()
			return
		var dr := sim.RemoveDeckAt(_selected_cell, _selected_layer)
		if bool(dr.get("ok", false)):
			hud.ShowToast("拆了「L%d 龙门机架」· 返还 %d / %d" % [_selected_layer, int(dr.get("refund", 0)), dk.cost])
			_clear_selection()
		else:
			hud.ShowToast(_reason(String(dr.get("reason", ""))))
		return
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))
	var name := _entity_name(kind, id)
	var cost := _entity_cost(kind, id)
	var result := sim.RemoveAt(_selected_cell, false, _selected_layer)
	if bool(result.get("ok", false)):
		var refund := int(result.get("refund", 0))
		hud.ShowToast("拆了「%s」· 返还 %d / %d" % [name, refund, cost])
		_clear_selection()
	else:
		hud.ShowToast(_reason(String(result.get("reason", ""))))


func _entity_name(kind: String, id: int) -> String:
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(id)
			return String(g.def.get("name", "鬼")) if g != null else "鬼"
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(id)
			return String(m.def.get("name", "机关")) if m != null else "机关"
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(id)
			return String(c.def.get("name", "鬼晶")) if c != null else "鬼晶"
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(id)
			return String(b.def.get("name", "传送带")) if b != null else "传送带"
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(id)
			return String(s.def.get("name", "装卸装置")) if s != null else "装卸装置"
		Sim.KIND_DECK:
			var dk: SimDeck = sim.decks.get(id)
			return String(dk.def.get("name", "龙门机架")) if dk != null else "龙门机架"
	return "东西"


func _entity_cost(kind: String, id: int) -> int:
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(id)
			return g.cost if g != null else 0
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(id)
			return m.cost if m != null else 0
		Sim.KIND_CRYSTAL:
			var c: SimCrystal = sim.crystals.get(id)
			return c.cost if c != null else 0
		Sim.KIND_BELT:
			var b: SimBelt = sim.belts.get(id)
			return b.cost if b != null else 0
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(id)
			return s.cost if s != null else 0
		Sim.KIND_DECK:
			var dk: SimDeck = sim.decks.get(id)
			return dk.cost if dk != null else 0
	return 0


func _on_hud_remove(cell: Vector2i) -> void:
	_selected_cell = cell
	_remove_selected()


func _on_hud_eject(cell: Vector2i) -> void:
	var r := sim.EjectCrystal(cell, _selected_layer)
	if bool(r.get("ok", false)):
		hud.ShowToast("取出了插槽里的鬼晶")
	else:
		hud.ShowToast("这个槽是空的")
	if _selected_cell == cell:
		hud.ShowInspector(cell, _selected_layer)


func _on_hud_belt_pick(cell: Vector2i) -> void:
	var r := sim.PickCrystal(cell, _selected_layer)
	if bool(r.get("ok", false)):
		hud.ShowToast("拿起了带面上的鬼晶")
	else:
		hud.ShowToast("带面上没有鬼晶")
	if _selected_cell == cell:
		hud.ShowInspector(cell, _selected_layer)


func _on_structure_changed(_kind: String, _id: int, _cell: Vector2i) -> void:
	if _selected_cell.x < 0:
		return
	if sim.CellEntity(_selected_cell, _selected_layer).is_empty() and (_selected_layer < 1 or sim.DeckAt(_selected_cell, _selected_layer) == null):
		_clear_selection()
	else:
		world.SetSelection(_selected_cell, _selected_layer)
		hud.ShowInspector(_selected_cell, _selected_layer)


func _on_structure_changed_removed(_kind: String, _id: int) -> void:
	if _selected_cell.x >= 0 and sim.CellEntity(_selected_cell, _selected_layer).is_empty() and (_selected_layer < 1 or sim.DeckAt(_selected_cell, _selected_layer) == null):
		_clear_selection()


func _on_structure_moved(_kind: String, _id: int, from_cell: Vector2i, to_cell: Vector2i) -> void:
	if _selected_cell == from_cell:
		_selected_cell = to_cell
		_selected_layer = active_layer
		world.SetSelection(to_cell, _selected_layer)
		hud.ShowInspector(to_cell, _selected_layer)


func _on_structure_rotated(_kind: String, _id: int, cell: Vector2i, _facing: int) -> void:
	if _selected_cell == cell:
		hud.ShowInspector(cell, _selected_layer)


## 选中状态下原地免费旋转（鬼 / 机关 / 带子 / 装卸臂）。
func _rotate_selected() -> void:
	if _selected_cell.x < 0:
		return
	var r := sim.RotateEntity(_selected_cell, 1, _selected_layer)
	if bool(r.get("ok", false)):
		var re := sim.CellEntity(_selected_cell, _selected_layer)
		if String(re.get("kind", "")) == Sim.KIND_BELT:
			if not _check_belt_loop_celebration(int(re.get("id", -1))):
				hud.ShowToast("已转向")
		else:
			hud.ShowToast("已转向")
	else:
		hud.ShowToast(_reason(String(r.get("reason", ""))))


func _on_hud_rotate(cell: Vector2i) -> void:
	_selected_cell = cell
	_rotate_selected()


## 传送带闭环接通正反馈：若该传送带刚接通一条闭合环路，立即播金青谐振流光、和弦音效与清晰提示！
func _check_belt_loop_celebration(belt_id: int) -> bool:
	if belt_id < 0 or sim == null:
		return false
	var info := sim.BeltLoopInfo(belt_id)
	if not bool(info.get("closed", false)):
		return false
	if world != null:
		world.PlayLoopClosedFx(info["ids"], int(info["layer"]))
	if sfx != null:
		sfx.Play("loop_closed", -4.0)
	if _shake_enabled and rig != null:
		rig.AddShake(0.06)
	var mechs := int(info.get("mech_count", 0))
	var crystals := int(info.get("crystal_count", 0))
	if mechs > 0 and crystals > 0:
		hud.ShowToast("✦ 永动闭环已接通！自动换晶运转中")
	elif mechs > 0:
		hud.ShowToast("✦ 闭环已接通！丢 1 颗备用鬼晶上带即永动")
	else:
		hud.ShowToast("✦ 传送带闭环已接通！贴紧机关即自动供能")
	return true


## 按住左键一笔流畅拖铺传送带：
##   - 支持快速滑动多格正交自动补全（绕开障碍绝不断带）；
##   - 自动把上一格转向拖入的新格，音调逐格攀升；
##   - 拖回已有传送带自动接驳收口，瞬间触发闭环接通庆典！
func _continue_belt_drag(screen_pos: Vector2) -> void:
	if pending_kind != Sim.KIND_BELT or _belt_drag_last == INVALID_CELL:
		return
	var pick := _pick_3d(screen_pos, _belt_drag_layer)
	var target: Vector2i = pick["cell"]
	if target == INVALID_CELL or target == _belt_drag_last or not sim.grid.InField(target):
		return
	for _step in 4:
		var delta := target - _belt_drag_last
		if delta == Vector2i.ZERO:
			break
		# 选出下一个相邻正交格（优先跨度大的轴，遇阻自动改走另一条拐角边）
		var candidates: Array[Vector2i] = []
		if absi(delta.x) >= absi(delta.y):
			if delta.x != 0:
				candidates.append(Vector2i(signi(delta.x), 0))
			if delta.y != 0:
				candidates.append(Vector2i(0, signi(delta.y)))
		else:
			if delta.y != 0:
				candidates.append(Vector2i(0, signi(delta.y)))
			if delta.x != 0:
				candidates.append(Vector2i(signi(delta.x), 0))
		var stepped := false
		for step_d in candidates:
			var next_c := _belt_drag_last + step_d
			if not sim.grid.InField(next_c):
				continue
			var f := _delta_to_facing(step_d)
			var ne := sim.CellEntity(next_c, _belt_drag_layer)
			var nkind := String(ne.get("kind", ""))
			# 若拖回已有的水平传送带：把上一格转向接驳进去，一键收口闭环！
			if nkind == Sim.KIND_BELT:
				var nb: SimBelt = sim.belts.get(int(ne.get("id", -1)))
				if nb != null and not nb.IsElevator():
					var prev_e2 := sim.CellEntity(_belt_drag_last, _belt_drag_layer)
					if String(prev_e2.get("kind", "")) == Sim.KIND_BELT:
						var pb2: SimBelt = sim.belts.get(int(prev_e2.get("id", -1)))
						if pb2 != null and pb2.facing != f:
							sim.RotateEntity(_belt_drag_last, posmod(f - pb2.facing, 4), _belt_drag_layer)
							pending_facing = f
							if _check_belt_loop_celebration(pb2.id):
								_belt_drag_last = INVALID_CELL
								_belt_drag_combo = 0
								return
					_belt_drag_last = next_c
					stepped = true
					break
				continue
			if not ne.is_empty():
				continue
			# 先把上一格转向当前前进方向，再在新格建带子
			pending_facing = f
			var prev_e := sim.CellEntity(_belt_drag_last, _belt_drag_layer)
			if String(prev_e.get("kind", "")) == Sim.KIND_BELT:
				var pb: SimBelt = sim.belts.get(int(prev_e.get("id", -1)))
				if pb != null and pb.facing != f:
					sim.RotateEntity(_belt_drag_last, posmod(f - pb.facing, 4), _belt_drag_layer)
			var br := sim.Build(pending_kind, pending_type, next_c, f, _belt_drag_layer)
			if bool(br.get("ok", false)):
				_belt_drag_last = next_c
				_belt_drag_combo += 1
				if sfx != null:
					sfx.Play("belt_place", -6.0, 0.88 + float(mini(_belt_drag_combo, 10)) * 0.065)
				var new_bid := int(br.get("id", -1))
				if _check_belt_loop_celebration(new_bid):
					_belt_drag_last = INVALID_CELL
					_belt_drag_combo = 0
					return
				stepped = true
				break
		if not stepped:
			break


func _delta_to_facing(delta: Vector2i) -> int:
	if delta.x > 0:
		return 0
	if delta.y > 0:
		return 1
	if delta.x < 0:
		return 2
	return 3


## 把手里那颗晶放到 (cell, layer)：空地/带子 → 放下，空槽机关 → 插槽，满槽机关 → 一键互换。
func _place_held(cell: Vector2i, layer: int = 0) -> bool:
	if cell == INVALID_CELL:
		return false
	var entry := sim.CellEntity(cell, layer)
	var k := String(entry.get("kind", ""))
	var r: Dictionary
	if entry.is_empty() or k == Sim.KIND_BELT:
		r = sim.DropHeld(cell, layer)
		if bool(r.get("ok", false)):
			sfx.Play("drop", -9.0)
			if k == Sim.KIND_BELT:
				var binfo2 := sim.BeltLoopInfo(int(entry.get("id", -1)))
				if bool(binfo2.get("closed", false)) and int(binfo2.get("mech_count", 0)) > 0:
					world.PlayLoopClosedFx(binfo2["ids"], int(binfo2["layer"]))
					sfx.Play("loop_closed", -6.0, 1.08)
					hud.ShowToast("✦ 鬼晶入轨！永动闭环全速运转")
	elif k == Sim.KIND_MECH:
		var m: SimMechanism = sim.mechanisms.get(int(entry.get("id", -1)))
		if m != null and m.crystal_id >= 0:
			r = sim.SwapHeld(cell, layer)
			if bool(r.get("ok", false)):
				hud.ShowToast("换晶完成 · 旧晶已拿到手上")
		else:
			r = sim.InsertHeld(cell, layer)
	else:
		hud.ShowToast("鬼晶只能放在空地、传送带或机关插槽")
		return false
	if bool(r.get("ok", false)):
		return true
	hud.ShowToast(_reason(String(r.get("reason", ""))))
	return false


## 右键：优先退出拆除模式 / 取消建造 / 放下手晶；空手态则从机关或带面快速取晶。
func _secondary_click() -> void:
	if _dismantle_mode:
		_set_dismantle_mode(false)
		return
	if _drag_from != INVALID_CELL or _crystal_drag_from != INVALID_CELL:
		_drag_from = INVALID_CELL
		_crystal_drag_from = INVALID_CELL
		return
	if pending_kind != "" or sim.held_crystal >= 0:
		_cancel()
		return
	var entry := sim.CellEntity(hover_cell, hover_layer)
	var k := String(entry.get("kind", ""))
	if k == Sim.KIND_MECH:
		var r := sim.EjectCrystal(hover_cell, hover_layer)
		if bool(r.get("ok", false)):
			hud.ShowToast("取出晶体")
		else:
			hud.ShowToast(_reason(String(r.get("reason", ""))))
		return
	if k == Sim.KIND_BELT:
		if bool(sim.PickCrystal(hover_cell, hover_layer).get("ok", false)):
			hud.ShowToast("拿起带面晶")
			return
	_clear_selection()


func _cancel() -> void:
	if _dismantle_mode:
		_set_dismantle_mode(false)
		return
	if _crystal_drag_from != INVALID_CELL:
		_crystal_drag_from = INVALID_CELL
	if _drag_from != INVALID_CELL:
		_drag_from = INVALID_CELL
		return
	if pending_kind != "":
		_clear_build()
		return
	if sim.held_crystal >= 0:
		var r := sim.DropHeld(hover_cell, hover_layer)
		if not bool(r.get("ok", false)):
			hud.ShowToast("这里放不下，找个空格")
		return
	if _selected_cell.x >= 0:
		_clear_selection()


func _toggle_eye() -> void:
	if hud.IsIntroVisible():
		return
	if rig.IsEye():
		_exit_eye()
	else:
		_enter_eye_smart(true)


func _enter_eye() -> void:
	_enter_eye_smart(true)


func _enter_eye_smart(show_toast: bool = true) -> void:
	if rig.IsPlan():
		hud.SetPlanMode(false)
	var focus_info := _best_eye_target_3d()
	var focus_pt: Vector2 = focus_info["pos"]
	var focus_y: float = float(focus_info["y"])
	if focus_pt.is_finite():
		rig.FocusEyeOn(focus_pt, 4.2, maxf(1.55, focus_y + 1.0), focus_y + 0.55)
	else:
		rig.ToggleMode()
	hud.SetEyeMode(true)
	if show_toast:
		hud.ShowToast("自由视角 · WASD 移 · Space/Ctrl 升降 · Shift 加速 · 右/中键环视 · Tab 回俯视")


func _best_eye_target_3d() -> Dictionary:
	if _selected_cell.x >= 0 and sim.grid.InField(_selected_cell):
		return {"pos": sim.grid.CellToWorld(_selected_cell), "y": sim.grid.LayerY(_selected_layer)}
	var featured: Array = sim.level.get("featured_ghosts", [])
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if featured.has(g.type_id) and (_codex == null or not _codex.IsGhostDiscovered(g.type_id)):
			return {"pos": g.base, "y": sim.grid.LayerY(g.layer)}
	for gid in sim.ghosts:
		var g2: SimGhost = sim.ghosts[gid]
		if featured.has(g2.type_id):
			return {"pos": g2.base, "y": sim.grid.LayerY(g2.layer)}
	for gid in sim.ghosts:
		var g3: SimGhost = sim.ghosts[gid]
		return {"pos": g3.base, "y": sim.grid.LayerY(g3.layer)}
	return {"pos": Vector2.ZERO, "y": 0.0}


func _best_eye_target() -> Vector2:
	return _best_eye_target_3d()["pos"]


func _end_rmb_look() -> void:
	var was_captured := _rmb_dragging or _mmb_looking
	_rmb_down = false
	_rmb_dragging = false
	_rmb_drag_dist = 0.0
	_mmb_looking = false
	if was_captured:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if DisplayServer.get_name() != "headless":
			Input.warp_mouse(_rmb_press_pos)


func _exit_eye() -> void:
	_end_rmb_look()
	if not rig.IsEye():
		return
	rig.ExitEye()
	hud.SetEyeMode(false)
	world.SetObserveCell(INVALID_CELL)
	hud.ShowToast("俯视布局视角 · 拖拽连铺/挪位 · Q/E 旋转 · Tab 切自由视角")


## 平视全景：一屏看全整张地图，主角用 WASD 自由走；建造与拆除仍然可用。
func _toggle_plan() -> void:
	if hud.IsIntroVisible():
		return
	if rig.IsPlan():
		_exit_plan()
	else:
		_enter_plan()


func _enter_plan() -> void:
	_clear_selection()
	if rig.IsEye():
		# 不要先 ExitEye：EnterPlan 需要看到 EYE 状态才能把主角种在当前幽灵位置。
		hud.SetEyeMode(false)
	rig.EnterPlan()
	hud.SetPlanMode(true)
	world.SetAvatar(rig.plan_pos, true, rig.plan_facing)
	hud.ShowToast("平视全景 · WASD 走位 · 可走出领地 · G/Esc 返回")


func _exit_plan() -> void:
	if not rig.IsPlan():
		return
	rig.ExitPlan()
	hud.SetPlanMode(false)
	world.SetAvatar(Vector3.ZERO, false)
	hud.ShowToast("回到上帝视角")


func _select_build(kind: String, type_id: String) -> void:
	if _dismantle_mode:
		_set_dismantle_mode(false, false)
	pending_kind = kind
	pending_type = type_id
	pending_facing = 0
	_manual_facing_cell = INVALID_CELL
	if hover_cell != INVALID_CELL:
		_apply_smart_facing(kind, type_id, hover_cell, _effective_build_layer())
	hud.SetSelected(type_id)


func _effective_build_layer() -> int:
	if pending_kind == Sim.KIND_DECK:
		return maxi(1, active_layer)
	return active_layer


func _highest_built_layer() -> int:
	var top_l := 0
	if sim == null:
		return 0
	for did in sim.decks:
		top_l = maxi(top_l, (sim.decks[did] as SimDeck).layer)
	for gid in sim.ghosts:
		top_l = maxi(top_l, (sim.ghosts[gid] as SimGhost).layer)
	for mid in sim.mechanisms:
		top_l = maxi(top_l, (sim.mechanisms[mid] as SimMechanism).layer)
	return top_l


func _set_active_layer(layer: int, show_toast: bool = true) -> void:
	if sim == null:
		return
	var prev_l := active_layer
	var next_l := clampi(layer, 0, maxi(0, sim.grid.max_layers - 1))
	active_layer = next_l
	var auto_sliced := false
	if sim.grid.max_layers > 1 and show_toast:
		var top_built := _highest_built_layer()
		if next_l < prev_l and top_built > next_l:
			layer_slice = true
			auto_sliced = true
		elif next_l >= top_built and top_built > 0 and layer_slice:
			layer_slice = false
	world.SetActiveLayer(active_layer, layer_slice)
	rig.SetFocusLayerHeight(sim.grid.LayerY(active_layer))
	hud.SetLayerState(active_layer, sim.grid.max_layers, layer_slice)
	if show_toast:
		if auto_sliced:
			hud.ShowToast("L%d · 底层视图" % active_layer)
		else:
			hud.ShowToast("L%d" % active_layer)


func _step_layer(delta: int) -> void:
	if sim == null or sim.grid.max_layers <= 1:
		return
	var next_l := clampi(active_layer + delta, 0, sim.grid.max_layers - 1)
	if next_l != active_layer:
		sfx.Play("ui_click", -8.0)
		_set_active_layer(next_l, true)


func _toggle_layer_slice() -> void:
	if sim == null or sim.grid.max_layers <= 1:
		return
	layer_slice = not layer_slice
	world.SetActiveLayer(active_layer, layer_slice)
	hud.SetLayerState(active_layer, sim.grid.max_layers, layer_slice)
	sfx.Play("ui_click", -8.0)
	var slice_msg := "全塔视图"
	if layer_slice:
		slice_msg = "仅看 L0 底层（已隐藏上层）" if active_layer == 0 else ("仅看 L0..L%d（已隐藏上层）" % active_layer)
	hud.ShowToast(slice_msg)


## 建造栏快捷键来自 Data/content.json，新增内容不需要改这里。
func _setup_hotkeys() -> void:
	_hotkeys.clear()
	for entry in GameData.Catalog():
		if not (entry is Dictionary):
			continue
		var hk := String(entry.get("hotkey", ""))
		if hk.is_empty():
			continue
		var key := hk.to_upper().unicode_at(0)
		if key <= 0:
			continue
		_hotkeys[key] = [String(entry.get("kind", "")), String(entry.get("id", ""))]


func _clear_build() -> void:
	pending_kind = ""
	pending_type = ""
	_manual_facing_cell = INVALID_CELL
	hud.SetSelected("")


func _toggle_pause() -> void:
	if sim.run_state != Sim.PLAYING:
		return
	if hud.IsIntroVisible():
		return
	sim.SetPaused(not sim.paused)


func _toggle_speed() -> void:
	_speed_mult = 2.0 if _speed_mult < 1.5 else 1.0
	hud.SetSpeedMult(_speed_mult)
	sfx.Play("ui_click", -8.0)
	hud.ShowToast("模拟速度：%.0f×" % _speed_mult)


func _skip_prep() -> void:
	var was_lab := sim.IsLabPrep()
	var r := sim.SkipPrep()
	if bool(r.get("ok", false)):
		sfx.Play("skip_prep", -6.0)
		hud.ShowToast("试机结束 · 正式开波守夜！" if was_lab else "提前开波！")


func _on_upgrade_requested(upgrade_id: String) -> void:
	var res := sim.BuyUpgrade(upgrade_id)
	if not bool(res.get("ok", false)):
		var reason := String(res.get("reason", ""))
		if reason == "max_level":
			hud.ShowToast("该项升级已满级")
		elif reason == "max_land":
			hud.ShowToast("厂区已扩至最大边界")
		elif reason == "no_budget":
			hud.ShowToast("魂币不足，先消灭魅赚取赏金")
		else:
			hud.ShowToast(_reason(reason))
		return
	if upgrade_id == "expand_land":
		rig.RebindLimits(sim.grid)
	elif upgrade_id == "expand_layers":
		_set_active_layer(active_layer, false)
		hud.SetLayerState(active_layer, sim.grid.max_layers, layer_slice)
		hud.ShowToast("建筑限高 → %d 层（按 ] 升层建塔）" % sim.grid.max_layers)
	sfx.Play("discover", -7.0)


func _on_summon_boss() -> void:
	if sim.boss_active_id >= 0:
		hud.ShowToast("第 %d 阶魅王正在交战中！" % sim.tier)
		return
	var res := sim.SummonTierBoss()
	if not bool(res.get("ok", false)):
		var need := maxi(0, sim.tier_goal - sim.tier_kills)
		hud.ShowToast("还需击杀 %d 只魅才可召唤第 %d 阶魅王" % [need, sim.tier])
		return
	sfx.Play("wave", -3.0)


func _on_layers_expanded(_new_max_layers: int) -> void:
	hud.SetLayerState(active_layer, sim.grid.max_layers, layer_slice)


func _on_tier_advanced(new_tier: int, _unlocked_ids: Array) -> void:
	_meta["inc_best_tier"] = maxi(int(_meta.get("inc_best_tier", 1)), new_tier)
	_save.SaveMeta(_meta)


func _toggle_prep_hold() -> void:
	if sim.waves.state != SimWaves.PREP or sim.run_state != Sim.PLAYING:
		return
	sim.SetPrepHold(not sim.prep_hold)
	sfx.Play("ui_click", -8.0)
	hud.ShowToast("已锁定准备倒计时（物理实时运转，安心调机）" if sim.prep_hold else "已恢复波次倒计时")


func _refill_lab_crystals() -> void:
	var r := sim.RefillLabCrystals()
	if bool(r.get("ok", false)):
		sfx.Play("pickup", -7.0)
		hud.ShowToast("试机鬼晶已补满，继续放心实验！")
	else:
		hud.ShowToast("仅第一波前的试机阶段可免费补电")


func _enter_endless() -> void:
	var r := sim.EnterEndless()
	if bool(r.get("ok", false)):
		hud.HideOverlay()
		sfx.Play("wave", -4.0)


func _return_to_title() -> void:
	if rig.IsPlan():
		_exit_plan()
	elif rig.IsEye():
		_exit_eye()
	_set_dismantle_mode(false, false)
	_clear_build()
	_clear_selection()
	sim.SetPaused(true)
	hud.HideOverlay()
	hud.SyncMeta(_meta)
	hud.ShowIntro()


# ---------------------------------------------------------------------------
# 悬停 / 拾取
# ---------------------------------------------------------------------------

func _update_hover() -> void:
	var pick := _resolve_eye_build_pick(get_viewport().get_mouse_position()) if (rig.IsEye() and pending_kind != "" and _dev_hover_cell == INVALID_CELL) else _pick_3d_mouse()
	var cell: Vector2i = pick["cell"]
	var layer: int = int(pick["layer"])
	var cell_changed := cell != hover_cell or layer != hover_layer
	if cell_changed:
		hover_cell = cell
		hover_layer = layer
		if pending_kind != "" and cell != _manual_facing_cell:
			_apply_smart_facing(pending_kind, pending_type, cell, _effective_build_layer() if pending_kind == Sim.KIND_DECK else layer)
	var valid := false
	var show_arrow := false
	var preview: Dictionary = {}
	var cursor_facing := pending_facing
	var cursor_layer := hover_layer
	if _drag_from != INVALID_CELL:
		var drag_pick := _pick_3d(get_viewport().get_mouse_position(), _drag_from_layer) if _dev_hover_cell == INVALID_CELL else {"cell": _dev_hover_cell, "layer": _drag_from_layer}
		cell = drag_pick["cell"]
		layer = _drag_from_layer
		hover_cell = cell
		hover_layer = layer
	if _drag_from != INVALID_CELL and (_drag_active or cell != _drag_from):
		cursor_layer = _drag_from_layer
		valid = _can_move_to(cell, _drag_from_layer)
		var drag_e := sim.CellEntity(_drag_from, _drag_from_layer)
		if not drag_e.is_empty():
			var dk := String(drag_e.get("kind", ""))
			var did := int(drag_e.get("id", -1))
			var dt_id := _entity_type_id(dk, did)
			var df := _entity_facing(dk, did)
			cursor_facing = df
			show_arrow = true
			preview = sim.PreviewPlacement(dk, dt_id, cell, df, _drag_from_layer)
		world.SetDragPreview(_drag_from, cell, valid, _drag_from_layer, _drag_from_layer)
	elif pending_kind != "":
		cursor_layer = _effective_build_layer() if pending_kind == Sim.KIND_DECK else hover_layer
		show_arrow = pending_kind != Sim.KIND_DECK
		valid = _can_place(cell, cursor_layer)
		preview = sim.PreviewPlacement(pending_kind, pending_type, cell, pending_facing, cursor_layer)
		if _needs_auto_deck(pending_kind, pending_type, cell, cursor_layer):
			preview["auto_deck"] = true
			var total_c := sim.CostOf(pending_kind, pending_type) + sim.CostOf(Sim.KIND_DECK, "gantry")
			var base_sum := String(preview.get("summary", ""))
			preview["summary"] = "自动垫 L%d 龙门架（总价 %d） · %s" % [cursor_layer, total_c, base_sum]
		world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	elif sim.held_crystal >= 0:
		valid = _can_drop(cell, hover_layer)
		world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	else:
		valid = _cell_valid_for_cursor(cell, hover_layer)
		world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	var dismantle_pv: Dictionary = {}
	if _dismantle_mode:
		dismantle_pv = _dismantle_preview(hover_cell, hover_layer)
		valid = false
		show_arrow = false
		world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
		world.SetCursor(hover_cell, 0, false, false, hover_layer)
		world.SetPlacementPreview({}, hover_cell, 0, false, hover_layer)
		if bool(dismantle_pv.get("has_target", false)):
			world.SetDismantleHover(hover_cell, hover_layer, bool(dismantle_pv.get("ok", false)), String(dismantle_pv.get("label", "")))
		else:
			world.SetObserveCell(INVALID_CELL, 0)
		hud.SetGazeTarget(INVALID_CELL, false, true, 0)
	else:
		world.SetCursor(hover_cell, cursor_facing, valid, show_arrow, cursor_layer)
		world.SetPlacementPreview(preview, hover_cell, cursor_facing, valid, cursor_layer)
		var can_observe := not hud.IsIntroVisible() and not hud.IsModalOpen() and pending_kind == "" and _drag_from == INVALID_CELL and sim.held_crystal < 0
		if can_observe:
			world.SetObserveCell(hover_cell, hover_layer)
		else:
			world.SetObserveCell(INVALID_CELL, 0)
		if rig.IsEye() and not hud.IsIntroVisible() and not hud.IsModalOpen():
			hud.SetGazeTarget(hover_cell, false, pending_kind != "", hover_layer)
		else:
			hud.SetGazeTarget(INVALID_CELL, false, true, 0)
	if sim.held_crystal >= 0:
		world.SetHeldPreview(hover_cell, valid, hover_layer)
	else:
		world.SetHeldPreview(INVALID_CELL, false, 0)
	_update_probe_hud(cell, preview, cursor_layer, dismantle_pv)
	_update_custom_cursor(cell, hover_layer)


## 根据当前操作语境切换程序化自定义光标（绝不用系统默认白箭头）。
func _update_custom_cursor(cell: Vector2i, layer: int = 0) -> void:
	if hud.IsIntroVisible() or hud.IsModalOpen():
		CursorFactory.Apply(CursorFactory.Kind.NORMAL)
	elif _dismantle_mode:
		CursorFactory.Apply(CursorFactory.Kind.DISMANTLE)
	elif sim.held_crystal >= 0:
		CursorFactory.Apply(CursorFactory.Kind.CRYSTAL)
	elif pending_kind != "":
		CursorFactory.Apply(CursorFactory.Kind.BUILD)
	elif cell != INVALID_CELL and not sim.CellEntity(cell, layer).is_empty():
		CursorFactory.Apply(CursorFactory.Kind.INSPECT)
	else:
		CursorFactory.Apply(CursorFactory.Kind.NORMAL)


## 第一人称近距观察计时：凝视某类未知鬼 0.55 秒自动完成阶段 1 初析，立即点亮底部卡片线索。
func _tick_gaze_observe(dt: float) -> void:
	if _codex == null or not rig.IsEye() or pending_kind != "" or hud.IsIntroVisible() or hud.IsModalOpen():
		_gaze_observe_tid = ""
		_gaze_observe_t = 0.0
		return
	var entry := sim.CellEntity(hover_cell, hover_layer) if hover_cell.x >= 0 else {}
	if String(entry.get("kind", "")) != Sim.KIND_GHOST:
		_gaze_observe_tid = ""
		_gaze_observe_t = 0.0
		return
	var g: SimGhost = sim.ghosts.get(int(entry.get("id", -1)))
	if g == null or _codex.GhostIntelStage(g.type_id) >= 1:
		_gaze_observe_tid = ""
		_gaze_observe_t = 0.0
		return
	if g.type_id != _gaze_observe_tid:
		_gaze_observe_tid = g.type_id
		_gaze_observe_t = 0.0
	_gaze_observe_t += dt
	if _gaze_observe_t >= 0.55:
		_codex.ObserveGhost(g.type_id)
		_gaze_observe_tid = ""
		_gaze_observe_t = 0.0


## 第一人称专属搭建落点解析（支持 Z 轴多层吸附）。
func _resolve_eye_build_pick(screen_pos: Vector2) -> Dictionary:
	if rig == null or rig.camera == null:
		return {"cell": INVALID_CELL, "layer": active_layer}
	var origin := rig.camera.project_ray_origin(screen_pos)
	var dir := rig.camera.project_ray_normal(screen_pos)
	if pending_kind == Sim.KIND_MECH:
		var mdef := GameData.Mechanism(pending_type)
		var eff := String(mdef.get("effect", "push"))
		if eff == "push" or eff == "crank":
			var hit := _raycast_entity_3d(origin, dir)
			var hcell: Vector2i = hit["cell"]
			var hlayer: int = int(hit["layer"])
			if hcell != INVALID_CELL and String(sim.CellEntity(hcell, hlayer).get("kind", "")) == Sim.KIND_GHOST:
				var snapped := _snap_mech_beside_ghost(hcell, pending_type, hlayer)
				if snapped != INVALID_CELL:
					return {"cell": snapped, "layer": hlayer}
	var target_l := _effective_build_layer()
	var plane_y := sim.grid.LayerY(maxi(0, target_l - 1)) if pending_kind == Sim.KIND_DECK else sim.grid.LayerY(target_l)
	var hit_cell := _ray_plane_cell(origin, dir, plane_y, 24.0)
	return {"cell": hit_cell, "layer": target_l}


## 寻找紧贴目标鬼（同层）且能形成有效受力（good=true）的最近空格，供第一人称自动吸附。
func _snap_mech_beside_ghost(ghost_cell: Vector2i, mech_type: String, layer: int = 0) -> Vector2i:
	var best_cell := INVALID_CELL
	var best_dist := 999.0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var eye2 := Vector2(rig.eye_pos.x, rig.eye_pos.z)
	for d in dirs:
		var cand := ghost_cell + d
		if not _can_place(cand, layer):
			continue
		for f in 4:
			var pv := sim.PreviewPlacement(Sim.KIND_MECH, mech_type, cand, f, layer)
			var good_hit := false
			for t in pv.get("targets", []):
				if bool(t.get("good", false)):
					good_hit = true
					break
			if good_hit:
				var dist := sim.grid.CellToWorld(cand).distance_to(eye2)
				if dist < best_dist:
					best_dist = dist
					best_cell = cand
				break
	return best_cell


## 智能朝向：悬停放机关 / 锤鬼 / 撑鬼时自动朝向邻鬼的最佳受力点，玩家仍可按 R 手动覆盖。
func _apply_smart_facing(kind: String, type_id: String, cell: Vector2i, layer: int = 0) -> void:
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		return
	if kind == Sim.KIND_MECH:
		var def := GameData.Mechanism(type_id)
		var eff := String(def.get("effect", "push"))
		if eff != "push" and eff != "crank":
			return
		for offset in 4:
			var f := posmod(pending_facing + offset, 4)
			var pv := sim.PreviewPlacement(kind, type_id, cell, f, layer)
			for t in pv.get("targets", []):
				if bool(t.get("good", false)):
					pending_facing = f
					return
	elif kind == Sim.KIND_GHOST:
		var gdef := GameData.Ghost(type_id)
		var gkind := String(gdef.get("kind", "tilt"))
		if gkind == SimGhost.KIND_TOPPLE:
			var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
			for f in 4:
				var e := sim.CellEntity(cell + dirs[f], layer)
				if e.is_empty() and layer > 0:
					e = sim.CellEntity(cell + dirs[f], layer - 1)
				if String(e.get("kind", "")) == Sim.KIND_GHOST:
					var tg: SimGhost = sim.ghosts.get(int(e.get("id", -1)))
					if tg != null and tg.IsOscillate():
						pending_facing = f
						return
			for f in 4:
				var e2 := sim.CellEntity(cell + dirs[f], layer)
				if e2.is_empty() and layer > 0:
					e2 = sim.CellEntity(cell + dirs[f], layer - 1)
				if String(e2.get("kind", "")) == Sim.KIND_GHOST:
					pending_facing = f
					return
		elif gkind == SimGhost.KIND_TILT or gkind == SimGhost.KIND_MULTI or gkind == SimGhost.KIND_BRACE:
			var dirs2: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
			for f in 4:
				var ne := sim.CellEntity(cell + dirs2[f], layer)
				if String(ne.get("kind", "")) == Sim.KIND_MECH:
					var nm: SimMechanism = sim.mechanisms.get(int(ne.get("id", -1)))
					if nm != null and not nm.ModifiesGhosts() and not nm.IsVerticalLift() and nm.facing == posmod(f + 2, 4):
						pending_facing = f
						return
	elif kind == Sim.KIND_SWAPPER:
		var best_f := pending_facing
		var best_score := -1
		for offset in 4:
			var f := posmod(pending_facing + offset, 4)
			var pv := sim.PreviewPlacement(kind, type_id, cell, f, layer)
			var sc := 0
			if bool(pv.get("front_belt", false)):
				sc += 2
			if bool(pv.get("back_belt", false)):
				sc += 1
			if sc > best_score:
				best_score = sc
				best_f = f
		if best_score > 0:
			pending_facing = best_f


func _update_probe_hud(cell: Vector2i, preview: Dictionary, layer: int = 0, dismantle_pv: Dictionary = {}) -> void:
	if hud.IsIntroVisible() or hud.IsModalOpen():
		hud.SetProbeText("")
		return
	if _dismantle_mode:
		if bool(dismantle_pv.get("has_target", false)):
			var ok_d := bool(dismantle_pv.get("ok", false))
			hud.SetProbeText(String(dismantle_pv.get("probe", "")), Palette.DANGER if ok_d else Palette.WARN)
		else:
			hud.SetProbeText("拆除模式 · 左键点击或按住扫过连拆（X / 右键退出）", Palette.DANGER)
		return
	if cell == INVALID_CELL or not sim.grid.InField(cell):
		hud.SetProbeText("")
		return
	if not preview.is_empty() and bool(preview.get("valid", false)):
		var summary := String(preview.get("summary", ""))
		if not summary.is_empty():
			var col := Palette.ACCENT
			var interf := String(preview.get("interference", ""))
			if interf == "clear":
				col = Palette.WARN
			elif interf == "cancel":
				col = Palette.DANGER
			hud.SetProbeText("放置预览 · " + summary, col)
			return
	if sim != null and sim.incremental:
		hud.SetProbeText("")
		return
	var probe := sim.ProbeCell(cell, layer)
	if not bool(probe.get("valid", false)):
		hud.SetProbeText("")
		return
	var env := float(probe.get("envelope", 0.0))
	var zone := String(probe.get("zone", "safe"))
	var zlabel := "安全区"
	var zcol := Palette.MUTED
	if zone == "clear":
		zlabel = "清场线以上（瞬杀）"
		zcol = Palette.WARN
	elif zone == "damage":
		zlabel = "伤害区"
		zcol = Palette.ACCENT
	var layer_note := (" L%d" % layer) if layer > 0 else ""
	var deck_note := ""
	if layer > 0:
		deck_note = " · 已有承重机架" if bool(probe.get("has_deck", false)) else " · 空悬（需按 T 搭机架）"
	var outlaw_note := " · 越界区（造物会引魅）" if bool(probe.get("outlaw", false)) else ""
	if env > 0.01 or bool(probe.get("outlaw", false)) or layer > 0:
		hud.SetProbeText("格 (%d,%d)%s · 地面场强 %.2f · %s%s%s" % [cell.x, cell.y, layer_note, env, zlabel, deck_note, outlaw_note], zcol)
	else:
		hud.SetProbeText("")


func _entity_type_id(kind: String, id: int) -> String:
	match kind:
		Sim.KIND_GHOST:
			return sim.ghosts[id].type_id if sim.ghosts.has(id) else ""
		Sim.KIND_MECH:
			return sim.mechanisms[id].type_id if sim.mechanisms.has(id) else ""
		Sim.KIND_BELT:
			return sim.belts[id].type_id if sim.belts.has(id) else ""
		Sim.KIND_SWAPPER:
			return sim.swappers[id].type_id if sim.swappers.has(id) else ""
	return ""


func _entity_facing(kind: String, id: int) -> int:
	match kind:
		Sim.KIND_GHOST:
			return sim.ghosts[id].facing if sim.ghosts.has(id) else 0
		Sim.KIND_MECH:
			return sim.mechanisms[id].facing if sim.mechanisms.has(id) else 0
		Sim.KIND_BELT:
			return sim.belts[id].facing if sim.belts.has(id) else 0
		Sim.KIND_SWAPPER:
			return sim.swappers[id].facing if sim.swappers.has(id) else 0
	return 0


func _pick_3d_mouse() -> Dictionary:
	if _dev_hover_cell != INVALID_CELL:
		return {"cell": _dev_hover_cell, "layer": active_layer}
	return _pick_3d(get_viewport().get_mouse_position())


## 真 3D 多层拾取：
##   - 非建造态（点选/拿晶/插晶/右键）：优先 3D 包围球命中任意可见楼层上的实体；未命中则求交当前施工层平面。
##   - 建造态：求交当前施工层平面（建龙门机架时求交正下方支撑面，指哪就在哪柱上起架！）。
func _pick_3d(screen_pos: Vector2, force_plane_layer: int = -1) -> Dictionary:
	if rig == null or rig.camera == null:
		return {"cell": INVALID_CELL, "layer": active_layer}
	var origin := rig.camera.project_ray_origin(screen_pos)
	var dir := rig.camera.project_ray_normal(screen_pos)
	if force_plane_layer >= 0:
		var fc := _ray_plane_cell(origin, dir, sim.grid.LayerY(force_plane_layer), 56.0)
		return {"cell": fc, "layer": force_plane_layer}
	# 非建造、非拖拽时（或手持晶插机关时）先做 3D 全层实体命中，直接点到二/三层上的机器
	if pending_kind == "" and _drag_from == INVALID_CELL:
		var hit := _raycast_entity_3d(origin, dir)
		if hit["cell"] != INVALID_CELL:
			return hit
	var target_l := _effective_build_layer() if pending_kind != "" else active_layer
	var plane_y := sim.grid.LayerY(maxi(0, target_l - 1)) if pending_kind == Sim.KIND_DECK else sim.grid.LayerY(target_l)
	var pcell := _ray_plane_cell(origin, dir, plane_y, 56.0)
	return {"cell": pcell, "layer": target_l}


func _ray_plane_cell(origin: Vector3, dir: Vector3, plane_y: float, max_t: float = 48.0) -> Vector2i:
	if absf(dir.y) < 0.0001:
		return INVALID_CELL
	var t := (plane_y - origin.y) / dir.y
	if t <= 0.0 or t > max_t:
		return INVALID_CELL
	var hit := origin + dir * t
	return sim.grid.WorldToCell(Vector2(hit.x, hit.z))


func _cell_under_mouse() -> Vector2i:
	return _pick_3d_mouse()["cell"]


func _cell_under_screen(screen_pos: Vector2) -> Vector2i:
	return _pick_3d(screen_pos)["cell"]


## 3D 射线全楼层实体拾取：对所有可见层的鬼 / 机关 / 鬼晶 / 搬运装置 / 传送带做真实高度包围球最近命中检测。
func _raycast_entity_3d(origin: Vector3, dir: Vector3) -> Dictionary:
	var best_t := 42.0 if not rig.IsEye() else 24.0
	var best_cell := INVALID_CELL
	var best_layer := active_layer
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if layer_slice and g.layer > active_layer:
			continue
		var gy := sim.grid.LayerY(g.layer)
		var t := _ray_sphere(origin, dir, Vector3(g.base.x, gy + 0.62, g.base.y), 0.54)
		if t > 0.0 and t < best_t:
			best_t = t
			best_cell = g.cell
			best_layer = g.layer
	for mid in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[mid]
		if layer_slice and m.layer > active_layer:
			continue
		var my := sim.grid.LayerY(m.layer)
		var t2 := _ray_sphere(origin, dir, Vector3(m.base.x, my + 0.34, m.base.y), 0.48)
		if t2 > 0.0 and t2 < best_t:
			best_t = t2
			best_cell = m.cell
			best_layer = m.layer
	for cid in sim.crystals:
		var c: SimCrystal = sim.crystals[cid]
		if not c.IsOnGround():
			continue
		if layer_slice and c.layer > active_layer:
			continue
		var cw := sim.grid.CellToWorld(c.cell)
		var cy := sim.grid.LayerY(c.layer)
		var t3 := _ray_sphere(origin, dir, Vector3(cw.x, cy + 0.36, cw.y), 0.36)
		if t3 > 0.0 and t3 < best_t:
			best_t = t3
			best_cell = c.cell
			best_layer = c.layer
	for sid in sim.swappers:
		var s: SimSwapper = sim.swappers[sid]
		if layer_slice and s.layer > active_layer:
			continue
		var sy := sim.grid.LayerY(s.layer)
		var t4 := _ray_sphere(origin, dir, Vector3(s.base.x, sy + 0.38, s.base.y), 0.46)
		if t4 > 0.0 and t4 < best_t:
			best_t = t4
			best_cell = s.cell
			best_layer = s.layer
	for bid in sim.belts:
		var b: SimBelt = sim.belts[bid]
		if layer_slice and b.layer > active_layer:
			continue
		var by := sim.grid.LayerY(b.layer)
		var cy_off := (sim.grid.layer_height * 0.5) if b.IsElevator() else 0.16
		var rad := 0.52 if b.IsElevator() else 0.46
		var t5 := _ray_sphere(origin, dir, Vector3(b.base.x, by + cy_off, b.base.y), rad)
		if t5 > 0.0 and t5 < best_t:
			best_t = t5
			best_cell = b.cell
			best_layer = b.layer
	for did in sim.decks:
		var dk: SimDeck = sim.decks[did]
		if layer_slice and dk.layer > active_layer:
			continue
		if sim.HasEntityAt(dk.cell, dk.layer):
			continue
		var dky := sim.grid.LayerY(dk.layer) - 0.06
		var t6 := _ray_sphere(origin, dir, Vector3(dk.base.x, dky, dk.base.y), 0.48)
		if t6 > 0.0 and t6 < best_t:
			best_t = t6
			best_cell = dk.cell
			best_layer = dk.layer
	return {"cell": best_cell, "layer": best_layer}


func _raycast_entity_cell(origin: Vector3, dir: Vector3) -> Vector2i:
	return _raycast_entity_3d(origin, dir)["cell"]


static func _ray_sphere(origin: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var oc := origin - center
	var b := oc.dot(dir)
	var c := oc.dot(oc) - radius * radius
	var disc := b * b - c
	if disc < 0.0:
		return -1.0
	var s := sqrt(disc)
	var t := -b - s
	if t > 0.05:
		return t
	var t2 := -b + s
	return t2 if t2 > 0.05 else -1.0


## 高层建造时若当前格悬空但下层有支撑、已解锁龙门架且预算足够「机架 + 本体」，允许一键自动垫架。
func _needs_auto_deck(kind: String, type_id: String, cell: Vector2i, layer: int) -> bool:
	if layer < 1 or kind == Sim.KIND_DECK or kind.is_empty():
		return false
	if not sim.grid.InField3(cell, layer):
		return false
	if sim.HasFloorSupport(cell, layer):
		return false
	if not sim.economy.IsUnlocked("gantry") or not sim.economy.IsUnlocked(type_id):
		return false
	if not sim.CanBuildDeckAt(cell, layer):
		return false
	if not sim.CanBuildAt(cell, layer) or sim.HasEntityAt(cell, layer):
		return false
	if sim.debug_free_build:
		return true
	var total_cost := sim.CostOf(kind, type_id) + sim.CostOf(Sim.KIND_DECK, "gantry")
	return sim.economy.CanAfford(total_cost)


func _can_place(cell: Vector2i, layer: int = 0) -> bool:
	if cell == INVALID_CELL:
		return false
	if pending_kind == Sim.KIND_DECK:
		var dl := maxi(1, layer)
		if not sim.CanBuildDeckAt(cell, dl):
			return false
	else:
		if not sim.CanBuildAt(cell, layer):
			return false
		if sim.HasEntityAt(cell, layer):
			return false
		if not sim.HasFloorSupport(cell, layer):
			return _needs_auto_deck(pending_kind, pending_type, cell, layer)
	if not sim.economy.IsUnlocked(pending_type):
		return false
	return sim.CanAffordBuild(pending_kind, pending_type)


func _can_drop(cell: Vector2i, layer: int = 0) -> bool:
	if cell == INVALID_CELL:
		return false
	var entry := sim.CellEntity(cell, layer)
	if entry.is_empty():
		return sim.CanBuildAt(cell, layer) and sim.HasFloorSupport(cell, layer)
	return String(entry.get("kind", "")) == Sim.KIND_MECH \
		or String(entry.get("kind", "")) == Sim.KIND_BELT


func _can_move_to(cell: Vector2i, layer: int = 0) -> bool:
	if cell == INVALID_CELL or not sim.CanBuildAt(cell, layer):
		return false
	if not sim.HasFloorSupport(cell, layer):
		return false
	return not sim.HasEntityAt(cell, layer)


func _cell_valid_for_cursor(cell: Vector2i, layer: int = 0) -> bool:
	if cell == INVALID_CELL or not sim.grid.InField3(cell, layer):
		return false
	var entry := sim.CellEntity(cell, layer)
	if entry.is_empty():
		return sim.HasFloorSupport(cell, layer)
	var kind := String(entry.get("kind", ""))
	return kind == Sim.KIND_GHOST or kind == Sim.KIND_CRYSTAL or kind == Sim.KIND_MECH or kind == Sim.KIND_BELT or kind == Sim.KIND_SWAPPER


func _report(result: Dictionary, fallback: String) -> void:
	if bool(result.get("ok", false)):
		return
	hud.ShowToast(_reason(String(result.get("reason", ""))) if result.has("reason") else fallback)


func _reason(code: String) -> String:
	match code:
		"outside_build":
			return "只能造在亮框以内"
		"no_support":
			return "高层悬空：需先按 T 在下方搭龙门机架承重"
		"deck_occupied":
			return "机架台面上还有造物，请先拆掉上层建筑"
		"deck_supported_above":
			return "正上方还有更高层机架，请先从顶层往下拆"
		"occupied":
			return "这一格已经有东西了"
		"no_budget":
			return "预算不够"
		"locked":
			return "还没解锁"
		"unknown_type":
			return "没有这种图纸"
		"empty_hand":
			return "手上没有东西"
		"hands_full":
			return "一次只能拿一块鬼晶"
		"no_crystal":
			return "这里没有鬼晶"
		"not_mechanism":
			return "要插在机关上"
		"slot_full":
			return "槽里已经有晶了"
		"empty_crystal":
			return "空的插进去也没用"
		"slot_empty":
			return "这个槽是空的"
		"run_not_playing":
			return "这一局已经结束了"
		"cannot_move":
			return "这个不能整体挪位"
		"cannot_rotate":
			return "这个不能旋转"
		"not_prep":
			return "交战中不能跳过准备"
		"no_room":
			return "拆开后没地方放带面上的鬼晶，先腾一格"
		"charged_crystal":
			return "这颗鬼晶还有电：先插进机关用掉，或拿起来挪走"
	return "做不到"


# ---------------------------------------------------------------------------
# HUD 接线
# ---------------------------------------------------------------------------

func _connect_hud() -> void:
	hud.BuildRequested.connect(func(kind: String, type_id: String):
		if kind.is_empty():
			_clear_build()
		else:
			_select_build(kind, type_id)
	)
	hud.PauseRequested.connect(_toggle_pause)
	hud.SpeedToggleRequested.connect(_toggle_speed)
	hud.SkipPrepRequested.connect(_skip_prep)
	hud.PrepHoldToggled.connect(_toggle_prep_hold)
	hud.LabRefillRequested.connect(_refill_lab_crystals)
	hud.EndlessRequested.connect(_enter_endless)
	hud.RestoreRequested.connect(_request_restore)
	hud.RestartRequested.connect(func():
		GameSession.autostart = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().reload_current_scene()
	)
	hud.TitleRequested.connect(_return_to_title)
	hud.NextLevelRequested.connect(_on_next_level)
	hud.VariantRestartRequested.connect(_on_variant_restart)
	hud.FirstNightRequested.connect(_on_first_night)
	hud.TutorialSkipped.connect(_finish_tutorial)
	hud.TutorialReplayRequested.connect(_start_tutorial)
	hud.TutorialNextRequested.connect(_tut_next_step)
	hud.TutorialPrevRequested.connect(_tut_prev_step)
	hud.TutorialStepJumpRequested.connect(_tut_jump_step)
	hud.TutorialGoNight1Requested.connect(_on_tut_go_night1)
	hud.TutorialAutoAssistRequested.connect(_on_tut_auto_assist)
	hud.IntroDismissed.connect(_on_intro_dismissed)
	hud.IntroTutorialRequested.connect(_on_intro_tutorial)
	hud.DebugToggleRequested.connect(_toggle_debug)
	hud.DebugFlagChanged.connect(_on_debug_flag_changed)
	hud.DebugActionRequested.connect(_on_debug_action)
	hud.LevelRequested.connect(_on_level_requested)
	hud.ModifierSelected.connect(_on_modifier_selected)
	hud.RemoveRequested.connect(_on_hud_remove)
	hud.RotateRequested.connect(_on_hud_rotate)
	hud.EjectRequested.connect(_on_hud_eject)
	hud.BeltPickRequested.connect(_on_hud_belt_pick)
	hud.EyeModeRequested.connect(_toggle_eye)
	hud.PlanModeRequested.connect(_toggle_plan)
	hud.DismantleModeRequested.connect(func(): _set_dismantle_mode(not _dismantle_mode))
	hud.LayerSelected.connect(func(l: int): _set_active_layer(l, true))
	hud.LayerSliceToggled.connect(_toggle_layer_slice)
	hud.UpgradeRequested.connect(_on_upgrade_requested)
	hud.SummonBossRequested.connect(_on_summon_boss)
	hud.VolumeChanged.connect(_on_volume_changed)
	hud.MuteToggled.connect(_on_mute_toggled)
	hud.ShakeToggled.connect(_on_shake_toggled)
	hud.InspectorClosed.connect(_clear_selection)


func _apply_saved_settings() -> void:
	var settings: Dictionary = _meta.get("settings", {})
	var vol := float(settings.get("volume", 0.8))
	var muted := bool(settings.get("muted", false))
	_shake_enabled = bool(settings.get("shake", true))
	sfx.SetVolume(vol)
	sfx.SetMuted(muted)
	hud.SyncMeta(_meta)


func _on_volume_changed(linear: float) -> void:
	sfx.SetVolume(linear)
	var settings: Dictionary = _meta.get("settings", {})
	settings["volume"] = linear
	_meta["settings"] = settings
	_save.SaveMeta(_meta)


func _on_mute_toggled(muted: bool) -> void:
	sfx.SetMuted(muted)
	var settings: Dictionary = _meta.get("settings", {})
	settings["muted"] = muted
	_meta["settings"] = settings
	_save.SaveMeta(_meta)


func _on_shake_toggled(enabled: bool) -> void:
	_shake_enabled = enabled
	var settings: Dictionary = _meta.get("settings", {})
	settings["shake"] = enabled
	_meta["settings"] = settings
	_save.SaveMeta(_meta)


func _on_modifier_selected(mod_id: String) -> void:
	GameSession.modifier_id = mod_id
	sfx.Play("ui_click", -8.0)


func _on_discovery_unlocked(_id: String, title: String) -> void:
	_meta["discoveries"] = _codex.ExportList()
	_save.SaveMeta(_meta)
	hud.SyncMeta(_meta)
	sfx.Play("discover", -4.0)
	hud.ShowToast("✦ 工场手记收录新规律：%s（按 J 查看）" % title)


func _on_ghost_discovered(type_id: String, ghost_name: String, summary: String) -> void:
	_meta["discovered_ghosts"] = _codex.ExportGhostList()
	_meta["ghost_intel"] = _codex.ExportGhostIntel()
	_save.SaveMeta(_meta)
	hud.SyncMeta(_meta)
	sfx.Play("discover", -3.0)
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if g.type_id == type_id:
			world.PlayDiscoveryBurst(g.base)
			break
	hud.PlayDiscoveryBanner(ghost_name, summary)


func _on_ghost_intel_advanced(_type_id: String, _stage: int, _note: String) -> void:
	_meta["ghost_intel"] = _codex.ExportGhostIntel()
	_save.SaveMeta(_meta)


func _has_dev_arg() -> bool:
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with("--dev-"):
			return true
	return false


func _shake(amount: float) -> void:
	if _shake_enabled:
		rig.Shake(amount)


func _on_intro_dismissed() -> void:
	if sim.incremental:
		if sim.run_state != Sim.PLAYING:
			GameSession.current_level = String(sim.level.get("id", "inc"))
			GameSession.autostart = true
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			get_tree().reload_current_scene()
			return
		hud.HideIntro()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		sim.SetPaused(false)
		if not _has_dev_arg() and not GameSession.debug_mode and not bool(_meta.get("tutorial_done", false)):
			_start_tutorial(0)
		return
	var target_lvl := String(_meta.get("current_level", String(sim.level.get("id", "inc"))))
	if not target_lvl.is_empty() and target_lvl != String(sim.level.get("id", "")) and not GameData.Level(target_lvl).is_empty():
		GameSession.current_level = target_lvl
		GameSession.autostart = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().reload_current_scene()
		return
	var active_mod := String(sim.level.get("active_modifier", {}).get("id", ""))
	if sim.run_state != Sim.PLAYING or active_mod != GameSession.modifier_id:
		GameSession.autostart = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		get_tree().reload_current_scene()
		return
	hud.HideIntro()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	sim.SetPaused(false)
	if not _has_dev_arg() and not GameSession.debug_mode and not bool(_meta.get("tutorial_done", false)):
		_start_tutorial(0)


## 从开始界面直接选一夜：若本局已结束、关卡或夜规有变化则重载场景并跳过开始界面直接开局。
func _on_level_requested(level_id: String) -> void:
	if level_id.is_empty():
		return
	var active_mod := String(sim.level.get("active_modifier", {}).get("id", ""))
	if sim.run_state == Sim.PLAYING and level_id == GameSession.current_level and active_mod == GameSession.modifier_id:
		hud.HideIntro()
		_on_intro_dismissed()
		return
	GameSession.current_level = level_id
	GameSession.autostart = true
	_meta["current_level"] = level_id
	_save.SaveMeta(_meta)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


# ---------------------------------------------------------------------------
# 傻瓜式 7 步「立体城邦工场」实战新手教程控制器（含一键「✦ 帮我做这一步」）
# ---------------------------------------------------------------------------

func _on_intro_tutorial() -> void:
	GameSession.current_level = "inc"
	GameSession.modifier_id = ""
	GameSession.autostart = true
	GameSession.force_tutorial = true
	_meta["current_level"] = "inc"
	_save.SaveMeta(_meta)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


func _on_tut_go_night1() -> void:
	_on_intro_tutorial()


func _start_tutorial(start_step: int = 0) -> void:
	hud.HideIntro()
	sim.SetPaused(false)
	_tut_active = true
	_tut_practice_spawned = false
	_tut_pulse_seen = int(sim.stats.get("pulses", 0)) > 0
	_tut_last_sig = ""
	_tut_last_tasks_sig = ""
	_enter_tut_step(start_step)


func _enter_tut_step(step: int) -> void:
	if not _tut_active:
		return
	var clamped := clampi(step, 0, TutorialGuide.STEP_COUNT - 1)
	_tut_step = clamped
	_tut_last_sig = ""
	_tut_last_tasks_sig = ""
	if _tut_step < 6:
		sim.SetPrepHold(true)
	else:
		sim.SetPrepHold(false)
		sim.TutorialEnsureBossReady()
	match _tut_step:
		0:
			if _first_charged_crystal() == null and not _any_powered_mech():
				sim.RefillLabCrystals()
		1:
			_tut_respawn_t = 0.0
			_ensure_tut_mech_powered()
			if not _tut_practice_spawned or sim.enemies.is_empty():
				_tut_practice_spawned = true
				sim.TutorialSpawnPracticeEnemy()
		2:
			sim.UnlockBlueprints(["belt", "arm"])
			if sim.economy.budget < 38:
				sim.TutorialGrantBonus(38 - sim.economy.budget)
		3:
			var c3 := sim.UpgradeCost("belt_speed")
			if c3 > 0 and sim.economy.budget < c3:
				sim.TutorialGrantBonus(c3 - sim.economy.budget)
		4:
			var c4 := sim.UpgradeCost("expand_land")
			if c4 > 0 and sim.economy.budget < c4:
				sim.TutorialGrantBonus(c4 - sim.economy.budget)
		5:
			sim.UnlockBlueprints(["gantry", "elevator", "lifter"])
			if sim.economy.budget < 22:
				sim.TutorialGrantBonus(22 - sim.economy.budget)
	hud.ShowTutorialStep(_tut_step, [], "", false)
	_sync_tutorial(0.0)


func _tut_next_step() -> void:
	if not _tut_active:
		return
	sfx.Play("ui_click", -8.0)
	if _tut_step >= TutorialGuide.STEP_COUNT - 1:
		_finish_tutorial(true)
		return
	_enter_tut_step(_tut_step + 1)


func _tut_prev_step() -> void:
	if not _tut_active or _tut_step <= 0:
		return
	sfx.Play("ui_click", -8.0)
	_enter_tut_step(_tut_step - 1)


func _tut_jump_step(step: int) -> void:
	if not _tut_active:
		_start_tutorial(step)
		return
	sfx.Play("ui_click", -8.0)
	_enter_tut_step(step)


## 一键「✦ 帮我做这一步」：傻瓜式自动演示并完成当前步骤，确保绝对不会卡关。
func _on_tut_auto_assist() -> void:
	if not _tut_active or sim == null:
		return
	sfx.Play("ui_click", -6.0)
	match _tut_step:
		0:
			_ensure_tut_mech_powered()
			var guard := 0
			while int(sim.stats.get("pulses", 0)) < 1 and guard < 60:
				sim.Step(sim.config.tick_step)
				guard += 1
			_tut_pulse_seen = _tut_pulse_seen or int(sim.stats.get("pulses", 0)) >= 1
			hud.ShowToast("✦ 已帮你把亮鬼晶插进顶足机，光波开工啦！")
		1:
			_ensure_tut_mech_powered()
			var epos := sim.grid.CellToWorld(Vector2i(11, 13))
			sim.SpawnEnemy(epos, 12.0, 0.25, 1.0, false, 10, 1, 0.0)
			hud.ShowToast("✦ 已在光圈内刷出小魅，马上炸出 +魂币！")
		2:
			_assist_build_automation_loop()
			hud.ShowToast("✦ 已紧贴顶足机铺好 4 格闭合传送带并放上备用晶，永动开工！")
		3:
			var c3 := sim.UpgradeCost("belt_speed")
			if c3 > 0 and sim.economy.budget < c3:
				sim.TutorialGrantBonus(c3 - sim.economy.budget)
			_on_upgrade_requested("belt_speed")
			hud.ShowToast("✦ 已帮你购买【轨道超频】，传送带加速飙车啦！")
		4:
			var c4 := sim.UpgradeCost("expand_land")
			if c4 > 0 and sim.economy.budget < c4:
				sim.TutorialGrantBonus(c4 - sim.economy.budget)
			_on_upgrade_requested("expand_land")
			hud.ShowToast("✦ 已帮你【扩建厂区】，工场变大了一圈！")
		5:
			sim.UnlockBlueprints(["gantry", "elevator", "lifter"])
			var need := sim.CostOf(Sim.KIND_DECK, "gantry") + sim.CostOf(Sim.KIND_GHOST, "waver")
			if sim.economy.budget < need:
				sim.TutorialGrantBonus(need - sim.economy.budget)
			_set_active_layer(1, false)
			var tc := _tut_upper_build_cell()
			if tc != INVALID_CELL:
				if sim.DeckAt(tc, 1) == null:
					sim.Build(Sim.KIND_DECK, "gantry", tc, 0, 1)
				if not sim.HasEntityAt(tc, 1):
					sim.Build(Sim.KIND_GHOST, "waver", tc, 0, 1)
			hud.ShowToast("✦ 已帮你切到 L1 二层并搭好龙门机架与翘脚鬼！")
		6:
			sim.SetPrepHold(false)
			sim.TutorialEnsureBossReady()
			_on_summon_boss()
			hud.ShowToast("✦ 已召唤第 1 阶魅王，冲鸭！")
	_sync_tutorial(0.0)


func _ensure_tut_mech_powered() -> void:
	if _any_powered_mech():
		return
	var target := _tutorial_unpowered_mech()
	if target == null:
		var pref_m := Vector2i(12, 13)
		var me := sim.CellEntity(pref_m, 0)
		if String(me.get("kind", "")) == Sim.KIND_MECH:
			target = sim.mechanisms.get(int(me.get("id", -1)))
	if target == null:
		return
	var charged := _first_charged_crystal()
	if charged == null and sim.held_crystal < 0:
		sim.RefillLabCrystals()
		charged = _first_charged_crystal()
	if sim.held_crystal < 0:
		var pref_c := Vector2i(12, 12)
		var ce := sim.CellEntity(pref_c, 0)
		if String(ce.get("kind", "")) == Sim.KIND_CRYSTAL:
			var pc: SimCrystal = sim.crystals.get(int(ce.get("id", -1)))
			if pc != null and pc.charge >= 1.0:
				charged = pc
		if charged != null:
			sim.PickCrystal(charged.cell, charged.layer)
	if sim.held_crystal >= 0:
		sim.InsertHeld(target.cell, target.layer)


func _assist_build_automation_loop() -> void:
	sim.UnlockBlueprints(["belt", "arm"])
	var need := sim.CostOf(Sim.KIND_BELT, "belt") * 4 + 8
	if sim.economy.budget < need:
		sim.TutorialGrantBonus(need - sim.economy.budget)
	_ensure_tut_mech_powered()
	# 极简 2×2 四格闭合传送带，紧贴 (12,13) 顶足机关右侧：
	# 机关耗尽空晶自动吐上 (13,13) ➔ (13,14) ➔ (14,14) ➔ (14,13) 绕经翘脚鬼光波充满 ➔ 回到 (13,13) 自动吸回机关！
	var loop_cells := [
		[Vector2i(13, 13), 1],
		[Vector2i(13, 14), 0],
		[Vector2i(14, 14), 3],
		[Vector2i(14, 13), 2],
	]
	var built_clean := true
	for item in loop_cells:
		var bc: Vector2i = item[0]
		if sim.CanBuildAt(bc, 0) and not sim.HasEntityAt(bc, 0):
			sim.Build(Sim.KIND_BELT, "belt", bc, int(item[1]), 0)
		elif String(sim.CellEntity(bc, 0).get("kind", "")) != Sim.KIND_BELT:
			built_clean = false
	if not built_clean:
		var belts_built := sim.belts.size()
		for _i in maxi(0, 4 - belts_built):
			var bc2 := _tutorial_belt_cell()
			if bc2 != INVALID_CELL:
				sim.Build(Sim.KIND_BELT, "belt", bc2, 1, 0)
	# 把地上多余的 2 颗鬼晶放进 4 格闭环（1 颗满晶在 (14,13) 待接班，1 颗空晶在 (13,14) 随带充能）
	var drop_targets := [Vector2i(14, 13), Vector2i(13, 14)]
	for dt in drop_targets:
		var de := sim.CellEntity(dt, 0)
		if String(de.get("kind", "")) != Sim.KIND_BELT:
			continue
		var db: SimBelt = sim.belts.get(int(de.get("id", -1)))
		if db == null or not db.items.is_empty():
			continue
		if sim.held_crystal < 0:
			var pick_c: SimCrystal = null
			for cid in sim.crystals:
				var cc: SimCrystal = sim.crystals[cid]
				if cc.IsOnGround():
					pick_c = cc
					if cc.charge >= 1.0 and dt == Vector2i(14, 13):
						break
			if pick_c != null and bool(sim.PickCrystal(pick_c.cell, pick_c.layer).get("ok", false)):
				sim.DropHeld(dt, 0)


func _tut_upper_build_cell() -> Vector2i:
	var pref := Vector2i(12, 12)
	if sim.CanBuildDeckAt(pref, 1) and not sim.HasEntityAt(pref, 1):
		return pref
	var br := sim.grid.build_rect
	for y in range(br.position.y, br.end.y):
		for x in range(br.position.x, br.end.x):
			var c := Vector2i(x, y)
			if sim.CanBuildDeckAt(c, 1) and not sim.HasEntityAt(c, 1):
				return c
	return pref


func _any_upgrade_bought() -> bool:
	for raw_u in GameData.Upgrades():
		if raw_u is Dictionary:
			var uid := String((raw_u as Dictionary).get("id", ""))
			if not uid.is_empty() and sim.UpgradeLevel(uid) >= 1:
				return true
	return false


func _any_entity_on_upper_layer() -> bool:
	for gid in sim.ghosts:
		if (sim.ghosts[gid] as SimGhost).layer >= 1:
			return true
	for mid in sim.mechanisms:
		if (sim.mechanisms[mid] as SimMechanism).layer >= 1:
			return true
	for bid in sim.belts:
		if (sim.belts[bid] as SimBelt).layer >= 1:
			return true
	for sid in sim.swappers:
		if (sim.swappers[sid] as SimSwapper).layer >= 1:
			return true
	return false


## 实时检测教程目标与动态更新 3D 信标 / HUD 聚焦高亮。
func _sync_tutorial(dt: float) -> void:
	if not _tut_active or sim == null or hud.IsIntroVisible():
		return
	if _tut_step < 6 and not sim.prep_hold:
		sim.SetPrepHold(true)
	var tasks: Array = []
	var note := ""
	var hl_target := ""
	var hl_text := ""
	var hl_col := Color("#ffd166")
	var m1_cell := INVALID_CELL
	var m1_col := Color("#ffd166")
	var m1_text := ""
	var m2_cell := INVALID_CELL
	var m2_col := Palette.ACCENT
	var m2_text := ""
	var m2_from := INVALID_CELL

	match _tut_step:
		0:
			# 1 · 通电开工：拖鬼晶进顶足机并见证第一圈光波
			var powered := _any_powered_mech()
			var pulsed := _tut_pulse_seen or int(sim.stats.get("pulses", 0)) >= 1
			var holding := sim.held_crystal >= 0
			tasks = [holding or powered, powered]
			if powered and pulsed:
				_advance_tut_with_toast(1, "✦ 通电成功！光波发出啦！")
				return
			if powered:
				note = "✓ 已通电，等第一圈光波发出…"
			else:
				var target_mech := _tutorial_unpowered_mech()
				var charged := _first_charged_crystal()
				if charged == null and not holding:
					sim.RefillLabCrystals()
					charged = _first_charged_crystal()
				if holding:
					if target_mech != null:
						m1_cell = target_mech.cell
						m1_col = Color("#ffd166")
						m1_text = "② 拖进机关槽松手"
						note = "松手放进金色光柱机关！"
				else:
					var c_cell := Vector2i(12, 12)
					if charged != null:
						c_cell = charged.cell
					var m_cell := Vector2i(12, 13)
					if target_mech != null:
						m_cell = target_mech.cell
					m1_cell = c_cell
					m1_col = Palette.CRYSTAL
					m1_text = "① 拖走鬼晶"
					m2_cell = m_cell
					m2_col = Color("#ffd166")
					m2_text = "② 放进机关"
					m2_from = m1_cell
		1:
			# 2 · 炸怪爆币：击杀第 1 只小魅赚到魂币
			var killed := int(sim.stats.get("killed", 0))
			tasks = [killed >= 1]
			if killed >= 1:
				_advance_tut_with_toast(2, "✦ 魂币到手！解锁【传送带】与【装卸臂】！")
				return
			var practice: SimEnemy = null
			for eid in sim.enemies:
				practice = sim.enemies[eid]
				break
			if practice != null:
				_tut_respawn_t = 0.0
				m1_cell = sim.grid.WorldToCell(practice.pos)
				m1_col = Palette.DANGER.lightened(0.18)
				m1_text = "▼ 小魅撞波就爆币"
				note = "小魅正在靠近光圈…"
			else:
				_tut_respawn_t += dt
				if _tut_respawn_t >= 0.65:
					_tut_respawn_t = 0.0
					_ensure_tut_mech_powered()
					sim.TutorialSpawnPracticeEnemy()
				m1_cell = Vector2i(11, 13)
				m1_col = Palette.ACCENT
				m1_text = "▼ 光波攻击范围"
				note = "正在刷出练习小魅…"
		2:
			# 3 · 自动物流：紧贴机关铺一圈 4+ 格闭合传送带即可自动吸满晶/吐空晶！
			sim.UnlockBlueprints(["belt", "arm"])
			if sim.economy.budget < 24:
				sim.TutorialGrantBonus(24 - sim.economy.budget)
			var belt_ok := sim.belts.size() >= 4
			tasks = [belt_ok]
			if belt_ok:
				_advance_tut_with_toast(3, "✦ 闭合传送带就位！机关会自动吸满晶、吐空晶永动！")
				return
			hl_target = "build:belt"
			hl_text = "▼ 选【传送带】贴顶足机画个 4 格环"
			hl_col = Palette.CRYSTAL
			var bc := Vector2i(13, 13)
			if sim.HasEntityAt(bc, 0) or not sim.CanBuildAt(bc, 0):
				bc = _tutorial_belt_cell()
			m1_cell = bc
			m1_col = Palette.CRYSTAL
			m1_text = "▼ 紧贴顶足机拖铺 4 格环"
			note = "紧贴机关铺 4 格闭合传送带（%d/4，或点✦帮我做）" % sim.belts.size()
		3:
			# 4 · 增量升级：购买 1 级轨道超频或任意升级
			var c3 := sim.UpgradeCost("belt_speed")
			if c3 > 0 and sim.economy.budget < c3:
				sim.TutorialGrantBonus(c3 - sim.economy.budget)
			var upg_ok := sim.UpgradeLevel("belt_speed") >= 1 or _any_upgrade_bought()
			tasks = [upg_ok]
			if upg_ok:
				_advance_tut_with_toast(4, "✦ 升级生效！去扩建工场地盘吧！")
				return
			hl_target = "upgrade:belt_speed"
			hl_text = "◀ 点买【轨道超频】"
			hl_col = Color("#ffd166")
			note = "魂币够了，点右边金色按钮！"
		4:
			# 5 · 城邦扩张：扩建厂区（自动解锁龙门机架/升降梯/顶升机）
			var c4 := sim.UpgradeCost("expand_land")
			if c4 > 0 and sim.economy.budget < c4:
				sim.TutorialGrantBonus(c4 - sim.economy.budget)
			var land_ok := sim.UpgradeLevel("expand_land") >= 1
			tasks = [land_ok]
			if land_ok:
				_advance_tut_with_toast(5, "✦ 地盘变大且解锁高塔图纸！准备盖二层！")
				return
			hl_target = "upgrade:expand_land"
			hl_text = "◀ 点【扩建厂区】"
			hl_col = Color("#ffd166")
			note = "点右边扩建，领地立刻变大一圈！"
		5:
			# 6 · 立体叠塔：切到 L1 二层放机架或鬼
			sim.UnlockBlueprints(["gantry", "elevator", "lifter"])
			if sim.economy.budget < 22:
				sim.TutorialGrantBonus(22 - sim.economy.budget)
			var on_l1 := active_layer >= 1
			var built_upper := not sim.decks.is_empty() or _any_entity_on_upper_layer()
			tasks = [on_l1 or built_upper, built_upper]
			if built_upper:
				_advance_tut_with_toast(6, "✦ 高塔动工！最后去挑翻第 1 阶魅王！")
				return
			if active_layer < 1:
				hl_target = "layer_up"
				hl_text = "▼ 点【▶】升到二层"
				hl_col = Color("#ffd166")
				note = "步骤 1/2：切到 L1 二层"
			else:
				if pending_type == "gantry":
					hl_target = "build:gantry"
					hl_text = "▼ 点金色光柱落机架"
				else:
					hl_target = "build:waver"
					hl_text = "▼ 选一张卡放二层"
				hl_col = Color("#ffd166")
				m1_cell = _tut_upper_build_cell()
				m1_col = Color("#ffd166")
				m1_text = "▼ 放这里盖二层！"
				note = "步骤 2/2：在二层落下一座造物"
		6:
			# 7 · 挑翻魅王：召唤第 1 阶魅王
			sim.SetPrepHold(false)
			var boss_ok := sim.boss_active_id >= 0 or sim.tier >= 2
			tasks = [boss_ok]
			if boss_ok:
				_finish_tutorial(true)
				return
			if not sim.CanSummonTierBoss():
				sim.TutorialEnsureBossReady()
			hl_target = "summon_boss"
			hl_text = "▲ 点这里召唤魅王！"
			hl_col = Color("#ffd166")
			note = "按 F 或点顶栏金色按钮开打！"

	var tsig := str(tasks) + "|" + note
	if tsig != _tut_last_tasks_sig:
		_tut_last_tasks_sig = tsig
		hud.UpdateTutorialTasks(tasks, note)

	var vsig := "%d|%d|%s|%s|%s|%s|%s|%s|%s" % [_tut_step, active_layer, pending_type, hl_target, hl_text, str(m1_cell), m1_text, str(m2_cell), m2_text]
	if vsig != _tut_last_sig:
		_tut_last_sig = vsig
		if hl_target.is_empty():
			hud.ClearBuildHighlight()
		else:
			hud.HighlightTarget(hl_target, hl_text, hl_col)
		if m1_cell != INVALID_CELL and sim.grid.InField(m1_cell):
			world.ShowCellMarker(m1_cell, m1_col, m1_text)
			if m2_cell != INVALID_CELL and sim.grid.InField(m2_cell):
				world.ShowSecondaryCellMarker(m2_cell, m2_col, m2_text, m2_from)
			else:
				world.HideSecondaryCellMarker()
		else:
			world.HideCellMarker()
			world.HideSecondaryCellMarker()


func _advance_tut_with_toast(next_step: int, toast_text: String) -> void:
	sfx.Play("discover", -6.0)
	if not toast_text.is_empty():
		hud.ShowToast(toast_text)
	_enter_tut_step(next_step)


func _tutorial_first_ghost() -> SimGhost:
	for gid in sim.ghosts:
		return sim.ghosts[gid]
	return null


func _tutorial_arm_status() -> Dictionary:
	if sim.swappers.is_empty():
		return {"ok": false, "note": ""}
	var any_mech := false
	for sid in sim.swappers:
		var s: SimSwapper = sim.swappers[sid]
		var pv := sim.PreviewPlacement(Sim.KIND_SWAPPER, s.type_id, s.cell, s.facing, s.layer)
		var mechs_in := int(pv.get("mechs_in", 0))
		var front_belt := bool(pv.get("front_belt", false))
		if mechs_in > 0 and front_belt:
			return {"ok": true, "note": ""}
		if mechs_in > 0:
			any_mech = true
	if any_mech:
		return {"ok": false, "note": "装卸臂已照看机关，但正前方没有来料传送带 — 悬停按 R 把青色箭头转向带子！"}
	return {"ok": false, "note": "装卸臂离机关太远 — 拖到机关 1.9 格内，并让青箭朝向传送带即可连通！"}


func _tutorial_standing_ghost() -> SimGhost:
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if g.standing:
			return g
	return null


func _tutorial_foot_cell() -> Vector2i:
	var g := _tutorial_first_ghost()
	if g == null:
		return INVALID_CELL
	return _ghost_foot_neighbor(g)


func _ghost_foot_neighbor(g: SimGhost) -> Vector2i:
	var d := Vector2i.ZERO
	match posmod(int(g.facing), 4):
		0:
			d = Vector2i(1, 0)
		1:
			d = Vector2i(0, 1)
		2:
			d = Vector2i(-1, 0)
		3:
			d = Vector2i(0, -1)
	var cand := g.cell + d
	if sim.CanBuildAt(cand) and not sim.cells.has(cand):
		return cand
	for alt in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c2: Vector2i = g.cell + alt
		if sim.CanBuildAt(c2) and not sim.cells.has(c2):
			return c2
	return cand


func _tutorial_second_ghost_cell() -> Vector2i:
	var g0 := _tutorial_first_ghost()
	if g0 == null:
		return Vector2i(3, 7)
	# 优先紧邻第 1 只鬼北侧或南侧，且其脚侧格也为空，保证直接叠出超大金白清场线
	for off in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(0, -2), Vector2i(0, 2), Vector2i(2, -1), Vector2i(-1, 0)]:
		var cand: Vector2i = g0.cell + off
		if sim.CanBuildAt(cand) and not sim.cells.has(cand):
			var foot_n := cand + Vector2i(1, 0)
			if sim.CanBuildAt(foot_n) and not sim.cells.has(foot_n):
				return cand
	for off2 in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var cand2: Vector2i = g0.cell + off2
		if sim.CanBuildAt(cand2) and not sim.cells.has(cand2):
			return cand2
	return Vector2i(3, 7)


func _tutorial_second_foot_cell() -> Vector2i:
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if not g.standing:
			var fc := _ghost_foot_neighbor(g)
			if sim.CanBuildAt(fc) and not sim.cells.has(fc):
				return fc
	return _tutorial_foot_cell()


func _tutorial_belt_cell() -> Vector2i:
	# 第一夜优先推荐 (6, 7)：在两台机关与脉冲区交界处，拖铺一圈即可自转充能
	for cand in [Vector2i(6, 7), Vector2i(6, 8), Vector2i(5, 7)]:
		if sim.CanBuildAt(cand) and not sim.cells.has(cand):
			return cand
	for mid in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[mid]
		for off in [Vector2i(2, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, -1)]:
			var c: Vector2i = m.cell + off
			if sim.CanBuildAt(c) and not sim.cells.has(c):
				return c
	return INVALID_CELL


func _tutorial_arm_cell() -> Vector2i:
	# 装卸臂放在已有传送带与机关之间
	for bid in sim.belts:
		var b: SimBelt = sim.belts[bid]
		for off in [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0)]:
			var cand: Vector2i = b.cell + off
			if sim.CanBuildAt(cand) and not sim.cells.has(cand):
				for mid in sim.mechanisms:
					if (sim.mechanisms[mid] as SimMechanism).cell.distance_to(cand) <= 1.95:
						return cand
	if String(sim.level.get("id", "")) == "01" and sim.CanBuildAt(Vector2i(5, 7)) and not sim.cells.has(Vector2i(5, 7)):
		return Vector2i(5, 7)
	for mid in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[mid]
		for off in [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(0, 1)]:
			var cand2: Vector2i = m.cell + off
			if sim.CanBuildAt(cand2) and not sim.cells.has(cand2):
				return cand2
	return INVALID_CELL


func _tutorial_unpowered_mech() -> SimMechanism:
	for mid in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[mid]
		if m.crystal_id < 0:
			return m
		var c: SimCrystal = sim.crystals.get(m.crystal_id)
		if c == null or c.charge < 1.0:
			return m
	return null


func _any_powered_mech() -> bool:
	for mid in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[mid]
		if m.crystal_id >= 0:
			var c: SimCrystal = sim.crystals.get(m.crystal_id)
			if c != null and c.charge >= 1.0:
				return true
	return false


func _mech_hits_foot(m: SimMechanism) -> bool:
	if m == null or m.ModifiesGhosts():
		return true
	var pv := sim.PreviewPlacement(Sim.KIND_MECH, m.type_id, m.cell, m.facing)
	for t in pv.get("targets", []):
		if bool(t.get("good", false)):
			return true
	return false


func _first_charged_crystal() -> SimCrystal:
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.slotted_in < 0 and c.ride_belt < 0 and c.cell.x >= 0 and c.charge >= 1.0:
			return c
	return null


func _on_tut_built(_kind: String, _id: int, _cell: Vector2i) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _on_tut_inserted(_mech_id: int, _crystal_id: int) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _on_tut_pulse(_ghost_id: int, _pos: Vector2, _amp: float, _period: float) -> void:
	if _tut_active:
		_tut_pulse_seen = true
		_sync_tutorial(0.0)


func _on_tut_wave_cleared(index: int) -> void:
	if _tut_active and _tut_step == 6 and not sim.incremental and index == 0:
		_finish_tutorial(true)


func _on_tut_enemy_killed(_id: int, _pos: Vector2, _by_clear: bool) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _on_tut_upgrade_purchased(_upgrade_id: String, _new_level: int, _cost: int) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _on_tut_boss_summoned(_tier: int, _enemy_id: int) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _on_tut_tier_advanced(_new_tier: int, _unlocked_ids: Array) -> void:
	if _tut_active:
		_sync_tutorial(0.0)


func _finish_tutorial(completed: bool = false) -> void:
	if not _tut_active:
		return
	_tut_active = false
	_tut_step = -1
	sim.SetPrepHold(false)
	hud.HideTutorial()
	world.HideCellMarker()
	world.HideSecondaryCellMarker()
	_meta["tutorial_done"] = true
	_save.SaveMeta(_meta)
	if completed:
		sfx.Play("discover", -3.0)
		hud.PlayTutorialCompleteBanner()


# ---------------------------------------------------------------------------
# Debug 调试模式控制器（F1 / ` 随时开关，全部经由 Sim 公开接口操作）
# ---------------------------------------------------------------------------

func _toggle_debug() -> void:
	var next_on := not hud.IsDebugOpen()
	GameSession.debug_mode = next_on
	if next_on and hud.IsIntroVisible():
		hud.HideIntro()
		sim.SetPaused(false)
	hud.SetDebugOpen(next_on)
	if next_on:
		_sync_debug_context()
		hud.ShowToast("⚙ Debug 调试模式已开启（F1 / ` 切换）")
	else:
		hud.ShowToast("Debug 调试模式已关闭")


func _sync_debug_context() -> void:
	var mode_str := "EYE" if rig.IsEye() else ("PLAN" if rig.IsPlan() else "BUILD")
	var cam_str := "%s L%d%s pos=(%.1f,%.1f,%.1f) zoom=%d" % [
		mode_str, active_layer, (" [SLICE]" if layer_slice else ""),
		rig.camera.position.x if rig.camera != null else 0.0,
		rig.camera.position.y if rig.camera != null else 0.0,
		rig.camera.position.z if rig.camera != null else 0.0,
		rig.zoom_index,
	]
	hud.SyncDebugState(hover_cell, _selected_cell, cam_str)


func _on_debug_flag_changed(key: String, enabled: bool) -> void:
	match key:
		"god_mode":
			sim.DebugSetGodMode(enabled)
			hud.ShowToast("Debug · 无敌模式：%s" % ("开" if enabled else "关"))
		"free_build":
			sim.DebugSetFreeBuild(enabled)
			hud.ShowToast("Debug · 免费建造：%s" % ("开" if enabled else "关"))
		"inf_energy":
			sim.DebugSetInfiniteEnergy(enabled)
			hud.ShowToast("Debug · 无限鬼能：%s" % ("开" if enabled else "关"))
		"build_anywhere":
			sim.DebugSetBuildAnywhere(enabled)
			world.RefreshOutlawRings()
			hud.ShowToast("Debug · 全图可建：%s" % ("开" if enabled else "关"))
		"overlay":
			hud.ShowToast("Debug · 底部调试条：%s" % ("开" if enabled else "关"))


func _on_debug_action(action: String, payload: Variant) -> void:
	match action:
		"add_budget":
			var amt := int(payload)
			sim.DebugAddBudget(amt)
			hud.ShowToast("Debug · 预算 +%d（当前 %d）" % [amt, sim.economy.budget])
		"unlock_all":
			var n := sim.DebugUnlockAll()
			hud.ShowToast("Debug · 已解锁全部图纸（新增 %d 项）" % n)
		"refill_crystals":
			var n2 := sim.DebugRefillAllCrystals()
			hud.ShowToast("Debug · 已补满 %d 颗鬼晶电量" % n2)
		"spawn_crystal":
			var pref := hover_cell if sim.grid.InField(hover_cell) else Vector2i(int(sim.grid.width * 0.5), int(sim.grid.height * 0.5))
			var cr := sim.DebugSpawnChargedCrystal(pref)
			if bool(cr.get("ok", false)):
				hud.ShowToast("Debug · 在 %s 生成了满电鬼晶" % str(cr.get("cell", pref)))
			else:
				hud.ShowToast("Debug · 场上已满，无法生成鬼晶")
		"trigger_resonance":
			sim.DebugTriggerResonance()
			hud.ShowToast("Debug · 已手动触发机器共振！")
		"expand_territory":
			var er := sim.ExpandTerritory(int(payload))
			if bool(er.get("ok", false)):
				rig.RebindLimits(sim.grid)
				hud.ShowToast("Debug · 领地已扩张至 %d×%d" % [sim.grid.build_rect.size.x, sim.grid.build_rect.size.y])
		"unlock_codex_all":
			if _codex != null:
				for entry in Codex.DISCOVERIES:
					_codex.Unlock(String(entry["id"]))
				for gid in Codex.GHOST_MYSTERIES.keys():
					_codex.UnlockGhost(String(gid))
				_meta["discoveries"] = _codex.ExportList()
				_meta["discovered_ghosts"] = _codex.ExportGhostList()
				_meta["ghost_intel"] = _codex.ExportGhostIntel()
				_save.SaveMeta(_meta)
				hud.SyncMeta(_meta)
				hud.ShowToast("Debug · 工场手记与 %d 种怪机器已全部破译！" % Codex.GHOST_MYSTERIES.size())
		"reset_codex":
			if _codex != null:
				_codex.LoadList([])
				_codex.LoadGhostList([])
				_codex.LoadGhostIntel({})
				_meta["discoveries"] = []
				_meta["discovered_ghosts"] = []
				_meta["ghost_intel"] = {}
				_save.SaveMeta(_meta)
				hud.SyncMeta(_meta)
				hud.ShowToast("Debug · 已重置全部手记与怪机器破译记录")
		"set_speed":
			_speed_mult = clampf(float(payload), 0.1, 16.0)
			hud.SetSpeedMult(_speed_mult)
			hud.ShowToast("Debug · 模拟流速：%s×" % DebugPanel._fmt_speed(_speed_mult))
		"toggle_pause":
			_toggle_pause()
		"step_tick":
			sim.DebugStepTick()
			hud.ShowToast("Debug · 单步推进 +1 Tick（t=%.2fs）" % sim.time)
		"skip_prep":
			_skip_prep()
		"toggle_prep_hold":
			if sim.waves.state == SimWaves.PREP:
				sim.SetPrepHold(not sim.prep_hold)
				hud.ShowToast("Debug · 试机锁定：%s" % ("开" if sim.prep_hold else "关"))
			else:
				hud.ShowToast("Debug · 仅在波次准备阶段可切换试机锁定")
		"clear_enemies":
			var k := sim.DebugClearEnemies()
			hud.ShowToast("Debug · 已清除 %d 只魅" % k)
		"skip_wave":
			var sr := sim.DebugSkipWave()
			if bool(sr.get("ok", false)):
				hud.ShowToast("Debug · 已跳过第 %d 波并发放奖励" % (int(sr.get("cleared_wave", 0)) + 1))
			else:
				hud.ShowToast("Debug · 当前无法跳波（%s）" % String(sr.get("reason", "")))
		"reset_breaches":
			sim.DebugResetBreaches()
			hud.ShowToast("Debug · 漏怪计数已归零")
		"enter_endless":
			if sim.run_state == Sim.PLAYING:
				sim.DebugForceWin()
			_enter_endless()
		"force_win":
			sim.DebugForceWin()
		"force_fail":
			sim.DebugForceFail("breaches")
		"spawn_enemy":
			_debug_spawn_enemy(String(payload))
		"load_level":
			var lid := String(payload)
			if not GameData.Level(lid).is_empty():
				GameSession.current_level = lid
				GameSession.autostart = true
				GameSession.debug_mode = true
				_meta["current_level"] = lid
				_save.SaveMeta(_meta)
				get_tree().reload_current_scene()
		"load_modifier":
			GameSession.modifier_id = String(payload)
			GameSession.autostart = true
			GameSession.debug_mode = true
			get_tree().reload_current_scene()
		"preset_duo":
			_debug_build_duo_preset()
		"preset_behemoth":
			if String(sim.level.get("id", "")) != "03":
				hud.ShowToast("Debug · 庞然大物需要第三夜立体高塔，正在跳转第三夜…")
				GameSession.current_level = "03"
				GameSession.autostart = true
				GameSession.debug_mode = true
				get_tree().reload_current_scene()
			else:
				var br := Behemoth.Build(sim)
				hud.ShowToast("Debug · 立体庞然大物建造完成（成功 %d 项）" % int(br.get("built", 0)))
		"clear_board":
			var rm := sim.DebugClearBoard()
			_clear_selection()
			hud.ShowToast("Debug · 已清空全场 %d 个实体" % rm)
		"restore_snapshot":
			_request_restore()
		"restart_level":
			GameSession.autostart = true
			GameSession.debug_mode = true
			get_tree().reload_current_scene()
		"return_title":
			_return_to_title()
		"start_tutorial":
			_start_tutorial(0)
		"reset_tutorial_flag":
			_meta["tutorial_done"] = false
			_save.SaveMeta(_meta)
			hud.ShowToast("Debug · 已重置 tutorial_done = false")
		"jump_tutorial":
			_tut_jump_step(int(payload))
		"reset_save":
			_meta = SaveService.DefaultMeta()
			_save.SaveMeta(_meta)
			if _codex != null:
				_codex.LoadList([])
				_codex.LoadGhostList([])
				_codex.LoadGhostIntel({})
			hud.SyncMeta(_meta)
			hud.ShowToast("Debug · 全部元存档已恢复出厂默认")
		"set_layer":
			_set_active_layer(int(payload), true)
		"toggle_slice":
			_toggle_layer_slice()
		"art_audit":
			ArtRegistry.ClearCache()
			var rep := ArtRegistry.AuditReport()
			var c: Dictionary = rep.get("counts", {})
			print(ArtRegistry.FormatAuditReport())
			hud.ShowToast("美术自检：3D %d · 2.5D %d · 占位 %d · UI图标 %d/%d · 音频 %d（详情见控制台）" % [
				int(c.get("scene", 0)), int(c.get("sprite", 0)),
				int(c.get("procedural", 0)), int(c.get("ui_icons", 0)),
				int(c.get("ui_icons_total", 0)), int(c.get("audio", 0)),
			])
		"toast":
			hud.ShowToast(String(payload))


func _debug_spawn_enemy(kind: String) -> void:
	var r := maxf(5.8, minf(sim.spawn_radius, sim.grid.FieldRadius() * 0.92))
	match kind:
		"normal":
			sim.SpawnEnemy(Vector2(-r, 0.0), 50.0, 0.55, 1.0, false)
			hud.ShowToast("Debug · 西侧刷出 1 只普通魅")
		"fast":
			sim.SpawnEnemy(Vector2(-r, 0.0), 26.0, 0.98, 1.0, false)
			hud.ShowToast("Debug · 西侧刷出 1 只疾魅")
		"armored":
			sim.SpawnEnemy(Vector2(-r, 0.0), 120.0, 0.42, 0.4, false)
			hud.ShowToast("Debug · 西侧刷出 1 只甲魅（0.4 重甲）")
		"boss":
			sim.SpawnEnemy(Vector2(-r, 0.0), 300.0, 0.20, 0.2, true)
			hud.ShowToast("Debug · 西侧刷出 1 只魅王（Boss）")
		"quad":
			for deg in [0.0, 90.0, 180.0, 270.0]:
				var a := deg_to_rad(float(deg))
				sim.SpawnEnemy(Vector2(cos(a), sin(a)) * r, 55.0, 0.55, 1.0, false)
			hud.ShowToast("Debug · 四向各刷出 1 只魅")
		"dummy":
			var p := sim.grid.CellToWorld(hover_cell) if sim.grid.InField(hover_cell) else Vector2(-2.0, 1.5)
			sim.SpawnEnemy(p, 500.0, 0.0, 1.0, false)
			hud.ShowToast("Debug · 已生成 500HP 静止测试木桩魅")


func _debug_build_duo_preset() -> void:
	sim.DebugAddBudget(140)
	sim.economy.Unlock("waver")
	sim.economy.Unlock("pusher")
	sim.economy.Unlock("belt")
	sim.economy.Unlock("arm")
	sim.economy.Unlock("crystal")
	var cx := clampi(3, sim.grid.build_rect.position.x, sim.grid.build_rect.end.x - 5)
	var cy := clampi(8, sim.grid.build_rect.position.y + 1, sim.grid.build_rect.end.y - 2)
	if String(sim.level.get("id", "")) != "01":
		cx = sim.grid.build_rect.position.x + 1
		cy = int((sim.grid.build_rect.position.y + sim.grid.build_rect.end.y) * 0.5)
	if not sim.cells.has(Vector2i(cx, cy)):
		sim.Build("ghost", "waver", Vector2i(cx, cy), 0)
	if not sim.cells.has(Vector2i(cx, cy - 1)):
		sim.Build("ghost", "waver", Vector2i(cx, cy - 1), 0)
	if not sim.cells.has(Vector2i(cx + 1, cy)):
		sim.Build("mechanism", "pusher", Vector2i(cx + 1, cy), 2)
	if not sim.cells.has(Vector2i(cx + 1, cy - 1)):
		sim.Build("mechanism", "pusher", Vector2i(cx + 1, cy - 1), 2)
	# 给两台机关上电
	for mc in [Vector2i(cx + 1, cy), Vector2i(cx + 1, cy - 1)]:
		var me := sim.CellEntity(mc)
		if String(me.get("kind", "")) == Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(int(me.get("id", -1)))
			if m != null and m.crystal_id < 0:
				var sc := sim.DebugSpawnChargedCrystal(Vector2i(cx + 2, cy - 1))
				if bool(sc.get("ok", false)):
					var ccell: Vector2i = sc.get("cell", INVALID_CELL)
					if bool(sim.PickCrystal(ccell).get("ok", false)):
						sim.InsertHeld(mc)
	# 搭建 6 格闭合传送带回环 + 装卸臂（青箭朝北从 (cx+3, cy-1) 取满晶、琥珀尾朝南向 (cx+3, cy+1) 吐空晶）
	var arm_cell := Vector2i(cx + 2, cy)
	if sim.cells.has(arm_cell):
		sim.RemoveAt(arm_cell, true)
	sim.Build("swapper", "arm", arm_cell, 3)
	var loop := [
		[Vector2i(cx + 3, cy + 1), 3],
		[Vector2i(cx + 3, cy), 3],
		[Vector2i(cx + 3, cy - 1), 0],
		[Vector2i(cx + 4, cy - 1), 1],
		[Vector2i(cx + 4, cy), 1],
		[Vector2i(cx + 4, cy + 1), 2],
	]
	for item in loop:
		var bc: Vector2i = item[0]
		if sim.cells.has(bc):
			sim.RemoveAt(bc, true)
		sim.Build("belt", "belt", bc, int(item[1]))
	# 往轨道里放 2 颗满电鬼晶形成永动循环
	for drop_cell in [Vector2i(cx + 3, cy - 1), Vector2i(cx + 4, cy)]:
		var sc2 := sim.DebugSpawnChargedCrystal(Vector2i(cx + 2, cy - 2))
		if bool(sc2.get("ok", false)):
			var cc2: Vector2i = sc2.get("cell", INVALID_CELL)
			if bool(sim.PickCrystal(cc2).get("ok", false)):
				sim.DropHeld(drop_cell)
	sim.DebugRefillAllCrystals()
	if rig.IsEye():
		_exit_eye()
	hud.ShowToast("Debug · 已搭建「双翘脚鬼 + 6 格自转传送带 + 装卸臂」清场示范阵！")


func _on_next_level(level_id: String) -> void:
	if level_id.is_empty():
		return
	GameSession.current_level = level_id
	GameSession.modifier_id = ""
	GameSession.autostart = true
	_meta["current_level"] = level_id
	_save.SaveMeta(_meta)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


## 回到城邦工场开头重新开始（会清掉当前夜规）。
func _on_first_night() -> void:
	GameSession.current_level = "inc"
	GameSession.modifier_id = ""
	GameSession.autostart = true
	_meta["current_level"] = "inc"
	_save.SaveMeta(_meta)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().reload_current_scene()


## 换一条夜规重打当前关卡（在 Data/modifiers.json 里循环）。
func _on_variant_restart() -> void:
	GameSession.autostart = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var mods := GameData.Modifiers()
	if mods.is_empty():
		get_tree().reload_current_scene()
		return
	var ids: Array = []
	for m in mods:
		ids.append(String(m.get("id", "")))
	var index := ids.find(GameSession.modifier_id)
	GameSession.modifier_id = String(ids[(index + 1) % ids.size()])
	get_tree().reload_current_scene()


var _restore_pending: bool = false


func _request_restore() -> void:
	_restore_pending = true


func _flush_requested_restore() -> void:
	if not _restore_pending:
		return
	_restore_pending = false
	_clear_selection()
	_clear_build()
	_set_dismantle_mode(false, false)
	sim.RestoreSnapshot()
	_accum = 0.0
	hud.HideOverlay()
	hud.ShowToast("已回溯到上一波")


# ---------------------------------------------------------------------------
# 元进度：只存「最佳波次 / 累计通关」这类跨局数据，不存波次中途状态。
# ---------------------------------------------------------------------------

## 支持 `-- --level=02` 直接载入某一夜（调试 / 验证用）。
func _requested_level() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			return arg.substr("--level=".length())
	# 开发场景固定关卡，避免存档里的 current_level 把测试带偏
	var dev_levels := {
		"--dev-shot": "01", "--dev-smoke": "01", "--dev-input": "01",
		"--dev-tutorial": "01", "--dev-tutorial-flow": "01", "--dev-debug": "01", "--dev-help": "01",
		"--dev-resonance": "01", "--dev-shot-variant": "01",
		"--dev-select": "01", "--dev-held": "01", "--dev-crystal": "01",
		"--dev-click-card": "01",
		"--dev-shot2": "02", "--dev-link": "02",
		"--dev-shot3": "03", "--dev-eye": "03", "--dev-plan": "03",
		"--dev-gallery": "03", "--dev-behemoth": "03",
		"--dev-balance": "03", "--dev-art": "03",
		"--dev-shot4": "03", "--dev-vertical": "03",
		"--dev-inc-shot": "inc",
	}
	for arg in OS.get_cmdline_user_args():
		if dev_levels.has(arg):
			return String(dev_levels[arg])
	return ""


func _requested_modifier() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--modifier="):
			return arg.substr("--modifier=".length())
	return ""


func _setup_progress() -> void:
	sim.events.WaveCleared.connect(_on_wave_cleared_progress)
	sim.events.RunCleared.connect(_on_run_cleared_progress)
	sim.events.EnemyKilled.connect(_on_enemy_killed_fx)
	sim.events.EnemyBreached.connect(func(_id: int, _total: int): _shake(0.10))
	sim.events.RunFailed.connect(func(_reason: String):
		_shake(0.30)
		_on_run_ended_cleanup()
	)
	sim.events.RunCleared.connect(func():
		_shake(0.16)
		_on_run_ended_cleanup()
	)
	sim.events.ResonanceBurst.connect(_on_resonance_burst_fx)


## 关卡结束时统一释放鼠标锁定、清掉拖拽/选中/教程残留，确保结算面板与快捷键畅通无阻。
func _on_run_ended_cleanup() -> void:
	_end_rmb_look()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_exit_plan()
	_set_dismantle_mode(false, false)
	_clear_build()
	_clear_selection()
	_drag_from = INVALID_CELL
	_drag_active = false
	_crystal_drag_from = INVALID_CELL
	_belt_drag_last = INVALID_CELL
	world.SetDragPreview(INVALID_CELL, INVALID_CELL, false)
	world.HideCellMarker()


## 越线抹杀时给「瞬间顿帧 + 镜头重震」的纯粹体感反馈（不弹文字横幅）。
func _on_enemy_killed_fx(_id: int, _pos: Vector2, by_clear: bool) -> void:
	if by_clear:
		_slowmo = maxf(_slowmo, 0.36)
		_shake(0.28)
	else:
		_shake(0.045)


func _on_resonance_burst_fx(_pos: Vector2, _amp: float, _radius: float) -> void:
	_slowmo = maxf(_slowmo, 0.30)
	_shake(0.45)


func _on_wave_cleared_progress(index: int) -> void:
	if _counted_waves.has(index):
		return
	_counted_waves[index] = true
	_meta["best_wave"] = maxi(int(_meta.get("best_wave", 0)), index + 1)
	if sim.IsEndless():
		_meta["best_endless_wave"] = maxi(int(_meta.get("best_endless_wave", 0)), index + 1)
	var st: Dictionary = _meta.get("stats", {})
	st["cleared_waves"] = int(st.get("cleared_waves", 0)) + 1
	_meta["stats"] = st
	_save.SaveMeta(_meta)


func _on_run_cleared_progress() -> void:
	var st: Dictionary = _meta.get("stats", {})
	st["runs"] = int(st.get("runs", 0)) + 1
	_meta["stats"] = st
	var cleared_map: Dictionary = _meta.get("cleared_levels", {})
	var lid := String(sim.level.get("id", "01"))
	var prev: Dictionary = cleared_map.get(lid, {}) if cleared_map.get(lid) is Dictionary else {}
	var mods: Array = prev.get("modifiers", []).duplicate()
	var mod_id := String(sim.level.get("active_modifier", {}).get("id", ""))
	if not mod_id.is_empty() and not mods.has(mod_id):
		mods.append(mod_id)
	var best_b := mini(int(prev.get("best_breaches", 999)), sim.breaches)
	var report_tags := NightReport.Tags(sim.stats, sim.breaches)
	cleared_map[lid] = {
		"tags": report_tags,
		"best_breaches": best_b,
		"modifiers": mods,
	}
	_meta["cleared_levels"] = cleared_map
	# 按难度独立记录通关进度（standard / tight / solo / rush 互不混淆）
	var by_mod: Dictionary = _meta.get("cleared_by_mod", {}) if _meta.get("cleared_by_mod") is Dictionary else {}
	var mod_key := "standard" if mod_id.is_empty() else mod_id
	var bucket: Dictionary = by_mod.get(mod_key, {}) if by_mod.get(mod_key) is Dictionary else {}
	var prev_m: Dictionary = bucket.get(lid, {}) if bucket.get(lid) is Dictionary else {}
	bucket[lid] = {
		"tags": report_tags,
		"best_breaches": mini(int(prev_m.get("best_breaches", 999)), sim.breaches),
	}
	by_mod[mod_key] = bucket
	_meta["cleared_by_mod"] = by_mod
	var next_id := String(sim.level.get("next_level", ""))
	if not next_id.is_empty() and not GameData.Level(next_id).is_empty():
		_meta["current_level"] = next_id
	_save.SaveMeta(_meta)
	hud.SyncMeta(_meta)


# ---------------------------------------------------------------------------
# 开发用：无头冒烟 / 截图
# ---------------------------------------------------------------------------

func _run_dev_args() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--dev-shot"):
		_dev_shot()
	elif args.has("--dev-smoke"):
		_dev_smoke()
	elif args.has("--dev-input"):
		_dev_input()
	elif args.has("--dev-tutorial"):
		_dev_tutorial_shot()
	elif args.has("--dev-tutorial-flow"):
		_dev_tutorial_flow()
	elif args.has("--dev-debug"):
		_dev_debug_shot()
	elif args.has("--dev-help"):
		_dev_help_shot()
	elif args.has("--dev-resonance"):
		_dev_resonance_shot()
	elif args.has("--dev-shot2"):
		_dev_shot2()
	elif args.has("--dev-shot3"):
		_dev_shot3()
	elif args.has("--dev-shot4"):
		_dev_shot4()
	elif args.has("--dev-gallery"):
		_dev_gallery()
	elif args.has("--dev-shot-variant"):
		_dev_shot_variant()
	elif args.has("--dev-behemoth"):
		_dev_behemoth()
	elif args.has("--dev-eye"):
		_dev_eye()
	elif args.has("--dev-plan"):
		_dev_plan()
	elif args.has("--dev-balance"):
		_dev_balance()
	elif args.has("--dev-select"):
		_dev_select()
	elif args.has("--dev-held"):
		_dev_held()
	elif args.has("--dev-click-card"):
		_dev_click_card()
	elif args.has("--dev-link"):
		_dev_link()
	elif args.has("--dev-crystal"):
		_dev_crystal()
	elif args.has("--dev-vertical"):
		_dev_vertical()
	elif args.has("--dev-art"):
		_dev_art()
	elif args.has("--dev-inc-shot"):
		_dev_inc_shot()


## 庞然大物：在第三夜上把参考机器一次搭好，跑一段并截图。
## 这是「内容上限」的可执行证明：同一个 Build，测试里也在跑。
func _dev_behemoth() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	var built := Behemoth.Build(sim)
	print("DEV_BEHEMOTH built=%d failed=%s" % [int(built["built"]), str(built["failed"])])
	for i in 10:
		await get_tree().create_timer(3.0).timeout
		var r := Behemoth.Report(sim)
		print("DEV_BEHEMOTH t=%.0f standing=%d/%d pulses=%d belt=%d loader=%d hot=%d kill=%d clear=%d breach=%d" % [
			float(r["time"]), int(r["standing"]), int(r["ghosts"]), int(r["pulses"]),
			int(r["belt_transfers"]), int(r["loader_swaps"]), int(r["hot_cells"]),
			int(r["killed"]), int(r["cleared_killed"]), int(r["breaches"]),
		])
	await _save_shot("behemoth")
	# 近距离：等六只鬼都立正（机器从换料抖动里恢复）再拍，看核心的十字与两条带子
	rig.zoom_index = 2
	rig.focus = Vector2(0.0, 0.0)
	for i in 80:
		await get_tree().create_timer(0.1).timeout
		var standing := 0
		for gid in sim.ghosts:
			if sim.ghosts[gid].standing:
				standing += 1
		if standing >= 6:
			break
	await _save_shot("behemoth_close")
	get_tree().quit(0)


## 端到端验证「按住鬼 → 拖到另一格 → 松开」这条输入链。
func _dev_input() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	await get_tree().create_timer(0.2).timeout
	var ghost: SimGhost = sim.ghosts.values()[0]
	var from_cell := ghost.cell
	var to_cell := Vector2i(from_cell.x + 2, from_cell.y - 1)
	var from_pos := _screen_of_cell(from_cell)
	var to_pos := _screen_of_cell(to_cell)
	_parse_click(from_pos, true)
	await get_tree().process_frame
	_parse_click(to_pos, false)
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := ghost.cell == to_cell
	print("DEV_INPUT from=%s target=%s result=%s moved=%s" % [
		str(from_cell), str(to_cell), str(ghost.cell), str(ok),
	])
	get_tree().quit(0 if ok else 1)


func _dev_tutorial_shot() -> void:
	# 拍 7 步新手教程（步骤 2：造第一台顶足机关 + 底部卡片聚焦气泡 + 3D 能量光柱信标）。
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	_start_tutorial(1)
	await get_tree().create_timer(0.6).timeout
	await _save_shot("tutorial")
	get_tree().quit(0)


func _dev_tutorial_flow() -> void:
	# 验证 7 步引导流：步骤 2 建机关 → 步骤 3 双信标插晶 → 步骤 4 脉冲闭环 → 步骤 6 传送带/装卸臂轨道。
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	_start_tutorial(1)
	await get_tree().create_timer(0.4).timeout
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	await get_tree().create_timer(0.45).timeout
	await _save_shot("tutorial_step2")
	if bool(sim.PickCrystal(Vector2i(5, 8)).get("ok", false)):
		sim.InsertHeld(Vector2i(4, 8))
	await get_tree().create_timer(1.4).timeout
	await _save_shot("tutorial_step3")
	_tut_jump_step(5)
	await get_tree().create_timer(0.45).timeout
	await _save_shot("tutorial_step5_auto")
	get_tree().quit(0)


func _dev_debug_shot() -> void:
	# 拍 Debug 调试模式（主控制台 + 双鬼清场示范 + 实时调试叠加条 + 监视器分页）。
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPaused(false)
	hud.SetDebugOpen(true)
	_debug_build_duo_preset()
	await get_tree().create_timer(1.6).timeout
	_dev_hover_cell = Vector2i(3, 8)
	_sync_debug_context()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("debug_cheats")
	hud.debug_panel._switch_tab("watch")
	await get_tree().create_timer(0.35).timeout
	await _save_shot("debug_watch")
	get_tree().quit(0)


func _dev_help_shot() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	hud.ToggleHelp()
	await get_tree().create_timer(0.3).timeout
	await _save_shot("help")
	get_tree().quit(0)


func _dev_resonance_shot() -> void:
	# 三只同频翘脚鬼一起脉冲，拍下「机器共振」的大波段。
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	hud.HideIntro()
	sim.SetPaused(false)
	sim.economy.budget = maxi(sim.economy.budget, 120)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	sim.PickCrystal(Vector2i(5, 8))
	sim.InsertHeld(Vector2i(4, 8))
	sim.Build("ghost", "waver", Vector2i(6, 8), 0)
	sim.Build("mechanism", "pusher", Vector2i(7, 8), 2)
	sim.PickCrystal(Vector2i(5, 6))
	sim.InsertHeld(Vector2i(7, 8))
	sim.Build("ghost", "waver", Vector2i(9, 8), 0)
	sim.Build("mechanism", "pusher", Vector2i(10, 8), 2)
	var res := sim.Build("crystal", "crystal", Vector2i(9, 6))
	var c: SimCrystal = sim.crystals.get(int(res.get("id", -1)))
	if c != null:
		c.charge = 5.0
	sim.PickCrystal(Vector2i(9, 6))
	sim.InsertHeld(Vector2i(10, 8))
	sim.SpawnEnemy(Vector2(3.0, 0.0), 120.0, 0.0)
	var start_time := sim.time
	while sim.time - start_time < 3.0:
		await get_tree().process_frame
		if int(sim.stats.get("resonance_bursts", 0)) >= 1:
			break
	await get_tree().create_timer(0.06).timeout
	await _save_shot("resonance")
	get_tree().quit(0)


func _dev_shot_variant() -> void:
	# 夜规结算面板：拍「约束 + 夜间报告 + 换约束重打」
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.stats = {
		"pulses": 38, "killed": 12, "cleared_killed": 4, "breached": 0,
		"built": 10, "spent": 50, "manual_inserts": 9, "auto_swaps": 2, "moves": 1,
	}
	sim._win()
	await get_tree().create_timer(0.4).timeout
	await _save_shot("variant_victory")
	get_tree().quit(0)


## 内容陈列：把全部 13 种核心鬼 / 机关 / 机架 / 轨道 / 装卸臂摆出来拍一张。
func _dev_gallery() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPaused(false)
	sim.DebugClearBoard()
	sim.economy.budget = 5000
	sim.DebugUnlockAll()
	sim.ExpandTerritory(5)
	var ghosts := ["waver", "relay", "hammer", "pendulum", "anchor"]
	for i in ghosts.size():
		sim.Build("ghost", ghosts[i], Vector2i(3 + i * 2, 5), 0)
	var mechs := ["pusher", "crank", "lifter"]
	for i in mechs.size():
		sim.Build("mechanism", mechs[i], Vector2i(4 + i * 2, 8), 0)
		sim.Build("crystal", "crystal", Vector2i(4 + i * 2, 9), 0)
	sim.Build("deck", "gantry", Vector2i(10, 8), 0, 1)
	sim.Build("belt", "belt", Vector2i(4, 11), 0)
	sim.Build("belt", "belt", Vector2i(5, 11), 0)
	sim.Build("belt", "elevator", Vector2i(7, 11), 0)
	sim.Build("swapper", "arm", Vector2i(9, 11), 3)
	rig.focus = Vector2(0.0, 0.2)
	rig.zoom_index = 2
	await get_tree().create_timer(1.0).timeout
	await _save_shot("gallery")
	get_tree().quit(0)


## 第三夜立体机关验收：顶升机直顶二层鬼 / 二层锤鬼高空砸一层摆锤 / 升降梯提晶 / 3 层叠构。
func _dev_vertical() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	sim.economy.budget = maxi(sim.economy.budget, 300)

	# 1) 给 L0 顶升机关 (6,6,0) 插晶 → 穿过龙门机架把 L1 翘脚鬼 (6,6,1) 顶正
	if bool(sim.PickCrystal(Vector2i(6, 5), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(6, 6), 0)
	# 2) 给 L1 顶足机关 (5,8,1) 插晶 → 推倒 L1 锤鬼 (5,9,1) 高空重锤砸向 L0 摆锤 (6,9,0)！
	if bool(sim.PickCrystal(Vector2i(5, 6), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(5, 8), 1)
	# 3) 在东侧叠一对 L0+L1 双层翘脚鬼 + L2 接力鬼 + L0 升降梯送晶上二层
	sim.Build("deck", "gantry", Vector2i(8, 8), 0, 1)
	sim.Build("deck", "gantry", Vector2i(9, 8), 0, 1)
	sim.Build("ghost", "waver", Vector2i(8, 8), 0, 0)
	sim.Build("mechanism", "pusher", Vector2i(9, 8), 2, 0)
	sim.Build("ghost", "waver", Vector2i(8, 8), 0, 1)
	sim.Build("mechanism", "pusher", Vector2i(9, 8), 2, 1)
	sim.Build("deck", "gantry", Vector2i(8, 8), 0, 2)
	sim.Build("ghost", "relay", Vector2i(8, 8), 0, 2)
	for target_m in [[Vector2i(9, 8), 0], [Vector2i(9, 8), 1]]:
		var sc := sim.DebugSpawnChargedCrystal(Vector2i(9, 7), "crystal", 0)
		if bool(sc.get("ok", false)):
			if bool(sim.PickCrystal(sc["cell"], int(sc["layer"])).get("ok", false)):
				sim.InsertHeld(target_m[0], int(target_m[1]))
	if bool(sim.PickCrystal(Vector2i(8, 6), 1).get("ok", false)):
		sim.DropHeld(Vector2i(7, 5), 0)
	sim.Build("belt", "belt", Vector2i(8, 6), 0, 1)
	var sc2 := sim.DebugSpawnChargedCrystal(Vector2i(7, 6), "crystal", 0)
	if bool(sc2.get("ok", false)):
		if bool(sim.PickCrystal(sc2["cell"], int(sc2["layer"])).get("ok", false)):
			sim.DropHeld(Vector2i(8, 6), 0)

	rig.focus = Vector2(0.0, 0.2)
	rig.zoom_index = 2
	await get_tree().create_timer(2.6).timeout
	var pend_pulses := 0
	var l1_standing := 0
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if g.type_id == "pendulum":
			pend_pulses += g.pulse_total
		if g.layer >= 1 and g.standing:
			l1_standing += 1
	print("DEV_VERTICAL decks=%d l1_standing=%d strikes=%d pend_pulses=%d peak=%.2f" % [
		sim.decks.size(), l1_standing, int(sim.stats.get("strikes", 0)), pend_pulses, sim.ResonanceIndex(),
	])
	await _save_shot("vertical_overview")

	_set_active_layer(1, false)
	_select_build("deck", "gantry")
	_dev_hover_cell = Vector2i(7, 7)
	await get_tree().create_timer(0.35).timeout
	await _save_shot("vertical_l1")
	_dev_hover_cell = INVALID_CELL
	_clear_build()
	world.SetPlacementPreview({}, INVALID_CELL, 0, false)

	_set_active_layer(0, false)
	_toggle_layer_slice()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("vertical_slice")
	_toggle_layer_slice()

	_enter_eye_smart(false)
	rig.MoveEyeTo(Vector2i(7, 11), sim.grid, 1.55)
	var look_pt := Vector3(sim.grid.CellToWorld(Vector2i(7, 7)).x, 1.55, sim.grid.CellToWorld(Vector2i(7, 7)).y)
	var d := look_pt - rig.eye_pos
	rig.eye_yaw = atan2(-d.x, -d.z)
	rig.eye_pitch = 0.04
	await get_tree().create_timer(0.4).timeout
	await _save_shot("vertical_eye")
	_exit_eye()
	hud.ShowIntro()
	hud.ShowStageSelect()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("vertical_stage_select")
	get_tree().quit(0)


## 美术陈列室与资产接入自检：打印所有槽位状态，并排布全 13 种精简蓝图 + 3 层叠构塔 + 4 种魅。
func _dev_art() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	hud.HideIntro()
	sim.SetPaused(true)
	print(ArtRegistry.FormatAuditReport())
	sim.DebugClearBoard()
	sim.economy.budget = 9999
	sim.DebugUnlockAll()
	sim.ExpandTerritory(5)

	var ghosts := ["waver", "relay", "hammer", "pendulum", "anchor"]
	for i in ghosts.size():
		sim.Build("ghost", ghosts[i], Vector2i(3 + i * 2, 4), 0, 0)
	var mechs := ["pusher", "crank", "lifter"]
	for i in mechs.size():
		sim.Build("mechanism", mechs[i], Vector2i(4 + i * 2, 7), 0, 0)
	sim.Build("belt", "belt", Vector2i(4, 10), 0, 0)
	sim.Build("belt", "elevator", Vector2i(6, 10), 0, 0)
	sim.Build("swapper", "arm", Vector2i(8, 10), 3, 0)
	sim.Build("crystal", "crystal", Vector2i(10, 10), 0, 0)
	# 3 层立体样本塔（L0 顶升机 -> L1 翘脚鬼 -> L2 接力鬼）
	sim.Build("deck", "gantry", Vector2i(12, 7), 0, 1)
	sim.Build("deck", "gantry", Vector2i(12, 7), 0, 2)
	sim.Build("mechanism", "lifter", Vector2i(12, 7), 0, 0)
	sim.Build("ghost", "waver", Vector2i(12, 7), 0, 1)
	sim.Build("ghost", "relay", Vector2i(12, 7), 0, 2)
	# 4 种魅样本
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(3, 12)), 50.0, 0.55, 1.0, false)
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(6, 12)), 30.0, 0.95, 1.0, false)
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(9, 12)), 120.0, 0.42, 0.4, false)
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(12, 12)), 300.0, 0.20, 0.2, true)

	rig.focus = Vector2(0.0, 0.2)
	rig.zoom_index = 2
	await get_tree().create_timer(0.6).timeout
	await _save_shot("art_showcase")
	get_tree().quit(0)


## 面板与系统验收：验证手记、设置抽屉、放置预览与无尽守夜。
func _dev_shot4() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.4).timeout
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	if bool(sim.PickCrystal(Vector2i(6, 5), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(6, 6), 0)
	if bool(sim.PickCrystal(Vector2i(5, 6), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(5, 8), 1)
	await get_tree().create_timer(2.4).timeout
	await _save_shot("night3_linkage")

	_select_build("ghost", "waver")
	_dev_hover_cell = Vector2i(8, 8)
	await get_tree().create_timer(0.25).timeout
	await _save_shot("night3_preview")
	_dev_hover_cell = INVALID_CELL
	_clear_build()
	world.SetPlacementPreview({}, INVALID_CELL, 0, false)

	hud.ToggleCodex("discoveries")
	await get_tree().create_timer(0.25).timeout
	await _save_shot("codex")
	hud.ToggleCodex()

	hud.ToggleMenu()
	await get_tree().create_timer(0.25).timeout
	await _save_shot("menu")
	hud.ToggleMenu()

	sim.SetPrepHold(false)
	sim._win()
	await get_tree().create_timer(0.2).timeout
	_enter_endless()
	_toggle_speed()
	await get_tree().create_timer(0.35).timeout
	print("DEV_SHOT4 endless=%s wave=%d discoveries=%d ghosts_disc=%d links=%d" % [
		str(sim.IsEndless()), sim.waves.next_index,
		_codex.Count(), _codex.GhostDiscoveredCount(), sim.links.size(),
	])
	await _save_shot("endless")
	get_tree().quit(0)


func _dev_shot2() -> void:
	# 第二夜（机巧联动）：北侧翘脚鬼唤醒接力鬼，南侧顶足推倒锤鬼重锤摆锤鬼 + 轨道供能。
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	await _save_shot("night2_intro")
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	sim.Build("mechanism", "pusher", Vector2i(5, 4), 2)
	if bool(sim.PickCrystal(Vector2i(6, 4)).get("ok", false)):
		sim.InsertHeld(Vector2i(5, 4))
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 0)
	if bool(sim.PickCrystal(Vector2i(4, 7)).get("ok", false)):
		sim.InsertHeld(Vector2i(4, 8))
	sim.Build("belt", "belt", Vector2i(5, 3), 0)
	sim.Build("belt", "belt", Vector2i(6, 3), 1)
	sim.Build("swapper", "arm", Vector2i(6, 4), 3)
	await get_tree().create_timer(2.6).timeout
	await _save_shot("night2")
	get_tree().quit(0)


## 第三夜（叠构高塔）：拍开局紧凑领地、双层联动，以及领地外越界哨站。
func _dev_shot3() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	await _save_shot("night3_intro")
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	sim.economy.budget = maxi(sim.economy.budget, 200)
	if bool(sim.PickCrystal(Vector2i(6, 5), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(6, 6), 0)
	if bool(sim.PickCrystal(Vector2i(5, 6), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(5, 8), 1)
	# 越界哨站：领地外立一只翘脚鬼 + 顶足机关，脚下亮红环
	sim.Build("ghost", "waver", Vector2i(2, 7), 0, 0)
	sim.Build("mechanism", "pusher", Vector2i(3, 7), 2, 0)
	var sc := sim.DebugSpawnChargedCrystal(Vector2i(3, 6), "crystal", 0)
	if bool(sc.get("ok", false)):
		if bool(sim.PickCrystal(sc["cell"], 0).get("ok", false)):
			sim.InsertHeld(Vector2i(3, 7), 0)
	await get_tree().create_timer(2.4).timeout
	await _save_shot("night3")
	get_tree().quit(0)


## 幽灵视角：在第三夜搭好参考机器，站到核心旁边平视它；顺便验证 W 是往前走。
func _dev_eye() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	Behemoth.Build(sim)
	await get_tree().create_timer(2.4).timeout
	_enter_eye()
	rig.MoveEyeTo(Vector2i(11, 7), sim.grid, 1.6)
	var target := Vector3(0.0, 1.1, 0.0)
	var d := target - rig.eye_pos
	rig.eye_yaw = atan2(-d.x, -d.z)
	rig.eye_pitch = 0.03
	await get_tree().create_timer(0.4).timeout
	var before := rig.eye_pos.distance_to(target)
	_press_key(KEY_W, true)
	await get_tree().create_timer(0.5).timeout
	_press_key(KEY_W, false)
	var after := rig.eye_pos.distance_to(target)
	print("DEV_EYE pos=%s eye=%s closer=%.2f->%.2f" % [str(rig.eye_pos), str(rig.IsEye()), before, after])
	# W 测试之后回到一个能看清整台机器的站位
	rig.MoveEyeTo(Vector2i(11, 7), sim.grid, 1.7)
	var d2 := target - rig.eye_pos
	rig.eye_yaw = atan2(-d2.x, -d2.z)
	rig.eye_pitch = -0.10
	await get_tree().create_timer(0.4).timeout
	await _save_shot("eye_view")
	_exit_eye()
	get_tree().quit(0)


## 平视全景验收：搭好参考机器，站到核心旁，按 W 往前走；
## 再往西一直走，证明主角能走出领地，而镜头仍然框着整台机器。
func _dev_plan() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	Behemoth.Build(sim)
	await get_tree().create_timer(1.2).timeout
	_enter_plan()
	rig.plan_pos = Vector3(2.0, CameraRig.PLAN_AVATAR_Y, 3.0)
	await get_tree().create_timer(0.5).timeout
	var p0 := rig.plan_pos
	_press_key(KEY_W, true)
	await get_tree().create_timer(0.6).timeout
	_press_key(KEY_W, false)
	await get_tree().create_timer(0.2).timeout
	print("DEV_PLAN mode=%s dist=%.2f start=%s after_w=%s moved_north=%s" % [
		"PLAN" if rig.IsPlan() else "OTHER", CameraRig.PlanDistance(sim.grid),
		str(p0), str(rig.plan_pos), str(rig.plan_pos.z < p0.z),
	])
	await _save_shot("plan_view")
	_press_key(KEY_A, true)
	await get_tree().create_timer(4.2).timeout
	_press_key(KEY_A, false)
	await get_tree().create_timer(0.3).timeout
	var cell := sim.grid.WorldToCell(Vector2(rig.plan_pos.x, rig.plan_pos.z))
	print("DEV_PLAN after_a pos=%s cell=%s in_build=%s in_field=%s fov=%.1f cam=%s dist=%.1f" % [
		str(rig.plan_pos), str(cell), str(sim.grid.InBuildArea(cell)), str(sim.grid.InField(cell)),
		rig.camera.fov if rig.camera != null else -1.0,
		str(rig.camera.position) if rig.camera != null else "?",
		rig._plan_dist,
	])
	await _save_shot("plan_walk")
	_exit_plan()
	get_tree().quit(0)


## 数值模型：打印逐波分析表与预算玩家实测表，然后退出。
func _dev_balance() -> void:
	print("--- BALANCE MODEL ROWS ---")
	print(BalanceModel.FormatRows())
	print("--- BALANCE MODEL SUMMARY ---")
	print(BalanceModel.FormatSummary())
	get_tree().quit(0)


func _press_key(key: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


## 点开始界面的第二张夜卡：验证「选关 → 重载 → 直接开局」这条路。
func _dev_click_card() -> void:
	await get_tree().process_frame
	if GameSession.current_level != "02":
		hud.ShowStageSelect()
		await get_tree().create_timer(0.6).timeout
		var card: Panel = hud._intro_cards.get("02")
		if card != null:
			var center := card.get_global_rect().get_center()
			_parse_click(center, true)
			await get_tree().create_timer(0.08).timeout
			_parse_click(center, false)
		await get_tree().create_timer(1.5).timeout
		print("DEV_CARD clicked level=%s intro=%s" % [GameSession.current_level, str(hud.IsIntroVisible())])
		get_tree().quit(0)
	else:
		print("DEV_CARD reloaded level=%s autostart_left=%s intro=%s" % [
			GameSession.current_level, str(GameSession.autostart), str(hud.IsIntroVisible())])
		get_tree().quit(0)


## 鬼晶手感：按住晶 → 拖到机关上松手 → 插进去；右键机关 → 取出。
func _dev_crystal() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	await get_tree().create_timer(0.2).timeout
	var from := _screen_of_cell(Vector2i(5, 8))
	var to := _screen_of_cell(Vector2i(4, 8))
	_parse_click(from, true)
	await get_tree().create_timer(0.1).timeout
	_parse_click(to, false)
	await get_tree().create_timer(0.2).timeout
	var entry := sim.CellEntity(Vector2i(4, 8))
	var mid := int(entry.get("id", -1))
	var m: SimMechanism = sim.mechanisms.get(mid)
	var inserted := m != null and m.crystal_id >= 0
	print("DEV_CRYSTAL drag_inserted=%s held_after_insert=%d" % [str(inserted), sim.held_crystal])
	hover_cell = Vector2i(4, 8)
	_secondary_click()
	await get_tree().create_timer(0.2).timeout
	var m2: SimMechanism = sim.mechanisms.get(mid)
	print("DEV_CRYSTAL after_eject mech_crystal=%d held=%d" % [
		m2.crystal_id if m2 != null else -1, sim.held_crystal,
	])
	get_tree().quit(0)


## 机械联动演示：第二夜里翘脚鬼唤醒接力鬼、顶足推倒锤鬼重锤摆锤。
func _dev_link() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	# 北排：顶足 → 翘脚鬼 (4,4) → 唤醒接力鬼 (8,4)
	sim.Build("mechanism", "pusher", Vector2i(5, 4), 2)
	if bool(sim.PickCrystal(Vector2i(6, 4)).get("ok", false)):
		sim.InsertHeld(Vector2i(5, 4))
	# 南排：顶足 (4,8) 东推 → 锤鬼 (5,8) 重锤摆锤鬼 (6,8)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 0)
	if bool(sim.PickCrystal(Vector2i(4, 7)).get("ok", false)):
		sim.InsertHeld(Vector2i(4, 8))
	rig.focus = Vector2(-1.0, 0.5)
	rig.zoom_index = 2
	await get_tree().create_timer(0.5).timeout
	await _save_shot("link_setup")
	await get_tree().create_timer(2.6).timeout
	var pend: SimGhost = null
	var relay_g: SimGhost = null
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if g.type_id == "pendulum":
			pend = g
		elif g.type_id == "relay":
			relay_g = g
	print("DEV_LINK strikes=%d pend_pulses=%d relay_pulses=%d links=%d" % [
		int(sim.stats.get("strikes", 0)),
		pend.pulse_total if pend != null else -1,
		relay_g.pulse_total if relay_g != null else -1,
		sim.links.size(),
	])
	await _save_shot("link")
	_enter_eye()
	rig.MoveEyeTo(Vector2i(6, 10), sim.grid, 2.0)
	var target := Vector3(sim.grid.CellToWorld(Vector2i(5, 7)).x, 0.8, sim.grid.CellToWorld(Vector2i(5, 7)).y)
	var d := target - rig.eye_pos
	rig.eye_yaw = atan2(-d.x, -d.z)
	rig.eye_pitch = -0.30
	await get_tree().create_timer(0.5).timeout
	await _save_shot("link_eye")
	_exit_eye()
	get_tree().quit(0)


## 选中 / 拆除：验证左键选中出现数值面板、Delete 返还 70%。
func _dev_select() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	var before := sim.economy.budget
	var ghosts_before := sim.ghosts.size()
	_select_cell(Vector2i(3, 8))
	await get_tree().create_timer(0.6).timeout
	await _save_shot("inspector")
	_remove_selected()
	await get_tree().create_timer(0.4).timeout
	print("DEV_SELECT budget_before=%d after=%d ghosts=%d->%d cell_empty=%s" % [
		before, sim.economy.budget, ghosts_before, sim.ghosts.size(),
		str(not sim.cells.has(Vector2i(3, 8))),
	])
	await _save_shot("after_remove")
	# 有电的鬼晶：拆除按钮应禁用（先用电 / 挪走）
	_select_cell(Vector2i(5, 8))
	await get_tree().create_timer(0.35).timeout
	print("DEV_SELECT charged_crystal remove_disabled=%s" % str(hud._ins_remove.disabled))
	await _save_shot("inspector_crystal")
	# 再看一眼机关面板：作用 / 耗能 / 每颗晶能撑多久
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	_select_cell(Vector2i(4, 8))
	await get_tree().create_timer(0.4).timeout
	await _save_shot("inspector_mech")
	get_tree().quit(0)


## 手持槽：拿起来 / 放下，检查图标是否跟着消失。
func _dev_held() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	sim.PickCrystal(Vector2i(5, 8))
	await get_tree().create_timer(0.5).timeout
	await _save_shot("held")
	sim.DropHeld(Vector2i(7, 8))
	await get_tree().create_timer(0.5).timeout
	print("DEV_HELD held=%d slot_visible=%s world_preview=%s" % [
		sim.held_crystal, str(hud._held_slot.visible), str(world._held_preview.visible),
	])
	await _save_shot("held_dropped")
	get_tree().quit(0)


func _screen_of_cell(cell: Vector2i) -> Vector2:
	var w := sim.grid.CellToWorld(cell)
	return rig.camera.unproject_position(Vector3(w.x, 0.25, w.y))


## 把视口坐标换算成窗口坐标再注入：工程用了 canvas_items 拉伸，
## Input.parse_input_event 收到的是窗口坐标，直接塞视口坐标会点偏。
func _parse_click(pos: Vector2, pressed: bool) -> void:
	var win := Vector2(get_window().size)
	var vp := get_viewport().get_visible_rect().size
	var scale := Vector2(1, 1)
	if vp.x > 0.0 and vp.y > 0.0:
		scale = win / vp
	var p := pos * scale
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)


func _dev_smoke() -> void:
	await get_tree().process_frame
	hud.HideIntro()
	sim.SetPaused(false)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	sim.PickCrystal(Vector2i(5, 8))
	sim.InsertHeld(Vector2i(4, 8))
	await get_tree().create_timer(7.0).timeout
	var standing := false
	var pulses := 0
	for id in sim.ghosts:
		standing = standing or sim.ghosts[id].standing
		pulses += sim.ghosts[id].pulse_total
	print("SMOKE_OK standing=%s pulses=%d pulses_stat=%d budget=%d enemies=%d state=%s" % [
		str(standing), pulses, int(sim.stats.get("pulses", 0)),
		sim.economy.budget, sim.enemies.size(), String(sim.run_state),
	])
	get_tree().quit(0)


func _dev_shot() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	await _save_shot("intro")
	hud.ShowStageSelect()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("stage_select")
	hud.HideIntro()
	sim.SetPrepHold(true)
	sim.SetPaused(false)
	sim.Build("mechanism", "pusher", Vector2i(4, 8), 2)
	sim.PickCrystal(Vector2i(5, 8))
	sim.InsertHeld(Vector2i(4, 8))
	await get_tree().create_timer(2.2).timeout
	await _save_shot("play")

	# 俯视悬停 3D 物理受力点提示验收
	_dev_hover_cell = Vector2i(3, 8)
	await get_tree().create_timer(0.25).timeout
	await _save_shot("hover_gizmo")
	_dev_hover_cell = INVALID_CELL

	# 右上角设置/操作提示/手记抽屉验收
	hud.ToggleMenu()
	await get_tree().create_timer(0.25).timeout
	await _save_shot("settings_menu")
	hud.ToggleMenu()

	# 第二只同频翘脚鬼：两只并肩立正，叠出金白清场线
	sim.Build("ghost", "waver", Vector2i(3, 7), 0)
	sim.Build("mechanism", "pusher", Vector2i(4, 7), 2)
	if bool(sim.PickCrystal(Vector2i(5, 6)).get("ok", false)):
		sim.InsertHeld(Vector2i(4, 7))
	await get_tree().create_timer(2.6).timeout
	await _save_shot("duo")

	# 在两只鬼的叠加点放一只厚魅，让它被清场线直接抹掉，拍下「一拱全爆」的反馈
	sim.SpawnEnemy(sim.grid.CellToWorld(Vector2i(3, 7)) + Vector2(-0.8, 0.5), 500.0, 0.0)
	await get_tree().create_timer(0.28).timeout
	await _save_shot("clear")
	await get_tree().create_timer(0.6).timeout

	# 传送带 + 装卸臂闭合供能轨道（无搬运手后的纯机械自动化核心）
	sim.DebugAddBudget(80)
	sim.Build("swapper", "arm", Vector2i(5, 8), 3)
	for item in [
		[Vector2i(6, 9), 3], [Vector2i(6, 8), 3], [Vector2i(6, 7), 0],
		[Vector2i(7, 7), 1], [Vector2i(7, 8), 1], [Vector2i(7, 9), 2],
	]:
		sim.Build("belt", "belt", item[0], int(item[1]))
	var sc := sim.DebugSpawnChargedCrystal(Vector2i(5, 5), "crystal", 0)
	if bool(sc.get("ok", false)):
		if bool(sim.PickCrystal(sc["cell"]).get("ok", false)):
			sim.DropHeld(Vector2i(6, 7))
	await get_tree().create_timer(1.2).timeout
	await _save_shot("swapper")

	# 拆除模式验收：亮起红框 + 返还金额预演
	_set_dismantle_mode(true, false)
	_dev_hover_cell = Vector2i(6, 7)
	await get_tree().create_timer(0.25).timeout
	await _save_shot("dismantle_mode")
	_dev_hover_cell = INVALID_CELL
	_set_dismantle_mode(false, false)

	# 自由指针漫游视角验收（无中心准星）
	_enter_eye_smart(false)
	await get_tree().create_timer(0.35).timeout
	await _save_shot("eye_free")
	_exit_eye()

	# 魅王造型与交战画面
	sim.SetPrepHold(false)
	sim.waves.prep_timer = 0.1
	await get_tree().create_timer(4.2).timeout
	await _save_shot("wave")

	# 结算面板：居中清晰展示夜间报告与无遮挡按钮
	sim.stats = {
		"pulses": 46, "killed": 14, "cleared_killed": 9, "breached": 0,
		"built": 12, "spent": 74, "manual_inserts": 3, "auto_swaps": 6, "moves": 4,
	}
	sim._win()
	await get_tree().create_timer(0.4).timeout
	await _save_shot("victory")
	get_tree().quit(0)


func _save_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("SHOT_FAILED " + name)
		return
	var dir := "res://_shots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.png" % [dir, name]
	var err := img.save_png(path)
	print("SHOT %s err=%d path=%s" % [name, err, ProjectSettings.globalize_path(path)])


## 增量立体城邦截图验收：动态哥特主页 + 对话框式极简教程 + 宏大哥特教堂全景 4 层高塔。
func _dev_inc_shot() -> void:
	await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _save_shot("final_intro")

	# 1. 对话框式极简新手教程（更近的饱满机位 + 纯悬浮游戏 UI + 零 3D 浮字干扰）
	hud.HideIntro()
	sim.SetPaused(false)
	rig.yaw_deg = 32.0
	rig.zoom_index = 0
	rig.focus = Vector2(-0.3, 0.2)
	_start_tutorial(0)
	_sync_tutorial(0.016)
	await get_tree().create_timer(0.85).timeout
	await _save_shot("final_tutorial")

	# 收起教程与引导信标，准备拍 4 层蒸汽高塔 + 弹丸论破剧场舞台全景
	_finish_tutorial(false)
	world.HideCellMarker()
	world.HideSecondaryCellMarker()
	sim.SetPrepHold(false)
	sim.SetPaused(false)
	sim.economy.budget = 50000
	# 扩建 3 圈厂区（5x5 -> 11x11）并加盖至 4 层
	for i in 3:
		sim.BuyUpgrade("expand_land")
	for i in 2:
		sim.BuyUpgrade("expand_layers")
	sim.BuyUpgrade("belt_speed")
	sim.BuyUpgrade("wave_power")
	sim.BuyUpgrade("tempo")
	sim.DebugUnlockAll()

	# 确保 (12,13) 初始顶足已通电，并在其右侧紧贴铺出极简 2×2 四格直连闭合传送带 + (13,12) 跨层装卸臂
	if bool(sim.PickCrystal(Vector2i(12, 12), 0).get("ok", false)):
		sim.InsertHeld(Vector2i(12, 13), 0)
	for b_item in [
		[Vector2i(13, 13), 1], [Vector2i(13, 14), 0], [Vector2i(14, 14), 3], [Vector2i(14, 13), 2],
	]:
		sim.Build("belt", "belt", b_item[0], int(b_item[1]), 0)
	# (13,12) 进阶全向装卸臂：跨层把地面闭环上的满电晶自动送到二层 (13,12,L1) 顶足机！
	sim.Build("swapper", "arm", Vector2i(13, 12), 0, 0)
	if bool(sim.PickCrystal(Vector2i(11, 12), 0).get("ok", false)):
		sim.DropHeld(Vector2i(14, 13), 0)
	if bool(sim.PickCrystal(Vector2i(11, 14), 0).get("ok", false)):
		sim.DropHeld(Vector2i(13, 14), 0)

	# 搭建 4 层蒸汽黄铜龙门机架高塔
	for cell in [
		Vector2i(11, 12), Vector2i(12, 12), Vector2i(13, 12),
		Vector2i(12, 13), Vector2i(13, 13),
	]:
		sim.Build("deck", "gantry", cell, 0, 1)
	for cell in [
		Vector2i(11, 12), Vector2i(12, 12), Vector2i(13, 12),
		Vector2i(12, 13),
	]:
		sim.Build("deck", "gantry", cell, 0, 2)
	for cell in [Vector2i(12, 12), Vector2i(13, 12), Vector2i(12, 13)]:
		sim.Build("deck", "gantry", cell, 0, 3)

	# L0 地面：全系 2.5D 立绘（锤鬼 / 摆锤 / 锚鬼+双支撑 / 接力 / 顶升 / 长撬 / 升降梯 / 6格闭环 / 装卸臂）
	sim.Build("mechanism", "lifter", Vector2i(12, 12), 0, 0)
	sim.Build("ghost", "hammer", Vector2i(10, 14), 0, 0)
	sim.Build("mechanism", "pusher", Vector2i(9, 14), 0, 0)
	sim.Build("ghost", "pendulum", Vector2i(11, 14), 0, 0)
	sim.Build("ghost", "anchor", Vector2i(10, 12), 0, 0)
	sim.Build("mechanism", "crank", Vector2i(10, 11), 1, 0)
	sim.Build("mechanism", "pusher", Vector2i(9, 12), 0, 0)
	sim.Build("ghost", "relay", Vector2i(12, 15), 0, 0)
	sim.Build("belt", "elevator", Vector2i(11, 12), 0, 0)

	# L1：翘脚鬼（由 L0 lifter 穿架顶起）+ 顶足 + 升降梯续升
	sim.Build("ghost", "waver", Vector2i(12, 12), 0, 1)
	sim.Build("mechanism", "pusher", Vector2i(13, 12), 2, 1)
	sim.Build("belt", "elevator", Vector2i(11, 12), 0, 1)

	# L2：接力鬼 + 锤鬼 + 摆锤
	sim.Build("ghost", "relay", Vector2i(12, 12), 0, 2)
	sim.Build("ghost", "hammer", Vector2i(12, 13), 0, 2)
	sim.Build("ghost", "waver", Vector2i(11, 12), 0, 2)

	# L3 塔顶：翘脚鬼 + 顶足 + 摆锤鬼
	sim.Build("ghost", "waver", Vector2i(12, 12), 0, 3)
	sim.Build("mechanism", "pusher", Vector2i(13, 12), 2, 3)
	sim.Build("ghost", "pendulum", Vector2i(12, 13), 0, 3)

	# 给各层机关插上充能鬼晶，让整座高塔同时起摆、发光发波并亮出 3D 因果推力连线
	for tgt in [
		[Vector2i(12, 12), 0], [Vector2i(9, 14), 0], [Vector2i(10, 11), 0], [Vector2i(9, 12), 0],
		[Vector2i(13, 12), 1], [Vector2i(13, 12), 3],
	]:
		var sc := sim.DebugSpawnChargedCrystal(Vector2i(9, 9), "crystal", 0)
		if bool(sc.get("ok", false)):
			if bool(sim.PickCrystal(sc["cell"], int(sc["layer"])).get("ok", false)):
				sim.InsertHeld(tgt[0], int(tgt[1]))

	# 再放 1 颗鬼晶骑在升降梯上
	for belt_pos in [
		[Vector2i(11, 12), 0],
	]:
		if sim.held_crystal >= 0:
			sim.DropHeld(Vector2i(16, 15), 0)
		var scb := sim.DebugSpawnChargedCrystal(Vector2i(16, 16), "crystal", 0)
		if bool(scb.get("ok", false)):
			if bool(sim.PickCrystal(scb["cell"], int(scb["layer"])).get("ok", false)):
				sim.DropHeld(belt_pos[0], int(belt_pos[1]))
	if sim.held_crystal >= 0:
		for gx in range(sim.grid.build_rect.position.x, sim.grid.build_rect.end.x):
			for gy in range(sim.grid.build_rect.position.y, sim.grid.build_rect.end.y):
				var drop_c := Vector2i(gx, gy)
				if not sim.HasEntityAt(drop_c, 0):
					if bool(sim.DropHeld(drop_c, 0).get("ok", false)):
						break
			if sim.held_crystal < 0:
				break

	# 刷齐 4 种魅立绘（普通 / 疾影 / 甲魅 / 阶位魅王），让魅王站在高塔左前方空旷处清晰入镜
	sim.DebugClearEnemies()
	sim.SpawnEnemy(Vector2(-3.8, 3.0), 120.0, 0.06, 1.0, false, 8, 1, 0.0)
	sim.SpawnEnemy(Vector2(-1.6, 4.4), 80.0, 0.08, 1.0, false, 8, 1, 0.0)
	sim.SpawnEnemy(Vector2(1.8, 4.1), 220.0, 0.05, 0.4, false, 14, 1, 0.0)
	sim.tier_kills = sim.tier_goal
	var s_boss := sim.SummonTierBoss()
	if bool(s_boss.get("ok", false)):
		var be: SimEnemy = sim.enemies.get(int(s_boss.get("enemy_id", -1)))
		if be != null:
			be.pos = Vector2(-5.4, 0.6)
			be.speed = 0.03

	# 饱满电影构图：默认收起侧边升级抽屉、置于 L0 全塔视角（无浮空紫网格横穿塔身），让暗靛溶洞 + 发光 4 层蒸汽高塔铺满画面！
	rig.yaw_deg = 32.0
	rig.zoom_index = 2
	rig.focus = Vector2(-0.2, 0.1)
	sim.economy.budget = 1280
	_set_active_layer(0, false)
	if hud.IsUpgradePanelOpen():
		hud.ToggleUpgradePanel()

	await get_tree().create_timer(2.6).timeout
	print("DEV_INC_SHOT decks=%d ghosts=%d mechs=%d belts=%d crystals=%d enemies=%d max_layers=%d tier=%d peak=%.2f stage_nodes=%d" % [
		sim.decks.size(), sim.ghosts.size(), sim.mechanisms.size(), sim.belts.size(),
		sim.crystals.size(), sim.enemies.size(), sim.grid.max_layers, sim.tier, sim.ResonanceIndex(),
		world._stage_nodes.size(),
	])
	await _save_shot("final_dangan_city")

	# 切回 L0 底层剖切视图：自动隐藏 L1~L3 上层遮挡，把第一层全新的蒸汽黄铜传送带闭环与 2.5D 立绘照得一清二楚！
	_set_active_layer(0, false)
	if not layer_slice:
		_toggle_layer_slice()
	rig.zoom_index = 1
	rig.focus = Vector2(-0.1, 0.4)
	await get_tree().create_timer(0.45).timeout
	await _save_shot("final_layer0_cutaway")

	# 触发条件 & 闭环速查图鉴（按 H 打开）
	hud.ToggleHelp()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("final_help_guide")
	get_tree().quit(0)
