class_name CrystalView
extends Node3D
## 鬼晶：半透明外壳 + 随存量缩放的发光内芯。
## 在传送带上时按 move_timer 平滑滑行，一眼看清满/空与物流流向。

var id: int = -1
var _shell: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _color: Color = Color(0.31, 0.88, 0.77)
var held_mode: bool = false
var _art_glow_mats: Array = []
var _art_sprite: Sprite3D
var _charge_label: Label3D
var _pivot: Node3D
var _base_sprite_scale: Vector3 = Vector3.ONE
var _base_sprite_pos: Vector3 = Vector3.ZERO
var _pop_t: float = 0.0
var _charge_flash: float = 0.0


## 被发波鬼充能瞬间触发弹性跃动与亮光闪烁（让传送带充电正反馈一目了然）。
func PlayChargePop() -> void:
	_charge_flash = 1.0


func Bind(sim: Sim, crystal_id: int) -> void:
	id = crystal_id
	var c: SimCrystal = sim.crystals.get(crystal_id)
	var geo: Dictionary = c.def.get("geometry", {}) if c != null else {}
	var tid := c.type_id if c != null else "crystal"
	_color = Color(String(geo.get("color", "#4fe0c4")))
	_build(tid, _color, float(geo.get("radius", 0.22)), float(geo.get("height", 0.46)))
	Sync(sim, 0.0, 0.0)


func _build(type_id: String, color: Color, radius: float, height: float) -> void:
	var art := ArtRegistry.InstantiateVisual("crystal", type_id, height)
	if bool(art.get("ok", false)):
		add_child(art["root"] as Node3D)
		_pivot = art.get("pivot") as Node3D
		_art_glow_mats = art.get("glow_mats", [])
		_art_sprite = art.get("sprite") as Sprite3D
		_pop_t = 0.0
		if _art_sprite != null:
			_base_sprite_scale = _art_sprite.scale
			_base_sprite_pos = _art_sprite.position
			if _pivot != null:
				_pivot.rotation.x = -1.45
		_build_charge_label()
		return

	# 外壳：空晶呈暗玻璃轮廓，满晶微微透光
	_shell = MeshInstance3D.new()
	var outer := SphereMesh.new()
	outer.radius = radius
	outer.height = height
	outer.radial_segments = 4
	outer.rings = 2
	_shell.mesh = outer
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(color.r, color.g, color.b, 0.40)
	_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shell_mat.metallic = 0.2
	_shell_mat.roughness = 0.2
	_shell_mat.emission_enabled = true
	_shell_mat.emission = color
	_shell_mat.emission_energy_multiplier = 0.1
	_shell.material_override = _shell_mat
	add_child(_shell)

	# 内芯：随电量比例放大并自发光
	_core = MeshInstance3D.new()
	var inner := SphereMesh.new()
	inner.radius = radius * 0.76
	inner.height = height * 0.76
	inner.radial_segments = 4
	inner.rings = 2
	_core.mesh = inner
	_core_mat = Palette.Glow(color.lightened(0.22), 0.9)
	_core.material_override = _core_mat
	add_child(_core)
	_build_charge_label()


func _build_charge_label() -> void:
	# 电量完全通过鬼晶本身的发光强度、尺寸与悬浮动态表达，不再浮空贴系统字。
	_charge_label = null


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


func Sync(sim: Sim, now: float, dt: float) -> void:
	var c: SimCrystal = sim.crystals.get(id)
	if c == null:
		visible = false
		return

	if held_mode:
		visible = sim.held_crystal == id
		position = Vector3(0.42, -0.30, -0.85)
		scale = Vector3.ONE * 0.55
		rotation = Vector3(now * 0.9, now * 1.7, 0.3)
		_set_energy(c)
		return

	visible = true
	var has_charge := c.charge >= 1.0
	if c.slotted_in >= 0 and sim.mechanisms.has(c.slotted_in):
		var m: SimMechanism = sim.mechanisms[c.slotted_in]
		position = Vector3(m.base.x, sim.grid.LayerY(m.layer) + 0.72, m.base.y)
		scale = Vector3.ONE * 0.62
		rotation = Vector3(0, now * (1.8 if has_charge else 0.3), 0)
	elif c.ride_belt >= 0 and sim.belts.has(c.ride_belt):
		var b: SimBelt = sim.belts[c.ride_belt]
		var idx := b.items.find(c.id)
		var progress := clampf(b.move_timer / maxf(0.05, b.MovePeriod()), 0.0, 1.0)
		var base_y := sim.grid.LayerY(b.layer)
		if b.IsElevator():
			# 升降梯：沿垂直导轨平滑爬升到正上方楼层！
			var lift_span := maxf(0.4, sim.grid.layer_height - 0.32)
			var y_off := (0.24 + progress * lift_span) if idx <= 0 else (0.14 + progress * lift_span * 0.45)
			position = Vector3(b.base.x, base_y + y_off, b.base.y)
		else:
			var dir := b.PushDir()
			var slide := (-0.28 + progress * 0.56) if idx <= 0 else (-0.42 + progress * 0.24)
			var wp := b.base + dir * slide
			position = Vector3(wp.x, base_y + 0.27, wp.y)
		scale = Vector3.ONE * 0.88
		rotation = Vector3(0, now * 1.5 + float(id), 0)
	elif c.cell.x >= 0:
		var w := sim.grid.CellToWorld(c.cell)
		var hover_y := (0.36 + sin(now * 2.0 + float(id)) * 0.055) if has_charge else 0.22
		position = Vector3(w.x, sim.grid.LayerY(c.layer) + hover_y, w.y)
		scale = Vector3.ONE * (1.0 if has_charge else 0.88)
		rotation = Vector3(0, now * (1.3 if has_charge else 0.25) + float(id) + PI * 0.25, 0)
	else:
		visible = false
	_set_energy(c)
	if _charge_flash > 0.0:
		_charge_flash = maxf(0.0, _charge_flash - dt * 2.8)
	if _art_sprite != null:
		_pop_t = minf(1.0, _pop_t + dt / 0.28)
		if _pivot != null:
			_pivot.rotation.x = lerpf(-1.45, 0.0, _ease_out_back(_pop_t)) if _pop_t < 1.0 else 0.0
		var ratio := clampf(c.charge / maxf(c.capacity, 0.001), 0.0, 1.0)
		var pop_kick := sin(_charge_flash * PI) * 0.24
		var sc := lerpf(0.74, 1.14, ratio) + pop_kick
		var bob := sin(now * 3.4 + float(id)) * (0.048 if has_charge else 0.004) + pop_kick * 0.35
		_art_sprite.scale = _base_sprite_scale * sc
		_art_sprite.position = _base_sprite_pos + Vector3(0.0, bob, 0.0)
		# 空晶呈低饱和烟灰紫，满晶呈通透明亮青金，无需浮空文字一眼区分空/满！
		var base_mod: Color
		if not has_charge:
			base_mod = Color(0.46, 0.44, 0.56, 0.86)
		elif ratio >= 0.99:
			base_mod = Color(1.08, 1.15, 1.10, 1.0)
		else:
			base_mod = Color(0.84, 0.98, 0.96, 1.0)
		if _charge_flash > 0.01:
			base_mod = base_mod.lerp(Color(1.45, 1.48, 1.18, 1.0), _charge_flash * 0.72)
		_art_sprite.modulate = base_mod
	if _charge_label != null:
		# 插在机关槽里时由机关头顶统一显示电量，地上与带面上独立显示电量避免重叠
		if c.slotted_in >= 0 or held_mode:
			_charge_label.visible = false
		else:
			_charge_label.visible = true
			var ch_i := int(floor(c.charge + 0.001))
			_charge_label.text = "⚡%d" % ch_i if ch_i > 0 else "空"
			_charge_label.modulate = Color(0.45, 1.0, 0.92, 0.95) if ch_i > 0 else Color(0.62, 0.64, 0.72, 0.78)


func _set_energy(c: SimCrystal) -> void:
	var ratio := clampf(c.charge / maxf(c.capacity, 0.001), 0.0, 1.0)
	var charged := c.charge >= 1.0
	if _core != null:
		_core.visible = ratio > 0.02
		if _core.visible:
			_core.scale = Vector3.ONE * lerpf(0.32, 1.02, ratio)
			_core_mat.emission_energy_multiplier = 0.25 + ratio * 1.45
	if _shell_mat != null:
		_shell_mat.albedo_color = Color(_color.r, _color.g, _color.b, 0.45 if charged else 0.22)
		_shell_mat.emission_energy_multiplier = (0.14 + ratio * 0.45) if charged else 0.02
	for gm in _art_glow_mats:
		var m := gm as StandardMaterial3D
		m.albedo_color = Color(_color.r, _color.g, _color.b, 0.90) if charged else Color(0.20, 0.26, 0.32, 0.55)
		m.emission = _color.lightened(0.08)
		m.emission_energy_multiplier = (0.18 + ratio * 0.88) if charged else 0.03
	if _art_sprite != null:
		_art_sprite.modulate = Color(0.55, 1.0, 0.95, 1.0).lerp(Color.WHITE, 0.35 + ratio * 0.45) if charged else Color(0.32, 0.36, 0.44, 0.66)
