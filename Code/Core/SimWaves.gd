class_name SimWaves
extends RefCounted
## 波次推进器。只产出「指令数组」，不直接碰 Sim 的实体——
## 这样波次逻辑可以脱离整个模拟单独测试。
##
## 指令（Array[Dictionary]）：
##   {"op":"wave_start", "index":int}
##   {"op":"spawn", "pos":Vector2, "hp":float, "speed":float}
##   {"op":"wave_clear", "index":int}
##   {"op":"all_clear"}

const PREP := 0
const SPAWNING := 1
const ACTIVE := 2
const DONE := 3

var defs: Array = []
var next_index: int = 0
var state: int = PREP
var prep_timer: float = 0.0
var time_to_wave: float = 0.0
var group: int = 0
var spawned: int = 0
var spawn_timer: float = 0.0
var spawn_radius: float = 8.0
## 无尽守夜模式：清空全部预置波后，自动按确定性配方生成下一波。
var endless: bool = false
var _endless_base_count: int = 0


func Configure(wave_defs: Array, radius: float) -> void:
	defs = wave_defs.duplicate(true)
	_endless_base_count = defs.size()
	endless = false
	spawn_radius = maxf(1.0, radius)
	next_index = 0
	state = DONE if defs.is_empty() else PREP
	prep_timer = 0.0
	time_to_wave = 0.0
	if not defs.is_empty():
		Begin(0)


## 开启无尽守夜：追加下一波确定性波次并进入准备阶段。
func StartEndless() -> int:
	endless = true
	next_index = maxi(next_index, defs.size())
	if next_index >= defs.size():
		var w := GenerateEndlessWave(next_index - _endless_base_count + 1, spawn_radius)
		defs.append(w)
	Begin(next_index)
	return next_index


## 提前结束当前准备倒计时，立刻开波。返回跳过前的剩余秒数（非准备态返回 0）。
func SkipPrep() -> float:
	if state != PREP or prep_timer <= 0.0:
		return 0.0
	var skipped := prep_timer
	prep_timer = 0.0
	time_to_wave = 0.0
	return skipped


## 确定性生成第 tier 波无尽波次（1, 2, 3...），每 3 波出一次魅王。
static func GenerateEndlessWave(tier: int, radius: float) -> Dictionary:
	var t := maxi(1, tier)
	var is_boss := (t % 3) == 0
	var base_deg := float((t * 135) % 360)
	var opp_deg := float((t * 135 + 180) % 360)
	var groups: Array = []
	var near_r := maxf(5.5, radius * clampf(0.88 - float(t) * 0.025, 0.58, 0.88))
	if is_boss:
		var boss_hp := 340.0 + float(t) * 28.0
		var boss_speed := clampf(0.18 + float(t) * 0.008, 0.18, 0.30)
		groups.append({
			"count": 1,
			"interval": 1.0,
			"center_deg": base_deg,
			"arc_deg": 0.0,
			"hp": boss_hp,
			"speed": boss_speed,
			"armor": 0.2,
			"boss": true,
			"radius": near_r,
		})
		groups.append({
			"count": mini(14, 5 + t),
			"interval": maxf(0.65, 1.4 - float(t) * 0.05),
			"center_deg": 0.0,
			"arc_deg": 360.0,
			"hp": 26.0 + float(t) * 3.0,
			"speed": clampf(0.92 + float(t) * 0.02, 0.92, 1.20),
		})
		groups.append({
			"count": mini(6, 1 + int(floor(float(t) / 3.0))),
			"interval": 2.2,
			"center_deg": opp_deg,
			"arc_deg": 60.0,
			"hp": 140.0 + float(t) * 10.0,
			"speed": 0.42,
			"armor": 0.4,
		})
	else:
		groups.append({
			"count": mini(10, 4 + int(floor(float(t) / 2.0))),
			"interval": maxf(0.85, 1.8 - float(t) * 0.06),
			"center_deg": base_deg,
			"arc_deg": 90.0,
			"hp": 62.0 + float(t) * 7.0,
			"speed": clampf(0.55 + float(t) * 0.02, 0.55, 0.85),
		})
		groups.append({
			"count": mini(6, 2 + int(floor(float(t) / 3.0))),
			"interval": 2.2,
			"center_deg": opp_deg,
			"arc_deg": 50.0,
			"hp": 125.0 + float(t) * 9.0,
			"speed": 0.42,
			"armor": 0.42,
			"radius": near_r,
		})
		if t >= 2:
			groups.append({
				"count": mini(12, 4 + t),
				"interval": maxf(0.65, 1.35 - float(t) * 0.04),
				"center_deg": 0.0,
				"arc_deg": 360.0,
				"hp": 24.0 + float(t) * 2.5,
				"speed": clampf(0.95 + float(t) * 0.015, 0.95, 1.20),
			})
	return {
		"prep": 22.0,
		"groups": groups,
		"endless_tier": t,
	}


## 回到第 index 波的准备阶段（失败回溯用）。
func Begin(index: int) -> void:
	next_index = maxi(0, index)
	group = 0
	spawned = 0
	spawn_timer = 0.0
	if next_index >= defs.size():
		state = DONE
		prep_timer = 0.0
		time_to_wave = 0.0
		return
	state = PREP
	prep_timer = float(_wave(next_index).get("prep", 10.0))
	time_to_wave = prep_timer


## 推进一个 tick。alive 为当前场上活着的魅数量。
## bonus 为「鬼屋激增」给每个刷怪组加的数量（越界造物越多，bonus 越大）。
func Step(dt: float, alive: int, out: Array, bonus: int = 0) -> void:
	if state == DONE:
		return

	if state == PREP:
		prep_timer -= dt
		time_to_wave = maxf(0.0, prep_timer)
		if prep_timer <= 0.0:
			out.append({"op": "wave_start", "index": next_index})
			state = SPAWNING
			group = 0
			spawned = 0
			spawn_timer = 0.0
		return

	if state == SPAWNING:
		var groups: Array = _wave(next_index).get("groups", [])
		spawn_timer -= dt
		var guard := 0
		while group < groups.size() and guard < 64:
			guard += 1
			var grp: Dictionary = groups[group]
			var count := maxi(1, int(grp.get("count", 1))) + maxi(0, bonus)
			var interval := maxf(0.02, float(grp.get("interval", 1.0)))
			if spawned >= count:
				group += 1
				spawned = 0
				spawn_timer = 0.0
				continue
			if spawn_timer <= 0.0:
				out.append(_make_spawn(grp, spawned, count))
				spawned += 1
				spawn_timer += interval
				continue
			break
		if group >= groups.size():
			state = ACTIVE
		return

	if state == ACTIVE:
		if alive <= 0:
			out.append({"op": "wave_clear", "index": next_index})
			next_index += 1
			if next_index >= defs.size():
				if endless:
					var tier := next_index - _endless_base_count + 1
					defs.append(GenerateEndlessWave(tier, spawn_radius))
					state = PREP
					prep_timer = float(_wave(next_index).get("prep", 22.0))
					time_to_wave = prep_timer
				else:
					state = DONE
					time_to_wave = 0.0
					out.append({"op": "all_clear"})
			else:
				state = PREP
				prep_timer = float(_wave(next_index).get("prep", 10.0))
				time_to_wave = prep_timer
		return


func _wave(index: int) -> Dictionary:
	if index < 0 or index >= defs.size():
		return {}
	return defs[index]


## 把一个组的第 i 只怪换算成「刷怪位置 + 属性」。
func _make_spawn(grp: Dictionary, i: int, count: int) -> Dictionary:
	var center_deg := float(grp.get("center_deg", 90.0))
	var arc_deg := float(grp.get("arc_deg", 0.0))
	var angle_deg := center_deg
	if count > 1:
		if arc_deg <= 0.0:
			angle_deg = center_deg
		elif arc_deg >= 359.0:
			angle_deg = 360.0 * float(i) / float(count)
		else:
			angle_deg = center_deg - arc_deg * 0.5 + arc_deg * float(i) / float(count - 1)
	var a := deg_to_rad(angle_deg)
	var radius := float(grp.get("radius", spawn_radius))
	return {
		"op": "spawn",
		"pos": Vector2(cos(a), sin(a)) * radius,
		"hp": float(grp.get("hp", 50.0)),
		"speed": float(grp.get("speed", 0.5)),
		"armor": float(grp.get("armor", 1.0)),
		"boss": bool(grp.get("boss", false)),
	}


## 下一波（准备阶段取待来的那波；战斗中取当前波）。
func NextWave() -> Dictionary:
	if next_index >= 0 and next_index < defs.size():
		return defs[next_index]
	return {}
