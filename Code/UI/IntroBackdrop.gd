class_name IntroBackdrop
extends Control
## 哥特蒸汽主界面「活态剧场舞台」（Neon 审美定制）：
##   - 底层：大画幅原画缓慢呼吸推拉 + 鼠标景深视差；
##   - 原画活态光效层：精准叠加在原画塔顶铁砧的打铁火星、中央祭坛 12 颗鬼晶的呼吸幽光与旋转金色星芒大环；
##   - 非重复活态角色层：前景萌萌齿轮小幽灵自由 8 字漂浮，外围空域有翼影疾魅、暗影小魅、
##     接力灯笼鬼与摆锤鬼活动，底部传送带更有发光鬼晶源源不断滚动前进（零重影、零穿帮）！

const SPARK_COUNT := 52

var _phase: float = 0.0
var _mouse_n: Vector2 = Vector2.ZERO
var _mouse_smooth: Vector2 = Vector2.ZERO
var _custom_tex: Texture2D = null
var _sparks: Array = []
var _actors: Dictionary = {}  # id -> Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -10
	_custom_tex = ArtRegistry.LoadBackdrop("title_bg")
	_load_actor_textures()
	_build_sparks()
	resized.connect(queue_redraw)
	set_process(true)


func _load_actor_textures() -> void:
	var paths := {
		"player":   "res://Assets/Art/sprites/avatar/player_ghost.png",
		"relay":    "res://Assets/Art/sprites/ghosts/relay.png",
		"pendulum": "res://Assets/Art/sprites/ghosts/pendulum.png",
		"crystal":  "res://Assets/Art/sprites/crystals/crystal.png",
		"enemy":    "res://Assets/Art/sprites/enemies/normal.png",
		"fast":     "res://Assets/Art/sprites/enemies/fast.png",
	}
	for k in paths:
		var p: String = paths[k]
		if ResourceLoader.exists(p):
			var tex := ResourceLoader.load(p) as Texture2D
			if tex != null:
				_actors[k] = tex


func _build_sparks() -> void:
	_sparks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261226
	for i in SPARK_COUNT:
		_sparks.append({
			"x": rng.randf_range(0.04, 0.96),
			"y": rng.randf_range(0.08, 0.96),
			"r": rng.randf_range(1.6, 4.2),
			"speed": rng.randf_range(0.032, 0.095),
			"sway": rng.randf_range(10.0, 26.0),
			"ph": rng.randf_range(0.0, TAU),
			"cyan": i % 4 == 0,
		})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_phase += delta
	if size.x > 10.0 and size.y > 10.0:
		var mp := get_local_mouse_position()
		_mouse_n = Vector2(
			clampf((mp.x / size.x - 0.5) * 2.0, -1.0, 1.0),
			clampf((mp.y / size.y - 0.5) * 2.0, -1.0, 1.0)
		)
	_mouse_smooth = _mouse_smooth.lerp(_mouse_n, clampf(delta * 4.0, 0.0, 1.0))
	queue_redraw()


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var w := size.x
	var h := size.y
	var par := _mouse_smooth

	# 1. 大画幅哥特蒸汽背景（缓慢呼吸推拉 + 鼠标准景深视差）
	if _custom_tex != null:
		var tsz := _custom_tex.get_size()
		if tsz.x > 1.0 and tsz.y > 1.0:
			var breath := 1.045 + 0.014 * sin(_phase * 0.45)
			var sc := maxf(w / tsz.x, h / tsz.y) * breath
			var dst_sz := tsz * sc
			var shift := Vector2(-par.x * 16.0, -par.y * 10.0)
			var dst_pos := (size - dst_sz) * 0.5 + shift
			draw_texture_rect(_custom_tex, Rect2(dst_pos, dst_sz), false, Color(0.84, 0.80, 0.86, 1.0))
	else:
		_draw_fallback_gradient()

	# 2. 原画点亮活态光效：金色脉冲星环 + 塔顶锻铁火星 + 中央鬼晶祭坛呼吸幽光
	_draw_magic_rings(par)
	_draw_scene_accents(par)

	# 3. 非重复活态角色层：让整个地下工场真正动起来且绝不与原画重影！
	_draw_living_cast(par)

	# 4. 上升的金色星芒余烬与幽青魂火粒子
	_draw_sparks(par)

	# 5. 柔和哥特暖紫暗角与中央微光压暗（托起鎏金大标题）
	_draw_vignette()


func _draw_fallback_gradient() -> void:
	var bands := 48
	var bh := size.y / float(bands)
	for i in bands:
		var t := float(i) / float(bands - 1)
		var c := Color(0.11, 0.08, 0.16).lerp(Color(0.05, 0.04, 0.08), t)
		draw_rect(Rect2(0.0, bh * float(i), size.x, bh + 1.0), c, true)


func _draw_magic_rings(par: Vector2) -> void:
	var center := Vector2(size.x * 0.50, size.y * 0.57) - par * Vector2(18.0, 11.0)
	var rx := size.x * 0.375
	var ry := size.y * 0.255
	var pulse := 0.5 + 0.5 * sin(_phase * 2.1)

	# 扩张金白脉冲波
	var wave_t := fmod(_phase * 0.40, 1.0)
	var wrx := rx * (0.38 + wave_t * 0.82)
	var wry := ry * (0.38 + wave_t * 0.82)
	var wa := (1.0 - wave_t) * 0.36
	_draw_ellipse(center, wrx, wry, Color(1.0, 0.88, 0.52, wa), 2.6)

	# 常驻鎏金星环与旋转星芒点
	_draw_ellipse(center, rx, ry, Color(1.0, 0.85, 0.46, 0.20 + 0.10 * pulse), 3.6)
	_draw_ellipse(center, rx * 0.96, ry * 0.96, Color(1.0, 0.96, 0.80, 0.16 + 0.08 * pulse), 1.4)
	for k in 20:
		var a := _phase * 0.28 + TAU * float(k) / 20.0
		var pt := center + Vector2(cos(a) * rx, sin(a) * ry)
		var glow := 0.5 + 0.5 * sin(_phase * 4.2 + float(k) * 1.3)
		var sz := 2.4 + 2.4 * glow
		draw_circle(pt, sz * 2.0, Color(1.0, 0.84, 0.42, 0.18 * glow))
		draw_circle(pt, sz * 0.75, Color(1.0, 0.98, 0.88, 0.78 * glow))


func _draw_scene_accents(par: Vector2) -> void:
	var w := size.x
	var h := size.y
	var s := minf(w / 1280.0, h / 720.0)
	var shift := -par * Vector2(16.0, 10.0)

	# 塔顶打铁锤砸击火星（与原画塔顶铁砧位置严丝合缝）
	var anvil := Vector2(w * 0.503, h * 0.265) + shift
	var hc := fmod(_phase * 0.65, 1.0)
	var flash := exp(-pow((hc - 0.18) * 10.0, 2.0))
	if flash > 0.04:
		draw_circle(anvil, (26.0 + (1.0 - flash) * 32.0) * s, Color(1.0, 0.84, 0.36, 0.28 * flash))
		draw_circle(anvil, 12.0 * s, Color(1.0, 0.97, 0.82, 0.68 * flash))
	for i in 8:
		var st := fmod(_phase * 0.95 + float(i) * 0.125, 1.0)
		var ang := -PI * 0.85 + float(i) * 0.34
		var dist := (10.0 + st * 72.0) * s
		var grav := st * st * 48.0 * s
		var p := anvil + Vector2(cos(ang) * dist, sin(ang) * dist * 0.65 + grav)
		var a := (1.0 - st) * 0.88
		draw_circle(p, (3.2 - st * 1.8) * s, Color(1.0, 0.90, 0.48, a))

	# 中央祭坛鬼晶环的律动幽青光斑
	var altar := Vector2(w * 0.502, h * 0.485) + shift
	for k in 8:
		var ang := TAU * float(k) / 8.0 + _phase * 0.12
		var cp := altar + Vector2(cos(ang) * 58.0 * s, sin(ang) * 26.0 * s)
		var g := 0.45 + 0.55 * sin(_phase * 3.2 + float(k) * 0.9)
		draw_circle(cp, (12.0 + 4.0 * g) * s, Color(0.32, 0.96, 0.88, 0.14 * g))


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var segs := 64
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in segs + 1:
		var a := TAU * float(i) / float(segs)
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_polyline(pts, col, width, true)


func _draw_living_cast(par: Vector2) -> void:
	var h := size.y
	var w := size.x
	var s := minf(w / 1280.0, h / 720.0)

	# 1) 外围深窟游荡的活态暗影小魅（原画外圈阴影区域，完全不重影！）
	if _actors.has("fast"):
		var f_pos := Vector2(w * 0.145 + cos(_phase * 1.7) * 26.0 * s, h * 0.28 + sin(_phase * 2.6) * 14.0 * s) - par * Vector2(18.0, 11.0)
		_draw_sprite(_actors["fast"], f_pos, 102.0 * s, -0.08 + sin(_phase * 4.0) * 0.10, Vector2.ONE, Color(1, 1, 1, 0.92))
	if _actors.has("enemy"):
		var e_pos := Vector2(w * 0.865 + sin(_phase * 1.3) * 18.0 * s, h * 0.74 + cos(_phase * 2.0) * 11.0 * s) - par * Vector2(22.0, 14.0)
		_draw_sprite(_actors["enemy"], e_pos, 112.0 * s, sin(_phase * 2.2) * 0.08, Vector2.ONE, Color(1, 1, 1, 0.92))

	# 2) 右上石拱门游弋的接力灯笼鬼 + 左上高廊摇曳的摆锤鬼（原画未画出的伙伴，为画面添动态生气）
	if _actors.has("relay"):
		var rp := Vector2(w * 0.835 + sin(_phase * 1.05) * 12.0 * s, h * 0.30 + cos(_phase * 1.9) * 10.0 * s) - par * Vector2(16.0, 10.0)
		var rg := 0.55 + 0.45 * sin(_phase * 3.0)
		draw_circle(rp, (58.0 + 10.0 * rg) * s, Color(0.55, 0.48, 0.98, 0.14 * rg))
		_draw_sprite(_actors["relay"], rp, 122.0 * s, sin(_phase * 1.5) * 0.06, Vector2.ONE, Color(1, 1, 1, 0.94))
	if _actors.has("pendulum"):
		var pp := Vector2(w * 0.265, h * 0.18 + sin(_phase * 1.4) * 5.0 * s) - par * Vector2(14.0, 9.0)
		_draw_sprite(_actors["pendulum"], pp, 104.0 * s, sin(_phase * 2.2) * 0.14, Vector2.ONE, Color(1, 1, 1, 0.88))

	# 3) 沿着原画下方幽青传送带循环滚过的发光鬼晶流（3 颗灵面鬼晶）
	if _actors.has("crystal"):
		for ci in 3:
			var ct := fmod(_phase * 0.24 + float(ci) / 3.0, 1.0)
			var cx := lerpf(w * 0.515, w * 0.655, ct) - par.x * 18.0
			var cy := lerpf(h * 0.855, h * 0.745, ct) - par.y * 11.0 + sin(_phase * 4.0 + float(ci)) * 2.0 * s
			var ca := sin(ct * PI)
			draw_circle(Vector2(cx, cy), 22.0 * s, Color(0.32, 0.96, 0.86, 0.24 * ca))
			_draw_sprite(_actors["crystal"], Vector2(cx, cy), 46.0 * s, sin(_phase * 3.0 + float(ci)) * 0.05, Vector2.ONE, Color(1, 1, 1, ca))

	# 4) 左下角前景主角：萌萌齿轮小幽灵（柔光羽化覆盖原画静态位置，赋予 8 字漂浮与强前景视差！）
	if _actors.has("player"):
		var bob_x := sin(_phase * 1.15) * 10.0 * s
		var bob_y := sin(_phase * 2.3) * 10.0 * s
		var base_fg := Vector2(w * 0.170, h * 0.775) - par * Vector2(16.0, 10.0)
		# 多层柔边暗紫羽化光晕，无硬圆边，自然托起前景活态小幽灵
		for ring_i in 5:
			var rf := 1.0 - float(ring_i) * 0.16
			draw_circle(base_fg, 128.0 * rf * s, Color(0.055, 0.040, 0.085, 0.18))
		var pp_fg := base_fg + Vector2(bob_x, bob_y) - par * Vector2(18.0, 11.0)
		var halo_r := (96.0 + 10.0 * sin(_phase * 2.6)) * s
		draw_circle(pp_fg, halo_r, Color(0.35, 0.94, 0.86, 0.08))
		draw_circle(pp_fg, halo_r * 0.62, Color(0.55, 0.98, 0.92, 0.09))
		_draw_sprite(_actors["player"], pp_fg, 206.0 * s, sin(_phase * 1.6) * 0.075, Vector2.ONE, Color.WHITE)


func _draw_sprite(tex: Texture2D, pos: Vector2, height_px: float, rot: float, sc: Vector2, tint: Color) -> void:
	if tex == null:
		return
	var tsz := tex.get_size()
	if tsz.x < 1.0 or tsz.y < 1.0:
		return
	var aspect := tsz.x / tsz.y
	var draw_sz := Vector2(height_px * aspect, height_px)
	draw_set_transform(pos, rot, sc)
	draw_texture_rect(tex, Rect2(-draw_sz * 0.5, draw_sz), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sparks(par: Vector2) -> void:
	for sp in _sparks:
		var t := fmod(float(sp["y"]) - _phase * float(sp["speed"]) + 10.0, 1.0)
		var x := float(sp["x"]) * size.x + sin(_phase * 1.8 + float(sp["ph"])) * float(sp["sway"]) - par.x * 12.0
		var y := t * size.y - par.y * 8.0
		var fade := sin(t * PI)
		var tw := 0.55 + 0.45 * sin(_phase * 4.5 + float(sp["ph"]))
		var r := float(sp["r"]) * (0.7 + 0.5 * tw)
		var col := Color(0.42, 0.96, 0.88, 0.72 * fade) if bool(sp["cyan"]) else Color(1.0, 0.88, 0.52, 0.78 * fade)
		draw_circle(Vector2(x, y), r * 1.8, Color(col.r, col.g, col.b, col.a * 0.25))
		draw_circle(Vector2(x, y), r * 0.7, col)


func _draw_vignette() -> void:
	var depth := minf(size.x, size.y) * 0.20
	var bands := 10
	for i in bands:
		var t := float(i) / float(bands)
		var alpha := 0.24 * (1.0 - t)
		var inset := depth * t
		draw_rect(Rect2(0.0, 0.0, size.x, inset), Color(0.05, 0.03, 0.07, alpha), true)
		draw_rect(Rect2(0.0, size.y - inset, size.x, inset), Color(0.05, 0.03, 0.07, alpha), true)
		draw_rect(Rect2(0.0, 0.0, inset, size.y), Color(0.05, 0.03, 0.07, alpha), true)
		draw_rect(Rect2(size.x - inset, 0.0, inset, size.y), Color(0.05, 0.03, 0.07, alpha), true)
	# 中央标题区柔和暗晕，确保鎏金大标题清晰可读且不破坏整体光影
	var sc_c := Vector2(size.x * 0.5, size.y * 0.50)
	var sr := minf(size.x, size.y) * 0.34
	draw_circle(sc_c, sr, Color(0.05, 0.03, 0.08, 0.22))
	draw_circle(sc_c, sr * 0.65, Color(0.04, 0.025, 0.07, 0.24))
