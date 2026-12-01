class_name SimGrid
extends RefCounted
## 只负责「格子坐标 <-> 世界坐标（含垂直 Z 层）」与边界判定。
## 刻意不保存占用表：占用只在 Sim 里存一份，避免两套真相打架。

var width: int = 13
var height: int = 13
var cell_size: float = 1.0
var build_rect: Rect2i = Rect2i(1, 1, 11, 11)
var max_layers: int = 3
var layer_height: float = 1.65


## 配置尺寸、可放置区域与垂直层数/层高。
func Configure(w: int, h: int, cs: float, build: Rect2i, max_layers_: int = 3, layer_h_: float = 1.65) -> void:
	width = maxi(1, w)
	height = maxi(1, h)
	cell_size = maxf(0.01, cs)
	build_rect = build
	max_layers = maxi(1, max_layers_)
	layer_height = maxf(0.5, layer_h_)


## 格子中心的世界平面坐标（x, z）。场地中心为原点。
func CellToWorld(cell: Vector2i) -> Vector2:
	return Vector2(
		(float(cell.x) - float(width - 1) * 0.5) * cell_size,
		(float(cell.y) - float(height - 1) * 0.5) * cell_size)


## 指定楼层的世界 Y 高度（层 0 = 0.0）。
func LayerY(layer: int) -> float:
	return float(maxi(0, layer)) * layer_height


## 3D 格子中心的世界三维坐标（x, y=层高, z）。
func CellToWorld3(cell: Vector2i, layer: int = 0) -> Vector3:
	var w := CellToWorld(cell)
	return Vector3(w.x, LayerY(layer), w.y)


## 3D 格子唯一键（x, y, z=层）。
static func CellKey(cell: Vector2i, layer: int = 0) -> Vector3i:
	return Vector3i(cell.x, cell.y, layer)


## 世界平面坐标落在哪个格子。
func WorldToCell(world: Vector2) -> Vector2i:
	var fx := world.x / cell_size + float(width - 1) * 0.5
	var fy := world.y / cell_size + float(height - 1) * 0.5
	return Vector2i(roundi(fx), roundi(fy))


## 层号是否在合法范围内。
func InLayer(layer: int) -> bool:
	return layer >= 0 and layer < max_layers


## 是否在场地内（含不可放置的边缘行）。
func InField(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


## 3D 格子是否在场地与层高范围内。
func InField3(cell: Vector2i, layer: int) -> bool:
	return InField(cell) and InLayer(layer)


## 是否在可放置区域内。
func InBuildArea(cell: Vector2i) -> bool:
	return build_rect.has_point(cell)


## 3D 格子是否在可放置区域与层高范围内。
func InBuildArea3(cell: Vector2i, layer: int) -> bool:
	return InBuildArea(cell) and InLayer(layer)


## 场地外接半径（世界单位），刷怪环用。
func FieldRadius() -> float:
	return Vector2(float(width), float(height)).length() * 0.5 * cell_size
