class_name UiMotion
extends RefCounted
## 独立、可复用的 UI 动效库（零业务耦合，适用于任意 Control 节点）。
##
## 特性：
##   - 通道级 Tween 去重：同一节点同一通道触发新动效时自动终止旧 Tween，快速悬停/连点绝不抖动打架；
##   - 容器布局安全：HoverLift / PressPunch 基于 pivot_offset 缩放，绝不与 HBoxContainer/GridContainer 抢 position；
##   - 无头环境安全：在 headless 测试模式下自动跳过异步补间并落到终态，0 泄漏、0 卡顿。

const _META_PREFIX := "_uim_tw_"
const _META_BASE_POS := "_uim_base_pos"


## 判断当前环境是否应直接跳到终态（无头测试或节点未入树）。
static func _should_snap(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return true
	return DisplayServer.get_name() == "headless"


## 替换指定通道上的旧 Tween，防止同一节点上的冲突补间叠加。
static func _make_tween(ctrl: Control, channel: String) -> Tween:
	var key := _META_PREFIX + channel
	if ctrl.has_meta(key):
		var old: Variant = ctrl.get_meta(key)
		if old is Tween and is_instance_valid(old):
			(old as Tween).kill()
	var tw := ctrl.create_tween()
	ctrl.set_meta(key, tw)
	return tw


## 停止指定通道（或默认全部常用通道）的动效。
static func Stop(ctrl: Control, channel: String = "") -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var channels := [channel] if not channel.is_empty() else ["pop", "slide", "hover", "punch", "pulse", "aura", "shake"]
	for ch in channels:
		var key := _META_PREFIX + String(ch)
		if ctrl.has_meta(key):
			var old: Variant = ctrl.get_meta(key)
			if old is Tween and is_instance_valid(old):
				(old as Tween).kill()
			ctrl.remove_meta(key)


## 把 pivot 置到中心或底边中点（用于缩放动效）。
static func _ensure_pivot(ctrl: Control, bottom_anchor: bool = false) -> void:
	var sz := ctrl.size
	if sz.x < 1.0 or sz.y < 1.0:
		sz = ctrl.custom_minimum_size
	ctrl.pivot_offset = Vector2(sz.x * 0.5, sz.y if bottom_anchor else sz.y * 0.5)


## 弹性弹出入场（适合弹窗、提示条、破译横幅、手持槽）。
static func PopIn(ctrl: Control, duration: float = 0.24, from_scale: float = 0.90, offset_y: float = 10.0) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.visible = true
	if _should_snap(ctrl):
		ctrl.scale = Vector2.ONE
		ctrl.modulate.a = 1.0
		return
	_ensure_pivot(ctrl, false)
	var target_y := ctrl.position.y
	if ctrl.has_meta(_META_BASE_POS):
		target_y = (ctrl.get_meta(_META_BASE_POS) as Vector2).y
	else:
		ctrl.set_meta(_META_BASE_POS, ctrl.position)
	ctrl.scale = Vector2(from_scale, from_scale)
	ctrl.modulate.a = 0.0
	ctrl.position.y = target_y + offset_y
	var tw := _make_tween(ctrl, "pop")
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, duration * 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "position:y", target_y, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 平滑收起退场。
static func PopOut(ctrl: Control, duration: float = 0.15, hide_on_finish: bool = true) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _should_snap(ctrl):
		if hide_on_finish:
			ctrl.visible = false
		ctrl.scale = Vector2.ONE
		ctrl.modulate.a = 1.0
		return
	_ensure_pivot(ctrl, false)
	var tw := _make_tween(ctrl, "pop")
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2(0.94, 0.94), duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ctrl, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if hide_on_finish:
		tw.chain().tween_callback(func():
			if is_instance_valid(ctrl):
				ctrl.visible = false
				ctrl.scale = Vector2.ONE
				ctrl.modulate.a = 1.0
		)


## 定向滑入 + 淡入（适合左侧详情/凝视卡、顶栏、底栏入场）。
static func SlideIn(ctrl: Control, offset: Vector2 = Vector2(-20.0, 0.0), duration: float = 0.22) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.visible = true
	if _should_snap(ctrl):
		ctrl.modulate.a = 1.0
		return
	var target_pos: Vector2 = ctrl.position
	if ctrl.has_meta(_META_BASE_POS):
		target_pos = ctrl.get_meta(_META_BASE_POS) as Vector2
	else:
		ctrl.set_meta(_META_BASE_POS, target_pos)
	ctrl.position = target_pos + offset
	ctrl.modulate.a = 0.0
	var tw := _make_tween(ctrl, "slide")
	tw.set_parallel(true)
	tw.tween_property(ctrl, "position", target_pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, duration * 0.80).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 容器安全的悬停微抬升（基于底边中点缩放 + 轻提亮，绝不与 HBoxContainer/GridContainer 冲突）。
static func HoverLift(ctrl: Control, hovered: bool, scale_to: float = 1.045, glow_mult: float = 1.10, duration: float = 0.14) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var target_scale := Vector2(scale_to, scale_to) if hovered else Vector2.ONE
	var target_tint := Color(glow_mult, glow_mult, glow_mult, 1.0) if hovered else Color.WHITE
	if _should_snap(ctrl):
		ctrl.scale = target_scale
		ctrl.self_modulate = target_tint
		return
	_ensure_pivot(ctrl, true)
	var tw := _make_tween(ctrl, "hover")
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", target_scale, duration).set_trans(Tween.TRANS_BACK if hovered else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "self_modulate", target_tint, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 点击回弹反馈（微压 → 回弹 → 归位，适合卡牌与按钮）。
static func PressPunch(ctrl: Control, squash: float = 0.94, rebound: float = 1.03, duration: float = 0.18) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _should_snap(ctrl):
		ctrl.scale = Vector2.ONE
		return
	_ensure_pivot(ctrl, false)
	var tw := _make_tween(ctrl, "punch")
	tw.tween_property(ctrl, "scale", Vector2(squash, squash), duration * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2(rebound, rebound), duration * 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "scale", Vector2.ONE, duration * 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 数值变化跳动 + 闪色（适合预算、波次、共振峰值刷新）。
static func ValuePulse(ctrl: Control, flash_color: Color, base_color: Color, scale_bump: float = 1.18, duration: float = 0.28) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if _should_snap(ctrl):
		ctrl.scale = Vector2.ONE
		if ctrl is Label:
			(ctrl as Label).add_theme_color_override("font_color", base_color)
		return
	_ensure_pivot(ctrl, false)
	ctrl.scale = Vector2(scale_bump, scale_bump)
	if ctrl is Label:
		(ctrl as Label).add_theme_color_override("font_color", flash_color)
	var tw := _make_tween(ctrl, "pulse")
	tw.set_parallel(true)
	tw.tween_property(ctrl, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if ctrl is Label:
		tw.tween_method(func(c: Color):
			if is_instance_valid(ctrl):
				(ctrl as Label).add_theme_color_override("font_color", c)
		, flash_color, base_color, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## 扫光特效：在卡牌或横幅表面掠过一道倾斜柔光（升级解析 / 破译 / 解锁时使用），播完自动释放子节点。
static func ShimmerSweep(ctrl: Control, color: Color = Color(0.55, 0.96, 0.92, 0.45), duration: float = 0.52) -> void:
	if _should_snap(ctrl):
		return
	var host := _ShimmerStrip.new()
	host.Setup(color, duration)
	ctrl.add_child(host)


## 呼吸微光循环（适合主 CTA 按钮如「开始守夜」与引导高亮，传 active=false 自动复位）。
static func PulseAura(ctrl: Control, active: bool, min_alpha: float = 0.80, max_alpha: float = 1.0, period: float = 1.5) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	Stop(ctrl, "aura")
	if not active or _should_snap(ctrl):
		ctrl.modulate = Color.WHITE
		return
	var tw := _make_tween(ctrl, "aura")
	tw.set_loops()
	tw.tween_property(ctrl, "modulate:a", min_alpha, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ctrl, "modulate:a", max_alpha, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 阻尼水平微震（用于漏怪警告或非法操作反馈）。
static func Shake(ctrl: Control, amplitude: float = 6.0, duration: float = 0.24) -> void:
	if _should_snap(ctrl):
		return
	var base_x := ctrl.position.x
	if ctrl.has_meta(_META_BASE_POS):
		base_x = (ctrl.get_meta(_META_BASE_POS) as Vector2).x
	else:
		ctrl.set_meta(_META_BASE_POS, ctrl.position)
	var tw := _make_tween(ctrl, "shake")
	var step := duration / 6.0
	tw.tween_property(ctrl, "position:x", base_x - amplitude, step)
	tw.tween_property(ctrl, "position:x", base_x + amplitude * 0.85, step)
	tw.tween_property(ctrl, "position:x", base_x - amplitude * 0.6, step)
	tw.tween_property(ctrl, "position:x", base_x + amplitude * 0.4, step)
	tw.tween_property(ctrl, "position:x", base_x - amplitude * 0.2, step)
	tw.tween_property(ctrl, "position:x", base_x, step)


## 交错级联入场（一组卡牌或夜卡按顺序错峰浮现，不破坏容器布局）。
static func StaggerReveal(controls: Array, stagger_sec: float = 0.04, from_scale: float = 0.90, duration: float = 0.24) -> void:
	var idx := 0
	for item in controls:
		if not (item is Control):
			continue
		var c: Control = item
		if not is_instance_valid(c) or not c.visible:
			continue
		if _should_snap(c):
			c.scale = Vector2.ONE
			c.modulate.a = 1.0
			idx += 1
			continue
		_ensure_pivot(c, true)
		c.scale = Vector2(from_scale, from_scale)
		c.modulate.a = 0.0
		var tw := _make_tween(c, "pop")
		if idx > 0:
			tw.tween_interval(stagger_sec * float(idx))
		tw.tween_property(c, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(c, "modulate:a", 1.0, duration * 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		idx += 1


## 一键给任意按钮挂上统一的悬停微抬升 + 点击回弹质感（幂等，重复调用安全）。
static func AttachButtonJuice(btn: BaseButton, scale_hover: float = 1.035) -> void:
	if btn == null or btn.has_meta("_uim_juiced"):
		return
	btn.set_meta("_uim_juiced", true)
	btn.mouse_entered.connect(func():
		if not btn.disabled:
			HoverLift(btn, true, scale_hover, 1.08, 0.12)
	)
	btn.mouse_exited.connect(func():
		HoverLift(btn, false, 1.0, 1.0, 0.14)
	)
	btn.pressed.connect(func():
		PressPunch(btn, 0.95, 1.025, 0.16)
	)


## 内部扫光覆盖节点：自动贴满父控件、绘制倾斜高光带并在结束后自我销毁。
class _ShimmerStrip:
	extends Control
	var _color: Color = Color(0.55, 0.96, 0.92, 0.45)
	var _progress: float = -0.35
	var _duration: float = 0.52

	func Setup(col: Color, dur: float) -> void:
		_color = col
		_duration = maxf(0.12, dur)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _ready() -> void:
		var tw := create_tween()
		tw.tween_method(func(v: float):
			_progress = v
			queue_redraw()
		, -0.35, 1.35, _duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(queue_free)

	func _draw() -> void:
		if size.x < 2.0 or size.y < 2.0:
			return
		var cx := _progress * size.x
		var w := maxf(26.0, size.x * 0.24)
		var skew := size.y * 0.32
		var pts := PackedVector2Array([
			Vector2(cx - w * 0.5 + skew, 0.0),
			Vector2(cx + w * 0.5 + skew, 0.0),
			Vector2(cx + w * 0.5 - skew, size.y),
			Vector2(cx - w * 0.5 - skew, size.y),
		])
		draw_colored_polygon(pts, _color)
		var core_pts := PackedVector2Array([
			Vector2(cx - w * 0.16 + skew, 0.0),
			Vector2(cx + w * 0.16 + skew, 0.0),
			Vector2(cx + w * 0.16 - skew, size.y),
			Vector2(cx - w * 0.16 - skew, size.y),
		])
		draw_colored_polygon(core_pts, Color(1.0, 1.0, 1.0, _color.a * 0.65))
