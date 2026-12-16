class_name IntroBackdrop
extends Control
## 开始界面背景层。参考旧项目 `GhostFactory/src/Code/UI/BackgroundLayer.gd` 的做法：
## 竖向渐变 + 蓝图网格 + 漂移光斑 + 暗角，再叠一层程序化的废弃工厂剪影。
##
## 全部用 CanvasItem 的 draw_* 画，不引入任何贴图 / 字体 / 音频文件；
## 背景只负责气氛，不接收鼠标，也不会挡住夜卡。

const GRID_SPACING := 56.0
const GRID_ALPHA := 0.12
const GLOW_COUNT := 6
const VIGNETTE_DEPTH := 0.22

var _phase: float = 0.0
var _spots: Array = []
var _custom_tex: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -10
	_custom_tex = ArtRegistry.LoadBackdrop("title_bg")
	_build_spots()
	resized.connect(queue_redraw)
	set_process(true)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_phase += delta
	queue_redraw()


func _build_spots() -> void:
	_spots.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261118
	for i in GLOW_COUNT:
		_spots.append({
			"anchor": Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(0.05, 0.85)),
			"radius": rng.randf_range(0.10, 0.23),
			"speed": rng.randf_range(0.35, 0.9),
			"phase": rng.randf_range(0.0, TAU),
			"alternate": i % 3 == 1,
		})


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	if _custom_tex != null:
		var tsz := _custom_tex.get_size()
		if tsz.x > 1.0 and tsz.y > 1.0:
			var sc := maxf(size.x / tsz.x, size.y / tsz.y)
			var dst_sz := tsz * sc
			var dst_pos := (size - dst_sz) * 0.5
			draw_texture_rect(_custom_tex, Rect2(dst_pos, dst_sz), false, Color(0.82, 0.88, 0.92, 1.0))
			_draw_glows()
			_draw_vignette()
			return
	_draw_gradient()
	_draw_grid()
	_draw_glows()
	_draw_factory()
	_draw_gears()
	_draw_ghost()
	_draw_vignette()


func _draw_gradient() -> void:
	var bands := 64
	var h := size.y / float(bands)
	for i in bands:
		var t := float(i) / float(bands - 1)
		var c := Color(0.030, 0.060, 0.085).lerp(Color(0.004, 0.010, 0.018), t)
		draw_rect(Rect2(0.0, h * float(i), size.x, h + 1.0), c, true)


func _draw_grid() -> void:
	var offset := fmod(_phase * 7.0, GRID_SPACING)
	var col := Color(Palette.BORDER.r, Palette.BORDER.g, Palette.BORDER.b, GRID_ALPHA)
	var x := -GRID_SPACING + offset
	while x <= size.x + GRID_SPACING:
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), col, 1.0)
		x += GRID_SPACING
	var y := -GRID_SPACING + offset * 0.6
	while y <= size.y + GRID_SPACING:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), col, 1.0)
		y += GRID_SPACING


func _draw_glows() -> void:
	for spot in _spots:
		var anchor: Vector2 = spot["anchor"]
		var radius: float = spot["radius"]
		var speed: float = spot["speed"]
		var ph: float = spot["phase"]
		var tint: Color = Palette.WARN if bool(spot["alternate"]) else Palette.ACCENT
		var drift := Vector2(sin(_phase * speed + ph), cos(_phase * speed * 0.7 + ph)) * 46.0
		var center := anchor * size + drift
		var breath := 1.0 + 0.16 * sin(_phase * 0.3 * speed + ph)
		var r := maxf(size.x, size.y) * radius * breath
		draw_circle(center, r, Color(tint.r, tint.g, tint.b, 0.075))
		draw_circle(center, r * 0.55, Color(tint.r, tint.g, tint.b, 0.055))
		draw_circle(center, r * 0.22, Color(tint.r, tint.g, tint.b, 0.045))


func _draw_factory() -> void:
	var w := size.x
	var h := size.y
	var ground := h * 0.80
	# 远景厂房剪影：先画后排，再画前排，形成纵深。
	var back := Rect2(w * 0.02, ground - h * 0.16, w * 0.96, h * 0.16)
	_block(back, Color(0.020, 0.040, 0.055, 0.85), Color(0.10, 0.20, 0.24, 0.55), 4, 0.25)
	var front := Rect2(w * 0.10, ground - h * 0.30, w * 0.52, h * 0.30)
	_block(front, Color(0.024, 0.048, 0.062, 0.96), Color(0.14, 0.30, 0.33, 0.65), 3, 0.45)
	# 前脸窗户：一部分亮着。
	var rows := 3
	var bays := 6
	for r in rows:
		var y := front.position.y + front.size.y * (0.22 + 0.24 * float(r))
		for b in bays:
			var x := front.position.x + front.size.x * (0.06 + 0.155 * float(b))
			var lit := _rand(r * 11 + b, 4.0) > 0.42
			var c := Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.55 if lit else 0.08)
			draw_rect(Rect2(x, y, front.size.x * 0.085, front.size.y * 0.12), c, true)
	# 管道与地面线。
	draw_line(Vector2(0.0, ground), Vector2(w, ground), Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.35), 2.0)
	draw_line(Vector2(w * 0.62, front.position.y + h * 0.02), Vector2(w * 0.62, ground), Color(0.20, 0.42, 0.44, 0.45), 3.0)
	draw_line(Vector2(w * 0.62, ground - h * 0.05), Vector2(w * 0.95, ground - h * 0.05), Color(0.20, 0.42, 0.44, 0.45), 3.0)
	# 地面透视格。
	var gx := 0.0
	while gx <= w:
		draw_line(Vector2(gx, ground), Vector2(w * 0.5 + (gx - w * 0.5) * 1.15, h), Color(Palette.BORDER.r, Palette.BORDER.g, Palette.BORDER.b, 0.18), 1.0)
		gx += 54.0


## 一栋带锯齿屋顶 + 烟囱 + 烟的厂房。
func _block(rect: Rect2, body: Color, trim: Color, chimneys: int, smoke: float) -> void:
	draw_rect(rect, body, true)
	var tooth := maxf(rect.size.x / 14.0, 10.0)
	var x := rect.position.x
	while x < rect.end.x - tooth * 0.5:
		var peak := Vector2(x + tooth * 0.5, rect.position.y - tooth * 0.55)
		draw_line(Vector2(x, rect.position.y), peak, trim, 1.5)
		draw_line(peak, Vector2(minf(x + tooth, rect.end.x), rect.position.y), trim, 1.5)
		x += tooth
	draw_line(Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.position.y), trim, 1.5)
	for c in chimneys:
		var step := rect.size.x / float(chimneys + 1)
		var cx := rect.position.x + step * float(c + 1)
		var ch := rect.size.y * (0.42 + _rand(c, 7.0) * 0.26)
		var cw := maxf(rect.size.x * 0.035, 5.0)
		draw_rect(Rect2(cx - cw * 0.5, rect.position.y - ch, cw, ch), body, true)
		draw_rect(Rect2(cx - cw * 0.5, rect.position.y - ch, cw, 2.0), trim, true)
		for p in 4:
			var t := fmod(_phase * 0.22 + float(p) * 0.25 + _rand(c, float(p) + 2.0), 1.0)
			var drift := sin(t * 5.0 + float(c)) * cw * 1.5
			var rr := cw * (0.45 + t * 0.9)
			draw_circle(
				Vector2(cx + drift, rect.position.y - ch - t * rect.size.y * 0.55),
				rr, Color(0.55, 0.75, 0.78, smoke * (1.0 - t) * 0.20))


func _draw_gears() -> void:
	_gear(Vector2(size.x * 0.82, size.y * 0.40), minf(size.x, size.y) * 0.085, Color(0.30, 0.82, 0.75, 0.34), 1.0)
	_gear(Vector2(size.x * 0.90, size.y * 0.52), minf(size.x, size.y) * 0.052, Color(1.0, 0.70, 0.33, 0.28), -1.4)


func _gear(center: Vector2, radius: float, tint: Color, dir: float) -> void:
	var spin := _phase * 0.22 * dir
	draw_arc(center, radius, 0.0, TAU, 40, tint, 2.0, true)
	draw_arc(center, radius * 0.62, 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, tint.a * 0.7), 1.5, true)
	for tooth in 12:
		var a := spin + float(tooth) * TAU / 12.0
		var d := Vector2(cos(a), sin(a))
		draw_line(center + d * radius * 0.96, center + d * radius * 1.20, tint, 2.5)
	draw_circle(center, radius * 0.15, tint)


func _draw_ghost() -> void:
	# 一只很大的、几乎融进背景的幽灵，站在厂房前。
	var c := Vector2(size.x * 0.72, size.y * 0.52 + sin(_phase * 0.8) * 6.0)
	var r := minf(size.x, size.y) * 0.075
	draw_circle(c, r * 2.6, Color(0.55, 0.86, 1.0, 0.018))
	draw_circle(c, r * 1.7, Color(0.55, 0.86, 1.0, 0.028))
	draw_circle(c, r, Color(0.62, 0.90, 1.0, 0.12))
	for i in 3:
		var off := (float(i) - 1.0) * r * 0.55
		var wave := sin(_phase * 1.6 + float(i)) * r * 0.18
		draw_line(Vector2(c.x + off, c.y + r * 0.6),
			Vector2(c.x + off + wave, c.y + r * 1.7),
			Color(0.55, 0.86, 1.0, 0.10), maxf(r * 0.20, 1.0))
	draw_circle(c + Vector2(-r * 0.30, -r * 0.10), r * 0.11, Color(0.01, 0.02, 0.03, 0.45))
	draw_circle(c + Vector2(r * 0.30, -r * 0.10), r * 0.11, Color(0.01, 0.02, 0.03, 0.45))


func _draw_vignette() -> void:
	var depth := minf(size.x, size.y) * VIGNETTE_DEPTH
	var bands := 14
	for i in bands:
		var t := float(i) / float(bands)
		var alpha := 0.30 * (1.0 - t)
		var inset := depth * t
		draw_rect(Rect2(0.0, 0.0, size.x, inset), Color(0, 0, 0, alpha), true)
		draw_rect(Rect2(0.0, size.y - inset, size.x, inset), Color(0, 0, 0, alpha), true)
		draw_rect(Rect2(0.0, 0.0, inset, size.y), Color(0, 0, 0, alpha), true)
		draw_rect(Rect2(size.x - inset, 0.0, inset, size.y), Color(0, 0, 0, alpha), true)
	# 左侧压暗，保证标题与说明可读。
	var left := size.x * 0.46
	for i in 8:
		var t := float(i) / 8.0
		draw_rect(Rect2(0.0, 0.0, left * (1.0 - t * 0.5), size.y),
			Color(0.004, 0.010, 0.018, 0.055), true)


static func _rand(index: int, salt: float = 0.0) -> float:
	return absf(fmod(sin(float(index) * 12.9898 + salt * 78.233) * 43758.5453, 1.0))
