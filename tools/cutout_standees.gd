extends SceneTree
## Danganronpa-style 2.5D Paper Standee Post-Processor.
## Usage:
##   Godot --headless --path D:\GhostFactory_deep --script res://tools/cutout_standees.gd
##
## Supports both single raw images AND 2x2 / 1x3 sprite sheets!
## Performs border-connected flood-fill chroma keying + magenta despill + crisp
## warm-ivory Danganronpa paper-cutout outline + bottom-center alignment,
## and exports both 512x512 2.5D standee PNGs and 128x128 UI icon PNGs.

const RAW_DIR := "res://Assets/Art/_raw_gen/"
const SPRITE_ROOT := "res://Assets/Art/sprites/"
const ICON_ROOT := "res://Assets/Art/ui/icons/"

## Optional quad field: [qx, qy, cols, rows] crops that grid cell from a sheet first.
const JOBS := [
	{ "raw": "ghost_waver.jpg",      "sprite": "ghosts/waver.png",        "icon": "waver.png",    "size": 512 },
	{ "raw": "ghost_sheet_4.jpg",    "quad": [0, 0, 2, 2], "sprite": "ghosts/hammer.png",    "icon": "hammer.png",   "size": 512 },
	{ "raw": "ghost_sheet_4.jpg",    "quad": [1, 0, 2, 2], "sprite": "ghosts/pendulum.png",  "icon": "pendulum.png", "size": 512 },
	{ "raw": "ghost_sheet_4.jpg",    "quad": [0, 1, 2, 2], "sprite": "ghosts/anchor.png",    "icon": "anchor.png",   "size": 512 },
	{ "raw": "ghost_sheet_4.jpg",    "quad": [1, 1, 2, 2], "sprite": "ghosts/relay.png",     "icon": "relay.png",    "size": 512 },
	{ "raw": "mech_pusher.jpg",      "sprite": "mechanisms/pusher.png",   "icon": "pusher.png",   "size": 512 },
	{ "raw": "mech_crank.jpg",       "sprite": "mechanisms/crank.png",    "icon": "crank.png",    "size": 512 },
	{ "raw": "machines_sheet_4.jpg", "quad": [0, 0, 2, 2], "sprite": "mechanisms/lifter.png","icon": "lifter.png",   "size": 512 },
	{ "raw": "machines_sheet_4.jpg", "quad": [1, 0, 2, 2], "sprite": "swappers/arm.png",     "icon": "arm.png",      "size": 512 },
	{ "raw": "machines_sheet_4.jpg", "quad": [0, 1, 2, 2], "sprite": "crystals/crystal.png", "icon": "crystal.png",  "size": 512 },
	{ "raw": "machines_sheet_4.jpg", "quad": [1, 1, 2, 2], "sprite": "avatar/player_ghost.png", "icon": "",          "size": 512 },
	{ "raw": "enemy_normal.jpg",     "sprite": "enemies/normal.png",      "icon": "",             "size": 512 },
	{ "raw": "enemies_sheet_4.jpg",  "quad": [0, 0, 2, 2], "sprite": "enemies/fast.png",     "icon": "",             "size": 512 },
	{ "raw": "enemies_sheet_4.jpg",  "quad": [1, 0, 2, 2], "sprite": "enemies/armored.png",  "icon": "",             "size": 512 },
	{ "raw": "enemies_sheet_4.jpg",  "quad": [0, 1, 2, 2], "sprite": "enemies/boss.png",     "icon": "",             "size": 512 },
	{ "raw": "enemies_sheet_4.jpg",  "quad": [1, 1, 2, 2], "sprite": "",                     "icon": "gantry.png",   "size": 512 },
]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "ghosts"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "mechanisms"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "swappers"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "crystals"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "enemies"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SPRITE_ROOT + "avatar"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ICON_ROOT))

	var ok_count := 0
	var miss_count := 0
	for job in JOBS:
		var raw_abs := ProjectSettings.globalize_path(RAW_DIR + String(job["raw"]))
		if not FileAccess.file_exists(raw_abs):
			print("[SKIP] missing raw: ", job["raw"])
			miss_count += 1
			continue
		var quad: Array = job.get("quad", [])
		if _process_one(raw_abs, quad, String(job["sprite"]), String(job["icon"]), int(job["size"])):
			ok_count += 1
		else:
			miss_count += 1
	print("=== cutout_standees done: %d ok, %d skipped/failed ===" % [ok_count, miss_count])
	quit(0)


func _process_one(raw_abs: String, quad: Array, sprite_rel: String, icon_rel: String, out_size: int) -> bool:
	var img := Image.new()
	var err := img.load(raw_abs)
	if err != OK:
		push_error("Failed to load " + raw_abs)
		return false
	img.convert(Image.FORMAT_RGBA8)
	if quad.size() == 4:
		var qx := int(quad[0])
		var qy := int(quad[1])
		var cols := maxi(1, int(quad[2]))
		var rows := maxi(1, int(quad[3]))
		var cell_w := img.get_width() / cols
		var cell_h := img.get_height() / rows
		img = img.get_region(Rect2i(qx * cell_w, qy * cell_h, cell_w, cell_h))

	var w := img.get_width()
	var h := img.get_height()
	if maxi(w, h) > 768:
		var scale := 768.0 / float(maxi(w, h))
		img.resize(maxi(1, roundi(w * scale)), maxi(1, roundi(h * scale)), Image.INTERPOLATE_LANCZOS)
		w = img.get_width()
		h = img.get_height()

	var corners := [
		img.get_pixel(2, 2),
		img.get_pixel(w - 3, 2),
		img.get_pixel(2, h - 3),
		img.get_pixel(w - 3, h - 3),
	]
	var bg := Color(0, 0, 0, 1)
	for c in corners:
		bg.r += c.r
		bg.g += c.g
		bg.b += c.b
	bg.r *= 0.25
	bg.g *= 0.25
	bg.b *= 0.25
	var bg_is_magenta := (bg.r > 0.65 and bg.b > 0.65 and bg.g < 0.45)

	var n := w * h
	var is_bg := PackedByteArray()
	is_bg.resize(n)
	is_bg.fill(0)
	var queue := PackedInt32Array()
	queue.resize(n)
	var qhead := 0
	var qtail := 0

	for x in w:
		for y in [0, h - 1]:
			var idx: int = y * w + x
			if is_bg[idx] == 0 and _is_bg_color(img.get_pixel(x, y), bg, bg_is_magenta):
				is_bg[idx] = 1
				queue[qtail] = idx
				qtail += 1
	for y in h:
		for x in [0, w - 1]:
			var idx2: int = y * w + x
			if is_bg[idx2] == 0 and _is_bg_color(img.get_pixel(x, y), bg, bg_is_magenta):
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
			if _is_bg_color(img.get_pixel(nx, ny), bg, bg_is_magenta):
				is_bg[nidx] = 1
				queue[qtail] = nidx
				qtail += 1

	if bg_is_magenta:
		for y in h:
			for x in w:
				var idx3 := y * w + x
				if is_bg[idx3] != 0:
					continue
				var p := img.get_pixel(x, y)
				if p.r > 0.76 and p.b > 0.76 and p.g < 0.30 and absf(p.r - p.b) < 0.24:
					is_bg[idx3] = 1

	for y in h:
		for x in w:
			var idx4 := y * w + x
			if is_bg[idx4] != 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if bg_is_magenta:
				var p := img.get_pixel(x, y)
				var magenta_excess := minf(p.r, p.b) - p.g
				if magenta_excess > 0.26 and _near_bg(is_bg, w, h, x, y, 2):
					if magenta_excess > 0.44:
						img.set_pixel(x, y, Color(0, 0, 0, 0))
						is_bg[idx4] = 1
					else:
						var lum := clampf(p.g * 0.85, 0.04, 0.25)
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

	if max_x <= min_x or max_y <= min_y:
		push_error("Empty cutout after chroma key for " + raw_abs)
		return false

	var crop_w := max_x - min_x + 1
	var crop_h := max_y - min_y + 1
	var cropped := img.get_region(Rect2i(min_x, min_y, crop_w, crop_h))

	var margin_top := 22
	var margin_bot := 12
	var margin_side := 22
	var avail_w := out_size - margin_side * 2
	var avail_h := out_size - margin_top - margin_bot
	var s := minf(float(avail_w) / float(crop_w), float(avail_h) / float(crop_h))
	var nw := maxi(1, roundi(crop_w * s))
	var nh := maxi(1, roundi(crop_h * s))
	cropped.resize(nw, nh, Image.INTERPOLATE_LANCZOS)

	var canvas := Image.create(out_size, out_size, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var dst_x := (out_size - nw) / 2
	var dst_y := out_size - margin_bot - nh
	canvas.blit_rect(cropped, Rect2i(0, 0, nw, nh), Vector2i(dst_x, dst_y))

	# Crisp Danganronpa die-cut paper sticker border (warm ivory #efe5cc, 5px + 1px dark outer hairline)
	var standee := _apply_paper_cutout_border(canvas, 5, Color(0.95, 0.91, 0.81, 1.0), Color(0.08, 0.07, 0.11, 0.96))

	if not sprite_rel.is_empty():
		var sprite_abs := ProjectSettings.globalize_path(SPRITE_ROOT + sprite_rel)
		if standee.save_png(sprite_abs) != OK:
			push_error("Failed to save sprite: " + sprite_abs)
			return false
		print("[OK  ] standee -> ", sprite_rel, " (crop=", crop_w, "x", crop_h, ")")
	else:
		print("[OK  ] icon-only -> ", icon_rel, " (crop=", crop_w, "x", crop_h, ")")

	if not icon_rel.is_empty():
		var icon_sz := 128
		var icon_img := Image.create(icon_sz, icon_sz, false, Image.FORMAT_RGBA8)
		icon_img.fill(Color(0, 0, 0, 0))
		var i_pad := 8
		var i_avail := icon_sz - i_pad * 2
		var iscale := minf(float(i_avail) / float(crop_w), float(i_avail) / float(crop_h))
		var iw := maxi(1, roundi(crop_w * iscale))
		var ih := maxi(1, roundi(crop_h * iscale))
		var ic := img.get_region(Rect2i(min_x, min_y, crop_w, crop_h))
		ic.resize(iw, ih, Image.INTERPOLATE_LANCZOS)
		icon_img.blit_rect(ic, Rect2i(0, 0, iw, ih), Vector2i((icon_sz - iw) / 2, (icon_sz - ih) / 2))
		var icon_final := _apply_paper_cutout_border(icon_img, 2, Color(0.95, 0.91, 0.80, 0.96), Color(0.06, 0.06, 0.09, 0.92))
		icon_final.save_png(ProjectSettings.globalize_path(ICON_ROOT + icon_rel))
	return true


func _is_bg_color(p: Color, bg: Color, bg_is_magenta: bool) -> bool:
	if p.a < 0.25:
		return true
	if bg_is_magenta:
		var rb_min := minf(p.r, p.b)
		if rb_min > 0.56 and (rb_min - p.g) > 0.26 and absf(p.r - p.b) < 0.34:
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


func _apply_paper_cutout_border(src: Image, radius: int, paper_col: Color, ink_col: Color) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var alpha_mask := PackedByteArray()
	alpha_mask.resize(w * h)
	for y in h:
		for x in w:
			alpha_mask[y * w + x] = 1 if src.get_pixel(x, y).a > 0.45 else 0

	var out := src.duplicate() as Image
	var r_outer := radius + 1
	var r_inner_sq := float(radius * radius)
	var r_outer_sq := float(r_outer * r_outer)

	var inner_offs: Array[Vector2i] = []
	var outer_offs: Array[Vector2i] = []
	for dy in range(-r_outer, r_outer + 1):
		for dx in range(-r_outer, r_outer + 1):
			var d2 := float(dx * dx + dy * dy)
			if d2 <= r_inner_sq:
				inner_offs.append(Vector2i(dx, dy))
			elif d2 <= r_outer_sq:
				outer_offs.append(Vector2i(dx, dy))

	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			if p.a > 0.45:
				continue
			var hit_paper := false
			for off in inner_offs:
				var nx := x + off.x
				var ny := y + off.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and alpha_mask[ny * w + nx] == 1:
					hit_paper = true
					break
			if hit_paper:
				if p.a > 0.05:
					var blended := paper_col.lerp(Color(p.r, p.g, p.b, 1.0), p.a)
					blended.a = 1.0
					out.set_pixel(x, y, blended)
				else:
					out.set_pixel(x, y, paper_col)
				continue
			var hit_ink := false
			for off2 in outer_offs:
				var nx2 := x + off2.x
				var ny2 := y + off2.y
				if nx2 >= 0 and ny2 >= 0 and nx2 < w and ny2 < h and alpha_mask[ny2 * w + nx2] == 1:
					hit_ink = true
					break
			if hit_ink:
				out.set_pixel(x, y, ink_col)
	return out
