extends SceneTree
## Cut out the 4 Danganronpa 2.5D pop-up stage theater backdrop flats from dangan_stage_props_4.jpg.

const RAW_PATH := "res://Assets/Art/_raw_env/dangan_stage_props_4.jpg"
const OUT_DIR := "res://Assets/Art/sprites/environment/"

const QUADS := [
	{ "quad": [0, 0, 2, 2], "out": "stage_arch.png" },
	{ "quad": [1, 0, 2, 2], "out": "stage_chimney.png" },
	{ "quad": [0, 1, 2, 2], "out": "stage_gears.png" },
	{ "quad": [1, 1, 2, 2], "out": "stage_spire.png" },
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var raw_abs := ProjectSettings.globalize_path(RAW_PATH)
	if not FileAccess.file_exists(raw_abs):
		push_error("Missing " + raw_abs)
		quit(1)
		return
	var sheet := Image.new()
	if sheet.load(raw_abs) != OK:
		push_error("Failed loading " + raw_abs)
		quit(1)
		return
	sheet.convert(Image.FORMAT_RGBA8)

	for item in QUADS:
		var q: Array = item["quad"]
		var cw := sheet.get_width() / int(q[2])
		var ch := sheet.get_height() / int(q[3])
		var img := sheet.get_region(Rect2i(int(q[0]) * cw, int(q[1]) * ch, cw, ch))
		if maxi(img.get_width(), img.get_height()) > 768:
			var sc := 768.0 / float(maxi(img.get_width(), img.get_height()))
			img.resize(maxi(1, roundi(img.get_width() * sc)), maxi(1, roundi(img.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
		var out_img := _cutout(img, 640)
		var dst := ProjectSettings.globalize_path(OUT_DIR + String(item["out"]))
		out_img.save_png(dst)
		print("[OK  ] stage flat -> ", item["out"])
	quit(0)


func _cutout(img: Image, out_size: int) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var n := w * h
	var is_bg := PackedByteArray()
	is_bg.resize(n)
	is_bg.fill(0)
	var queue := PackedInt32Array()
	queue.resize(n)
	var qhead := 0
	var qtail := 0
	var bg := img.get_pixel(2, 2)

	for x in w:
		for y in [0, h - 1]:
			var idx: int = y * w + x
			if is_bg[idx] == 0 and _is_magenta(img.get_pixel(x, y), bg):
				is_bg[idx] = 1
				queue[qtail] = idx
				qtail += 1
	for y in h:
		for x in [0, w - 1]:
			var idx2: int = y * w + x
			if is_bg[idx2] == 0 and _is_magenta(img.get_pixel(x, y), bg):
				is_bg[idx2] = 1
				queue[qtail] = idx2
				qtail += 1

	while qhead < qtail:
		var cur := queue[qhead]
		qhead += 1
		var cx := cur % w
		var cy := cur / w
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d.x
			var ny: int = cy + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var nidx: int = ny * w + nx
			if is_bg[nidx] != 0:
				continue
			if _is_magenta(img.get_pixel(nx, ny), bg):
				is_bg[nidx] = 1
				queue[qtail] = nidx
				qtail += 1

	# Also punch interior magenta holes (inside arches, chains, gear spokes!)
	for y in h:
		for x in w:
			var idx3 := y * w + x
			if is_bg[idx3] != 0:
				continue
			var p := img.get_pixel(x, y)
			if p.r > 0.75 and p.b > 0.75 and p.g < 0.30 and absf(p.r - p.b) < 0.25:
				is_bg[idx3] = 1

	for y in h:
		for x in w:
			var idx4 := y * w + x
			if is_bg[idx4] != 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var p := img.get_pixel(x, y)
			var me := minf(p.r, p.b) - p.g
			if me > 0.26 and _near_bg(is_bg, w, h, x, y, 2):
				if me > 0.44:
					img.set_pixel(x, y, Color(0, 0, 0, 0))
					is_bg[idx4] = 1
				else:
					var lum := clampf(p.g * 0.85, 0.04, 0.22)
					img.set_pixel(x, y, Color(lum, lum, lum * 1.1, p.a))

	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.2:
				if x < min_x: min_x = x
				if y < min_y: min_y = y
				if x > max_x: max_x = x
				if y > max_y: max_y = y

	var cw := maxi(1, max_x - min_x + 1)
	var ch := maxi(1, max_y - min_y + 1)
	var cropped := img.get_region(Rect2i(min_x, min_y, cw, ch))
	var pad := 24
	var avail := out_size - pad * 2
	var sc := minf(float(avail) / float(cw), float(avail) / float(ch))
	var nw := maxi(1, roundi(cw * sc))
	var nh := maxi(1, roundi(ch * sc))
	cropped.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

	var canvas := Image.create(out_size, out_size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	canvas.blit_rect(cropped, Rect2i(0, 0, nw, nh), Vector2i((out_size - nw) / 2, out_size - 12 - nh))

	# Crisp Danganronpa warm-ivory cardboard theater cutout rim (6px + 1px dark outer edge)
	return _outline(canvas, 6, Color(0.92, 0.87, 0.76, 1.0), Color(0.07, 0.06, 0.10, 0.96))


func _is_magenta(p: Color, bg: Color) -> bool:
	if p.a < 0.25:
		return true
	var rb := minf(p.r, p.b)
	if rb > 0.56 and (rb - p.g) > 0.26 and absf(p.r - p.b) < 0.34:
		return true
	var dr := p.r - bg.r
	var dg := p.g - bg.g
	var db := p.b - bg.b
	return (dr * dr + dg * dg + db * db) < 0.065


func _near_bg(is_bg: PackedByteArray, w: int, h: int, x: int, y: int, rad: int) -> bool:
	for dy in range(-rad, rad + 1):
		var ny := y + dy
		if ny < 0 or ny >= h:
			return true
		for dx in range(-rad, rad + 1):
			var nx := x + dx
			if nx < 0 or nx >= w:
				return true
			if is_bg[ny * w + nx] != 0:
				return true
	return false


func _outline(src: Image, radius: int, paper_col: Color, ink_col: Color) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var mask := PackedByteArray()
	mask.resize(w * h)
	for y in h:
		for x in w:
			mask[y * w + x] = 1 if src.get_pixel(x, y).a > 0.45 else 0
	var out := src.duplicate() as Image
	var ro := radius + 1
	var inner_offs: Array[Vector2i] = []
	var outer_offs: Array[Vector2i] = []
	for dy in range(-ro, ro + 1):
		for dx in range(-ro, ro + 1):
			var d2 := float(dx * dx + dy * dy)
			if d2 <= float(radius * radius):
				inner_offs.append(Vector2i(dx, dy))
			elif d2 <= float(ro * ro):
				outer_offs.append(Vector2i(dx, dy))
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			if p.a > 0.45:
				continue
			var hit := false
			for o in inner_offs:
				var nx := x + o.x
				var ny := y + o.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1:
					hit = true
					break
			if hit:
				out.set_pixel(x, y, paper_col if p.a <= 0.05 else Color(lerpf(paper_col.r, p.r, p.a), lerpf(paper_col.g, p.g, p.a), lerpf(paper_col.b, p.b, p.a), 1.0))
				continue
			for o2 in outer_offs:
				var nx2 := x + o2.x
				var ny2 := y + o2.y
				if nx2 >= 0 and ny2 >= 0 and nx2 < w and ny2 < h and mask[ny2 * w + nx2] == 1:
					out.set_pixel(x, y, ink_col)
					break
	return out
