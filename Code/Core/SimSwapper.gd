class_name SimSwapper
extends RefCounted
## 机械装卸臂（arm）：在传送带、机关槽与地面之间做定向搬运，是「自持轨道产线」的唯一自动化接口。
##
## 朝向规则（零无线传送，全靠物理轨道配合）：
##   · 只从「正前方」的传送带上取充能晶塞进邻近机关；
##   · 把槽里用空的晶吐到「背后」的回程带上（或附近空地）；
##   · 把地面的充能晶装上「和自己同向走」的去程带或升降梯。
##   · 一次动作可同时「取出空晶 + 塞入满晶」，让机关不断电持续运转。

var id: int = -1
var type_id: String = ""
var def: Dictionary = {}
var cell: Vector2i = Vector2i.ZERO
var layer: int = 0
var facing: int = 0
var base: Vector2 = Vector2.ZERO

var source: String = "belt"     # belt（纯轨道定向装卸）
var service_radius: float = 1.9 # 到机关
var crystal_radius: float = 1.9 # 到地上鬼晶
var belt_radius: float = 1.75   # 到传送带
var swap_period: float = 1.0
var drain: float = 1.0
var timer: float = 0.0
var work_pulse: float = 0.0
var last_status: String = "idle"
var cost: int = 0


func Configure(id_: int, type_id_: String, d: Dictionary, cell_: Vector2i, facing_: int, base_: Vector2, layer_: int = 0) -> SimSwapper:
	id = id_
	type_id = type_id_
	def = d
	cell = cell_
	layer = maxi(0, layer_)
	facing = posmod(facing_, 4)
	base = base_
	cost = int(d.get("cost", 0))
	source = String(d.get("source", "ground"))
	service_radius = float(d.get("service_radius", 1.7))
	crystal_radius = float(d.get("crystal_radius", 2.6))
	belt_radius = float(d.get("belt_radius", 2.2))
	swap_period = maxf(0.2, float(d.get("swap_period", 2.5)))
	drain = maxf(0.0, float(d.get("drain", 1.0)))
	timer = 0.0
	work_pulse = 0.0
	return self


## 朝向的单位向量。
func FacingDir() -> Vector2:
	match facing:
		0:
			return Vector2(1, 0)
		1:
			return Vector2(0, 1)
		2:
			return Vector2(-1, 0)
	return Vector2(0, -1)


## 某条带子相对这台装置的「前后」：>0 正前方，<0 背后，≈0 侧向。
func BeltSide(belt: SimBelt) -> float:
	var off := belt.base - base
	if off.length_squared() < 0.0001:
		return 0.0
	return off.normalized().dot(FacingDir())


func Export() -> Dictionary:
	return {
		"id": id,
		"type": type_id,
		"cell": [cell.x, cell.y],
		"layer": layer,
		"facing": facing,
		"timer": timer,
	}


func Import(data: Dictionary) -> void:
	id = int(data.get("id", id))
	type_id = String(data.get("type", type_id))
	var c: Array = data.get("cell", [cell.x, cell.y])
	cell = Vector2i(int(c[0]), int(c[1]))
	layer = maxi(0, int(data.get("layer", 0)))
	facing = int(data.get("facing", facing))
	timer = float(data.get("timer", 0.0))
