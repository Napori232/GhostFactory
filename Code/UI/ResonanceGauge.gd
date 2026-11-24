class_name ResonanceGauge
extends Control
## 共振指数精密仪柱：带刻度线、平滑阻尼指针、分层发光液柱与伤害线/清场线标记。

var value: float = 0.0
var _display_value: float = 0.0
var damage_line: float = 0.55
var clear_line: float = 1.75


func _ready() -> void:
	custom_minimum_size = Vector2(24, 118)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func SetValues(v: float, dmg: float, clr: float) -> void:
	var changed := absf(v - value) >= 0.001 or absf(dmg - damage_line) >= 0.001 or absf(clr - clear_line) >= 0.001
	value = v
	damage_line = dmg
	clear_line = maxf(clr, 0.01)
	if DisplayServer.get_name() == "headless":
		_display_value = value
	if changed:
		queue_redraw()


func _process(delta: float) -> void:
	if absf(_display_value - value) > 0.002:
		_display_value = lerpf(_display_value, value, 1.0 - exp(-12.0 * delta))
		queue_redraw()


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, size)
	draw_rect(full, Color(0.018, 0.032, 0.048, 0.94), true)
	# 背景微刻度线
	for i in range(1, 8):
		var ty := size.y * float(i) / 8.0
		draw_line(Vector2(2.0, ty), Vector2(size.x - 2.0, ty), Color(0.18, 0.30, 0.40, 0.25), 1.0)
	var ratio := clampf(_display_value / clear_line, 0.0, 1.0)
	var h := size.y * ratio
	if h > 0.8:
		var col := Palette.ACCENT.lerp(Palette.WARN, clampf(ratio * 1.45, 0.0, 1.0))
		col = col.lerp(Palette.DANGER, clampf((ratio - 0.68) / 0.32, 0.0, 1.0))
		var top_y := size.y - h
		draw_rect(Rect2(Vector2(2, top_y), Vector2(size.x - 4, h)), Color(col.r, col.g, col.b, 0.88), true)
		# 液面高光边
		draw_line(Vector2(2, top_y), Vector2(size.x - 2, top_y), Color(0.95, 1.0, 0.98, 0.92), 2.0)
	# 伤害线
	var dy := size.y * (1.0 - clampf(damage_line / clear_line, 0.0, 1.0))
	draw_line(Vector2(0, dy), Vector2(size.x, dy), Palette.WARN, 1.6)
	# 清场线
	draw_line(Vector2(0, 1.5), Vector2(size.x, 1.5), Palette.DANGER, 2.2)
	draw_rect(full, Color(0.20, 0.36, 0.46, 0.80), false, 1.2)
