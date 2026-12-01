class_name SimDeck
extends RefCounted
## 龙门承重机架：架空在 (cell, layer - 1) 上方的工业承重台，为 (cell, layer) 提供建筑落脚面。
##
## 设计口径（机关的立体）：
##   - 机架不占用下层 cells_3d：下层仍可正常放置传送带、顶升机、鬼或鬼晶；
##   - layer == 1 的机架四角直接立柱撑地；layer >= 2 的机架必须有正下方 (cell, layer - 1) 机架承重；
##   - 若正上方存在更高层机架，或台面上站着造物，则拒绝拆除（物理承重不变量）。

var id: int = -1
var type_id: String = ""
var def: Dictionary = {}
var cell: Vector2i = Vector2i.ZERO
var layer: int = 1
var facing: int = 0
var base: Vector2 = Vector2.ZERO
var cost: int = 3


## 从定义字典初始化。返回 self 便于链式调用。
func Configure(id_: int, type_id_: String, d: Dictionary, cell_: Vector2i, layer_: int, facing_: int, base_: Vector2) -> SimDeck:
	id = id_
	type_id = type_id_
	def = d
	cell = cell_
	layer = maxi(1, layer_)
	facing = posmod(facing_, 4)
	base = base_
	cost = int(d.get("cost", 3))
	return self


## 存档 / 回溯用快照。
func Export() -> Dictionary:
	return {
		"id": id,
		"type": type_id,
		"cell": [cell.x, cell.y],
		"layer": layer,
		"facing": facing,
	}


## 从快照恢复（保留 id）。
func Import(data: Dictionary) -> void:
	id = int(data.get("id", id))
	type_id = String(data.get("type", type_id))
	var c: Array = data.get("cell", [cell.x, cell.y])
	cell = Vector2i(int(c[0]), int(c[1]))
	layer = maxi(1, int(data.get("layer", layer)))
	facing = posmod(int(data.get("facing", facing)), 4)
