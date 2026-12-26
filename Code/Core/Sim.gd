class_name Sim
extends RefCounted
## 本作的完整规则模拟。
##
## 分层约定：
##   - 本文件不 import 任何 Node / 场景 / 渲染类型，可 headless 跑、可单测。
##   - 时间由外部驱动（固定 tick），本类不读 delta，也不管暂停的真实时间。
##   - 表现层只通过 SimEvents 订阅事件，并读取公开状态做每帧同步。
##
## 一 tick 的顺序是刻意排的：
##   搬运（手 / 装卸臂）→ 传送带 → 机关（耗能、发力）→ 鬼（受力、过阈值、发脉冲、充能鬼晶）
##   → 重建场 → 魅（移动、吃伤害、抵达 / 拆越界造物）→ 波次 → 热力图
## 脉冲先于伤害结算，所以「刚立正的那一拍」就能打到魅。

const KIND_GHOST := "ghost"
const KIND_MECH := "mechanism"
const KIND_CRYSTAL := "crystal"
const KIND_SWAPPER := "swapper"
const KIND_BELT := "belt"
const KIND_DECK := "deck"

const PLAYING := &"playing"
const FAILED := &"failed"
const CLEARED := &"cleared"

var config: SimConfig
var level: Dictionary
var grid: SimGrid
var field: SimField
var events: SimEvents
var economy: SimEconomy
var waves: SimWaves

var ghosts: Dictionary = {}      # id:int -> SimGhost
var mechanisms: Dictionary = {}  # id:int -> SimMechanism
var crystals: Dictionary = {}    # id:int -> SimCrystal
var swappers: Dictionary = {}    # id:int -> SimSwapper
var belts: Dictionary = {}       # id:int -> SimBelt
var decks: Dictionary = {}       # id:int -> SimDeck（layer >= 1 龙门承重机架）
var enemies: Dictionary = {}     # id:int -> SimEnemy
var cells: Dictionary = {}       # Vector2i -> {"kind": String, "id": int}（层 0 兼容镜像，统一经 _set_cell/_erase_cell 维护）
var cells_3d: Dictionary = {}    # Vector3i(x, y, layer) -> {"kind": String, "id": int}（全层实体占用唯一真相）
var deck_cells: Dictionary = {}  # Vector3i(x, y, layer) -> deck_id:int（全层承重机架唯一真相）

var paused: bool = false
## 试机锁定：准备阶段暂停波次倒计时，物理 / 机关 / 鬼 / 物流仍 20 Hz 实时运转，供零压迫探索规律。
var prep_hold: bool = false
## 调试模式开关（默认全关，不影响任何正式规则与单测）。
var debug_god_mode: bool = false
var debug_free_build: bool = false
var debug_infinite_energy: bool = false
var debug_build_anywhere: bool = false
var run_state: StringName = PLAYING
var breaches: int = 0
var time: float = 0.0
var held_crystal: int = -1

var center_radius: float = 1.6
var max_breaches: int = 10
var spawn_radius: float = 8.0

# 大地图：领地 / 越界造物
var allow_outlaw: bool = false
var outlaw_pressure: float = 0.34
var aggro_radius: float = 6.0
var outlaw_attack_time: float = 2.4
var expand_per_wave: int = 0
var territory_rings: int = 0
var outlaw_cells: Array = []      # Array[Vector2i]，供魅找目标
var outlaw_count: int = 0
## 鬼与鬼之间的物理支撑连线：[{"from": brace_id, "to": supported_id}]，给视图画连杆。
var links: Array = []

# 增量立体城邦模式（Data/levels/inc.json 开启，旧关卡默认全关）
var incremental: bool = false
var strict_belt_loop: bool = false
var omni_trigger: bool = false
var direct_belt_loop: bool = false
var crystal_cap_base: float = 0.0
var positive_interference: bool = false
var no_fail: bool = false
var salvage_ratio_override: float = -1.0
var elevation_amp_bonus: float = 0.0
var tier: int = 1
var tier_kills: int = 0
var tier_goal: int = 8
var boss_active_id: int = -1
var upgrades: Dictionary = {}
var upg_belt_speed_mult: float = 1.0
var upg_arm_speed_mult: float = 1.0
var upg_arm_drain_mult: float = 1.0
var upg_crystal_cap_bonus: float = 0.0
var upg_crystal_charge_bonus: float = 0.0
var upg_tempo_mult: float = 1.0
var upg_amp_mult: float = 1.0
var upg_range_mult: float = 1.0
var _inc_spawn_timer: float = 0.0
var _inc_spawn_seq: int = 0
var _inc_max_alive: int = 16

# 热力图缓存：heat[y * heat_w + x]
var heat: PackedFloat32Array = PackedFloat32Array()
var heat_w: int = 0
var heat_h: int = 0
var field_peak: float = 0.0

# 机器共振：同频鬼在同一 tick 发出的脉冲总和越过阈值，就打出一次大波段。
var resonance_charge: float = 0.0
var resonance_ready_at: float = 0.0
var resonance_last_sum: float = 0.0
var _pulse_tick_sum: float = 0.0
var _pulse_tick_count: int = 0
var _pulse_centroid: Vector2 = Vector2.ZERO

var stats: Dictionary = {}

var _next_id: int = 1
var _heat_timer: float = 0.0
var _snapshot: Dictionary = {}
var _hint_key: String = ""
var _ghost_defs: Dictionary = {}
var _mech_defs: Dictionary = {}
var _crystal_defs: Dictionary = {}
var _swapper_defs: Dictionary = {}
var _belt_defs: Dictionary = {}
var _deck_defs: Dictionary = {}


## 建立一局。level_data 见 Data/levels/*.json。
func Setup(level_data: Dictionary, cfg: SimConfig) -> void:
	config = cfg
	level = level_data
	events = SimEvents.new()
	# 用 WeakRef 接自己的脉冲信号：Sim 持有 events，events 的信号若强引用 Sim 会形成
	# RefCounted 环，测试/重开时析构不掉（ObjectDB 泄漏）。这里只捕获 weakref。
	var weak_self: WeakRef = weakref(self)
	events.GhostPulse.connect(func(ghost_id: int, pos: Vector2, amplitude: float, period: float):
		var s: Sim = weak_self.get_ref() as Sim
		if s != null:
			s._on_ghost_pulse(ghost_id, pos, amplitude, period)
	)
	field = SimField.new()
	field.speed = config.wave_speed
	field.vertical_weight = config.vertical_dist_weight
	economy = SimEconomy.new()
	grid = SimGrid.new()

	var grid_def: Dictionary = level.get("grid", {})
	var build_def: Dictionary = level.get("buildable", {})
	var max_l := int(level.get("max_layers", config.max_layers))
	var layer_h := float(level.get("layer_height", config.layer_height))
	grid.Configure(
		int(grid_def.get("w", 13)),
		int(grid_def.get("h", 13)),
		config.cell_size,
		Rect2i(
			int(build_def.get("x", 0)),
			int(build_def.get("y", 0)),
			int(build_def.get("w", int(grid_def.get("w", 13)))),
			int(build_def.get("h", int(grid_def.get("h", 13))))),
		max_l,
		layer_h)

	center_radius = float(level.get("center_radius", 1.6))
	max_breaches = maxi(1, int(level.get("max_breaches", 10)))
	spawn_radius = float(level.get("spawn_radius", grid.FieldRadius() + 1.5))
	allow_outlaw = bool(level.get("allow_outlaw", false))
	outlaw_pressure = maxf(0.0, float(level.get("outlaw_pressure", 0.34)))
	aggro_radius = maxf(0.0, float(level.get("aggro_radius", 6.0)))
	outlaw_attack_time = maxf(0.2, float(level.get("outlaw_attack_time", 2.4)))
	expand_per_wave = maxi(0, int(level.get("expand_per_wave", 0)))
	incremental = bool(level.get("incremental", false))
	strict_belt_loop = bool(level.get("strict_belt_loop", false))
	omni_trigger = bool(level.get("omni_trigger", false))
	direct_belt_loop = bool(level.get("direct_belt_loop", false))
	crystal_cap_base = maxf(0.0, float(level.get("crystal_cap_base", 0.0)))
	positive_interference = bool(level.get("positive_interference", false))
	no_fail = bool(level.get("no_fail", false))
	elevation_amp_bonus = maxf(0.0, float(level.get("elevation_amp_bonus", 0.0)))
	if level.has("salvage_ratio"):
		salvage_ratio_override = clampf(float(level["salvage_ratio"]), 0.0, 1.0)
	else:
		salvage_ratio_override = -1.0
	field.positive_only = positive_interference
	tier = 1
	tier_kills = 0
	tier_goal = 8
	boss_active_id = -1
	upgrades = {}
	_inc_spawn_timer = 1.5
	_inc_spawn_seq = 0
	_recalc_upgrades()
	territory_rings = 0
	outlaw_cells.clear()
	outlaw_count = 0
	links.clear()

	economy.Configure(int(level.get("budget", config.starting_budget)))
	for uid in level.get("unlocks", []):
		economy.Unlock(String(uid))

	waves = SimWaves.new()
	waves.Configure(level.get("waves", []), spawn_radius)
	waves.Begin(0)

	time = 0.0
	breaches = 0
	run_state = PLAYING
	paused = false
	prep_hold = false
	debug_god_mode = false
	debug_free_build = false
	debug_infinite_energy = false
	debug_build_anywhere = false
	held_crystal = -1
	_next_id = 1
	heat = PackedFloat32Array()
	heat_w = grid.width
	heat_h = grid.height
	heat.resize(heat_w * heat_h)
	heat.fill(0.0)
	field_peak = 0.0
	resonance_charge = 0.0
	resonance_ready_at = 0.0
	resonance_last_sum = 0.0
	_pulse_tick_sum = 0.0
	_pulse_tick_count = 0
	_pulse_centroid = Vector2.ZERO
	stats = {
		"pulses": 0,
		"killed": 0,
		"cleared_killed": 0,
		"breached": 0,
		"built": 0,
		"spent": 0,
		"manual_inserts": 0,
		"auto_swaps": 0,
		"moves": 0,
		"resonance_bursts": 0,
		"resonance_damage": 0.0,
		"belt_deliveries": 0,
		"belt_transfers": 0,
		"loader_swaps": 0,
		"relay_pulses": 0,
		"strikes": 0,
		"outlaw_built": 0,
		"outlaw_lost": 0,
		"annexed": 0,
		"salvaged": 0,
		"scrapped": 0,
		"bounty_earned": 0,
		"energy_charged": 0.0,
		"energy_spent": 0.0,
	}

	_ghost_defs.clear()
	_mech_defs.clear()
	_crystal_defs.clear()
	_swapper_defs.clear()
	_belt_defs.clear()
	_deck_defs.clear()
	_clear_entities()

	for entry in level.get("initial_decks", []):
		if entry is Dictionary:
			var dcell: Array = entry.get("cell", [0, 0])
			var dlayer := maxi(1, int(entry.get("layer", 1)))
			var dtype := String(entry.get("type", "gantry"))
			var dfacing := int(entry.get("facing", 0))
			if _create_deck(dtype, Vector2i(int(dcell[0]), int(dcell[1])), dlayer, dfacing) == null:
				push_error("Sim: 初始机架创建失败 " + str(entry))
	for entry in level.get("initial", []):
		_place_initial(entry)
	for entry in level.get("initial_crystals", []):
		var cdata: Array = entry.get("cell", [0, 0])
		var clayer := maxi(0, int(entry.get("layer", 0)))
		var c := _create_crystal(String(entry.get("type", "crystal")), Vector2i(int(cdata[0]), int(cdata[1])), float(entry.get("charge", 0.0)), true, -1, clayer)
		if c == null:
			push_error("Sim: 初始鬼晶放置失败 " + str(entry))

	_recount_outlaws()
	_recalc_upgrades()
	_rebuild_field()
	_update_heat_now()
	_snapshot = Snapshot()
	_hint_key = ""
	_update_hint(true)


## 固定步长推进。
func Step(dt: float) -> void:
	if paused or run_state != PLAYING:
		return
	if dt <= 0.0:
		return
	time += dt
	_tick_swappers(dt)
	_tick_belts(dt)
	_tick_mechanisms(dt)
	_tick_ghosts(dt)
	_rebuild_field()
	_tick_enemies(dt)
	_tick_waves(dt)
	_update_heat(dt)
	_update_hint(false)


func SetPaused(value: bool) -> void:
	paused = value


func TogglePause() -> void:
	paused = not paused


## 当前波结束的倒计时（秒）。非准备阶段返回 0。
func WaveCountdown() -> float:
	if waves == null:
		return 0.0
	return waves.time_to_wave if waves.state == SimWaves.PREP else 0.0


## 共振指数（0..，与清场线比较）。
func ResonanceIndex() -> float:
	return field_peak


## 清场线。
func ClearLine() -> float:
	return config.clear_line


## 伤害线。
func DamageLine() -> float:
	return config.damage_line


## 场上活着的魅。
func AliveEnemies() -> int:
	return enemies.size()


## 越界造物数量（鬼 / 机关 / 传送带 / 装卸装置）。
func OutlawCount() -> int:
	return outlaw_count


## 每个刷怪组因为越界造物多出来的数量。
func WavePressureBonus() -> int:
	if outlaw_count <= 0 or outlaw_pressure <= 0.0:
		return 0
	return int(round(float(outlaw_count) * outlaw_pressure))


## 查询格子上的东西（默认层 0）；没有返回空字典。
func CellEntity(cell: Vector2i, layer: int = 0) -> Dictionary:
	return _get_cell(cell, layer)


## 指定 (cell, layer) 上是否已有实体占据。
func HasEntityAt(cell: Vector2i, layer: int = 0) -> bool:
	return _has_cell(cell, layer)


## 指定 (cell, layer) 处是否有龙门机架（layer >= 1）。没有返回 null。
func DeckAt(cell: Vector2i, layer: int) -> SimDeck:
	if layer < 1:
		return null
	var did := int(deck_cells.get(SimGrid.CellKey(cell, layer), -1))
	return decks.get(did) if did >= 0 else null


## 指定 (cell, layer) 是否有物理承重台面可供落脚：层 0 地面恒为 true；上层需已建龙门机架。
func HasFloorSupport(cell: Vector2i, layer: int = 0) -> bool:
	if not grid.InField3(cell, layer):
		return false
	if layer == 0:
		return true
	return deck_cells.has(SimGrid.CellKey(cell, layer))


## 指定 (cell, layer) 是否可新建一块龙门机架：layer >= 1，且本层尚未建机架、正下方已有承重面。
func CanBuildDeckAt(cell: Vector2i, layer: int) -> bool:
	if layer < 1 or not grid.InField3(cell, layer):
		return false
	if not CanBuildAt(cell):
		return false
	if deck_cells.has(SimGrid.CellKey(cell, layer)):
		return false
	return HasFloorSupport(cell, layer - 1)


## 某格最高有实体的层（没有返回 -1）；给视图 / 拾取 / 越界拆毁用。
func TopEntityLayer(cell: Vector2i) -> int:
	for l in range(grid.max_layers - 1, -1, -1):
		if _has_cell(cell, l):
			return l
	return -1


## 某格最高承重台面层（至少 0）。
func TopSupportLayer(cell: Vector2i) -> int:
	for l in range(grid.max_layers - 1, 0, -1):
		if deck_cells.has(SimGrid.CellKey(cell, l)):
			return l
	return 0


## 某类定义的成本（没有定义返回 0）。
func CostOf(kind: String, type_id: String) -> int:
	return int(_def_for(kind, type_id).get("cost", 0))


## 当前生效的拆除返还比例（关卡覆盖优先，否则取 config.salvage_ratio）。
func EffectiveSalvageRatio() -> float:
	return salvage_ratio_override if salvage_ratio_override >= 0.0 else config.salvage_ratio


## 拆除返还的预算：成本 × EffectiveSalvageRatio()，向下取整（不凭空生钱）。
func SalvageOf(kind: String, type_id: String) -> int:
	return _salvage_value(CostOf(kind, type_id))


func _salvage_value(cost: int) -> int:
	return maxi(0, int(floor(float(cost) * EffectiveSalvageRatio() + 0.0001)))


## 某格（指定层或任意层）是不是越界造物（在领地外，但仍建成了）。
func IsOutlaw(cell: Vector2i, layer: int = 0) -> bool:
	if debug_build_anywhere:
		return false
	if not allow_outlaw:
		return false
	if grid.InBuildArea(cell):
		return false
	var entry := _get_cell(cell, layer)
	if not entry.is_empty():
		return String(entry.get("kind", "")) != KIND_CRYSTAL
	return layer >= 1 and deck_cells.has(SimGrid.CellKey(cell, layer))


func _set_cell(cell: Vector2i, layer: int, entry: Dictionary) -> void:
	var k := SimGrid.CellKey(cell, layer)
	cells_3d[k] = entry
	if layer == 0:
		cells[cell] = entry


func _erase_cell(cell: Vector2i, layer: int) -> void:
	var k := SimGrid.CellKey(cell, layer)
	cells_3d.erase(k)
	if layer == 0:
		cells.erase(cell)


func _has_cell(cell: Vector2i, layer: int = 0) -> bool:
	return cells_3d.has(SimGrid.CellKey(cell, layer))


func _get_cell(cell: Vector2i, layer: int = 0) -> Dictionary:
	return cells_3d.get(SimGrid.CellKey(cell, layer), {})


## 计算两处 3D 坐标的加权距离（用于立体充能 / 接力 / 改鬼机关 / 跨层搬运）。
func _dist3(pos_a: Vector2, layer_a: int, pos_b: Vector2, layer_b: int) -> float:
	if layer_a == layer_b:
		return pos_a.distance_to(pos_b)
	var dz := float(layer_a - layer_b) * grid.layer_height * config.vertical_dist_weight
	return sqrt(pos_a.distance_squared_to(pos_b) + dz * dz)


## 计算一颗鬼晶在世界中的 3D 位置（供 3D 特效弧线与视觉使用）。
func CrystalWorld3(c: SimCrystal) -> Vector3:
	if c == null:
		return Vector3.ZERO
	if c.slotted_in >= 0 and mechanisms.has(c.slotted_in):
		var m: SimMechanism = mechanisms[c.slotted_in]
		return Vector3(m.base.x, grid.LayerY(m.layer) + 0.72, m.base.y)
	if c.ride_belt >= 0 and belts.has(c.ride_belt):
		var b: SimBelt = belts[c.ride_belt]
		return Vector3(b.base.x, grid.LayerY(b.layer) + 0.27, b.base.y)
	if c.cell.x >= 0:
		var w := grid.CellToWorld(c.cell)
		return Vector3(w.x, grid.LayerY(c.layer) + 0.34, w.y)
	return Vector3.ZERO


# ---------------------------------------------------------------------------
# 建造 / 拆除 / 搬运
# ---------------------------------------------------------------------------

## 建造是否允许落在这一格：领地内永远可以；领地外要看关卡是否放开越界（或调试全图可建）。
func CanBuildAt(cell: Vector2i, layer: int = 0) -> bool:
	if not grid.InLayer(layer):
		return false
	if debug_build_anywhere:
		return grid.InField(cell)
	if grid.InBuildArea(cell):
		return true
	return allow_outlaw and grid.InField(cell)


## 当前是否买得起指定建造项（免费建造调试开启时恒为 true）。
func CanAffordBuild(kind: String, type_id: String) -> bool:
	if debug_free_build:
		return true
	return economy.CanAfford(CostOf(kind, type_id))


## 尝试在 (cell, layer) 上建造（layer 默认 0；龙门机架 KIND_DECK 在 layer >= 1 上建造）。
## 返回 {"ok": bool, "reason": String, "id": int}。
func Build(kind: String, type_id: String, cell: Vector2i, facing: int = 0, layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	var target_layer := layer
	if kind == KIND_DECK:
		# 放龙门机架时若传入层 0，自动升到层 1（地面已有地板）；但超界层仍拒绝。
		if target_layer == 0:
			target_layer = 1
		if not grid.InField3(cell, target_layer) or not CanBuildAt(cell, target_layer):
			return _err("outside_build")
		if deck_cells.has(SimGrid.CellKey(cell, target_layer)):
			return _err("occupied")
		if not HasFloorSupport(cell, target_layer - 1):
			return _err("no_support")
	else:
		if not CanBuildAt(cell, target_layer):
			return _err("outside_build")
		if not HasFloorSupport(cell, target_layer):
			return _err("no_support")
		if _has_cell(cell, target_layer):
			return _err("occupied")
	var def := _def_for(kind, type_id)
	if def.is_empty():
		return _err("unknown_type")
	if not economy.IsUnlocked(type_id):
		return _err("locked")
	var cost := 0 if debug_free_build else int(def.get("cost", 0))
	if cost > 0:
		if not economy.CanAfford(cost):
			return _err("no_budget")
		if not economy.Spend(cost):
			return _err("no_budget")

	var new_id := -1
	match kind:
		KIND_DECK:
			var dk := _create_deck(type_id, cell, target_layer, facing)
			if dk == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = dk.id
			events.DeckChanged.emit(cell, target_layer, true)
			events.Built.emit(KIND_DECK, dk.id, cell)
		KIND_GHOST:
			var g := _create_ghost(type_id, cell, facing, true, -1, target_layer)
			if g == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = g.id
			events.Built.emit(KIND_GHOST, g.id, cell)
		KIND_MECH:
			var m := _create_mechanism(type_id, cell, facing, true, -1, target_layer)
			if m == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = m.id
			events.Built.emit(KIND_MECH, m.id, cell)
		KIND_CRYSTAL:
			var c := _create_crystal(type_id, cell, 0.0, true, -1, target_layer)
			if c == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = c.id
			events.Built.emit(KIND_CRYSTAL, c.id, cell)
		KIND_SWAPPER:
			var s := _create_swapper(type_id, cell, facing, true, -1, target_layer)
			if s == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = s.id
			events.Built.emit(KIND_SWAPPER, s.id, cell)
		KIND_BELT:
			var b := _create_belt(type_id, cell, facing, true, -1, target_layer)
			if b == null:
				economy.Refund(cost)
				return _err("create_failed")
			new_id = b.id
			events.Built.emit(KIND_BELT, b.id, cell)
		_:
			economy.Refund(cost)
			return _err("unknown_kind")

	stats["built"] = int(stats["built"]) + 1
	stats["spent"] = int(stats["spent"]) + cost
	if _is_structure(kind) and not grid.InBuildArea(cell):
		stats["outlaw_built"] = int(stats.get("outlaw_built", 0)) + 1
	_recount_outlaws()
	_refresh_after_change()
	return {"ok": true, "reason": "", "id": new_id, "layer": target_layer}


## 拆除 (cell, layer) 上的建筑（layer 默认 0）。若该层无实体但存在空龙门机架（layer >= 1），则拆机架。
## 按 config.salvage_ratio 返还预算（默认 70%），剩余部分记入 stats["scrapped"]；
## 插槽 / 带面上的鬼晶会落到同层台面上；有电鬼晶拒绝白拆（force=true 只给参考解/调试）。
## 返回 {"ok": bool, "reason": String, "refund": int, "cost": int}。
func RemoveAt(cell: Vector2i, force: bool = false, layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if _has_cell(cell, layer):
		if not force:
			var e := _get_cell(cell, layer)
			if String(e.get("kind", "")) == KIND_CRYSTAL:
				var c: SimCrystal = crystals.get(int(e.get("id", -1)))
				if c != null and c.charge > 0.0001:
					return _err("charged_crystal")
		var result := _remove_entity(cell, EffectiveSalvageRatio(), layer)
		if bool(result.get("ok", false)):
			_refresh_after_change()
		return result
	if layer >= 1 and deck_cells.has(SimGrid.CellKey(cell, layer)):
		return RemoveDeckAt(cell, layer, EffectiveSalvageRatio())
	return _err("empty")


## 拆除 (cell, layer) 上的龙门承重机架。若台面有造物或正上方还有更高层机架，拒绝拆除。
func RemoveDeckAt(cell: Vector2i, layer: int, refund_ratio: float = -1.0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if layer < 1:
		return _err("empty")
	var k := SimGrid.CellKey(cell, layer)
	if not deck_cells.has(k):
		return _err("empty")
	if _has_cell(cell, layer):
		return _err("deck_occupied")
	if deck_cells.has(SimGrid.CellKey(cell, layer + 1)):
		return _err("deck_supported_above")
	var did := int(deck_cells[k])
	var dk: SimDeck = decks.get(did)
	if dk == null:
		deck_cells.erase(k)
		return _err("missing")
	var ratio := EffectiveSalvageRatio() if refund_ratio < 0.0 else refund_ratio
	var refund_cost := dk.cost
	deck_cells.erase(k)
	decks.erase(did)
	var refund := 0
	if ratio > 0.0 and refund_cost > 0:
		refund = maxi(0, int(floor(float(refund_cost) * ratio + 0.0001)))
		economy.Refund(refund)
		stats["salvaged"] = int(stats.get("salvaged", 0)) + refund
		stats["scrapped"] = int(stats.get("scrapped", 0)) + (refund_cost - refund)
	events.DeckChanged.emit(cell, layer, false)
	events.Removed.emit(KIND_DECK, did)
	_recount_outlaws()
	_refresh_after_change()
	return {"ok": true, "reason": "", "refund": refund, "cost": refund_cost}


## 拆除并把插槽 / 带面上的鬼晶落到同层台面上。refund_ratio=0 用于「被魅拆掉」。
func _remove_entity(cell: Vector2i, refund_ratio: float, layer: int = 0) -> Dictionary:
	if not _has_cell(cell, layer):
		return _err("empty")
	var entry := _get_cell(cell, layer)
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))
	var refund_cost := 0
	match kind:
		KIND_GHOST:
			var g: SimGhost = ghosts.get(id)
			if g == null:
				return _err("missing")
			refund_cost = g.cost
			ghosts.erase(id)
			_erase_cell(cell, layer)
			events.Removed.emit(KIND_GHOST, id)
		KIND_MECH:
			var m: SimMechanism = mechanisms.get(id)
			if m == null:
				return _err("missing")
			refund_cost = m.cost
			var slotted := m.crystal_id
			mechanisms.erase(id)
			_erase_cell(cell, layer)
			if slotted >= 0:
				var c: SimCrystal = crystals.get(slotted)
				if c != null:
					c.slotted_in = -1
					c.cell = cell
					c.layer = layer
					c.ride_belt = -1
					_set_cell(cell, layer, {"kind": KIND_CRYSTAL, "id": c.id})
			events.Removed.emit(KIND_MECH, id)
		KIND_CRYSTAL:
			var c2: SimCrystal = crystals.get(id)
			if c2 == null:
				return _err("missing")
			refund_cost = c2.cost
			crystals.erase(id)
			_erase_cell(cell, layer)
			events.Removed.emit(KIND_CRYSTAL, id)
		KIND_SWAPPER:
			var s: SimSwapper = swappers.get(id)
			if s == null:
				return _err("missing")
			refund_cost = s.cost
			swappers.erase(id)
			_erase_cell(cell, layer)
			events.Removed.emit(KIND_SWAPPER, id)
		KIND_BELT:
			var b: SimBelt = belts.get(id)
			if b == null:
				return _err("missing")
			refund_cost = b.cost
			# 先规划每颗带面晶落点：放不下就整次拆除失败，绝不把鬼晶丢成 cell=(-1,-1)。
			var planned: Array = []
			for cid in b.items:
				if crystals.get(int(cid)) == null:
					continue
				var spot := _claim_belt_drop(cell, planned, layer)
				if spot.x < 0:
					return _err("no_room")
				planned.append(spot)
			_erase_cell(cell, layer)
			belts.erase(id)
			var pi := 0
			for cid in b.items:
				var bc: SimCrystal = crystals.get(int(cid))
				if bc == null:
					continue
				var target: Vector2i = planned[pi]
				pi += 1
				bc.ride_belt = -1
				bc.slotted_in = -1
				bc.cell = target
				bc.layer = layer
				_set_cell(target, layer, {"kind": KIND_CRYSTAL, "id": bc.id})
			b.items.clear()
			events.Removed.emit(KIND_BELT, id)
		_:
			return _err("unknown_kind")
	var refund := 0
	if refund_ratio > 0.0 and refund_cost > 0:
		refund = maxi(0, int(floor(float(refund_cost) * refund_ratio + 0.0001)))
		economy.Refund(refund)
		stats["salvaged"] = int(stats.get("salvaged", 0)) + refund
		stats["scrapped"] = int(stats.get("scrapped", 0)) + (refund_cost - refund)
	if _is_structure(kind) and not grid.InBuildArea(cell):
		_recount_outlaws()
	return {"ok": true, "reason": "", "refund": refund, "cost": refund_cost}


## 把一格上的建筑整体挪到另一格（支持同层或跨层挪位，目标层需有承重台面）。
## 插槽里的鬼晶跟着机关走；带面上的鬼晶跟着带子走；相位不变（位置变了，场会立刻重算）。
func MoveEntity(from_cell: Vector2i, to_cell: Vector2i, from_layer: int = 0, to_layer: int = -1) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	var dst_layer := from_layer if to_layer < 0 else to_layer
	if not _has_cell(from_cell, from_layer):
		return _err("empty")
	if not CanBuildAt(to_cell, dst_layer):
		return _err("outside_build")
	if not HasFloorSupport(to_cell, dst_layer):
		return _err("no_support")
	if _has_cell(to_cell, dst_layer):
		return _err("occupied")
	var entry := _get_cell(from_cell, from_layer)
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))

	if kind == KIND_GHOST:
		var g: SimGhost = ghosts.get(id)
		if g == null:
			return _err("missing")
		_erase_cell(from_cell, from_layer)
		_set_cell(to_cell, dst_layer, {"kind": KIND_GHOST, "id": id})
		g.cell = to_cell
		g.layer = dst_layer
		g.base = grid.CellToWorld(to_cell)
	elif kind == KIND_MECH:
		var m: SimMechanism = mechanisms.get(id)
		if m == null:
			return _err("missing")
		_erase_cell(from_cell, from_layer)
		_set_cell(to_cell, dst_layer, {"kind": KIND_MECH, "id": id})
		m.cell = to_cell
		m.layer = dst_layer
		m.base = grid.CellToWorld(to_cell)
		if m.crystal_id >= 0 and crystals.has(m.crystal_id):
			crystals[m.crystal_id].layer = dst_layer
	elif kind == KIND_BELT:
		var b: SimBelt = belts.get(id)
		if b == null:
			return _err("missing")
		_erase_cell(from_cell, from_layer)
		_set_cell(to_cell, dst_layer, {"kind": KIND_BELT, "id": id})
		b.cell = to_cell
		b.layer = dst_layer
		b.base = grid.CellToWorld(to_cell)
		for cid in b.items:
			var bc: SimCrystal = crystals.get(int(cid))
			if bc != null:
				bc.cell = to_cell
				bc.layer = dst_layer
	elif kind == KIND_SWAPPER:
		var s: SimSwapper = swappers.get(id)
		if s == null:
			return _err("missing")
		_erase_cell(from_cell, from_layer)
		_set_cell(to_cell, dst_layer, {"kind": KIND_SWAPPER, "id": id})
		s.cell = to_cell
		s.layer = dst_layer
		s.base = grid.CellToWorld(to_cell)
	else:
		return _err("cannot_move")

	events.Moved.emit(kind, id, from_cell, to_cell)
	stats["moves"] = int(stats.get("moves", 0)) + 1
	_recount_outlaws()
	_refresh_after_change()
	return {"ok": true, "reason": ""}


## 原地旋转一格上的建筑朝向（鬼 / 机关 / 传送带 / 装卸臂）。不收费用，暂停中也可执行。
func RotateEntity(cell: Vector2i, step: int = 1, layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if not _has_cell(cell, layer):
		return _err("empty")
	var entry := _get_cell(cell, layer)
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))
	var new_facing := 0
	match kind:
		KIND_GHOST:
			var g: SimGhost = ghosts.get(id)
			if g == null:
				return _err("missing")
			g.facing = posmod(g.facing + step, 4)
			new_facing = g.facing
		KIND_MECH:
			var m: SimMechanism = mechanisms.get(id)
			if m == null:
				return _err("missing")
			m.facing = posmod(m.facing + step, 4)
			new_facing = m.facing
		KIND_BELT:
			var b: SimBelt = belts.get(id)
			if b == null:
				return _err("missing")
			b.facing = posmod(b.facing + step, 4)
			new_facing = b.facing
		KIND_SWAPPER:
			var s: SimSwapper = swappers.get(id)
			if s == null:
				return _err("missing")
			s.facing = posmod(s.facing + step, 4)
			new_facing = s.facing
		_:
			return _err("cannot_rotate")
	events.Rotated.emit(kind, id, cell, new_facing)
	_refresh_after_change()
	return {"ok": true, "reason": "", "facing": new_facing}


## 拿起地上或带面上的鬼晶（一次只能拿一块）。传送带最前面那颗也能拿。
func PickCrystal(cell: Vector2i, layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if held_crystal >= 0:
		return _err("hands_full")
	var entry := CellEntity(cell, layer)
	if entry.is_empty():
		return _err("no_crystal")
	var kind := String(entry.get("kind", ""))
	if kind == KIND_BELT:
		var b: SimBelt = belts.get(int(entry["id"]))
		if b == null or b.items.is_empty():
			return _err("no_crystal")
		var cid := b.TakeFront()
		var bc: SimCrystal = crystals.get(cid)
		if bc == null:
			return _err("missing")
		bc.ride_belt = -1
		bc.cell = Vector2i(-1, -1)
		held_crystal = cid
		events.CrystalHeld.emit(cid, true)
		return {"ok": true, "reason": ""}
	if kind != KIND_CRYSTAL:
		return _err("no_crystal")
	var c: SimCrystal = crystals.get(int(entry["id"]))
	if c == null:
		return _err("missing")
	_erase_cell(cell, layer)
	c.cell = Vector2i(-1, -1)
	held_crystal = c.id
	events.CrystalHeld.emit(c.id, true)
	return {"ok": true, "reason": ""}


## 把手上的鬼晶放到空地（或传送带上）。上层需要承重机架。
func DropHeld(cell: Vector2i, layer: int = 0) -> Dictionary:
	if held_crystal < 0:
		return _err("empty_hand")
	if not grid.InField3(cell, layer):
		return _err("outside_build")
	var c: SimCrystal = crystals.get(held_crystal)
	if c == null:
		held_crystal = -1
		return _err("missing")
	if _has_cell(cell, layer):
		var entry := _get_cell(cell, layer)
		if String(entry.get("kind", "")) == KIND_BELT:
			var b: SimBelt = belts.get(int(entry["id"]))
			if b != null and b.HasRoom():
				c.cell = cell
				c.layer = b.layer
				c.slotted_in = -1
				c.ride_belt = b.id
				b.Accept(c.id)
				held_crystal = -1
				events.CrystalChanged.emit(c.id, c.charge)
				_refresh_after_change()
				return {"ok": true, "reason": ""}
		return _err("occupied")
	if not CanBuildAt(cell, layer):
		return _err("outside_build")
	if not HasFloorSupport(cell, layer):
		return _err("no_support")
	c.cell = cell
	c.layer = layer
	c.slotted_in = -1
	c.ride_belt = -1
	_set_cell(cell, layer, {"kind": KIND_CRYSTAL, "id": c.id})
	held_crystal = -1
	events.CrystalChanged.emit(c.id, c.charge)
	_refresh_after_change()
	return {"ok": true, "reason": ""}


## 把手上的鬼晶插进机关的槽。
func InsertHeld(mech_cell: Vector2i, layer: int = 0) -> Dictionary:
	if held_crystal < 0:
		return _err("empty_hand")
	var entry := CellEntity(mech_cell, layer)
	if entry.is_empty() or String(entry.get("kind", "")) != KIND_MECH:
		return _err("not_mechanism")
	var m: SimMechanism = mechanisms.get(int(entry["id"]))
	if m == null:
		return _err("missing")
	if m.crystal_id >= 0:
		return _err("slot_full")
	var c: SimCrystal = crystals.get(held_crystal)
	if c == null:
		held_crystal = -1
		return _err("missing")
	if c.charge < 1.0:
		return _err("empty_crystal")
	m.crystal_id = c.id
	c.slotted_in = m.id
	c.layer = m.layer
	c.cell = Vector2i(-1, -1)
	c.ride_belt = -1
	held_crystal = -1
	stats["manual_inserts"] = int(stats.get("manual_inserts", 0)) + 1
	events.CrystalInserted.emit(m.id, c.id)
	_refresh_after_change()
	return {"ok": true, "reason": ""}


## 一键换晶：把手里有电的鬼晶直接换进已有鬼晶的机关槽里，旧晶直接落回手上。
## 避免「先取旧晶 → 放地上 → 拿新晶 → 插槽」的四步重复操作。
func SwapHeld(mech_cell: Vector2i, layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if held_crystal < 0:
		return _err("empty_hand")
	var entry := CellEntity(mech_cell, layer)
	if entry.is_empty() or String(entry.get("kind", "")) != KIND_MECH:
		return _err("not_mechanism")
	var m: SimMechanism = mechanisms.get(int(entry["id"]))
	if m == null:
		return _err("missing")
	if m.crystal_id < 0:
		return InsertHeld(mech_cell, layer)
	var new_c: SimCrystal = crystals.get(held_crystal)
	if new_c == null:
		held_crystal = -1
		return _err("missing")
	if new_c.charge < 1.0:
		return _err("empty_crystal")
	var old_id := m.crystal_id
	var old_c: SimCrystal = crystals.get(old_id)
	m.crystal_id = new_c.id
	new_c.slotted_in = m.id
	new_c.layer = m.layer
	new_c.cell = Vector2i(-1, -1)
	new_c.ride_belt = -1
	if old_c != null:
		old_c.slotted_in = -1
		old_c.cell = Vector2i(-1, -1)
		old_c.ride_belt = -1
		held_crystal = old_c.id
		events.CrystalEjected.emit(m.id, old_c.id)
		events.CrystalHeld.emit(old_c.id, true)
	else:
		held_crystal = -1
	stats["manual_inserts"] = int(stats.get("manual_inserts", 0)) + 1
	events.CrystalInserted.emit(m.id, new_c.id)
	_refresh_after_change()
	return {"ok": true, "reason": "swapped", "ejected": old_id}


## 开关「试机锁定」：锁定后准备阶段的波次倒计时冻结，物理与自动化仍全速运行。
func SetPrepHold(held: bool) -> void:
	if prep_hold == held:
		return
	prep_hold = held
	events.PrepHoldChanged.emit(prep_hold)
	_update_hint(true)


## 当前是否正处于自由试机（准备期且倒计时已锁定）。
func IsLabPrep() -> bool:
	return prep_hold and run_state == PLAYING and waves != null and waves.state == SimWaves.PREP


## 试机阶段一键补满初始电量（第 1 波开始前的试机锁定期间，或增量模式试机锁定期间可用，防止反复实验把电量耗光）。
func RefillLabCrystals() -> Dictionary:
	var allowed := (incremental and prep_hold and run_state == PLAYING) or (IsLabPrep() and waves.next_index == 0)
	if not allowed:
		return _err("not_lab_prep")
	var refilled := 0
	for cid in crystals:
		var c: SimCrystal = crystals[cid]
		if incremental and c.slotted_in >= 0:
			continue
		if c.charge < c.capacity - 0.01:
			c.charge = c.capacity
			events.CrystalChanged.emit(c.id, c.charge)
			refilled += 1
	events.LabRefilled.emit()
	_refresh_after_change()
	return {"ok": true, "reason": "", "refilled": refilled}


## 教程辅助：发放引导鼓励魂币，防止新手因余额不足卡在升级/扩地教学步骤。
func TutorialGrantBonus(amount: int) -> void:
	if amount > 0:
		economy.Earn(amount)


## 教程辅助：在领地边缘刷出 1 只低血缓慢的练习小魅，供新手亲眼见证脉冲炸怪与即时爆币。
func TutorialSpawnPracticeEnemy() -> int:
	var spawn_cell := Vector2i(maxi(0, grid.build_rect.position.x - 1), int(grid.height / 2))
	var pos := grid.CellToWorld(spawn_cell)
	return SpawnEnemy(pos, 16.0, 0.65, 1.0, false, 8, 1, 0.0)


## 解锁一组蓝图（供渐进里程碑与新手引导调用），返回本次新解锁的 id 列表并广播 BlueprintsUnlocked。
func UnlockBlueprints(ids: Array) -> Array:
	var newly: Array = []
	for raw_id in ids:
		var uid := String(raw_id)
		if not uid.is_empty() and not economy.IsUnlocked(uid):
			economy.Unlock(uid)
			newly.append(uid)
	if not newly.is_empty():
		events.BlueprintsUnlocked.emit(newly)
	return newly


## 教程辅助：补齐本阶魅王召唤进度，方便新手立刻体验召唤第 1 阶魅王。
func TutorialEnsureBossReady() -> void:
	if incremental and boss_active_id < 0:
		tier_kills = maxi(tier_kills, tier_goal)
		_update_hint(true)


## 提前开波：若处于试机锁定先解除锁定，并跳过准备阶段剩余倒计时，下一 tick 立刻刷怪。
func SkipPrep() -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	if waves == null or waves.state != SimWaves.PREP:
		return _err("not_prep")
	if prep_hold:
		prep_hold = false
		events.PrepHoldChanged.emit(false)
	var skipped := waves.SkipPrep()
	if skipped <= 0.0:
		return _err("not_prep")
	_update_hint(true)
	return {"ok": true, "reason": "", "skipped": skipped}


## 通关后保留整座工场无缝进入无尽守夜模式。
func EnterEndless() -> Dictionary:
	if run_state != CLEARED:
		return _err("not_cleared")
	run_state = PLAYING
	paused = false
	var idx := waves.StartEndless()
	_snapshot = Snapshot()
	events.EndlessStarted.emit(idx)
	_refresh_after_change()
	return {"ok": true, "reason": "", "wave": idx}


## 当前是否处于无尽守夜模式。
func IsEndless() -> bool:
	return waves != null and waves.endless


## 探查某格的场强与分区（只读，不修改模拟状态；layer 用于查看高台状态）。
func ProbeCell(cell: Vector2i, layer: int = 0) -> Dictionary:
	if not grid.InField(cell):
		return {"valid": false}
	var pos := grid.CellToWorld(cell)
	var env := field.EnvelopeAt(pos, 0.0)
	var zone := "safe"
	if env >= config.clear_line:
		zone = "clear"
	elif env >= config.damage_line:
		zone = "damage"
	return {
		"valid": true,
		"cell": cell,
		"layer": layer,
		"has_deck": layer >= 1 and deck_cells.has(SimGrid.CellKey(cell, layer)),
		"supported": HasFloorSupport(cell, layer),
		"envelope": env,
		"zone": zone,
		"outlaw": allow_outlaw and not grid.InBuildArea(cell),
	}


## 放置前预览：只读计算如果把 (kind, type_id, facing) 放在 (cell, layer) 会发生什么几何/波场交互。
## 不修改任何 Sim 状态，供表现层画范围环 / 接触提示 / 干涉预测。
func PreviewPlacement(kind: String, type_id: String, cell: Vector2i, facing: int, layer: int = 0) -> Dictionary:
	var target_layer := maxi(1, layer) if kind == KIND_DECK else layer
	var out: Dictionary = {
		"valid": false,
		"kind": kind,
		"type_id": type_id,
		"layer": target_layer,
		"radius": 0.0,
		"secondary_radius": 0.0,
		"targets": [],
		"env_before": 0.0,
		"env_after": 0.0,
		"interference": "",
		"summary": "",
	}
	if not grid.InField3(cell, target_layer):
		return out
	var def := _def_for(kind, type_id)
	if def.is_empty():
		return out
	out["valid"] = true
	var base := grid.CellToWorld(cell)
	var f := posmod(facing, 4)
	var dir := _facing_vec(f)
	out["env_before"] = field.EnvelopeAt(base, 0.0)

	match kind:
		KIND_DECK:
			var below_e := _get_cell(cell, target_layer - 1)
			var below_note := ""
			if not below_e.is_empty():
				below_note = " · 跨过下层造物"
			if not CanBuildDeckAt(cell, target_layer):
				if deck_cells.has(SimGrid.CellKey(cell, target_layer)):
					out["summary"] = "L%d 已有龙门机架" % target_layer
				elif not HasFloorSupport(cell, target_layer - 1):
					out["summary"] = "需先在正下方 L%d 搭建机架承重" % (target_layer - 1)
				else:
					out["summary"] = "超出可建造区域"
			else:
				out["summary"] = "L%d 承重机架 · 供上层叠放鬼/机关/带%s" % [target_layer, below_note]

		KIND_GHOST:
			var gkind := String(def.get("kind", SimGhost.KIND_TILT))
			var pulse: Dictionary = def.get("pulse", {})
			var amp := float(pulse.get("amplitude", 1.0))
			var period := maxf(0.05, float(pulse.get("period", 2.0)))
			var rng := maxf(0.1, float(pulse.get("range", 6.0)))
			# 考虑周围已有改鬼机关的 3D 实时增幅
			var amp_m := 1.0
			var rng_m := 1.0
			var p_over := 0.0
			for mid in mechanisms:
				var m: SimMechanism = mechanisms[mid]
				if not m.pushing or not m.ModifiesGhosts():
					continue
				if _dist3(m.base, m.layer, base, target_layer) <= m.effect_radius + 0.001:
					if m.effect == "amp":
						amp_m += m.amplitude_mult - 1.0
					elif m.effect == "reach":
						rng_m += m.range_mult - 1.0
					elif m.effect == "tune" and m.target_period > 0.0:
						p_over = m.target_period
			amp *= minf(amp_m, config.effect_amp_cap) * (1.0 + float(target_layer) * elevation_amp_bonus) * upg_amp_mult
			rng *= minf(rng_m, config.effect_range_cap) * (1.0 + float(target_layer) * config.elevation_range_bonus) * upg_range_mult
			if p_over > 0.0:
				period = p_over
			period /= maxf(0.2, upg_tempo_mult)
			out["radius"] = rng
			# 模拟这只鬼立正后，地面层（魅行进面）的 3D 合成场强
			var sim_field := field.Clone()
			var ph := fmod(time, period) / period * TAU
			sim_field.AddSource(base, period, ph, amp, rng, grid.LayerY(target_layer))
			var env_self := sim_field.EnvelopeAt(base, 0.0)
			var best_after := env_self
			var best_before := field.EnvelopeAt(base, 0.0)
			var worst_drop := 0.0
			var drop_before := 0.0
			var drop_after := 0.0
			for gid in ghosts:
				var og: SimGhost = ghosts[gid]
				if not og.standing and og.relay_active <= 0.0:
					continue
				var mid_p := (base + og.base) * 0.5
				var b0 := field.EnvelopeAt(mid_p, 0.0)
				var a0 := sim_field.EnvelopeAt(mid_p, 0.0)
				if a0 > best_after:
					best_after = a0
					best_before = b0
				if b0 - a0 > worst_drop:
					worst_drop = b0 - a0
					drop_before = b0
					drop_after = a0
			out["env_before"] = best_before
			out["env_after"] = best_after
			if not positive_interference and worst_drop > 0.22:
				out["interference"] = "cancel"
				out["summary"] = "局部反相抵消（%.2f → %.2f）" % [drop_before, drop_after]
			elif best_after >= config.clear_line and best_before < config.clear_line:
				out["interference"] = "clear"
				out["summary"] = "立正可越清场线（%.2f → %.2f）" % [best_before, best_after]
			elif best_after >= config.clear_line:
				out["interference"] = "clear"
				out["summary"] = "清场区叠加（峰值 %.2f）" % best_after
			elif best_after >= config.damage_line:
				out["interference"] = "damage"
				out["summary"] = "伤害区（%.2f → %.2f）" % [best_before, best_after]
			else:
				out["summary"] = "射程 %.1f · 周期 %.1fs" % [rng, period]
			if target_layer > 0:
				var bonus_pct := int(round(float(target_layer) * config.elevation_range_bonus * 100.0))
				out["summary"] = ("L%d 高层(+%d%%射程) · " % [target_layer, bonus_pct]) + String(out["summary"])
			# 锤鬼 / 撑鬼 / 接力鬼的目标提示（锤鬼支持高打低砸击！）
			var targets: Array = []
			if gkind == SimGhost.KIND_TOPPLE:
				var strike_cell := cell + _dir_delta(f)
				var target_e := _get_cell(strike_cell, target_layer)
				var strike_layer := target_layer
				var drop_strike := false
				if String(target_e.get("kind", "")) != KIND_GHOST and target_layer > 0:
					var lower_e := _get_cell(strike_cell, target_layer - 1)
					if String(lower_e.get("kind", "")) == KIND_GHOST:
						target_e = lower_e
						strike_layer = target_layer - 1
						drop_strike = true
				var label := "砸击格"
				var good := true
				if String(target_e.get("kind", "")) == KIND_GHOST:
					var tg: SimGhost = ghosts.get(int(target_e.get("id", -1)))
					if tg != null:
						var helps := tg.LeanDir() == -dir
						var drop_tag := ("高砸L%d(×%.2f) " % [strike_layer, config.vertical_strike_bonus]) if drop_strike else ""
						if tg.IsOscillate():
							label = "%s砸响「%s」" % [drop_tag, String(tg.def.get("name", "摆锤"))]
						elif helps:
							label = "%s砸脚助立「%s」" % [drop_tag, String(tg.def.get("name", "鬼"))]
						else:
							label = "%s推倒「%s」" % [drop_tag, String(tg.def.get("name", "鬼"))]
							good = false
				targets.append({"cell": strike_cell, "layer": strike_layer, "role": "strike", "good": good, "label": label})
				out["summary"] = label + " · " + String(out["summary"])
			elif gkind == SimGhost.KIND_BRACE:
				var braced := 0
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Vector2i = cell + d
					var ne := _get_cell(nc, target_layer)
					if String(ne.get("kind", "")) == KIND_GHOST:
						var ng: SimGhost = ghosts.get(int(ne.get("id", -1)))
						if ng != null and not ng.IsRelay() and ng.LeanDir() == Vector2(-float(d.x), -float(d.y)):
							braced += 1
							targets.append({"cell": nc, "layer": target_layer, "role": "support", "good": true, "label": "撑住「%s」" % String(ng.def.get("name", "鬼"))})
				if braced > 0:
					out["summary"] = "立正可撑住 %d 只同层邻鬼" % braced
			out["targets"] = targets

		KIND_MECH:
			var eff := String(def.get("effect", "push"))
			var targets2: Array = []
			if eff == "lift":
				var upper_layer := target_layer + 1
				var upper_e := _get_cell(cell, upper_layer) if grid.InLayer(upper_layer) else {}
				if String(upper_e.get("kind", "")) == KIND_GHOST:
					var ug: SimGhost = ghosts.get(int(upper_e.get("id", -1)))
					if ug != null and not ug.IsRelay():
						var gname := String(ug.def.get("name", "鬼"))
						targets2.append({"cell": cell, "layer": upper_layer, "role": "lift", "good": true, "label": "垂直顶升「%s」" % gname})
						out["summary"] = "穿架顶升正上方 L%d「%s」✓" % [upper_layer, gname]
					else:
						out["summary"] = "正上方 L%d 鬼不吃顶力" % upper_layer
				else:
					out["summary"] = "垂直向上顶升正上方 L%d 格的鬼（需搭机架）" % upper_layer
			elif eff == "push" or eff == "crank":
				var reach := float(def.get("reach", 0.62))
				var min_r := float(def.get("min_reach", 0.0))
				var hr := float(def.get("head_radius", 0.22))
				out["radius"] = reach
				out["min_reach"] = min_r
				var foot_good: Array = []
				var body_good: Array = []
				var head := base + dir * reach
				var seg_a := base + dir * maxf(0.0, min_r)
				var seg_b := base + dir * maxf(min_r + 0.05, reach)
				for gid in ghosts:
					var g2: SimGhost = ghosts[gid]
					if g2.IsRelay() or g2.layer != target_layer:
						continue
					if omni_trigger:
						var hit_omni := _cells_reached_by_mech(cell, f, eff).has(g2.cell)
						if not hit_omni:
							continue
						var gname_o := String(g2.def.get("name", "鬼"))
						if g2.IsTopple():
							body_good.append(gname_o)
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "body", "good": true, "label": "推锤发砸「%s」✓" % gname_o})
						elif g2.IsOscillate():
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "body", "good": false, "label": "慢推不动「%s」（需用锤鬼重砸！）" % gname_o})
						else:
							foot_good.append(gname_o)
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "foot", "good": true, "label": "驱动「%s」✓" % gname_o})
						continue
					var d_foot := head.distance_to(g2.FootWorld()) if eff == "push" else _seg_dist(g2.FootWorld(), seg_a, seg_b)
					var d_body := head.distance_to(g2.BodyWorld()) if eff == "push" else _seg_dist(g2.BodyWorld(), seg_a, seg_b)
					if d_foot <= g2.foot_radius + hr:
						var gname := String(g2.def.get("name", "鬼"))
						if g2.IsTopple():
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "foot", "good": false, "label": "顶脚不发锤「%s」（需从背后推倒！）" % gname})
						elif g2.IsOscillate():
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "foot", "good": false, "label": "慢推不动「%s」（需锤鬼重砸！）" % gname})
						else:
							foot_good.append(gname)
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "foot", "good": true, "label": "顶脚「%s」" % gname})
					elif d_body <= g2.body_radius + hr:
						var gname2 := String(g2.def.get("name", "鬼"))
						if g2.IsTopple():
							body_good.append(gname2)
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "body", "good": true, "label": "推倒发锤「%s」" % gname2})
						elif g2.IsOscillate():
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "body", "good": false, "label": "慢推不动「%s」（需锤鬼重砸！）" % gname2})
						else:
							targets2.append({"cell": g2.cell, "layer": g2.layer, "role": "body", "good": false, "label": "推身会倒「%s」（应改顶翘脚）" % gname2})
				if not foot_good.is_empty():
					out["summary"] = ("驱动 ✓：" if omni_trigger else "顶住脚 ✓：") + "、".join(foot_good)
				elif not body_good.is_empty():
					out["summary"] = ("推动发锤 ✓：" if omni_trigger else "推背发锤 ✓：") + "、".join(body_good)
				elif not targets2.is_empty():
					out["summary"] = String(targets2[0]["label"])
				else:
					out["summary"] = "未对准同层鬼（按 R 旋转朝向）"
			else:
				var er := float(def.get("effect_radius", 4.5))
				out["radius"] = er
				var affected := 0
				for gid in ghosts:
					var g3: SimGhost = ghosts[gid]
					if _dist3(base, target_layer, g3.base, g3.layer) <= er + 0.001:
						affected += 1
						targets2.append({"cell": g3.cell, "layer": g3.layer, "role": eff, "good": true, "label": String(g3.def.get("name", "鬼"))})
				out["summary"] = "立体覆盖 %d 只鬼（3D 半径 %.1f）" % [affected, er]
			out["targets"] = targets2

		KIND_SWAPPER:
			var sr := float(def.get("service_radius", 1.7))
			var cr := float(def.get("crystal_radius", 2.6))
			var br := float(def.get("belt_radius", 2.2))
			var drain_v := float(def.get("drain", 1.0))
			out["radius"] = sr
			out["secondary_radius"] = cr
			var mechs_in := 0
			var targets3: Array = []
			for mid in mechanisms:
				var m2: SimMechanism = mechanisms[mid]
				if absi(m2.layer - target_layer) <= 1 and _dist3(base, target_layer, m2.base, m2.layer) <= sr + 0.001:
					mechs_in += 1
					targets3.append({"cell": m2.cell, "layer": m2.layer, "role": "service", "good": true, "label": String(m2.def.get("name", "机关"))})
			var front_belt := false
			var back_belt := false
			var belts_in := 0
			for bid in belts:
				var b2: SimBelt = belts[bid]
				if absi(b2.layer - target_layer) > 1 or _dist3(b2.base, b2.layer, base, target_layer) > br + 0.001:
					continue
				belts_in += 1
				var off2 := b2.base - base
				if off2.length_squared() < 0.0001:
					continue
				var side := off2.normalized().dot(dir)
				if side >= 0.3:
					front_belt = true
				elif side <= -0.3:
					back_belt = true
			out["targets"] = targets3
			out["mechs_in"] = mechs_in
			out["belts_in"] = belts_in
			out["front_belt"] = front_belt or (direct_belt_loop and belts_in > 0)
			out["back_belt"] = back_belt or (direct_belt_loop and belts_in > 0)
			out["drain"] = drain_v
			if direct_belt_loop:
				if mechs_in == 0:
					out["summary"] = "跨格/跨层高速装卸臂：范围内暂无机关（可隔格/跨 ±1 层服务）"
				elif belts_in == 0:
					out["summary"] = "照看 %d 台机关 · 范围内需有传送带才能自动换晶" % mechs_in
				else:
					out["summary"] = "跨格/跨层换晶已连通 ✓：照看 %d 台机关 · 连接 %d 格传送带" % [mechs_in, belts_in]
			elif String(def.get("source", "ground")) == "belt":
				if mechs_in == 0:
					out["summary"] = "照看 0 台机关 · 正前吃料/背后吐空（换料耗 %.0f 能 · R 旋转）" % drain_v
				elif not front_belt:
					out["summary"] = "照看 %d 台机关 · 缺正前方来料带！（R 旋转 · 换料耗 %.0f 能）" % [mechs_in, drain_v]
				elif not back_belt:
					out["summary"] = "照看 %d 台机关 · 前带已接 ✓ / 背后无带将吐落空地（耗 %.0f 能）" % [mechs_in, drain_v]
				else:
					out["summary"] = "照看 %d 台机关 · 前吃后吐已连通 ✓（换料耗 %.0f 能）" % [mechs_in, drain_v]
			else:
				out["summary"] = "跨层照看 %d 台机关（半径 %.1f）" % [mechs_in, sr]

		KIND_BELT:
			var vstep := int(def.get("vertical", 0))
			if vstep != 0:
				var up_l := target_layer + vstep
				if grid.InLayer(up_l):
					var ue := _get_cell(cell, up_l)
					if String(ue.get("kind", "")) == KIND_MECH:
						out["summary"] = "垂直升料直插 L%d 机关 · %.1f 格/秒" % [up_l, float(def.get("speed", 1.0))]
					elif String(ue.get("kind", "")) == KIND_BELT:
						out["summary"] = "垂直升料接续 L%d 轨道 · %.1f 格/秒" % [up_l, float(def.get("speed", 1.0))]
					else:
						out["summary"] = "垂直升降梯：将鬼晶升至 L%d（%.1f 格/秒）" % [up_l, float(def.get("speed", 1.0))]
				else:
					out["summary"] = "已达顶层，无法继续上升"
			else:
				var next_c := cell + _dir_delta(f)
				var ne2 := _get_cell(next_c, target_layer)
				var adj_mech := false
				if direct_belt_loop:
					for d4 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if String(_get_cell(cell + d4, target_layer).get("kind", "")) == KIND_MECH:
							adj_mech = true
							break
				if adj_mech:
					out["summary"] = "紧贴机关 ✓：铺成闭合环路并放备用晶，机关自动吸满晶/吐空晶永动！"
				elif String(ne2.get("kind", "")) == KIND_MECH:
					out["summary"] = "直插前方机关 · %.1f 格/秒（按住拖可连铺）" % float(def.get("speed", 1.0))
				elif String(ne2.get("kind", "")) == KIND_BELT:
					out["summary"] = "接续前方传送带 · %.1f 格/秒（按住拖可连铺）" % float(def.get("speed", 1.0))
				elif target_layer > 0 and grid.InField(next_c) and not HasFloorSupport(next_c, target_layer):
					out["summary"] = "边缘重力下坠：鬼晶将直落低层（%.1f 格/秒）" % float(def.get("speed", 1.0))
				else:
					out["summary"] = "单向输送 %.1f 格/秒（按住拖可连铺 · 贴机关铺成一圈即闭环）" % float(def.get("speed", 1.0))

		KIND_CRYSTAL:
			var nearest_g := false
			for gid in ghosts:
				var g4: SimGhost = ghosts[gid]
				if _dist3(base, target_layer, g4.base, g4.layer) <= g4.EffRange():
					nearest_g = true
					break
			out["summary"] = "在鬼的脉冲充能范围内 ✓" if nearest_g else "不在任何鬼的脉冲范围内"
	return out


static func _facing_vec(facing: int) -> Vector2:
	match posmod(facing, 4):
		0:
			return Vector2(1, 0)
		1:
			return Vector2(0, 1)
		2:
			return Vector2(-1, 0)
	return Vector2(0, -1)


static func _seg_dist(point: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.0001:
		return point.distance_to(a)
	var t := clampf((point - a).dot(ab) / len_sq, 0.0, 1.0)
	return point.distance_to(a + ab * t)


## 把机关槽里的鬼晶取出来：优先放手上，手占着就放到同层相邻空格。
func EjectCrystal(mech_cell: Vector2i, layer: int = 0) -> Dictionary:
	var entry := CellEntity(mech_cell, layer)
	if entry.is_empty() or String(entry.get("kind", "")) != KIND_MECH:
		return _err("not_mechanism")
	var m: SimMechanism = mechanisms.get(int(entry["id"]))
	if m == null:
		return _err("missing")
	if m.crystal_id < 0:
		return _err("slot_empty")
	var c: SimCrystal = crystals.get(m.crystal_id)
	m.crystal_id = -1
	if c == null:
		return {"ok": true, "reason": ""}
	c.slotted_in = -1
	if held_crystal < 0:
		c.cell = Vector2i(-1, -1)
		held_crystal = c.id
		events.CrystalEjected.emit(m.id, c.id)
		events.CrystalHeld.emit(c.id, true)
		_refresh_after_change()
		return {"ok": true, "reason": "to_hand"}
	var spot := _adjacent_free_cell(mech_cell, m.layer)
	if spot.x < 0:
		# 没地方放，塞回槽里，保持状态自洽
		m.crystal_id = c.id
		c.slotted_in = m.id
		return _err("no_space")
	c.cell = spot
	c.layer = m.layer
	c.ride_belt = -1
	_set_cell(spot, m.layer, {"kind": KIND_CRYSTAL, "id": c.id})
	events.CrystalEjected.emit(m.id, c.id)
	_refresh_after_change()
	return {"ok": true, "reason": "to_ground"}


## 把领地向外扩 rings 圈（波次奖励）。新圈进来的越界造物自动合法化。
## 返回 {"ok": bool, "rect": Rect2i, "annexed": int}。
func ExpandTerritory(rings: int = 1) -> Dictionary:
	if rings <= 0:
		return {"ok": false, "reason": "no_rings", "annexed": 0}
	if run_state != PLAYING:
		return _err("run_not_playing")
	var before := outlaw_count
	var r := grid.build_rect
	for i in rings:
		var x0 := maxi(0, r.position.x - 1)
		var y0 := maxi(0, r.position.y - 1)
		var x1 := mini(grid.width, r.position.x + r.size.x + 1)
		var y1 := mini(grid.height, r.position.y + r.size.y + 1)
		r = Rect2i(x0, y0, x1 - x0, y1 - y0)
	grid.build_rect = r
	territory_rings += rings
	_recount_outlaws()
	var annexed := maxi(0, before - outlaw_count)
	stats["annexed"] = int(stats.get("annexed", 0)) + annexed
	events.TerritoryExpanded.emit(r, annexed)
	_refresh_after_change()
	return {"ok": true, "reason": "", "rect": r, "annexed": annexed}


## 提高建筑最大层数限制（增量模式加盖楼层用）。
func ExpandLayers(delta: int = 1) -> Dictionary:
	if delta <= 0:
		return {"ok": false, "max_layers": grid.max_layers}
	grid.max_layers += delta
	events.LayersExpanded.emit(grid.max_layers)
	return {"ok": true, "max_layers": grid.max_layers}


# ---------------------------------------------------------------------------
# 增量升级与阶位魅王
# ---------------------------------------------------------------------------

## 查询某项增量升级当前等级。
func UpgradeLevel(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))


## 查询某项增量升级下一级花费；若已满级或不存在则返回 -1。
func UpgradeCost(upgrade_id: String) -> int:
	var def := GameData.Upgrade(upgrade_id)
	if def.is_empty():
		return -1
	var lvl := UpgradeLevel(upgrade_id)
	var max_lvl := int(def.get("max_level", 0))
	if max_lvl > 0 and lvl >= max_lvl:
		return -1
	var base_cost := float(def.get("base_cost", 10))
	var cost_mult := float(def.get("cost_mult", 1.5))
	return maxi(1, roundi(base_cost * pow(cost_mult, float(lvl))))


## 判断当前是否能购买指定增量升级。
func CanBuyUpgrade(upgrade_id: String) -> bool:
	if run_state != PLAYING:
		return false
	var cost := UpgradeCost(upgrade_id)
	if cost < 0:
		return false
	if upgrade_id == "expand_land" and grid.build_rect.size.x >= grid.width and grid.build_rect.size.y >= grid.height:
		return false
	return debug_free_build or economy.CanAfford(cost)


## 购买一项增量升级并立刻应用其对场地 / 实体倍率的效果。
func BuyUpgrade(upgrade_id: String) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	var def := GameData.Upgrade(upgrade_id)
	if def.is_empty():
		return _err("unknown_upgrade")
	var cost := UpgradeCost(upgrade_id)
	if cost < 0:
		return _err("max_level")
	if upgrade_id == "expand_land" and grid.build_rect.size.x >= grid.width and grid.build_rect.size.y >= grid.height:
		return _err("max_land")
	if not debug_free_build:
		if not economy.CanAfford(cost):
			return _err("no_budget")
		if not economy.Spend(cost):
			return _err("no_budget")
	var new_lvl := UpgradeLevel(upgrade_id) + 1
	upgrades[upgrade_id] = new_lvl
	if upgrade_id == "expand_land":
		ExpandTerritory(1)
	elif upgrade_id == "expand_layers":
		ExpandLayers(1)
	if incremental:
		var upg_unlocks: Variant = level.get("upgrade_unlocks", {})
		if upg_unlocks is Dictionary:
			var ids: Variant = upg_unlocks.get(upgrade_id, [])
			if ids is Array and not ids.is_empty():
				UnlockBlueprints(ids)
	_recalc_upgrades()
	events.UpgradePurchased.emit(upgrade_id, new_lvl, cost)
	_refresh_after_change()
	return {"ok": true, "reason": "", "id": upgrade_id, "level": new_lvl, "cost": cost}


## 根据当前升级等级重算所有全局倍率，并同步到存活的鬼与鬼晶。
func _recalc_upgrades() -> void:
	upg_belt_speed_mult = 1.0 + 0.25 * float(UpgradeLevel("belt_speed"))
	var arm_lvl := UpgradeLevel("arm_speed")
	upg_arm_speed_mult = 1.0 + 0.25 * float(arm_lvl)
	upg_arm_drain_mult = 0.0 if arm_lvl >= 2 else (0.5 if arm_lvl == 1 else 1.0)
	var crystal_lvl := UpgradeLevel("crystal_cap")
	if crystal_cap_base > 0.0:
		var default_cap := maxf(1.0, float(GameData.Crystal("crystal").get("capacity", 5.0)))
		upg_crystal_cap_bonus = (crystal_cap_base - default_cap) + 3.0 * float(crystal_lvl)
	else:
		upg_crystal_cap_bonus = (3.0 if incremental else 0.0) + 3.0 * float(crystal_lvl)
	upg_crystal_charge_bonus = 1.0 * float(crystal_lvl)
	upg_tempo_mult = 1.0 + 0.15 * float(UpgradeLevel("tempo"))
	var wave_lvl := UpgradeLevel("wave_power")
	upg_amp_mult = 1.0 + 0.18 * float(wave_lvl)
	upg_range_mult = 1.0 + 0.10 * float(wave_lvl)

	for gid in ghosts:
		var g: SimGhost = ghosts[gid]
		g.elevation_amp_bonus = elevation_amp_bonus
		g.global_amp_mult = upg_amp_mult
		g.global_range_mult = upg_range_mult
		g.global_tempo_mult = upg_tempo_mult
	for cid in crystals:
		var c: SimCrystal = crystals[cid]
		var base_cap := maxf(1.0, float(c.def.get("capacity", 3.0)))
		c.capacity = base_cap + upg_crystal_cap_bonus
		c.charge = minf(c.charge, c.capacity)


## 计算增量模式第 t 阶的普通魅或阶位魅王属性（确定性递增曲线）。
func TierEnemyStats(t: int, is_boss: bool = false) -> Dictionary:
	var lv := maxi(1, t)
	if is_boss:
		return {
			"hp": roundf(220.0 * pow(1.72, float(lv - 1))),
			"speed": clampf(0.18 + float(lv - 1) * 0.012, 0.18, 0.34),
			"armor": clampf(0.45 - float(lv - 1) * 0.03, 0.18, 0.45),
			"bounty": maxi(45, roundi(55.0 * pow(1.62, float(lv - 1)))),
			"clear_resist": config.clear_line * (1.35 + float(lv - 1) * 0.48),
		}
	return {
		"hp": roundf(32.0 * pow(1.52, float(lv - 1))),
		"speed": clampf(0.46 + float(lv - 1) * 0.035, 0.46, 0.95),
		"armor": 1.0,
		"bounty": maxi(4, roundi(5.0 * pow(1.48, float(lv - 1)))),
		"clear_resist": 0.0 if lv <= 2 else config.clear_line * (1.0 + maxf(0.0, float(lv - 3)) * 0.12),
	}


## 当前是否可以主动召唤本阶魅王挑战晋阶。
func CanSummonTierBoss() -> bool:
	return incremental and run_state == PLAYING and boss_active_id < 0 and tier_kills >= tier_goal


## 在当前厂区外圈召唤本阶魅王。
func SummonTierBoss() -> Dictionary:
	if not CanSummonTierBoss():
		return _err("boss_not_ready")
	var est := TierEnemyStats(tier, true)
	var angle_rad := deg_to_rad(fmod(float(tier) * 127.0 + 45.0, 360.0))
	var rad := clampf(maxf(float(grid.build_rect.size.x), float(grid.build_rect.size.y)) * 0.5 + 3.2, 6.2, grid.FieldRadius() + 0.8)
	var pos := Vector2(cos(angle_rad), sin(angle_rad)) * rad
	var eid := SpawnEnemy(
		pos,
		float(est["hp"]),
		float(est["speed"]),
		float(est["armor"]),
		true,
		int(est["bounty"]),
		tier,
		float(est["clear_resist"]))
	boss_active_id = eid
	events.TierBossSummoned.emit(tier, eid)
	_update_hint(true)
	return {"ok": true, "reason": "", "enemy_id": eid, "tier": tier}


# ---------------------------------------------------------------------------
# 快照 / 回溯
# ---------------------------------------------------------------------------

## 完整快照（用于失败回溯与存档，含 3D 楼层与龙门机架）。
func Snapshot() -> Dictionary:
	var ghost_list: Array = []
	for id in ghosts:
		ghost_list.append(ghosts[id].Export())
	var mech_list: Array = []
	for id in mechanisms:
		mech_list.append(mechanisms[id].Export())
	var crystal_list: Array = []
	for id in crystals:
		crystal_list.append(crystals[id].Export())
	var swapper_list: Array = []
	for id in swappers:
		swapper_list.append(swappers[id].Export())
	var belt_list: Array = []
	for id in belts:
		belt_list.append(belts[id].Export())
	var deck_list: Array = []
	for id in decks:
		deck_list.append(decks[id].Export())
	return {
		"version": 3,
		"ghosts": ghost_list,
		"mechanisms": mech_list,
		"crystals": crystal_list,
		"swappers": swapper_list,
		"belts": belt_list,
		"decks": deck_list,
		"economy": economy.Export(),
		"breaches": breaches,
		"next_wave": waves.next_index,
		"endless": waves.endless,
		"next_id": _next_id,
		"stats": stats.duplicate(),
		"resonance_charge": resonance_charge,
		"resonance_ready_at": resonance_ready_at,
		"build_rect": [grid.build_rect.position.x, grid.build_rect.position.y, grid.build_rect.size.x, grid.build_rect.size.y],
		"territory_rings": territory_rings,
		"upgrades": upgrades.duplicate(),
		"tier": tier,
		"tier_kills": tier_kills,
		"tier_goal": tier_goal,
		"max_layers": grid.max_layers,
	}


## 失败后回到「上一波刚打完」的瞬间：布局、楼层机架、预算、鬼能全部回滚，解锁保留。
func RestoreSnapshot() -> void:
	if _snapshot.is_empty():
		return
	var snap := _snapshot
	_clear_entities()
	economy.Import(snap.get("economy", {}))
	breaches = int(snap.get("breaches", 0))
	_next_id = int(snap.get("next_id", 1))
	stats = snap.get("stats", stats).duplicate()
	held_crystal = -1
	resonance_charge = float(snap.get("resonance_charge", 0.0))
	resonance_ready_at = float(snap.get("resonance_ready_at", 0.0))
	_pulse_tick_sum = 0.0
	_pulse_tick_count = 0
	_pulse_centroid = Vector2.ZERO
	territory_rings = int(snap.get("territory_rings", 0))
	var br: Array = snap.get("build_rect", [])
	if br.size() == 4:
		grid.build_rect = Rect2i(int(br[0]), int(br[1]), int(br[2]), int(br[3]))
	if snap.has("max_layers"):
		grid.max_layers = maxi(1, int(snap["max_layers"]))
	var snap_upgs: Variant = snap.get("upgrades", {})
	upgrades = snap_upgs.duplicate() if snap_upgs is Dictionary else {}
	tier = maxi(1, int(snap.get("tier", tier)))
	tier_kills = maxi(0, int(snap.get("tier_kills", 0)))
	tier_goal = maxi(1, int(snap.get("tier_goal", tier_goal)))
	boss_active_id = -1
	_recalc_upgrades()

	for data in snap.get("decks", []):
		var dk := _create_deck(String(data.get("type", "gantry")), Vector2i.ZERO, maxi(1, int(data.get("layer", 1))), 0, false, int(data.get("id", -1)))
		if dk != null:
			dk.Import(data)
			dk.base = grid.CellToWorld(dk.cell)
			deck_cells[SimGrid.CellKey(dk.cell, dk.layer)] = dk.id
	for data in snap.get("ghosts", []):
		var g := _create_ghost(String(data.get("type", "")), Vector2i.ZERO, 0, false, int(data.get("id", -1)), int(data.get("layer", 0)))
		if g != null:
			g.Import(data)
			g.base = grid.CellToWorld(g.cell)
	for data in snap.get("mechanisms", []):
		var m := _create_mechanism(String(data.get("type", "")), Vector2i.ZERO, 0, false, int(data.get("id", -1)), int(data.get("layer", 0)))
		if m != null:
			m.Import(data)
			m.base = grid.CellToWorld(m.cell)
	for data in snap.get("belts", []):
		var b := _create_belt(String(data.get("type", "")), Vector2i.ZERO, 0, false, int(data.get("id", -1)), int(data.get("layer", 0)))
		if b != null:
			b.Import(data)
			b.base = grid.CellToWorld(b.cell)
	for data in snap.get("swappers", []):
		var s := _create_swapper(String(data.get("type", "")), Vector2i.ZERO, int(data.get("facing", 0)), false, int(data.get("id", -1)), int(data.get("layer", 0)))
		if s != null:
			s.Import(data)
			s.base = grid.CellToWorld(s.cell)
	for data in snap.get("crystals", []):
		var c := _create_crystal(String(data.get("type", "")), Vector2i.ZERO, 0.0, false, int(data.get("id", -1)), int(data.get("layer", 0)))
		if c != null:
			c.Import(data)
			if c.slotted_in >= 0:
				c.cell = Vector2i(-1, -1)
			elif c.ride_belt >= 0:
				var b2: SimBelt = belts.get(c.ride_belt)
				if b2 != null:
					c.cell = b2.cell
					c.layer = b2.layer
					if not b2.items.has(c.id):
						b2.items.append(c.id)
				else:
					c.ride_belt = -1
			elif c.cell.x >= 0:
				_set_cell(c.cell, c.layer, {"kind": KIND_CRYSTAL, "id": c.id})
	# 重建 3D 占用表与层 0 镜像（Import 不负责写 cells_3d）
	for id in ghosts:
		var g2: SimGhost = ghosts[id]
		_set_cell(g2.cell, g2.layer, {"kind": KIND_GHOST, "id": id})
	for id in mechanisms:
		var m2: SimMechanism = mechanisms[id]
		_set_cell(m2.cell, m2.layer, {"kind": KIND_MECH, "id": id})
	for id in swappers:
		var s2: SimSwapper = swappers[id]
		_set_cell(s2.cell, s2.layer, {"kind": KIND_SWAPPER, "id": id})
	for id in belts:
		var b3: SimBelt = belts[id]
		_set_cell(b3.cell, b3.layer, {"kind": KIND_BELT, "id": id})
	# 插槽引用修复
	for id in mechanisms:
		var m3: SimMechanism = mechanisms[id]
		if m3.crystal_id >= 0 and not crystals.has(m3.crystal_id):
			m3.crystal_id = -1
		elif m3.crystal_id >= 0:
			crystals[m3.crystal_id].layer = m3.layer

	enemies.clear()
	run_state = PLAYING
	paused = false
	prep_hold = false
	waves.endless = bool(snap.get("endless", false))
	waves.Begin(int(snap.get("next_wave", 0)))
	_recount_outlaws()
	_recalc_upgrades()
	_rebuild_field()
	_update_heat_now()
	_hint_key = ""
	_update_hint(true)
	events.WorldRestored.emit()


# ---------------------------------------------------------------------------
# 内部：实体创建
# ---------------------------------------------------------------------------

func _def_for(kind: String, type_id: String) -> Dictionary:
	if not GameData.HasDefinition(kind, type_id):
		return {}
	match kind:
		KIND_GHOST:
			if not _ghost_defs.has(type_id):
				_ghost_defs[type_id] = GameData.Ghost(type_id)
			return _ghost_defs[type_id]
		KIND_MECH:
			if not _mech_defs.has(type_id):
				_mech_defs[type_id] = GameData.Mechanism(type_id)
			return _mech_defs[type_id]
		KIND_CRYSTAL:
			if not _crystal_defs.has(type_id):
				_crystal_defs[type_id] = GameData.Crystal(type_id)
			return _crystal_defs[type_id]
		KIND_SWAPPER:
			if not _swapper_defs.has(type_id):
				_swapper_defs[type_id] = GameData.Swapper(type_id)
			return _swapper_defs[type_id]
		KIND_BELT:
			if not _belt_defs.has(type_id):
				_belt_defs[type_id] = GameData.Belt(type_id)
			return _belt_defs[type_id]
		KIND_DECK:
			if not _deck_defs.has(type_id):
				_deck_defs[type_id] = GameData.Deck(type_id)
			return _deck_defs[type_id]
	return {}


func _create_deck(type_id: String, cell: Vector2i, layer: int, facing: int = 0, register: bool = true, forced_id: int = -1) -> SimDeck:
	var d := _def_for(KIND_DECK, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var dk := SimDeck.new()
	dk.Configure(id, type_id, d, cell, maxi(1, layer), facing, grid.CellToWorld(cell))
	decks[id] = dk
	if register:
		deck_cells[SimGrid.CellKey(cell, dk.layer)] = id
	return dk


func _create_ghost(type_id: String, cell: Vector2i, facing: int, register: bool = true, forced_id: int = -1, layer: int = 0) -> SimGhost:
	var d := _def_for(KIND_GHOST, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var g := SimGhost.new()
	g.Configure(id, type_id, d, cell, posmod(facing, 4), grid.CellToWorld(cell), layer)
	g.elevation_range_bonus = config.elevation_range_bonus
	g.elevation_amp_bonus = elevation_amp_bonus
	g.global_amp_mult = upg_amp_mult
	g.global_range_mult = upg_range_mult
	g.global_tempo_mult = upg_tempo_mult
	ghosts[id] = g
	if register:
		_set_cell(cell, layer, {"kind": KIND_GHOST, "id": id})
	return g


func _create_mechanism(type_id: String, cell: Vector2i, facing: int, register: bool = true, forced_id: int = -1, layer: int = 0) -> SimMechanism:
	var d := _def_for(KIND_MECH, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var m := SimMechanism.new()
	m.Configure(id, type_id, d, cell, posmod(facing, 4), grid.CellToWorld(cell), layer)
	mechanisms[id] = m
	if register:
		_set_cell(cell, layer, {"kind": KIND_MECH, "id": id})
	return m


func _create_crystal(type_id: String, cell: Vector2i, charge: float, register: bool = true, forced_id: int = -1, layer: int = 0) -> SimCrystal:
	var d := _def_for(KIND_CRYSTAL, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var c := SimCrystal.new()
	c.Configure(id, type_id, d, cell, 0.0, layer)
	var base_cap := maxf(1.0, float(d.get("capacity", 3.0)))
	c.capacity = base_cap + upg_crystal_cap_bonus
	c.charge = clampf(charge, 0.0, c.capacity)
	crystals[id] = c
	if register and cell.x >= 0 and cell.y >= 0:
		_set_cell(cell, layer, {"kind": KIND_CRYSTAL, "id": id})
	return c


func _create_swapper(type_id: String, cell: Vector2i, facing: int = 0, register: bool = true, forced_id: int = -1, layer: int = 0) -> SimSwapper:
	var d := _def_for(KIND_SWAPPER, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var s := SimSwapper.new()
	s.Configure(id, type_id, d, cell, posmod(facing, 4), grid.CellToWorld(cell), layer)
	swappers[id] = s
	if register:
		_set_cell(cell, layer, {"kind": KIND_SWAPPER, "id": id})
	return s


func _create_belt(type_id: String, cell: Vector2i, facing: int, register: bool = true, forced_id: int = -1, layer: int = 0) -> SimBelt:
	var d := _def_for(KIND_BELT, type_id)
	if d.is_empty():
		return null
	var id := forced_id if forced_id >= 0 else _next_id
	if forced_id < 0:
		_next_id += 1
	var b := SimBelt.new()
	b.Configure(id, type_id, d, cell, posmod(facing, 4), grid.CellToWorld(cell), layer)
	belts[id] = b
	if register:
		_set_cell(cell, layer, {"kind": KIND_BELT, "id": id})
	return b


func _place_initial(entry: Dictionary) -> void:
	var kind := String(entry.get("kind", ""))
	var type_id := String(entry.get("type", ""))
	var cdata: Array = entry.get("cell", [0, 0])
	var cell := Vector2i(int(cdata[0]), int(cdata[1]))
	var facing := int(entry.get("facing", 0))
	var layer := maxi(0, int(entry.get("layer", 0)))
	match kind:
		KIND_DECK:
			if _create_deck(type_id, cell, maxi(1, layer), facing) == null:
				push_error("Sim: 初始机架创建失败 " + str(entry))
		KIND_GHOST:
			if _create_ghost(type_id, cell, facing, true, -1, layer) == null:
				push_error("Sim: 初始鬼创建失败 " + str(entry))
		KIND_MECH:
			if _create_mechanism(type_id, cell, facing, true, -1, layer) == null:
				push_error("Sim: 初始机关创建失败 " + str(entry))
		KIND_CRYSTAL:
			if _create_crystal(type_id, cell, float(entry.get("charge", 0.0)), true, -1, layer) == null:
				push_error("Sim: 初始鬼晶创建失败 " + str(entry))
		KIND_SWAPPER:
			if _create_swapper(type_id, cell, facing, true, -1, layer) == null:
				push_error("Sim: 初始搬运装置创建失败 " + str(entry))
		KIND_BELT:
			if _create_belt(type_id, cell, facing, true, -1, layer) == null:
				push_error("Sim: 初始传送带创建失败 " + str(entry))


func _clear_entities() -> void:
	ghosts.clear()
	mechanisms.clear()
	crystals.clear()
	swappers.clear()
	belts.clear()
	decks.clear()
	enemies.clear()
	cells.clear()
	cells_3d.clear()
	deck_cells.clear()


func _adjacent_free_cell(cell: Vector2i, layer: int = 0) -> Vector2i:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d in dirs:
		var c: Vector2i = cell + d
		if CanBuildAt(c, layer) and HasFloorSupport(c, layer) and not _has_cell(c, layer):
			return c
	return Vector2i(-1, -1)


## 拆传送带时给带面晶找一个同层落点：先带子原格，再向外一圈圈找有承重面的空地。
## planned 里已经有别的晶要占的格，不能重复；找不到返回 (-1,-1)，整次拆除会被拒绝。
func _claim_belt_drop(belt_cell: Vector2i, planned: Array, layer: int = 0) -> Vector2i:
	if not planned.has(belt_cell) and HasFloorSupport(belt_cell, layer):
		return belt_cell
	for radius in range(1, 7):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := belt_cell + Vector2i(dx, dy)
				if not grid.InField3(c, layer) or not HasFloorSupport(c, layer) or _has_cell(c, layer) or planned.has(c):
					continue
				return c
	return Vector2i(-1, -1)


## 找出 radius 内最近的空格（给装卸臂把晶放到同层或相邻层台面上用）。
func _free_ground_near(pos: Vector2, radius: float, layer: int = 0) -> Vector2i:
	var center := grid.WorldToCell(pos)
	var r := int(ceil(radius))
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cell := center + Vector2i(dx, dy)
			if not grid.InField3(cell, layer) or not HasFloorSupport(cell, layer) or _has_cell(cell, layer):
				continue
			var d := pos.distance_to(grid.CellToWorld(cell))
			if d <= radius and d < best_d:
				best_d = d
				best = cell
	return best


## 把鬼晶放到 (cell, layer) 的台面上。
func _drop_crystal_at(c: SimCrystal, cell: Vector2i, layer: int = 0) -> bool:
	if not grid.InField3(cell, layer) or not HasFloorSupport(cell, layer) or _has_cell(cell, layer):
		return false
	c.cell = cell
	c.layer = layer
	c.slotted_in = -1
	c.ride_belt = -1
	_set_cell(cell, layer, {"kind": KIND_CRYSTAL, "id": c.id})
	return true


## 记账：哪些平面列上存在领地外的越界造物（多层同一列按独立造物计入压力，魅寻路按列去重）。
func _recount_outlaws() -> void:
	outlaw_cells.clear()
	outlaw_count = 0
	if allow_outlaw and not debug_build_anywhere:
		var seen: Dictionary = {}
		for k in cells_3d:
			var cell := Vector2i(k.x, k.y)
			if grid.InBuildArea(cell):
				continue
			var kind := String(cells_3d[k].get("kind", ""))
			if _is_structure(kind):
				outlaw_count += 1
				if not seen.has(cell):
					seen[cell] = true
					outlaw_cells.append(cell)
		for dk_key in deck_cells:
			var dcell := Vector2i(dk_key.x, dk_key.y)
			if grid.InBuildArea(dcell):
				continue
			outlaw_count += 1
			if not seen.has(dcell):
				seen[dcell] = true
				outlaw_cells.append(dcell)


func _is_structure(kind: String) -> bool:
	return kind == KIND_GHOST or kind == KIND_MECH or kind == KIND_BELT or kind == KIND_SWAPPER or kind == KIND_DECK


# ---------------------------------------------------------------------------
# 内部：每 tick 结算
# ---------------------------------------------------------------------------

func _tick_swappers(dt: float) -> void:
	for sid in swappers:
		var s: SimSwapper = swappers[sid]
		s.work_pulse = maxf(0.0, s.work_pulse - dt)
		s.timer += dt
		if s.timer < s.swap_period / maxf(0.1, upg_arm_speed_mult):
			continue
		var worked := _loader_action(s)
		if worked:
			s.timer = 0.0
			s.work_pulse = 0.5


## 装卸臂：带面 / 机关槽 / 地面之间的定向搬运，支持 ±1 层立体抓放，一次只做一个动作。
## strict_belt_loop=true 时：彻底杜绝「扔地上/捡地上」绕过闭环的后门，必须搭真传送带闭环！
## 朝向规则：正前方的带子是来料（青箭吸满晶），背后的带子是回程（橙尾吐空晶去光波区充能）。
func _loader_action(s: SimSwapper) -> bool:
	# ① 槽里的空晶：能换就一次换完（空晶走背后回程带，前带充能晶塞回槽），机关不断电
	var spent_mech := _spent_mechanism_near(s)
	if spent_mech != null:
		var spent: SimCrystal = crystals.get(spent_mech.crystal_id)
		if spent == null:
			spent_mech.crystal_id = -1
			s.last_status = "idle"
			return false
		var src := _charged_belt_crystal_near(s, not direct_belt_loop)
		var dest := _belt_with_room_any(s) if direct_belt_loop else _belt_with_room_behind(s)
		if src != null:
			var placed := false
			if dest != null:
				_detach_crystal(spent)
				spent.slotted_in = -1
				spent.ride_belt = dest.id
				spent.cell = dest.cell
				spent.layer = dest.layer
				dest.Accept(spent.id)
				placed = true
			elif not strict_belt_loop:
				var spot := _free_ground_near(s.base, s.crystal_radius, s.layer)
				if spot.x >= 0:
					_detach_crystal(spent)
					spent.slotted_in = -1
					spent.ride_belt = -1
					_drop_crystal_at(spent, spot, s.layer)
					placed = true
			else:
				s.last_status = "no_return_belt"
			if placed:
				spent_mech.crystal_id = -1
				_detach_crystal(src)
				if not debug_infinite_energy:
					src.charge = maxf(0.0, src.charge - s.drain * upg_arm_drain_mult)
				src.slotted_in = spent_mech.id
				src.layer = spent_mech.layer
				src.ride_belt = -1
				src.cell = Vector2i(-1, -1)
				spent_mech.crystal_id = src.id
				stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
				s.last_status = "working"
				events.CrystalEjected.emit(spent_mech.id, spent.id)
				events.CrystalInserted.emit(spent_mech.id, src.id)
				events.CrystalChanged.emit(src.id, src.charge)
				events.SwapperWorked.emit(s.id, spent_mech.id, src.id)
				return true
		# 没有可换的前带充能晶：先把空晶卸到背后回程带（严格闭环模式下绝不扔地上！）
		if dest != null:
			_detach_crystal(spent)
			spent.slotted_in = -1
			spent.ride_belt = dest.id
			spent.cell = dest.cell
			spent.layer = dest.layer
			dest.Accept(spent.id)
			spent_mech.crystal_id = -1
			stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
			s.last_status = "no_intake_crystal"
			events.CrystalEjected.emit(spent_mech.id, spent.id)
			return true
		if not strict_belt_loop:
			var spot2 := _free_ground_near(s.base, s.crystal_radius, s.layer)
			if spot2.x >= 0:
				_detach_crystal(spent)
				spent.slotted_in = -1
				spent.ride_belt = -1
				_drop_crystal_at(spent, spot2, s.layer)
				spent_mech.crystal_id = -1
				stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
				s.last_status = "working"
				events.CrystalEjected.emit(spent_mech.id, spent.id)
				return true
		s.last_status = "no_return_belt"
		return false

	# ② 空槽上料：仅从传送带取充能晶
	var empty_mech := _empty_mechanism_near(s)
	if empty_mech != null:
		var src2 := _charged_belt_crystal_near(s, not direct_belt_loop)
		if src2 != null:
			_detach_crystal(src2)
			if not debug_infinite_energy:
				src2.charge = maxf(0.0, src2.charge - s.drain * upg_arm_drain_mult)
			src2.slotted_in = empty_mech.id
			src2.layer = empty_mech.layer
			src2.ride_belt = -1
			src2.cell = Vector2i(-1, -1)
			empty_mech.crystal_id = src2.id
			stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
			s.last_status = "working"
			events.CrystalInserted.emit(empty_mech.id, src2.id)
			events.CrystalChanged.emit(src2.id, src2.charge)
			events.SwapperWorked.emit(s.id, empty_mech.id, src2.id)
			return true
		s.last_status = "no_intake_crystal"
		return false

	# 严格闭环模式：禁止把带面晶丢地上，也禁止从地上隔空捡晶上带！
	if strict_belt_loop:
		s.last_status = "idle"
		return false

	# ③ 尽头带面上的空晶 → 附近空地（不打断正在流动的回程闭环）
	for bid in belts:
		var b: SimBelt = belts[bid]
		if b.items.is_empty():
			continue
		if absi(b.layer - s.layer) > 1 or _dist3(b.base, b.layer, s.base, s.layer) > s.belt_radius + 0.001:
			continue
		if s.BeltSide(b) < -0.15 or _belt_flows_into_belt(b):
			continue
		var front: SimCrystal = crystals.get(int(b.items[0]))
		if front == null:
			b.TakeFront()
			continue
		if front.charge >= 1.0:
			continue
		var spot3 := _free_ground_near(b.base, s.crystal_radius, b.layer)
		if spot3.x < 0:
			continue
		b.TakeFront()
		front.ride_belt = -1
		front.slotted_in = -1
		_drop_crystal_at(front, spot3, b.layer)
		stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
		s.last_status = "working"
		return true

	# ④ 地面充能晶 → 同向的去程带（或垂直升降梯）
	var belt2 := _belt_with_room_aligned(s)
	if belt2 != null:
		var src3 := _charged_ground_crystal_near(s)
		if src3 != null:
			_detach_crystal(src3)
			if not debug_infinite_energy:
				src3.charge = maxf(0.0, src3.charge - s.drain * upg_arm_drain_mult)
			src3.cell = belt2.cell
			src3.layer = belt2.layer
			src3.ride_belt = belt2.id
			src3.slotted_in = -1
			belt2.Accept(src3.id)
			stats["loader_swaps"] = int(stats.get("loader_swaps", 0)) + 1
			s.last_status = "working"
			events.CrystalChanged.emit(src3.id, src3.charge)
			return true
	s.last_status = "idle"
	return false


## 判断一条带子前方（或悬边下落目标）是否直接衔接另一条带子（属于流动回路，不中途截胡）。
func _belt_flows_into_belt(b: SimBelt) -> bool:
	if b.IsElevator():
		var up_l := b.layer + b.vertical_step
		return grid.InLayer(up_l) and String(_get_cell(b.cell, up_l).get("kind", "")) == KIND_BELT
	var to := b.cell + _dir_delta(b.facing)
	if not grid.InField(to):
		return false
	if _has_cell(to, b.layer) or HasFloorSupport(to, b.layer):
		return String(_get_cell(to, b.layer).get("kind", "")) == KIND_BELT
	if b.layer > 0:
		for drop_l in range(b.layer - 1, -1, -1):
			if _has_cell(to, drop_l) or HasFloorSupport(to, drop_l):
				return String(_get_cell(to, drop_l).get("kind", "")) == KIND_BELT
	return false


## 服务范围内最近的一个空槽机关（支持 ±1 层）。
func _empty_mechanism_near(s: SimSwapper) -> SimMechanism:
	var best: SimMechanism = null
	var best_d := INF
	for mid in mechanisms:
		var m: SimMechanism = mechanisms[mid]
		if m.crystal_id >= 0:
			continue
		if absi(m.layer - s.layer) > 1:
			continue
		var d := _dist3(m.base, m.layer, s.base, s.layer)
		if d <= s.service_radius + 0.001 and d < best_d:
			best_d = d
			best = m
	return best


## 附近地上、够搬的充能晶（装卸臂用，半径取 crystal_radius，支持 ±1 层）。
func _charged_ground_crystal_near(s: SimSwapper) -> SimCrystal:
	var best: SimCrystal = null
	var best_d := INF
	for id in crystals:
		var c: SimCrystal = crystals[id]
		if not c.IsOnGround():
			continue
		if c.charge < 1.0 + s.drain * upg_arm_drain_mult:
			continue
		if absi(c.layer - s.layer) > 1:
			continue
		var w := grid.CellToWorld(c.cell)
		var dist := _dist3(w, c.layer, s.base, s.layer)
		if dist <= s.crystal_radius and dist < best_d:
			best_d = dist
			best = c
	return best


## 附近带面上、够搬的充能晶（支持 ±1 层）。front_first=true 时优先拿正前方带子上的。
func _charged_belt_crystal_near(s: SimSwapper, front_first: bool = false) -> SimCrystal:
	var passes := [true, false] if front_first else [false]
	for want_front in passes:
		var best: SimCrystal = null
		var best_d := INF
		for bid in belts:
			var b: SimBelt = belts[bid]
			if b.items.is_empty():
				continue
			if absi(b.layer - s.layer) > 1:
				continue
			var side := s.BeltSide(b)
			if want_front and side <= 0.15:
				continue
			var d := _dist3(b.base, b.layer, s.base, s.layer)
			if d > s.belt_radius + 0.001:
				continue
			if d >= best_d:
				continue
			for cid in b.items:
				var c: SimCrystal = crystals.get(int(cid))
				if c == null:
					continue
				if c.charge >= 1.0 + s.drain * upg_arm_drain_mult:
					best_d = d
					best = c
					break
		if best != null:
			return best
	return null


## 全向装卸臂（direct_belt_loop 模式）：服务半径内任意一条有空位的流动传送带（支持 ±1 层），无需死记前后半区！
func _belt_with_room_any(s: SimSwapper) -> SimBelt:
	var best_flow: SimBelt = null
	var best_flow_d := INF
	var best_any: SimBelt = null
	var best_any_d := INF
	for bid in belts:
		var b: SimBelt = belts[bid]
		if not b.HasRoom():
			continue
		if absi(b.layer - s.layer) > 1:
			continue
		var d := _dist3(b.base, b.layer, s.base, s.layer)
		if d > s.belt_radius + 0.001:
			continue
		if _belt_flows_into_belt(b):
			if d < best_flow_d:
				best_flow_d = d
				best_flow = b
		elif not strict_belt_loop and d < best_any_d:
			best_any_d = d
			best_any = b
	return best_flow if best_flow != null else best_any


## 背后（回程方向）还有空位的传送带（支持 ±1 层）。
func _belt_with_room_behind(s: SimSwapper) -> SimBelt:
	var best: SimBelt = null
	var best_d := INF
	for bid in belts:
		var b: SimBelt = belts[bid]
		if not b.HasRoom():
			continue
		if absi(b.layer - s.layer) > 1:
			continue
		if s.BeltSide(b) >= -0.15:
			continue
		var d := _dist3(b.base, b.layer, s.base, s.layer)
		if d <= s.belt_radius + 0.001 and d < best_d:
			best_d = d
			best = b
	return best


## 正前方、且和装置朝同一方向走（或是升降梯）的空位传送带（支持 ±1 层）。
func _belt_with_room_aligned(s: SimSwapper) -> SimBelt:
	var best: SimBelt = null
	var best_d := INF
	var face := s.FacingDir()
	for bid in belts:
		var b: SimBelt = belts[bid]
		if not b.HasRoom():
			continue
		if absi(b.layer - s.layer) > 1:
			continue
		if s.BeltSide(b) <= 0.15:
			continue
		if not b.IsElevator() and b.PushDir().dot(face) < 0.5:
			continue
		var d := _dist3(b.base, b.layer, s.base, s.layer)
		if d <= s.belt_radius + 0.001 and d < best_d:
			best_d = d
			best = b
	return best


## 服务范围内「最需要换料」的机关（支持 ±1 层）：先比谁更空，再比谁更近。
func _spent_mechanism_near(s: SimSwapper) -> SimMechanism:
	var best: SimMechanism = null
	var best_charge := 2.0
	var best_d := INF
	for mid in mechanisms:
		var m: SimMechanism = mechanisms[mid]
		if m.crystal_id < 0:
			continue
		var c: SimCrystal = crystals.get(m.crystal_id)
		if c == null:
			m.crystal_id = -1
			continue
		if c.charge >= 1.0:
			continue
		if absi(m.layer - s.layer) > 1:
			continue
		var d := _dist3(m.base, m.layer, s.base, s.layer)
		if d > s.service_radius + 0.001:
			continue
		if c.charge < best_charge - 0.001 or (absf(c.charge - best_charge) <= 0.001 and d < best_d):
			best_charge = c.charge
			best_d = d
			best = m
	return best


## 把一颗晶从它现在的位置（地面 / 带面）摘下来，不处理槽内引用。
func _detach_crystal(c: SimCrystal) -> void:
	if c.ride_belt >= 0:
		var b: SimBelt = belts.get(c.ride_belt)
		if b != null:
			b.RemoveItem(c.id)
		c.ride_belt = -1
	elif c.cell.x >= 0 and c.slotted_in < 0:
		_erase_cell(c.cell, c.layer)
	c.cell = Vector2i(-1, -1)


func _tick_belts(dt: float) -> void:
	for bid in belts:
		var b: SimBelt = belts[bid]
		b.move_timer += dt
		var period := b.MovePeriod() / maxf(0.1, upg_belt_speed_mult)
		var guard := 0
		while b.move_timer >= period and guard < 4:
			guard += 1
			b.move_timer -= period
			if b.items.is_empty():
				break
			if not _belt_advance(b):
				break


## 把带子最前面那颗晶往前送一格（升降梯则垂直上升一层；高层悬边带会借重力自然下坠到低层）。成功返回 true。
func _belt_advance(b: SimBelt) -> bool:
	if b.items.is_empty():
		return false
	var cid := int(b.items[0])
	var c: SimCrystal = crystals.get(cid)
	if c == null:
		b.TakeFront()
		return true
	if b.IsElevator():
		var up_layer := b.layer + b.vertical_step
		if not grid.InLayer(up_layer):
			return false
		return _belt_deliver_to(b, c, b.cell, up_layer)
	var to := b.cell + _dir_delta(b.facing)
	if not grid.InField(to):
		return false
	# 先尝试送到同层 (to, b.layer)
	if _has_cell(to, b.layer) or HasFloorSupport(to, b.layer):
		return _belt_deliver_to(b, c, to, b.layer)
	# 同层前方既无实体又无机架托底 → 借重力垂直落向低层第一个有实体或有台面的层！
	if b.layer > 0:
		for drop_l in range(b.layer - 1, -1, -1):
			if _has_cell(to, drop_l) or HasFloorSupport(to, drop_l):
				return _belt_deliver_to(b, c, to, drop_l)
	return false


func _belt_deliver_to(b: SimBelt, c: SimCrystal, to: Vector2i, to_layer: int) -> bool:
	var entry := _get_cell(to, to_layer)
	if entry.is_empty():
		if _drop_crystal_at(c, to, to_layer):
			b.TakeFront()
			stats["belt_transfers"] = int(stats.get("belt_transfers", 0)) + 1
			events.BeltDelivered.emit(b.id, c.id)
			return true
		return false
	var kind := String(entry.get("kind", ""))
	if kind == KIND_BELT:
		var nb: SimBelt = belts.get(int(entry.get("id", -1)))
		if nb != null and nb.HasRoom():
			b.TakeFront()
			nb.Accept(c.id)
			c.ride_belt = nb.id
			c.cell = to
			c.layer = to_layer
			stats["belt_transfers"] = int(stats.get("belt_transfers", 0)) + 1
			events.BeltDelivered.emit(b.id, c.id)
			return true
		return false
	if kind == KIND_MECH:
		var m: SimMechanism = mechanisms.get(int(entry.get("id", -1)))
		if m != null and m.crystal_id < 0 and c.charge >= 1.0:
			b.TakeFront()
			c.ride_belt = -1
			c.cell = Vector2i(-1, -1)
			c.layer = m.layer
			c.slotted_in = m.id
			m.crystal_id = c.id
			stats["belt_deliveries"] = int(stats.get("belt_deliveries", 0)) + 1
			stats["belt_transfers"] = int(stats.get("belt_transfers", 0)) + 1
			events.CrystalInserted.emit(m.id, c.id)
			events.BeltDelivered.emit(b.id, c.id)
			return true
		return false
	return false


func _dir_delta(facing: int) -> Vector2i:
	match posmod(facing, 4):
		0:
			return Vector2i(1, 0)
		1:
			return Vector2i(0, 1)
		2:
			return Vector2i(-1, 0)
	return Vector2i(0, -1)


func _tick_mechanisms(dt: float) -> void:
	for mid in mechanisms:
		var m: SimMechanism = mechanisms[mid]
		m.belt_io_cooldown = maxf(0.0, m.belt_io_cooldown - dt)
		m.pushing = false
		if m.crystal_id < 0:
			continue
		var c: SimCrystal = crystals.get(m.crystal_id)
		if c == null:
			m.crystal_id = -1
			continue
		if c.charge < 1.0:
			continue
		m.pushing = true
		m.push_timer += dt
		var m_period := m.push_period / maxf(0.1, upg_tempo_mult)
		if m.push_timer >= m_period:
			m.push_timer -= m_period
			if not debug_infinite_energy:
				c.charge = maxf(0.0, c.charge - m.energy_per_push)
				stats["energy_spent"] = float(stats.get("energy_spent", 0.0)) + m.energy_per_push
			events.MechanismPushed.emit(m.id, m.HeadWorld())
			events.MechanismEnergyChanged.emit(m.id, c.charge)
			if c.charge < 1.0:
				m.pushing = false
	if direct_belt_loop:
		_direct_belt_service()


## 极简直连传送带闭环（direct_belt_loop=true）：
##   只要一条流动的传送带紧贴机关（上下左右 4 邻格同层），机关就会自动：
##     1) 耗尽空晶时立刻吐到相邻流动传送带上（带它绕去光波区充能）；
##     2) 槽空时自动从相邻传送带吸取满电鬼晶（支持一步无缝对调不断电！）。
func _direct_belt_service() -> void:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for mid in mechanisms:
		var m: SimMechanism = mechanisms[mid]
		if m.belt_io_cooldown > 0.0:
			continue
		var adj_belts: Array = []
		for d in dirs:
			var e := _get_cell(m.cell + d, m.layer)
			if String(e.get("kind", "")) == KIND_BELT:
				var b: SimBelt = belts.get(int(e.get("id", -1)))
				if b != null and not b.IsElevator():
					adj_belts.append(b)
		if adj_belts.is_empty():
			continue

		# 寻找相邻带面上最饱满的一颗满电鬼晶（排除刚刚吐出的同一颗，避免原地抖动）
		var best_src: SimCrystal = null
		var best_src_belt: SimBelt = null
		var best_charge := 0.0
		for b_raw in adj_belts:
			var b: SimBelt = b_raw
			for cid in b.items:
				var c: SimCrystal = crystals.get(int(cid))
				if c == null or c.charge < 1.0:
					continue
				if c.id == m.last_ejected_id and c.charge < minf(c.capacity, 2.0):
					continue
				if c.charge > best_charge:
					best_charge = c.charge
					best_src = c
					best_src_belt = b

		# 寻找相邻带面上能把空晶带走的流动回程带（strict_belt_loop 下要求带子后续连通下一格）
		var out_belt: SimBelt = null
		for b_raw2 in adj_belts:
			var b2: SimBelt = b_raw2
			if not b2.HasRoom():
				continue
			if strict_belt_loop and not _belt_flows_into_belt(b2):
				continue
			out_belt = b2
			break

		# 情况 A：机关槽里的晶耗尽了（charge < 1.0）
		if m.crystal_id >= 0:
			var cur: SimCrystal = crystals.get(m.crystal_id)
			if cur == null:
				m.crystal_id = -1
			elif cur.charge < 1.0 and out_belt != null:
				# 一步无缝换晶：把空晶吐上回程带，同时若有满电晶就直接吸进槽！
				_detach_crystal(cur)
				cur.slotted_in = -1
				cur.ride_belt = out_belt.id
				cur.cell = out_belt.cell
				cur.layer = out_belt.layer
				out_belt.Accept(cur.id)
				m.crystal_id = -1
				m.last_ejected_id = cur.id
				m.belt_io_cooldown = 0.28
				stats["belt_transfers"] = int(stats.get("belt_transfers", 0)) + 1
				events.CrystalEjected.emit(m.id, cur.id)
				events.BeltDelivered.emit(out_belt.id, cur.id)
				if best_src != null and best_src.id != cur.id:
					_detach_crystal(best_src)
					best_src.slotted_in = m.id
					best_src.layer = m.layer
					best_src.ride_belt = -1
					best_src.cell = Vector2i(-1, -1)
					m.crystal_id = best_src.id
					stats["belt_deliveries"] = int(stats.get("belt_deliveries", 0)) + 1
					events.CrystalInserted.emit(m.id, best_src.id)
					if best_src_belt != null:
						events.BeltDelivered.emit(best_src_belt.id, best_src.id)
			continue

		# 情况 B：机关是空槽，旁边传送带有满电鬼晶直接吸入！
		if m.crystal_id < 0 and best_src != null:
			_detach_crystal(best_src)
			best_src.slotted_in = m.id
			best_src.layer = m.layer
			best_src.ride_belt = -1
			best_src.cell = Vector2i(-1, -1)
			m.crystal_id = best_src.id
			m.last_ejected_id = -1
			m.belt_io_cooldown = 0.28
			stats["belt_deliveries"] = int(stats.get("belt_deliveries", 0)) + 1
			events.CrystalInserted.emit(m.id, best_src.id)
			if best_src_belt != null:
				events.BeltDelivered.emit(best_src_belt.id, best_src.id)


## 查询指定水平传送带是否处于一条「闭合传送带环路」中；若是，返回环内全部传送带 ID（按流动顺序），否则返回空数组。
func BeltLoopIds(start_belt_id: int) -> Array[int]:
	var out: Array[int] = []
	if not belts.has(start_belt_id):
		return out
	var start_b: SimBelt = belts[start_belt_id]
	if start_b == null or start_b.IsElevator():
		return out
	var cur: SimBelt = start_b
	var seen: Dictionary = {}
	for _step in 48:
		if seen.has(cur.id):
			if cur.id == start_belt_id and out.size() >= 2:
				return out
			return []
		seen[cur.id] = true
		out.append(cur.id)
		var next_cell := cur.cell + _dir_delta(cur.facing)
		var ne := _get_cell(next_cell, cur.layer)
		if String(ne.get("kind", "")) != KIND_BELT:
			return []
		var nb: SimBelt = belts.get(int(ne.get("id", -1)))
		if nb == null or nb.IsElevator():
			return []
		cur = nb
	return []


## 查询某条传送带所在闭环的综合状态（供表现层高亮流光与接通正反馈使用，纯只读）。
func BeltLoopInfo(belt_id: int) -> Dictionary:
	var ids := BeltLoopIds(belt_id)
	if ids.is_empty():
		return {"closed": false, "ids": [], "cells": [], "layer": 0, "mech_count": 0, "crystal_count": 0}
	var cells_arr: Array[Vector2i] = []
	var layer := 0
	var mech_seen: Dictionary = {}
	var crystal_count := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for bid in ids:
		var b: SimBelt = belts.get(bid)
		if b == null:
			continue
		layer = b.layer
		cells_arr.append(b.cell)
		crystal_count += b.items.size()
		for d in dirs:
			var e := _get_cell(b.cell + d, b.layer)
			if String(e.get("kind", "")) == KIND_MECH:
				mech_seen[int(e.get("id", -1))] = true
	return {
		"closed": true,
		"ids": ids,
		"cells": cells_arr,
		"layer": layer,
		"mech_count": mech_seen.size(),
		"crystal_count": crystal_count,
	}


## 返回一台水平机关按朝向能触及的格子集合（push=前方 1 格，crank=前方 2 格）。
func _cells_reached_by_mech(m_cell: Vector2i, m_facing: int, eff: String) -> Array[Vector2i]:
	var d := _dir_delta(m_facing)
	if eff == "crank":
		return [m_cell + d, m_cell + d * 2]
	return [m_cell + d]


## 供表现层查询：这台机关当前是否对准并作用于指定鬼（支持 omni_trigger 与经典模式统一口径）。
func MechanismDrivesGhost(m: SimMechanism, g: SimGhost) -> bool:
	if m == null or g == null or g.IsRelay() or not m.AppliesTorque():
		return false
	if m.effect == "lift":
		return g.cell == m.cell and g.layer == m.layer + 1
	if g.layer != m.layer:
		return false
	if omni_trigger:
		if g.IsOscillate():
			return false
		return _cells_reached_by_mech(m.cell, m.facing, m.effect).has(g.cell)
	if m.effect == "crank":
		return m.SegmentDistance(g.FootWorld()) <= g.foot_radius + m.head_radius \
			or m.SegmentDistance(g.BodyWorld()) <= g.body_radius + m.head_radius
	var head := m.HeadWorld()
	return head.distance_to(g.FootWorld()) <= g.foot_radius + m.head_radius \
		or head.distance_to(g.BodyWorld()) <= g.body_radius + m.head_radius


func _tick_ghosts(dt: float) -> void:
	# 先发掉到点的接力脉冲（它们会作为波源进入本 tick 的场）。
	_flush_due_relays()

	# 机关对鬼的参数改写（每 tick 重算，离开半径就恢复）。
	for gid in ghosts:
		var gr: SimGhost = ghosts[gid]
		gr.amp_mult = 1.0
		gr.range_mult = 1.0
		gr.period_override = 0.0
	for mid in mechanisms:
		var m: SimMechanism = mechanisms[mid]
		if not m.pushing or not m.ModifiesGhosts():
			continue
		for gid in ghosts:
			var g: SimGhost = ghosts[gid]
			if _dist3(m.base, m.layer, g.base, g.layer) > m.effect_radius + 0.001:
				continue
			match m.effect:
				"amp":
					g.amp_mult += m.amplitude_mult - 1.0
				"reach":
					g.range_mult += m.range_mult - 1.0
				"tune":
					if m.target_period > 0.0:
						g.period_override = m.target_period
	for gid in ghosts:
		var gc: SimGhost = ghosts[gid]
		gc.amp_mult = minf(gc.amp_mult, config.effect_amp_cap)
		gc.range_mult = minf(gc.range_mult, config.effect_range_cap)

	# 先把每只鬼受到的总力矩与支撑数算出来，再统一步进（与遍历顺序无关）。
	_pulse_tick_sum = 0.0
	_pulse_tick_count = 0
	_pulse_centroid = Vector2.ZERO
	var torques: Dictionary = {}
	var supports: Dictionary = {}
	# 鬼与鬼的物理支撑：撑鬼站着时，撑住所有同层「倒向它」的邻鬼
	_compute_brace_supports(torques, supports)
	for mid in mechanisms:
		var m2: SimMechanism = mechanisms[mid]
		if not m2.pushing or not m2.AppliesTorque():
			continue
		if m2.effect == "lift":
			# 垂直顶升机关：从正下方穿架向上顶起 (cell, layer + 1) 的鬼
			var upper_e := _get_cell(m2.cell, m2.layer + 1)
			if String(upper_e.get("kind", "")) == KIND_GHOST:
				var ug: SimGhost = ghosts.get(int(upper_e.get("id", -1)))
				if ug != null and not ug.IsRelay():
					torques[ug.id] = float(torques.get(ug.id, 0.0)) - m2.push_torque
					supports[ug.id] = int(supports.get(ug.id, 0)) + 1
			continue
		for gid in ghosts:
			var g2: SimGhost = ghosts[gid]
			if g2.IsRelay() or g2.layer != m2.layer:
				continue
			if omni_trigger:
				if _cells_reached_by_mech(m2.cell, m2.facing, m2.effect).has(g2.cell):
					if g2.IsTopple():
						torques[gid] = float(torques.get(gid, 0.0)) + m2.push_torque * g2.topple_factor
					elif not g2.IsOscillate():
						torques[gid] = float(torques.get(gid, 0.0)) - m2.push_torque
						supports[gid] = int(supports.get(gid, 0)) + 1
				continue
			if m2.effect == "crank":
				if m2.SegmentDistance(g2.FootWorld()) <= g2.foot_radius + m2.head_radius:
					torques[gid] = float(torques.get(gid, 0.0)) - m2.push_torque
					supports[gid] = int(supports.get(gid, 0)) + 1
				elif m2.SegmentDistance(g2.BodyWorld()) <= g2.body_radius + m2.head_radius:
					torques[gid] = float(torques.get(gid, 0.0)) + m2.push_torque * g2.topple_factor
				continue
			var head := m2.HeadWorld()
			if head.distance_to(g2.FootWorld()) <= g2.foot_radius + m2.head_radius:
				torques[gid] = float(torques.get(gid, 0.0)) - m2.push_torque
				supports[gid] = int(supports.get(gid, 0)) + 1
			elif head.distance_to(g2.BodyWorld()) <= g2.body_radius + m2.head_radius:
				torques[gid] = float(torques.get(gid, 0.0)) + m2.push_torque * g2.topple_factor

	for gid in ghosts:
		var g3: SimGhost = ghosts[gid]
		if g3.IsRelay():
			continue
		g3.Step(dt, float(torques.get(gid, 0.0)), events, time, int(supports.get(gid, 0)))

	# 计时器与「倒下砸邻格」的结算
	var strike_ids: Array = []
	for gid in ghosts:
		var g4: SimGhost = ghosts[gid]
		g4.TickTimers(dt)
		if g4.strike_pending:
			g4.strike_pending = false
			strike_ids.append(gid)
	for gid in strike_ids:
		_resolve_strike(ghosts.get(gid))
	_resolve_resonance(dt)


## 撑鬼的支撑关系：撑鬼站着时，凡是同层「倒向它」的邻鬼都算被撑住。
## 支撑关系同时写进本 tick 的支撑数与一条给视图画的连杆。
func _compute_brace_supports(torques: Dictionary, supports: Dictionary) -> void:
	links.clear()
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for bid in ghosts:
		var b: SimGhost = ghosts[bid]
		b.support_load = 0
		if not b.IsBrace() or not b.standing:
			continue
		for d in dirs:
			var e := _get_cell(b.cell + d, b.layer)
			if e.is_empty() or String(e.get("kind", "")) != KIND_GHOST:
				continue
			var n: SimGhost = ghosts.get(int(e.get("id", -1)))
			if n == null or n.IsRelay():
				continue
			if n.LeanDir() != Vector2(-float(d.x), -float(d.y)):
				continue
			b.support_load += 1
			supports[n.id] = int(supports.get(n.id, 0)) + 1
			# 撑住 = 一直压着对方的脚，帮它立正
			torques[n.id] = float(torques.get(n.id, 0.0)) - b.support_weight
			links.append({"from": b.id, "to": n.id})


## 一只鬼倒下/倾倒时砸进它倒向的那一格。
## 同层优先；若同层为空且自身在高层（layer > 0），顺势向下砸中低一层的邻鬼，并获重力势能加成！
func _resolve_strike(g: SimGhost) -> void:
	if g == null:
		return
	var dir := g.LeanDir()
	var target_cell := g.cell + Vector2i(roundi(dir.x), roundi(dir.y))
	var e := _get_cell(target_cell, g.layer)
	var drop_mult := 1.0
	if (e.is_empty() or String(e.get("kind", "")) != KIND_GHOST) and g.layer > 0:
		var lower_e := _get_cell(target_cell, g.layer - 1)
		if String(lower_e.get("kind", "")) == KIND_GHOST:
			e = lower_e
			drop_mult = config.vertical_strike_bonus
	# 2.5D 纸片统一模式：若朝向格空着但旁边有摆锤鬼，智能重砸摆锤鬼（不会因为纸片看不清朝向而砸空）
	if omni_trigger and (e.is_empty() or String(e.get("kind", "")) != KIND_GHOST):
		for d_alt in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ne_alt := _get_cell(g.cell + d_alt, g.layer)
			if String(ne_alt.get("kind", "")) == KIND_GHOST:
				var ng_alt: SimGhost = ghosts.get(int(ne_alt.get("id", -1)))
				if ng_alt != null and ng_alt.IsOscillate():
					e = ne_alt
					drop_mult = 1.0
					break
			elif g.layer > 0:
				var le_alt := _get_cell(g.cell + d_alt, g.layer - 1)
				if String(le_alt.get("kind", "")) == KIND_GHOST:
					var lg_alt: SimGhost = ghosts.get(int(le_alt.get("id", -1)))
					if lg_alt != null and lg_alt.IsOscillate():
						e = le_alt
						drop_mult = config.vertical_strike_bonus
						break
	if not e.is_empty() and String(e.get("kind", "")) == KIND_GHOST and g.strike_torque > 0.0:
		var t: SimGhost = ghosts.get(int(e.get("id", -1)))
		if t != null and not t.IsRelay():
			var helps := t.LeanDir() == -dir
			var torque_val := g.strike_torque * drop_mult
			t.pending_impulse += (-torque_val if helps else torque_val)
			stats["strikes"] = int(stats.get("strikes", 0)) + 1
			events.GhostStruck.emit(g.id, t.id, t.base, helps)
	if g.pulse_on_strike:
		g.FireStrikePulse(events)


## 发掉所有到点的接力脉冲。只发「这一 tick 开始时就已经到点」的那批，
## 避免一条长链在同一 tick 里递归传到底。
func _flush_due_relays() -> void:
	var due: Array = []
	for gid in ghosts:
		var g: SimGhost = ghosts[gid]
		if not g.IsRelay():
			continue
		if g.relay_due >= 0.0 and g.relay_due <= time + 0.0001:
			due.append(gid)
	for gid in due:
		var g2: SimGhost = ghosts.get(gid)
		if g2 != null and g2.FireRelay(time, events):
			stats["relay_pulses"] = int(stats.get("relay_pulses", 0)) + 1


func _rebuild_field() -> void:
	field.Clear()
	for id in ghosts:
		var g: SimGhost = ghosts[id]
		var gh := grid.LayerY(g.layer)
		# 冲击脉冲的短窗口波源（锤鬼 / 摆锤鬼）
		if g.burst_active > 0.0:
			field.AddSource(g.base, g.burst_period, g.burst_phase, g.EffAmplitude(), g.EffRange(), gh)
		if g.IsRelay():
			if g.relay_active > 0.0:
				field.AddSource(g.base, g.relay_period, g.relay_phase, g.EffAmplitude(), g.EffRange(), gh)
			continue
		# 撑鬼只有在承重时才是波源；普通鬼立正就是波源
		if g.standing and (not g.IsBrace() or g.support_load > 0):
			field.AddSource(g.base, g.EffPeriod(), g.phase, g.EffAmplitude(), g.EffRange(), gh)


func _on_ghost_pulse(ghost_id: int, pos: Vector2, amplitude: float, period: float) -> void:
	if not ghosts.has(ghost_id):
		return
	_pulse_tick_sum += amplitude
	_pulse_tick_count += 1
	_pulse_centroid += pos
	stats["pulses"] = int(stats["pulses"]) + 1
	var g: SimGhost = ghosts[ghost_id]
	for i in g.charges_per_pulse:
		var c := _nearest_chargable_crystal(pos, g.EffRange(), g.layer)
		if c == null:
			break
		var added := c.AddCharge(g.charge_amount + upg_crystal_charge_bonus)
		if added > 0.0:
			stats["energy_charged"] = float(stats.get("energy_charged", 0.0)) + added
			events.CrystalChanged.emit(c.id, c.charge)
			if c.cell.x >= 0:
				events.CrystalCharged.emit(ghost_id, c.id, pos, grid.CellToWorld(c.cell), added)
	# 接力：脉冲扫到的接力鬼（含跨层立体射程内）排一次发射（下一 tick 起生效）。
	for rid in ghosts:
		if rid == ghost_id:
			continue
		var r: SimGhost = ghosts[rid]
		if not r.IsRelay():
			continue
		if _dist3(pos, g.layer, r.base, r.layer) <= g.EffRange():
			r.ScheduleRelay(time, period)


## 同频鬼在同一 tick 一起发脉冲时，把振幅加总；越过阈值就打出一发大波段。
func _resolve_resonance(dt: float) -> void:
	if _pulse_tick_count > 0:
		resonance_last_sum = _pulse_tick_sum
		resonance_charge = clampf(_pulse_tick_sum / config.resonance_threshold, 0.0, 1.0)
		if _pulse_tick_count >= 2 and _pulse_tick_sum >= config.resonance_threshold and time >= resonance_ready_at:
			_fire_resonance()
	else:
		resonance_charge = maxf(0.0, resonance_charge - config.resonance_decay * dt)


func _fire_resonance() -> void:
	var centroid := _pulse_centroid / float(maxi(1, _pulse_tick_count))
	resonance_ready_at = time + config.resonance_cooldown
	resonance_charge = 0.0

	var total_damage := 0.0
	for eid in enemies.keys():
		if not enemies.has(eid):
			continue
		var e: SimEnemy = enemies[eid]
		var d := e.pos.distance_to(centroid)
		if d > config.resonance_radius:
			continue
		var falloff := 1.0 - 0.5 * clampf(d / config.resonance_radius, 0.0, 1.0)
		var dmg := config.resonance_damage * _pulse_tick_sum * falloff
		e.hp -= dmg
		total_damage += dmg
		if e.hp <= 0.0:
			_kill_enemy(e, false)

	# 大波段也会把地上的空晶一起充满：机器轰鸣之后，下一轮有电。
	for cid in crystals:
		var c: SimCrystal = crystals[cid]
		if c.IsChargable():
			var added := c.AddCharge(config.resonance_charge_amount)
			if added > 0.0:
				stats["energy_charged"] = float(stats.get("energy_charged", 0.0)) + added
				events.CrystalChanged.emit(c.id, c.charge)

	stats["resonance_bursts"] = int(stats.get("resonance_bursts", 0)) + 1
	stats["resonance_damage"] = float(stats.get("resonance_damage", 0.0)) + total_damage
	events.ResonanceBurst.emit(centroid, _pulse_tick_sum, config.resonance_radius)


func _nearest_chargable_crystal(pos: Vector2, radius: float, src_layer: int = 0) -> SimCrystal:
	var best: SimCrystal = null
	var best_d := INF
	for id in crystals:
		var c: SimCrystal = crystals[id]
		if not c.IsChargable():
			continue
		var d := _dist3(pos, src_layer, grid.CellToWorld(c.cell), c.layer)
		if d <= radius and d < best_d:
			best_d = d
			best = c
	return best


func _tick_enemies(dt: float) -> void:
	for eid in enemies.keys():
		var e: SimEnemy = enemies[eid]
		if not enemies.has(eid):
			continue
		# 先吃脉冲伤害
		var envelope := field.EnvelopeAt(e.pos)
		if e.clear_resist > 0.0:
			if envelope >= e.clear_resist:
				_kill_enemy(e, true)
				continue
			if envelope >= config.clear_line:
				e.hp -= (envelope - config.damage_line) * config.dps_scale * 4.5 * dt
				events.EnemyDamaged.emit(e.id, e.hp)
				if e.hp <= 0.0:
					_kill_enemy(e, false)
					continue
			elif envelope >= config.damage_line:
				e.hp -= (envelope - config.damage_line) * config.dps_scale * dt * e.armor
				events.EnemyDamaged.emit(e.id, e.hp)
				if e.hp <= 0.0:
					_kill_enemy(e, false)
					continue
		else:
			if envelope >= config.clear_line:
				_kill_enemy(e, true)
				continue
			if envelope >= config.damage_line:
				e.hp -= (envelope - config.damage_line) * config.dps_scale * dt * e.armor
				events.EnemyDamaged.emit(e.id, e.hp)
				if e.hp <= 0.0:
					_kill_enemy(e, false)
					continue

		# 魅会先去拆「越界造物」——这是扩张的真实代价（支持拆毁高层结构）。
		var target := _enemy_outlaw_target(e)
		if target.x >= 0 and (TopEntityLayer(target) >= 0 or TopSupportLayer(target) > 0):
			var tp := grid.CellToWorld(target)
			var td := e.pos.distance_to(tp)
			if td <= 0.62:
				e.chew_cell = target
				e.attack_timer += dt
				if e.attack_timer >= outlaw_attack_time:
					_raze_outlaw(target, e)
				continue
			e.chew_cell = Vector2i(-1, -1)
			e.pos += (tp - e.pos).normalized() * e.speed * dt
			continue

		e.chew_cell = Vector2i(-1, -1)
		var to_center := -e.pos
		var dist := to_center.length()
		if dist <= center_radius:
			_breach(e)
			continue
		e.pos += to_center.normalized() * e.speed * dt


## 离这只魅最近的越界造物（在仇恨半径内）。没有返回 (-1,-1)。
func _enemy_outlaw_target(e: SimEnemy) -> Vector2i:
	if outlaw_cells.is_empty() or aggro_radius <= 0.0:
		return Vector2i(-1, -1)
	var best := Vector2i(-1, -1)
	var best_d := INF
	for cell in outlaw_cells:
		var d := e.pos.distance_to(grid.CellToWorld(cell))
		if d <= aggro_radius and d < best_d:
			best_d = d
			best = cell
	return best


## 拆掉一处越界造物（优先拆该列最高层的造物，跳过非越界鬼晶；否则安全移开台上鬼晶并拆空机架），魅也被这次啃食耗尽。
func _raze_outlaw(cell: Vector2i, e: SimEnemy) -> void:
	var kind := ""
	var target_layer := -1
	for l in range(grid.max_layers - 1, -1, -1):
		if _has_cell(cell, l):
			var ek := String(_get_cell(cell, l).get("kind", ""))
			if _is_structure(ek):
				target_layer = l
				kind = ek
				break
	if target_layer >= 0:
		var rm := _remove_entity(cell, 0.0, target_layer)
		if not bool(rm.get("ok", false)):
			return
	else:
		var top_dk := TopSupportLayer(cell)
		if top_dk < 1:
			return
		# 若顶层空机架上放着非越界鬼晶，先安全挪到下层或邻近空地，绝不把鬼晶当建筑啃掉
		if _has_cell(cell, top_dk) and String(_get_cell(cell, top_dk).get("kind", "")) == KIND_CRYSTAL:
			var cid := int(_get_cell(cell, top_dk).get("id", -1))
			var cr: SimCrystal = crystals.get(cid)
			if cr != null:
				var fall_l := top_dk - 1
				var dst := Vector2i(-1, -1)
				if not _has_cell(cell, fall_l) and HasFloorSupport(cell, fall_l):
					dst = cell
				else:
					dst = _free_ground_near(grid.CellToWorld(cell), 2.5, fall_l)
					if dst.x < 0 and fall_l > 0:
						fall_l = 0
						dst = _free_ground_near(grid.CellToWorld(cell), 2.5, 0)
				if dst.x < 0:
					return
				_erase_cell(cell, top_dk)
				_drop_crystal_at(cr, dst, fall_l)
		var rdk := RemoveDeckAt(cell, top_dk, 0.0)
		if not bool(rdk.get("ok", false)):
			return
		kind = KIND_DECK
	stats["outlaw_lost"] = int(stats.get("outlaw_lost", 0)) + 1
	events.OutlawRazed.emit(cell, kind)
	# 啃食者同归于尽：每个越界造物最多换掉一只魅。
	if enemies.has(e.id):
		enemies.erase(e.id)
		events.EnemyKilled.emit(e.id, e.pos, false)
	_recount_outlaws()


## 在场上生成一只魅。波次系统、增量模式与调试工具共用。
func SpawnEnemy(pos: Vector2, hp: float, speed: float, armor: float = 1.0, boss: bool = false, bounty: int = 0, enemy_tier: int = 1, clear_resist: float = 0.0) -> int:
	var id := _next_id
	_next_id += 1
	var e := SimEnemy.new().Configure(id, pos, hp, speed, armor, boss, bounty, enemy_tier, clear_resist)
	enemies[id] = e
	events.EnemySpawned.emit(id, pos, hp)
	return id


## 下一波（准备阶段为待来的波）。HUD 与场地标记用来做「读下一波」。
func NextWave() -> Dictionary:
	return waves.NextWave()


func _kill_enemy(e: SimEnemy, by_clear: bool) -> void:
	if not enemies.has(e.id):
		return
	enemies.erase(e.id)
	stats["killed"] = int(stats["killed"]) + 1
	if by_clear:
		stats["cleared_killed"] = int(stats["cleared_killed"]) + 1
	if e.bounty > 0:
		economy.Earn(e.bounty)
		stats["bounty_earned"] = int(stats.get("bounty_earned", 0)) + e.bounty
		events.EnemyBountyEarned.emit(e.id, e.pos, e.bounty, e.IsBoss())
	events.EnemyKilled.emit(e.id, e.pos, by_clear)
	if incremental:
		if e.id == boss_active_id:
			boss_active_id = -1
			tier += 1
			tier_kills = 0
			tier_goal = 8 + mini((tier - 1) * 2, 16)
			var newly_unlocked: Array = []
			var tier_unlocks: Dictionary = level.get("tier_unlocks", {})
			for raw_id in tier_unlocks.get(str(tier), []):
				var uid := String(raw_id)
				if not uid.is_empty() and not economy.IsUnlocked(uid):
					economy.Unlock(uid)
					newly_unlocked.append(uid)
			events.TierAdvanced.emit(tier, newly_unlocked)
		else:
			tier_kills += 1
		var total_kills := int(stats.get("killed", 0))
		var kill_unlocks: Variant = level.get("kill_unlocks", {})
		if kill_unlocks is Dictionary:
			for threshold_key in kill_unlocks.keys():
				var tstr := String(threshold_key)
				if not tstr.is_valid_int():
					continue
				if total_kills >= int(tstr):
					var kids: Variant = kill_unlocks[threshold_key]
					if kids is Array and not kids.is_empty():
						UnlockBlueprints(kids)


func _breach(e: SimEnemy) -> void:
	if not enemies.has(e.id):
		return
	if debug_god_mode:
		_kill_enemy(e, false)
		return
	enemies.erase(e.id)
	breaches += 1
	stats["breached"] = int(stats["breached"]) + 1
	events.EnemyBreached.emit(e.id, breaches)
	if no_fail or incremental:
		if e.id == boss_active_id:
			boss_active_id = -1
			events.TierBossRetreated.emit(tier)
		return
	if e.IsBoss():
		_run_fail("boss")
		return
	if breaches >= max_breaches and run_state == PLAYING:
		_run_fail("breaches")


func _run_fail(reason: String) -> void:
	if run_state != PLAYING:
		return
	_fail(reason)


func _tick_waves(dt: float) -> void:
	if incremental:
		if prep_hold:
			return
		if enemies.size() >= _inc_max_alive:
			return
		_inc_spawn_timer -= dt
		if _inc_spawn_timer <= 0.0:
			_inc_spawn_seq += 1
			var angle_rad := deg_to_rad(fmod(float(_inc_spawn_seq) * 137.5, 360.0))
			var rad := clampf(maxf(float(grid.build_rect.size.x), float(grid.build_rect.size.y)) * 0.5 + 3.2, 6.2, grid.FieldRadius() + 0.8)
			var spawn_pos := Vector2(cos(angle_rad), sin(angle_rad)) * rad
			var est := TierEnemyStats(tier, false)
			var shp := float(est["hp"])
			var sspd := float(est["speed"])
			var sarm := float(est["armor"])
			var sbnt := int(est["bounty"])
			var sres := float(est["clear_resist"])
			if tier >= 3 and (_inc_spawn_seq % 3 == 0):
				sarm = 0.55
				sres = config.clear_line * (1.0 + float(tier - 2) * 0.22)
			elif tier >= 2 and (_inc_spawn_seq % 4 == 0):
				sspd = minf(1.05, sspd * 1.45)
				shp = maxf(10.0, roundf(shp * 0.72))
			SpawnEnemy(spawn_pos, shp, sspd, sarm, false, sbnt, tier, sres)
			_inc_spawn_timer = clampf(2.4 - float(tier - 1) * 0.10, 0.85, 2.4)
		return
	if prep_hold and waves.state == SimWaves.PREP:
		return
	var out: Array = []
	waves.Step(dt, enemies.size(), out, WavePressureBonus())
	for directive in out:
		match String(directive.get("op", "")):
			"wave_start":
				events.WaveStarted.emit(int(directive.get("index", 0)))
			"spawn":
				SpawnEnemy(
					directive.get("pos", Vector2.ZERO),
					float(directive.get("hp", 50.0)),
					float(directive.get("speed", 0.5)),
					float(directive.get("armor", 1.0)),
					bool(directive.get("boss", false)))
			"wave_clear":
				_on_wave_cleared(int(directive.get("index", 0)))
			"all_clear":
				_win()


func _on_wave_cleared(index: int) -> void:
	var rewards: Array = level.get("rewards", [])
	if index >= 0 and index < rewards.size():
		var reward: Dictionary = rewards[index]
		economy.Earn(int(reward.get("budget", 0)))
		if reward.has("unlock"):
			economy.Unlock(String(reward.get("unlock")))
		var expand := int(reward.get("expand", expand_per_wave))
		if expand > 0:
			ExpandTerritory(expand)
	elif IsEndless():
		# 无尽守夜每清一波给递进预算；允许扩地的地图顺便扩一圈直到全图。
		var tier := maxi(1, index - rewards.size() + 1)
		economy.Earn(32 + mini(tier * 4, 40))
		if expand_per_wave > 0:
			ExpandTerritory(expand_per_wave)
	elif expand_per_wave > 0:
		ExpandTerritory(expand_per_wave)
	events.WaveCleared.emit(index)
	# 存档点：波次边界。失败回溯回到这一刻。
	_snapshot = Snapshot()


func _fail(reason: String) -> void:
	run_state = FAILED
	paused = false
	events.RunFailed.emit(reason)


func _win() -> void:
	run_state = CLEARED
	paused = false
	events.RunCleared.emit()


# ---------------------------------------------------------------------------
# 内部：热力图 / 提示
# ---------------------------------------------------------------------------

func _update_heat(dt: float) -> void:
	_heat_timer -= dt
	if _heat_timer > 0.0:
		return
	_update_heat_now()


func _update_heat_now() -> void:
	_heat_timer = 1.0 / config.heat_sample_hz
	if heat.size() != grid.width * grid.height:
		heat_w = grid.width
		heat_h = grid.height
		heat = PackedFloat32Array()
		heat.resize(heat_w * heat_h)
		heat.fill(0.0)
	var peak := 0.0
	for y in heat_h:
		for x in heat_w:
			var v := field.EnvelopeAt(grid.CellToWorld(Vector2i(x, y)))
			heat[y * heat_w + x] = v
			if v > peak:
				peak = v
	field_peak = peak


## 建造 / 取值变化后立刻刷新场与热力图（暂停时也要正确）。
func _refresh_after_change() -> void:
	_rebuild_field()
	_update_heat_now()
	_update_hint(false)


## 当前教程提示文本（HUD 初始化时直接取用；若当前键未在关卡配置，回退 default）。
func CurrentHintText() -> String:
	var fallback := ""
	for rule in level.get("hints", []):
		var w := String(rule.get("when", ""))
		if w == _hint_key:
			return String(rule.get("text", ""))
		if w == "default":
			fallback = String(rule.get("text", ""))
	return fallback


func _update_hint(force: bool) -> void:
	if run_state != PLAYING:
		return
	var key := _current_hint_key()
	if not force and key == _hint_key:
		return
	_hint_key = key
	events.HintChanged.emit(CurrentHintText())


func _has_hint_key(k: String) -> bool:
	for rule in level.get("hints", []):
		if String(rule.get("when", "")) == k:
			return true
	return false


func _any_mechanism_powered() -> bool:
	for id in mechanisms:
		var m: SimMechanism = mechanisms[id]
		if m.crystal_id >= 0:
			var c: SimCrystal = crystals.get(m.crystal_id)
			if c != null and c.charge >= 1.0:
				return true
	return false


func _current_hint_key() -> String:
	if IsLabPrep() and waves.next_index == 0 and int(stats.get("built", 0)) == 0 and not _any_mechanism_powered() and _has_hint_key("lab_prep"):
		return "lab_prep"
	if mechanisms.is_empty():
		return "no_mechanism"
	if not _any_mechanism_powered():
		return "no_power"
	if incremental and CanSummonTierBoss() and _has_hint_key("boss_ready"):
		return "boss_ready"
	if allow_outlaw and outlaw_count > 0 and _has_hint_key("outlaw"):
		return "outlaw"
	if _has_unlocked_link() and int(stats.get("strikes", 0)) == 0 and _has_hint_key("link_available"):
		return "link_available"
	if economy.IsUnlocked("belt") and belts.is_empty() and (mechanisms.size() >= 2 or time > 35.0) and _has_hint_key("no_belt"):
		return "no_belt"
	if economy.IsUnlocked("arm") and not belts.is_empty() and not _has_swapper_type("arm") and _has_hint_key("no_arm"):
		return "no_arm"
	if ghosts.size() >= 2 and resonance_charge > 0.01 and resonance_charge < 0.999 and _has_hint_key("resonance"):
		return "resonance"
	for id in ghosts:
		var g: SimGhost = ghosts[id]
		if g.standing or g.burst_active > 0.0 or g.relay_active > 0.0:
			return "default"
	return "ghost_idle"


func _has_swapper_type(type_id: String) -> bool:
	for id in swappers:
		if swappers[id].type_id == type_id:
			return true
	return false


func _has_unlocked_link() -> bool:
	for id in ["hammer", "pendulum"]:
		if economy.IsUnlocked(id):
			return true
	return false


func _has_link_ghost() -> bool:
	for id in ghosts:
		var g: SimGhost = ghosts[id]
		if g.IsTopple() or g.IsBrace() or g.IsOscillate():
			return true
	return false


func _has_ghost_type(type_id: String) -> bool:
	for id in ghosts:
		if ghosts[id].type_id == type_id:
			return true
	return false


func _err(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "id": -1}


# ---------------------------------------------------------------------------
# 调试模式公开接口（仅由 DebugPanel / Main 在调试模式下调用，不影响常规规则）
# ---------------------------------------------------------------------------

## 开关无敌模式：魅抵达中央时直接清除，不增加漏怪数也不触发魅王判负。
func DebugSetGodMode(on: bool) -> void:
	debug_god_mode = on


## 开关免费建造：建造不检查也不扣除预算。
func DebugSetFreeBuild(on: bool) -> void:
	debug_free_build = on


## 开关无限鬼能：机关发力不消耗插槽内鬼晶的电量。
func DebugSetInfiniteEnergy(on: bool) -> void:
	debug_infinite_energy = on


## 开关全图可建：无视领地范围且不触发越界激增或魅拆建筑。
func DebugSetBuildAnywhere(on: bool) -> void:
	debug_build_anywhere = on
	_recount_outlaws()
	_refresh_after_change()


## 增加或调整当前预算（向下封底为 0）。
func DebugAddBudget(amount: int) -> void:
	economy.budget = maxi(0, economy.budget + amount)


## 解锁内容目录中的全部图纸，返回本次新解锁的数量。
func DebugUnlockAll() -> int:
	var added := 0
	for entry in GameData.Catalog():
		if not (entry is Dictionary):
			continue
		var tid := String(entry.get("id", ""))
		if not tid.is_empty() and not economy.IsUnlocked(tid):
			economy.Unlock(tid)
			added += 1
	return added


## 将场上所有鬼晶（地上 / 插槽 / 带面 / 手持）一键充满至最大容量。
func DebugRefillAllCrystals() -> int:
	var count := 0
	for cid in crystals:
		var c: SimCrystal = crystals[cid]
		if c.charge < c.capacity - 0.001:
			c.charge = c.capacity
			events.CrystalChanged.emit(c.id, c.charge)
			count += 1
	_refresh_after_change()
	return count


## 在指定格（或附近最近空格）生成一颗满电鬼晶，便于调试供电。
func DebugSpawnChargedCrystal(preferred_cell: Vector2i, type_id: String = "crystal", layer: int = 0) -> Dictionary:
	if run_state != PLAYING:
		return _err("run_not_playing")
	var target := preferred_cell
	if not grid.InField(target):
		target = Vector2i(int(grid.width * 0.5), int(grid.height * 0.5))
	var dst_layer := layer if HasFloorSupport(target, layer) else 0
	if _has_cell(target, dst_layer):
		target = _claim_belt_drop(target, [target], dst_layer)
	if target.x < 0 or not grid.InField3(target, dst_layer) or _has_cell(target, dst_layer):
		return _err("no_room")
	var def := _def_for(KIND_CRYSTAL, type_id)
	if def.is_empty():
		return _err("unknown_type")
	var cap := float(def.get("capacity", 5.0)) + upg_crystal_cap_bonus
	var c := _create_crystal(type_id, target, cap, true, -1, dst_layer)
	if c == null:
		return _err("create_failed")
	events.Built.emit(KIND_CRYSTAL, c.id, target)
	_refresh_after_change()
	return {"ok": true, "reason": "", "id": c.id, "cell": target, "layer": dst_layer}


## 立即清除场上所有存活的魅（用于跳过交战或排错）。
func DebugClearEnemies() -> int:
	var killed := 0
	for eid in enemies.keys():
		if enemies.has(eid):
			_kill_enemy(enemies[eid], false)
			killed += 1
	return killed


## 直接跳过当前波次（自动清空场上残魅并正常发放清波预算 / 解锁 / 扩地奖励与保存快照）。
func DebugSkipWave() -> Dictionary:
	if run_state != PLAYING or waves == null:
		return _err("run_not_playing")
	if waves.state == SimWaves.DONE:
		return _err("waves_done")
	var idx := waves.next_index
	if prep_hold:
		prep_hold = false
		events.PrepHoldChanged.emit(false)
	DebugClearEnemies()
	waves.next_index = idx + 1
	_on_wave_cleared(idx)
	if waves.next_index >= waves.defs.size():
		if waves.endless:
			var tier := waves.next_index - waves._endless_base_count + 1
			waves.defs.append(SimWaves.GenerateEndlessWave(tier, waves.spawn_radius))
			waves.Begin(waves.next_index)
		else:
			waves.state = SimWaves.DONE
			waves.time_to_wave = 0.0
			_win()
	else:
		waves.Begin(waves.next_index)
	_update_hint(true)
	return {"ok": true, "reason": "", "cleared_wave": idx, "next_wave": waves.next_index}


## 将已漏入中央的魅计数清零。
func DebugResetBreaches() -> void:
	breaches = 0


## 立即触发通关结算（测试结算面板 / 无尽入口）。
func DebugForceWin() -> void:
	if run_state == PLAYING:
		_win()


## 立即触发失败结算（测试失败回溯面板）。
func DebugForceFail(reason: String = "breaches") -> void:
	if run_state == PLAYING:
		_fail(reason)


## 手动触发一次机器共振大波段（无视冷却，测试特效与范围伤害）。
func DebugTriggerResonance() -> void:
	if run_state != PLAYING:
		return
	var sum_pos := Vector2.ZERO
	var cnt := 0
	for gid in ghosts:
		sum_pos += (ghosts[gid] as SimGhost).base
		cnt += 1
	_pulse_centroid = sum_pos if cnt > 0 else Vector2.ZERO
	_pulse_tick_count = maxi(2, cnt)
	_pulse_tick_sum = maxf(config.resonance_threshold + 0.5, 3.5)
	resonance_ready_at = 0.0
	_fire_resonance()
	_refresh_after_change()


## 清空场上全部实体与机架与手持鬼晶（保留当前预算与解锁），广播 WorldRestored 供视图重建。
func DebugClearBoard() -> int:
	var removed := ghosts.size() + mechanisms.size() + crystals.size() + swappers.size() + belts.size() + decks.size()
	_clear_entities()
	held_crystal = -1
	links.clear()
	_recount_outlaws()
	_recalc_upgrades()
	_rebuild_field()
	_update_heat_now()
	_hint_key = ""
	_update_hint(true)
	events.WorldRestored.emit()
	return removed


## 在暂停状态下精确向前单步推进 1 tick（config.tick_step），便于逐帧检视物理积分。
func DebugStepTick() -> void:
	if run_state != PLAYING:
		return
	var was_paused := paused
	paused = false
	Step(config.tick_step)
	paused = was_paused


## 返回给调试监视器显示的汇总状态字典（只读）。
func DebugTelemetry() -> Dictionary:
	var standing := 0
	for gid in ghosts:
		if ghosts[gid].standing:
			standing += 1
	var pushing := 0
	for mid in mechanisms:
		if mechanisms[mid].pushing:
			pushing += 1
	var wave_state_name := "DONE"
	if waves != null:
		match waves.state:
			SimWaves.PREP:
				wave_state_name = "PREP(HOLD)" if prep_hold else "PREP"
			SimWaves.SPAWNING:
				wave_state_name = "SPAWNING"
			SimWaves.ACTIVE:
				wave_state_name = "ACTIVE"
	return {
		"time": time,
		"run_state": String(run_state),
		"paused": paused,
		"prep_hold": prep_hold,
		"wave_idx": waves.next_index if waves != null else 0,
		"wave_total": waves.defs.size() if waves != null else 0,
		"wave_state": wave_state_name,
		"wave_cd": WaveCountdown(),
		"endless": IsEndless(),
		"budget": economy.budget,
		"breaches": breaches,
		"max_breaches": max_breaches,
		"ghosts": ghosts.size(),
		"standing": standing,
		"mechanisms": mechanisms.size(),
		"pushing": pushing,
		"crystals": crystals.size(),
		"belts": belts.size(),
		"decks": decks.size(),
		"swappers": swappers.size(),
		"enemies": enemies.size(),
		"links": links.size(),
		"outlaws": outlaw_count,
		"field_peak": field_peak,
		"resonance_charge": resonance_charge,
		"god_mode": debug_god_mode,
		"free_build": debug_free_build,
		"inf_energy": debug_infinite_energy,
		"build_anywhere": debug_build_anywhere,
	}
