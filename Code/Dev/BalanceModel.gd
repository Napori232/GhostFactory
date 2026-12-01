class_name BalanceModel
extends RefCounted
## 数值模型（G1）。
##
## 这个文件不是玩法代码，也不改任何状态；它做两件事：
##   1) 从 Data/ 的关卡表算出「这一波要多久、预算够不够」；
##   2) 用同一套 Sim 跑一个「参考玩家」——四台翘脚鬼 + 四台顶足机关 + 周转晶，
##      记录每波实际清空时间、漏怪、鬼能产出与消耗。
##
## 关键口径（写进 docs/数值模型.md）：
##   · 清场线无视血量：只要鬼的合成振幅越过 clear_line，任何血量的魅都会当场消失。
##     所以「后期难度」不能靠堆 HP，只能靠覆盖缺口、建造时间、物流与越界。
##   · 参考机器 4 只同周期翘脚鬼 = 360° 闭合清场泡；这是数值天花板。
##   · 单位时间鬼能产出 = 脉冲充入（energy_charged）/ 存活秒数 × 60；
##     消耗 = 机关发力（energy_spent）/ 存活秒数 × 60。
##
## 所有常数都来自 Data / game.json；这里只有「参考玩家怎么摆」这一层策略假设。

const REFERENCE_UNITS := 4
const REFERENCE_CRYSTALS := 4
const CRYSTAL_CHARGE := 5.0
## 参考机器每只鬼的「站立占空比」：来自 Behemoth 60 秒实测 6/7 常立。
const STANDING_UPTIME := 6.0 / 7.0
## 实际玩家会暂停、看面板、重摆；战斗秒数 × 这个系数 ≈ 真实游玩时长。
const PLAYER_TIME_FACTOR := 1.35
const MAX_SIM_SECONDS := 900.0

static var _coverage_cache: Dictionary = {}


## 参考机器的摆位（与关卡形状绑定：走廊摆横排，其余摆十字）。
static func UnitSpecs(level_id: String) -> Array:
	var level := GameData.Level(level_id)
	if level.is_empty():
		return []
	var grid: Dictionary = level.get("grid", {})
	var c := Vector2i(int(int(grid.get("w", 13)) / 2), int(int(grid.get("h", 13)) / 2))
	var specs: Array = []
	if level_id == "02":
		# 走廊只有三行：沿 x 排一条四连，每只鬼朝东、机关在它东侧朝西。
		for dx in [-3, -1, 1, 3]:
			var gcell: Vector2i = c + Vector2i(int(dx), 0)
			specs.append({"ghost": gcell, "facing": 0, "pusher": gcell + Vector2i(1, 0), "pusher_facing": 2})
	else:
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var facings: Array[int] = [0, 2, 1, 3]
		var back: Array[int] = [2, 0, 3, 1]
		for i in 4:
			var gcell: Vector2i = c + dirs[i]
			specs.append({
				"ghost": gcell, "facing": facings[i],
				"pusher": gcell + dirs[i], "pusher_facing": back[i],
			})
	return specs


## 周转晶的位置：4 颗插在机关里，4 颗留在外面接脉冲；走廊只放得下 6 颗。
static func CrystalSpecs(level_id: String) -> Array:
	var level := GameData.Level(level_id)
	if level.is_empty():
		return []
	var grid: Dictionary = level.get("grid", {})
	var c := Vector2i(int(int(grid.get("w", 13)) / 2), int(int(grid.get("h", 13)) / 2))
	var out: Array = []
	if level_id == "02":
		out = [c + Vector2i(-1, -1), c + Vector2i(1, -1), c + Vector2i(-1, 1), c + Vector2i(1, 1),
			c + Vector2i(-4, 0), c + Vector2i(5, 0)]
	else:
		out = [c + Vector2i(-1, -1), c + Vector2i(1, -1), c + Vector2i(-1, 1), c + Vector2i(1, 1),
			c + Vector2i(-2, -2), c + Vector2i(2, -2), c + Vector2i(-2, 2), c + Vector2i(2, 2)]
	return out


## 清空场上已有东西（参考解从一块干净的地开始；从高层到低层清实体再清机架，按 70% 返还）。
static func _clear_field(sim: Sim) -> void:
	for layer in range(sim.grid.max_layers - 1, -1, -1):
		for k in sim.cells_3d.keys():
			if k.z == layer and sim.cells_3d.has(k):
				sim.RemoveAt(Vector2i(k.x, k.y), true, layer)
	for layer in range(sim.grid.max_layers - 1, 0, -1):
		for k in sim.deck_cells.keys():
			if k.z == layer and sim.deck_cells.has(k):
				sim.RemoveDeckAt(Vector2i(k.x, k.y), layer)


## 在 sim 上搭参考机器。返回 {built, failed, cost, units}。
static func BuildReference(sim: Sim, units: int = REFERENCE_UNITS) -> Dictionary:
	_clear_field(sim)
	var specs := UnitSpecs(String(sim.level.get("id", "")))
	var built: Array = []
	var failed: Array = []
	var spent := 0
	for i in mini(units, specs.size()):
		var s: Dictionary = specs[i]
		var gr := sim.Build("ghost", "waver", s["ghost"], int(s["facing"]))
		if bool(gr.get("ok", false)):
			built.append("ghost")
			spent += 10
		else:
			failed.append("ghost@%s:%s" % [str(s["ghost"]), String(gr.get("reason", ""))])
		var pr := sim.Build("mechanism", "pusher", s["pusher"], int(s["pusher_facing"]))
		if bool(pr.get("ok", false)):
			built.append("pusher")
			spent += 6
		else:
			failed.append("pusher@%s:%s" % [str(s["pusher"]), String(pr.get("reason", ""))])
	var crystals := CrystalSpecs(String(sim.level.get("id", "")))
	for i in crystals.size():
		var cr := sim.Build("crystal", "crystal", crystals[i])
		if bool(cr.get("ok", false)):
			var c: SimCrystal = sim.crystals.get(int(cr.get("id", -1)))
			if c != null:
				c.charge = CRYSTAL_CHARGE
			built.append("crystal")
			spent += 3
		else:
			failed.append("crystal@%s:%s" % [str(crystals[i]), String(cr.get("reason", ""))])
	return {"built": built.size(), "failed": failed, "cost": spent, "units": mini(units, specs.size())}


## 跑一遍「预算玩家」：不白送整台机器——开局只搭买得起的几组，
## 每清一波拿到奖励后再加下一组。这样测到的是曲线本身，而不是一个满配参考解。
static func RunLevel(level_id: String, units: int = REFERENCE_UNITS, max_seconds: float = MAX_SIM_SECONDS) -> Dictionary:
	var level := GameData.Level(level_id)
	if level.is_empty():
		return {}
	return RunLevelData(level, units, max_seconds)


## 用一份关卡字典直接跑（数值模型的 before/after 对比用；不改 GameData）。
static func RunLevelData(level: Dictionary, units: int = REFERENCE_UNITS, max_seconds: float = MAX_SIM_SECONDS) -> Dictionary:
	if level.is_empty():
		return {}
	var level_id := String(level.get("id", "?"))
	var sim := Sim.new()
	sim.Setup(level, SimConfig.FromDictionary(GameData.Game()))
	sim.config.heat_sample_hz = 0.001
	var specs := UnitSpecs(level_id)
	var built_units: Array = []
	built_units.resize(specs.size())
	built_units.fill(false)
	var ctx := {"seeded": 0}
	var built := _grow(sim, specs, built_units, units, ctx)
	var starts: Array = []
	var clears: Array = []
	# 用 WeakRef 接波次事件：lambda 若强引用 sim，会形成
	# sim → events → lambda → sim 的 RefCounted 环，测试退出时留下 ObjectDB 泄漏。
	var weak_sim: WeakRef = weakref(sim)
	sim.events.WaveStarted.connect(func(i: int):
		var s: Sim = weak_sim.get_ref() as Sim
		if s == null:
			return
		starts.append({"wave": i, "t": s.time})
		_grow(s, specs, built_units, units, ctx)
	)
	sim.events.WaveCleared.connect(func(i: int):
		var s: Sim = weak_sim.get_ref() as Sim
		if s != null:
			clears.append({"wave": i, "t": s.time})
	)
	var step := sim.config.tick_step
	var t := 0.0
	while sim.run_state == Sim.PLAYING and t < max_seconds:
		sim.Step(step)
		t += step
		for mid in sim.mechanisms:
			_feed(sim, sim.mechanisms[mid])
	var waves: Array = []
	var wdefs: Array = level.get("waves", [])
	for i in clears.size():
		var ct: float = float(clears[i]["t"])
		var wi := int(clears[i]["wave"])
		var st := 0.0
		for s in starts:
			if int(s["wave"]) == wi:
				st = float(s["t"])
				break
		var prep := float(wdefs[wi].get("prep", 0.0)) if wi < wdefs.size() else 0.0
		waves.append({
			"wave": wi,
			"start": st,
			"clear": ct,
			"combat": ct - st,
			"prep": prep,
			"total": ct - st + prep,
		})
	var alive := sim.run_state
	var charged := float(sim.stats.get("energy_charged", 0.0))
	var spent := float(sim.stats.get("energy_spent", 0.0))
	var elapsed := maxf(0.001, sim.time)
	var unit_count := 0
	for b in built_units:
		if bool(b):
			unit_count += 1
	return {
		"level": level_id,
		"state": String(alive),
		"time": sim.time,
		"breaches": sim.breaches,
		"waves": waves,
		"units": unit_count,
		"built": built,
		"budget": sim.economy.budget,
		"crystals": sim.crystals.size(),
		"energy_charged": charged,
		"energy_spent": spent,
		"energy_charged_per_min": charged / elapsed * 60.0,
		"energy_spent_per_min": spent / elapsed * 60.0,
		"pulses": int(sim.stats.get("pulses", 0)),
		"killed": int(sim.stats.get("killed", 0)),
		"cleared_killed": int(sim.stats.get("cleared_killed", 0)),
		"salvaged": int(sim.stats.get("salvaged", 0)),
	}


## 在预算允许时补下一组「鬼 + 机关」，并保持至少一颗地面周转晶。
static func _grow(sim: Sim, specs: Array, built_units: Array, max_units: int, ctx: Dictionary) -> Dictionary:
	var built := 0
	var failed: Array = []
	var used := 0
	for b in built_units:
		if bool(b):
			used += 1
	for i in specs.size():
		if used >= max_units:
			break
		if bool(built_units[i]):
			continue
		var s: Dictionary = specs[i]
		var gcell: Vector2i = s["ghost"]
		var pcell: Vector2i = s["pusher"]
		if not _make_room(sim, gcell) or not _make_room(sim, pcell):
			continue
		# 留三颗周转晶的钱：没有地面空晶，机关里的晶收不到充能。
		if sim.economy.budget < UnitCost() + 3 * CrystalCost():
			break
		var gr := sim.Build("ghost", "waver", gcell, int(s["facing"]))
		if not bool(gr.get("ok", false)):
			failed.append("ghost@%s" % str(gcell))
			continue
		var pr := sim.Build("mechanism", "pusher", pcell, int(s["pusher_facing"]))
		if not bool(pr.get("ok", false)):
			# 机关建不下就把鬼拆了，别留下半组
			sim.RemoveAt(gcell)
			failed.append("pusher@%s" % str(pcell))
			continue
		built_units[i] = true
		built += 1
		used += 1
	# 至少保留一颗地面空晶，否则机关里的晶收不到充能。
	var crystal_cells := CrystalSpecs(String(sim.level.get("id", "")))
	var target_crystals := used + 3
	while sim.crystals.size() < target_crystals and sim.economy.budget >= 3:
		var placed := false
		for cell in crystal_cells:
			# 周转晶只放空地：不要把刚建好的晶再拆了重来。
			if sim.cells.has(cell) or not sim.CanBuildAt(cell):
				continue
			var cr := sim.Build("crystal", "crystal", cell)
			if bool(cr.get("ok", false)):
				# 关卡初始的 2 颗充能晶如果被腾格卖掉，把「那 10 单位能量」补到新晶上，
				# 不能让玩家因为重摆而白丢开局电量。
				if int(ctx.get("seeded", 0)) < 2:
					var cc: SimCrystal = sim.crystals.get(int(cr.get("id", -1)))
					if cc != null:
						cc.charge = CRYSTAL_CHARGE
					ctx["seeded"] = int(ctx.get("seeded", 0)) + 1
				built += 1
				placed = true
				break
		if not placed:
			break
	return {"built": built, "failed": failed}


## 为参考机器腾格：空地直接过；只有初始鬼晶可以被卖掉，已有建筑不拆。
static func _make_room(sim: Sim, cell: Vector2i) -> bool:
	if not sim.CanBuildAt(cell):
		return false
	if not sim.cells.has(cell):
		return true
	var e := sim.CellEntity(cell)
	if String(e.get("kind", "")) != Sim.KIND_CRYSTAL:
		return false
	sim.RemoveAt(cell, true)
	return not sim.cells.has(cell)


## 参考玩家的手：机关里没电就换一颗地上的充能晶（支持多层机关）。
static func _feed(sim: Sim, mech: SimMechanism) -> void:
	if mech == null or not sim.mechanisms.has(mech.id):
		return
	if mech.crystal_id >= 0:
		var c: SimCrystal = sim.crystals.get(mech.crystal_id)
		if c != null and c.charge >= 1.0:
			return
		sim.EjectCrystal(mech.cell, mech.layer)
	if sim.held_crystal >= 0:
		var spot := _free_cell_near(sim, mech.cell)
		if spot.x >= 0:
			sim.DropHeld(spot, 0)
	var src := _find_charged_on_ground(sim)
	if src == null:
		return
	if bool(sim.PickCrystal(src.cell, src.layer).get("ok", false)):
		sim.InsertHeld(mech.cell, mech.layer)


static func _free_cell_near(sim: Sim, cell: Vector2i) -> Vector2i:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := cell + Vector2i(dx, dy)
			if c == cell:
				continue
			if sim.CanBuildAt(c) and not sim.cells.has(c):
				return c
	return Vector2i(-1, -1)


static func _find_charged_on_ground(sim: Sim) -> SimCrystal:
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		if c.IsOnGround() and c.charge >= 1.0:
			return c
	return null


## 角度覆盖率：从刷怪环沿径向走到中央，有多少角度会踩到「清场线以上」。
## 这是「一屏可见 / 后期不靠堆数值」的核心读数：覆盖率 100% = 闭合清场泡。
static func Coverage(level_id: String, units: int = REFERENCE_UNITS) -> float:
	var key := "%s/%d" % [level_id, units]
	if _coverage_cache.has(key):
		return float(_coverage_cache[key])
	var level := GameData.Level(level_id)
	if level.is_empty():
		return 0.0
	var sim := Sim.new()
	sim.Setup(level, SimConfig.FromDictionary(GameData.Game()))
	sim.economy.budget = 100000
	for entry in GameData.Catalog():
		sim.economy.Unlock(String(entry.get("id", "")))
	_clear_field(sim)
	BuildReference(sim, units)
	for id in sim.ghosts:
		var g: SimGhost = sim.ghosts[id]
		g.angle = 0.0
		g.angular_velocity = 0.0
		g.standing = true
		g.phase = 0.0
	sim._rebuild_field()
	var covered := 0
	var samples := 240
	for i in samples:
		var ang := TAU * float(i) / float(samples)
		if _covered_along(sim, ang):
			covered += 1
	var value := float(covered) / float(samples)
	_coverage_cache[key] = value
	return value


static func _covered_along(sim: Sim, ang: float) -> bool:
	var spawn := sim.spawn_radius
	var stop := sim.center_radius
	var steps := 80
	for k in steps:
		var d := spawn + (stop - spawn) * float(k) / float(steps - 1)
		var p := Vector2(cos(ang), sin(ang)) * d
		if sim.field.EnvelopeAt(p) >= sim.ClearLine():
			return true
	return false


## 闭合清场泡的最低预算：最少几只鬼能覆盖 360°，以及它们的造价。
static func BubbleBudget(level_id: String) -> Dictionary:
	for n in [1, 2, 3, 4]:
		var c := Coverage(level_id, n)
		if c >= 0.995:
			return {"units": n, "coverage": c, "cost": n * (UnitCost() + CrystalCost())}
	return {"units": -1, "coverage": Coverage(level_id, 4), "cost": 0}


## 用覆盖缺口估算「第一次打这一夜，平均要重来几次」：
## boss 必须被清场泡盖住，否则它一漏就判负；非 boss 允许少量漏。
static func ExpectedRetries(level_id: String, units: int) -> float:
	var c := Coverage(level_id, units)
	if c >= 0.995:
		return 0.0
	# 每一夜最后一波都是 boss；覆盖不足时，boss 漏过去的概率 = 1-c。
	return 1.0 / maxf(0.05, c) - 1.0


## 0.7 是建造效率：新手会摆错、拆掉重来、留一点余量；每组按 UnitCost() 预算算
## （翘脚鬼 + 顶足机关；周转晶另计）。
const BUILD_EFFICIENCY := 0.7


## 一组参考机器（翘脚鬼 + 顶足机关）的造价，从 Data 读。
static func UnitCost() -> int:
	return int(GameData.Ghost("waver").get("cost", 10)) + int(GameData.Mechanism("pusher").get("cost", 6))


## 一颗周转鬼晶的造价，从 Data 读。
static func CrystalCost() -> int:
	return int(GameData.Crystal("crystal").get("cost", 3))


static func AffordableUnits(budget: int) -> int:
	return clampi(int(floor(float(budget) * BUILD_EFFICIENCY / float(UnitCost()))), 0, REFERENCE_UNITS)


## 逐波的分析表：刷怪跨度、最短 / 最慢到场、威胁、预算、能摆几组、缺几组。
static func WaveRows() -> Array:
	var rows: Array = []
	for level_id in GameData.LevelIds():
		var id := String(level_id)
		var level := GameData.Level(id)
		if level.is_empty():
			continue
		var waves: Array = level.get("waves", [])
		var rewards: Array = level.get("rewards", [])
		var budget := int(level.get("budget", 0))
		var spawn_radius := float(level.get("spawn_radius", 8.0))
		var center_radius := float(level.get("center_radius", 1.6))
		var bubble := BubbleBudget(id)
		for i in waves.size():
			var wave: Dictionary = waves[i]
			var groups: Array = wave.get("groups", [])
			var last_spawn := 0.0
			var offset := 0.0
			var fastest := 0.0
			var slowest := 0.0
			var first_time := 999.0
			for grp in groups:
				var count := maxi(1, int(grp.get("count", 1)))
				var interval := maxf(0.02, float(grp.get("interval", 1.0)))
				last_spawn = maxf(last_spawn, offset + float(count - 1) * interval)
				offset += float(count) * interval
				var speed := maxf(0.05, float(grp.get("speed", 0.5)))
				var radius := float(grp.get("radius", spawn_radius))
				var travel := maxf(0.0, radius - center_radius) / speed
				fastest = travel if fastest <= 0.0 else minf(fastest, travel)
				slowest = maxf(slowest, travel)
				first_time = minf(first_time, travel)
			var reward := int(rewards[i].get("budget", 0)) if i < rewards.size() else 0
			var affordable := AffordableUnits(budget)
			rows.append({
				"level": id,
				"wave": i,
				"prep": float(wave.get("prep", 0.0)),
				"spawn_span": last_spawn,
				"travel_fast": fastest,
				"travel_slow": slowest,
				"threat": WaveMath.Threat(wave),
				"boss": WaveMath.HasBoss(wave),
				"budget_before": budget,
				"reward": reward,
				"affordable_units": affordable,
				"bubble_units": int(bubble.get("units", -1)),
				"expected_retries": ExpectedRetries(id, mini(affordable, maxi(1, int(bubble.get("units", 1))))) if WaveMath.HasBoss(wave) else 0.0,
				"est_combat": last_spawn + slowest,
			})
			budget += reward
	return rows


## 一份给文档 / 日志用的文本表。
static func FormatRows() -> String:
	var lines: Array = []
	lines.append("level wave  spawn  travel  threat  boss  budget  units  bubble  retries  est_combat")
	for r in WaveRows():
		lines.append("%-5s %-4d %-6.1f %-6.1f %-6d %-4s  %-6d  %-5d  %-6d  %-7.2f  %.1f" % [
			String(r["level"]), int(r["wave"]) + 1, float(r["spawn_span"]), float(r["travel_slow"]),
			int(float(r["threat"])), "Y" if bool(r["boss"]) else "-", int(r["budget_before"]),
			int(r["affordable_units"]), int(r["bubble_units"]), float(r["expected_retries"]),
			float(r["est_combat"]),
		])
	return "\n".join(lines)


## 参考玩家实测 + 覆盖率 + 鬼能账本，一行一夜。
static func FormatSummary(units: int = REFERENCE_UNITS) -> String:
	var lines: Array = []
	lines.append("level state    battle_s  player_s  breach  waves  charged/m  spent/m  net/m  pulses  bubble(cost)  cover@open  retries@boss")
	for level_id in GameData.LevelIds():
		var id := String(level_id)
		var run := RunLevel(id, units)
		var bubble := BubbleBudget(id)
		var waves: Array = run.get("waves", [])
		var combat := 0.0
		for w in waves:
			combat += float(w.get("combat", 0.0))
		var level := GameData.Level(id)
		var open_units := AffordableUnits(int(level.get("budget", 0)))
		var boss_budget: int = int(level.get("budget", 0))
		var rewards_list: Array = level.get("rewards", [])
		for ri in rewards_list.size():
			if ri < rewards_list.size() - 1:
				boss_budget += int(rewards_list[ri].get("budget", 0))
		var boss_units := AffordableUnits(boss_budget)
		var charged := float(run.get("energy_charged_per_min", 0.0))
		var spent := float(run.get("energy_spent_per_min", 0.0))
		lines.append("%-5s %-8s %-9.1f %-9.1f %-7d %-6d %-10.1f %-8.1f %-6.1f %-7d %d(%d)          %.1f%%          %.2f" % [
			id, String(run.get("state", "?")), float(run.get("time", 0.0)),
			float(run.get("time", 0.0)) * PLAYER_TIME_FACTOR, int(run.get("breaches", 0)),
			waves.size(), charged, spent, charged - spent, int(run.get("pulses", 0)),
			int(bubble.get("units", -1)), int(bubble.get("cost", 0)),
			Coverage(id, open_units) * 100.0, ExpectedRetries(id, boss_units),
		])
	return "\n".join(lines)
