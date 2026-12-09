class_name CursorFactory
extends RefCounted
## 程序化生成独特的《鬼工厂》自定义鼠标指针（不依赖外部图片，替代系统默认白箭头）。
## 支持 5 种语境光标：常规蓝图指针 / 凝视实体指针 / 搭建准星指针 / 手持鬼晶指针 / 拆除红叉指针。

enum Kind { NORMAL, INSPECT, BUILD, CRYSTAL, DISMANTLE }

static var _cache: Dictionary = {}
static var _current: int = -1


## 切换当前鼠标指针样式；无头模式下安全空转。
static func Apply(kind: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _current == kind:
		return
	_current = kind
	var pair: Dictionary = _get_or_build(kind)
	var tex: Texture2D = pair.get("tex")
	var hot: Vector2 = pair.get("hot", Vector2.ZERO)
	if tex != null:
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, hot)
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_POINTING_HAND, hot)


## 场景退出时释放静态纹理缓存，避免退出阶段残留 RenderingServer Texture RID。
static func ClearCache() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	_cache.clear()
	_current = -1


## 生成或取缓存纹理（也供单元测试验证尺寸与有效像素）。
static func BuildTexture(kind: int) -> Texture2D:
	return _get_or_build(kind).get("tex")


static func _get_or_build(kind: int) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hot := Vector2(3, 3)
	match kind:
		Kind.NORMAL:
			_draw_dart(img, Color(0.36, 0.92, 0.88, 1.0), Color(0.04, 0.08, 0.12, 0.95), Color(0.82, 1.0, 0.98, 1.0))
			hot = Vector2(3, 3)
		Kind.INSPECT:
			_draw_dart(img, Color(0.98, 0.78, 0.34, 1.0), Color(0.08, 0.06, 0.03, 0.95), Color(1.0, 0.94, 0.72, 1.0))
			_draw_ring(img, 20.0, 20.0, 5.5, 7.2, Color(0.98, 0.78, 0.34, 0.92))
			_draw_dot(img, 20.0, 20.0, 1.8, Color(1.0, 0.95, 0.78, 1.0))
			hot = Vector2(3, 3)
		Kind.BUILD:
			_draw_reticle(img, Color(0.32, 0.96, 0.80, 1.0), Color(0.02, 0.05, 0.07, 0.92))
			hot = Vector2(15, 15)
		Kind.CRYSTAL:
			_draw_dart(img, Color(0.38, 0.95, 0.84, 1.0), Color(0.03, 0.09, 0.11, 0.95), Color(0.88, 1.0, 0.98, 1.0))
			_draw_crystal(img, 20.0, 21.0, Color(0.36, 0.98, 0.86, 0.98), Color(0.88, 1.0, 0.98, 1.0))
			hot = Vector2(3, 3)
		Kind.DISMANTLE:
			_draw_dismantle(img, Color(0.98, 0.34, 0.34, 1.0), Color(0.08, 0.02, 0.02, 0.92))
			hot = Vector2(15, 15)
	var tex := ImageTexture.create_from_image(img)
	var res := {"tex": tex, "hot": hot}
	_cache[kind] = res
	return res


## 棱角分明的阴间工场菱形蓝图指针：左上锐尖、暗曜石内芯、发光青边。
static func _draw_dart(img: Image, rim: Color, fill: Color, tip: Color) -> void:
	# 四个顶点构成非对称菱刃指针（尖端在 (3,3)）
	var poly := PackedVector2Array([
		Vector2(3.0, 3.0),
		Vector2(18.0, 9.0),
		Vector2(11.5, 11.5),
		Vector2(9.0, 18.0),
	])
	for y in 24:
		for x in 24:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var inside := Geometry2D.is_point_in_polygon(p, poly)
			var d := _dist_to_poly_edges(p, poly)
			if inside:
				if d < 1.35:
					img.set_pixel(x, y, rim)
				else:
					img.set_pixel(x, y, fill)
			elif d < 1.0:
				var a := clampf(1.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(0.01, 0.03, 0.05, a * 0.85))
	# 锐尖发光星点
	_draw_dot(img, 4.0, 4.0, 1.4, tip)
	_draw_dot(img, 10.5, 10.5, 1.5, rim)


## 搭建态精致菱形十字准星（中心热点 15,15）。
static func _draw_reticle(img: Image, col: Color, shadow: Color) -> void:
	var c := Vector2(15.5, 15.5)
	for y in 32:
		for x in 32:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var manh := absf(p.x - c.x) + absf(p.y - c.y)
			# 外菱框
			if absf(manh - 9.0) < 1.1:
				img.set_pixel(x, y, col)
			elif absf(manh - 9.0) < 2.0:
				img.set_pixel(x, y, shadow)
			# 四向短刻度
			var on_h := absf(p.y - c.y) <= 0.9 and absf(p.x - c.x) >= 4.0 and absf(p.x - c.x) <= 13.0
			var on_v := absf(p.x - c.x) <= 0.9 and absf(p.y - c.y) >= 4.0 and absf(p.y - c.y) <= 13.0
			if on_h or on_v:
				img.set_pixel(x, y, col)
	_draw_dot(img, 15.5, 15.5, 1.8, Color(0.92, 1.0, 0.98, 1.0))


## 拆除态醒目红叉圆框光标（中心热点 15,15）。
static func _draw_dismantle(img: Image, col: Color, shadow: Color) -> void:
	var c := Vector2(15.5, 15.5)
	_draw_ring(img, c.x, c.y, 9.8, 11.4, col)
	for y in 32:
		for x in 32:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var dx := p.x - c.x
			var dy := p.y - c.y
			if absf(dx) <= 6.2 and absf(dy) <= 6.2:
				var d1 := absf(dx - dy) * 0.7071
				var d2 := absf(dx + dy) * 0.7071
				var md := minf(d1, d2)
				if md <= 1.25:
					img.set_pixel(x, y, col)
				elif md <= 2.15:
					img.set_pixel(x, y, shadow)


static func _draw_ring(img: Image, cx: float, cy: float, r_in: float, r_out: float, col: Color) -> void:
	for y in 32:
		for x in 32:
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			if d >= r_in and d <= r_out:
				img.set_pixel(x, y, col)


static func _draw_dot(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	for y in 32:
		for x in 32:
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			if d <= r:
				img.set_pixel(x, y, col)


static func _draw_crystal(img: Image, cx: float, cy: float, rim: Color, core: Color) -> void:
	var poly := PackedVector2Array([
		Vector2(cx, cy - 7.5),
		Vector2(cx + 5.2, cy - 2.0),
		Vector2(cx + 5.2, cy + 2.5),
		Vector2(cx, cy + 7.5),
		Vector2(cx - 5.2, cy + 2.5),
		Vector2(cx - 5.2, cy - 2.0),
	])
	for y in 32:
		for x in 32:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			if Geometry2D.is_point_in_polygon(p, poly):
				var d := _dist_to_poly_edges(p, poly)
				img.set_pixel(x, y, rim if d < 1.6 else core)


static func _dist_to_poly_edges(p: Vector2, poly: PackedVector2Array) -> float:
	var best := 999.0
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var closest := Geometry2D.get_closest_point_to_segment(p, a, b)
		best = minf(best, p.distance_to(closest))
	return best
