class_name Behemoth
extends RefCounted
## 「庞然大物」参考解：一台靠「传送带闭环 + 装卸臂 + Z 轴双层叠构」100% 自持运转的立体机器。
## 仅使用精简后的核心图纸（翘脚鬼 / 接力鬼 / 顶足机关 / 龙门机架 / 传送带 / 装卸臂 / 鬼晶），
## 证明在删除搬运手后，纯物理轨道闭环即可让多层大型工场永动清场。

static func Build(sim: Sim) -> Dictionary:
	var failed: Array = []
	var built: Array = []
	sim.ExpandTerritory(5)
	sim.economy.budget = maxi(sim.economy.budget, 800)
	for id in ["waver", "relay", "anchor", "pusher", "crank", "lifter", "gantry", "belt", "elevator", "arm", "crystal"]:
		sim.economy.Unlock(id)
	_clear_field(sim)

	var cx := int(sim.grid.width / 2)
	var cy := int(sim.grid.height / 2)

	# ---- 核心 L0：三只翘脚鬼围着中央装卸臂 ----
	_ghost(sim, "waver", Vector2i(cx - 2, cy), 0, 0, built, failed)
	_mech(sim, "pusher", Vector2i(cx - 1, cy), 2, 0, built, failed)

	_ghost(sim, "waver", Vector2i(cx - 1, cy - 2), 1, 0, built, failed)
	_mech(sim, "pusher", Vector2i(cx - 1, cy - 1), 3, 0, built, failed)

	_ghost(sim, "waver", Vector2i(cx - 1, cy + 2), 3, 0, built, failed)
	_mech(sim, "pusher", Vector2i(cx - 1, cy + 1), 1, 0, built, failed)

	# ---- 核心 L1 立体叠构（若地图支持多层）：机架上方叠一只二层翘脚鬼 + 二层顶足，由底层装卸臂跨层换晶！ ----
	if sim.grid.max_layers >= 2:
		_deck(sim, "gantry", Vector2i(cx, cy), 1, built, failed)
		_deck(sim, "gantry", Vector2i(cx - 1, cy), 1, built, failed)
		_ghost(sim, "waver", Vector2i(cx, cy), 2, 1, built, failed)
		_mech(sim, "pusher", Vector2i(cx - 1, cy), 0, 1, built, failed)
	else:
		# 纯平面地图时再补北侧一对鬼
		_ghost(sim, "waver", Vector2i(cx + 1, cy - 2), 1, 0, built, failed)
		_mech(sim, "pusher", Vector2i(cx + 1, cy - 1), 3, 0, built, failed)

	# ---- 中央装卸臂：面朝北侧来料带 (cx, cy-1)，背朝南侧回程带 (cx, cy+1) ----
	_swapper(sim, "arm", Vector2i(cx, cy), 3, 0, built, failed)

	# ---- 东侧 7 格自充能闭环轨道：(cx,cy+1) 接空晶 → 东绕经脉冲区自动充能 → 回到 (cx,cy-1) 正前待换 ----
	_belt(sim, "belt", Vector2i(cx, cy + 1), 0, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx + 1, cy + 1), 0, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx + 2, cy + 1), 3, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx + 2, cy), 3, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx + 2, cy - 1), 2, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx + 1, cy - 1), 2, 0, built, failed)
	_belt(sim, "belt", Vector2i(cx, cy - 1), 1, 0, built, failed)

	# ---- 外圈接力鬼：免机关把清场波向外推一圈 ----
	if sim.CanBuildAt(Vector2i(cx + 4, cy)):
		_ghost(sim, "relay", Vector2i(cx + 4, cy), 0, 0, built, failed)
	if sim.CanBuildAt(Vector2i(cx - 4, cy)):
		_ghost(sim, "relay", Vector2i(cx - 4, cy), 0, 0, built, failed)

	# ---- 预填初始满电鬼晶：每台机关先给一颗起步，带面上再循环 6 颗 ----
	for mid in sim.mechanisms.keys():
		var m: SimMechanism = sim.mechanisms[mid]
		var seed_cell := Vector2i(cx, cy - 2)
		var cr := sim.Build("crystal", "crystal", seed_cell, 0, 0)
		if bool(cr.get("ok", false)):
			var cid := int(cr["id"])
			var c: SimCrystal = sim.crystals.get(cid)
			if c != null:
				c.charge = c.capacity
			if bool(sim.PickCrystal(seed_cell, 0).get("ok", false)):
				sim.InsertHeld(m.cell, m.layer)
			built.append("crystal")

	# 往闭环带面上直接放 6 颗周转满晶
	var loop_cells := [
		Vector2i(cx, cy - 1), Vector2i(cx + 1, cy - 1), Vector2i(cx + 2, cy - 1),
		Vector2i(cx + 2, cy), Vector2i(cx + 2, cy + 1), Vector2i(cx + 1, cy + 1),
	]
	for bcell in loop_cells:
		var tmp_cell := Vector2i(cx, cy - 2)
		var cr2 := sim.Build("crystal", "crystal", tmp_cell, 0, 0)
		if bool(cr2.get("ok", false)):
			var cid2 := int(cr2["id"])
			var c2: SimCrystal = sim.crystals.get(cid2)
			if c2 != null:
				c2.charge = c2.capacity
			if bool(sim.PickCrystal(tmp_cell, 0).get("ok", false)):
				sim.DropHeld(bcell, 0)
			built.append("crystal")

	return {"built": built.size(), "failed": failed}


static func _clear_field(sim: Sim) -> void:
	for layer in range(sim.grid.max_layers - 1, -1, -1):
		for k in sim.cells_3d.keys():
			if k.z == layer and sim.cells_3d.has(k):
				sim.RemoveAt(Vector2i(k.x, k.y), true, layer)
	for layer in range(sim.grid.max_layers - 1, 0, -1):
		for k in sim.deck_cells.keys():
			if k.z == layer and sim.deck_cells.has(k):
				sim.RemoveDeckAt(Vector2i(k.x, k.y), layer)


static func Report(sim: Sim) -> Dictionary:
	var standing := 0
	var pulses := 0
	var relay_pulses := 0
	for id in sim.ghosts:
		var g: SimGhost = sim.ghosts[id]
		if g.standing:
			standing += 1
		pulses += g.pulse_total
		if g.IsRelay():
			relay_pulses += g.pulse_total
	var energy := 0.0
	var full_crystals := 0
	for id in sim.crystals:
		var c: SimCrystal = sim.crystals[id]
		energy += c.charge
		if c.slotted_in < 0 and c.charge >= 1.0:
			full_crystals += 1
	var powered := 0
	var starving := 0
	var hungry: Array = []
	for id in sim.mechanisms:
		var m: SimMechanism = sim.mechanisms[id]
		if m.pushing:
			powered += 1
		else:
			starving += 1
			hungry.append("%s@%d,%d(%.1f)" % [m.type_id, m.cell.x, m.cell.y, _charge_of(sim, m)])
	var hot := 0
	for v in sim.heat:
		if v >= sim.ClearLine():
			hot += 1
	var belt_items := 0
	for bid in sim.belts:
		belt_items += sim.belts[bid].items.size()
	return {
		"time": sim.time,
		"standing": standing,
		"ghosts": sim.ghosts.size(),
		"pulses": pulses,
		"relay_pulses": relay_pulses,
		"energy": energy,
		"full_crystals": full_crystals,
		"powered": powered,
		"starving": starving,
		"hungry": hungry,
		"hot_cells": hot,
		"belt_items": belt_items,
		"mechs": sim.mechanisms.size(),
		"belt_deliveries": int(sim.stats.get("belt_deliveries", 0)),
		"belt_transfers": int(sim.stats.get("belt_transfers", 0)),
		"loader_swaps": int(sim.stats.get("loader_swaps", 0)),
		"field_peak": sim.field_peak,
		"clear_line": sim.ClearLine(),
		"killed": int(sim.stats.get("killed", 0)),
		"cleared_killed": int(sim.stats.get("cleared_killed", 0)),
		"breaches": sim.breaches,
		"wave": sim.waves.next_index,
	}


static func _charge_of(sim: Sim, m: SimMechanism) -> float:
	if m.crystal_id < 0:
		return 0.0
	var c: SimCrystal = sim.crystals.get(m.crystal_id)
	return c.charge if c != null else 0.0


static func _ghost(sim: Sim, type_id: String, cell: Vector2i, facing: int, layer: int, built: Array, failed: Array) -> void:
	_try(sim, "ghost", type_id, cell, facing, layer, built, failed)


static func _mech(sim: Sim, type_id: String, cell: Vector2i, facing: int, layer: int, built: Array, failed: Array) -> void:
	_try(sim, "mechanism", type_id, cell, facing, layer, built, failed)


static func _deck(sim: Sim, type_id: String, cell: Vector2i, layer: int, built: Array, failed: Array) -> void:
	_try(sim, "deck", type_id, cell, 0, layer, built, failed)


static func _swapper(sim: Sim, type_id: String, cell: Vector2i, facing: int, layer: int, built: Array, failed: Array) -> void:
	_try(sim, "swapper", type_id, cell, facing, layer, built, failed)


static func _belt(sim: Sim, type_id: String, cell: Vector2i, facing: int, layer: int, built: Array, failed: Array) -> void:
	_try(sim, "belt", type_id, cell, facing, layer, built, failed)


static func _try(sim: Sim, kind: String, type_id: String, cell: Vector2i, facing: int, layer: int, built: Array, failed: Array) -> void:
	var r := sim.Build(kind, type_id, cell, facing, layer)
	if bool(r.get("ok", false)):
		built.append("%s/%s" % [kind, type_id])
	else:
		failed.append("%s/%s@%s:%s" % [kind, type_id, str(cell), String(r.get("reason", ""))])
