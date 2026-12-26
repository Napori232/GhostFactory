class_name BeltView
extends Node3D
## 蒸汽哥特传送带 / 垂直升降梯表现层（全面重做）：
##   - 水平传送带：铆接暗铁导槽 + 做旧黄铜压边 + 4 枚实时旋转黄铜滚轴齿轮 + 中央幽青魂纹流道 + 4 块锻铁镶铜流向履板；
##   - 闭环高亮：当该传送带接通闭合环路时，中央魂纹流道与履板镶钻自动点亮流淌的金青辉光，一眼看清永动闭环！
##   - 垂直升降梯：四柱锻铁框架 + 黄铜箍环 + 镂空升降托架与中央幽青引晶珠。

var id: int = -1
var _slats: Array = []
var _rollers: Array = []
var _slat_mat: StandardMaterial3D
var _tip_mat: StandardMaterial3D
var _conduit_mat: StandardMaterial3D
var _brass_mat: StandardMaterial3D
var _base_mat: StandardMaterial3D
var _speed: float = 1.0
var _offset: float = 0.0
var _count: int = 4
var _is_elevator: bool = false
var _layer_h: float = 1.65
var _art_anim: AnimationPlayer
var _art_glow_mats: Array = []
var _slat_y: float = 0.112
var _pop_t: float = 0.0
var _loop_flash: float = 0.0
var _in_loop: bool = false
var _loop_check_cd: float = 0.0


func Bind(sim: Sim, belt_id: int) -> void:
	id = belt_id
	_layer_h = sim.grid.layer_height
	var b: SimBelt = sim.belts.get(belt_id)
	if b != null:
		_build(b)
		position = Vector3(b.base.x, sim.grid.LayerY(b.layer), b.base.y)
		var dir := b.PushDir()
		rotation.y = atan2(dir.x, dir.y)
		_in_loop = not sim.BeltLoopIds(id).is_empty()


## 闭环接通瞬间触发金青谐振流光脉冲（纯表现正反馈）。
func FlashLoopGlow(strength: float = 1.0) -> void:
	_loop_flash = maxf(_loop_flash, strength)
	_in_loop = true


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


func _build(b: SimBelt) -> void:
	var base_color := Color(0.115, 0.125, 0.165)
	var brass_color := Color(0.76, 0.58, 0.28)
	_speed = b.speed
	_is_elevator = b.IsElevator()
	_count = 5 if _is_elevator else 4
	_pop_t = 0.0

	if _is_elevator or b.type_id != "belt":
		var art := ArtRegistry.InstantiateVisual("belt", b.type_id, _layer_h if _is_elevator else 0.24)
		if bool(art.get("ok", false)):
			add_child(art["root"] as Node3D)
			_art_anim = art.get("anim") as AnimationPlayer
			_art_glow_mats = art.get("glow_mats", [])
			ArtRegistry.PlayAnim(_art_anim, "run")
			if not _is_elevator:
				_slat_mat = Palette.Solid(Color(0.20, 0.22, 0.28), 0.72, 0.36)
				_tip_mat = Palette.Glow(Color(0.32, 0.90, 0.82), 0.36)
				_slat_y = 0.165
				_build_steampunk_slats()
			return

	_base_mat = Palette.Solid(base_color, 0.76, 0.38)
	_brass_mat = Palette.Solid(brass_color, 0.86, 0.26)
	_slat_mat = Palette.Solid(Color(0.18, 0.20, 0.26), 0.72, 0.38)
	_tip_mat = Palette.Glow(Color(0.86, 0.68, 0.34), 0.28)
	_slat_y = 0.106

	if _is_elevator:
		_build_elevator(base_color)
		return

	# 1. 贴地无缝暗铁轨道基座（0.98 长度前后无缝咬合）
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.86, 0.084, 0.98)
	base.mesh = box
	base.material_override = _base_mat
	base.position = Vector3(0, 0.042, 0)
	add_child(base)

	# 2. 中央内嵌魂能导槽（未闭环呈沉稳暗铁，接通闭环即亮流动金青辉光，一眼识别闭环！）
	var conduit := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.16, 0.016, 0.96)
	conduit.mesh = cm
	_conduit_mat = Palette.Glow(Color(0.26, 0.88, 0.80), 0.10)
	conduit.material_override = _conduit_mat
	conduit.position = Vector3(0, 0.088, 0)
	conduit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(conduit)

	# 2.5 四角做旧黄铜铆钉角座（让 2×2 闭环转角自然铆合如蒸汽工业铸件）
	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.048
	rivet_mesh.bottom_radius = 0.056
	rivet_mesh.height = 0.036
	rivet_mesh.radial_segments = 8
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var rivet := MeshInstance3D.new()
			rivet.mesh = rivet_mesh
			rivet.material_override = _brass_mat
			rivet.position = Vector3(0.415 * sx, 0.178, 0.425 * sz)
			rivet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(rivet)

	# 3. 两侧铆接暗铁护栏 + 顶部做旧黄铜压条 + 4 枚实时旋转黄铜滚轴齿轮
	var rail_mat := Palette.Solid(base_color.lightened(0.06), 0.80, 0.32)
	var roller_mesh := CylinderMesh.new()
	roller_mesh.top_radius = 0.068
	roller_mesh.bottom_radius = 0.068
	roller_mesh.height = 0.055
	roller_mesh.radial_segments = 8
	var hub_mesh := BoxMesh.new()
	hub_mesh.size = Vector3(0.062, 0.085, 0.024)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.072, 0.125, 0.98)
		rail.mesh = rail_mesh
		rail.material_override = rail_mat
		rail.position = Vector3(0.415 * side, 0.095, 0)
		add_child(rail)

		var trim := MeshInstance3D.new()
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(0.088, 0.024, 0.98)
		trim.mesh = trim_mesh
		trim.material_override = _brass_mat
		trim.position = Vector3(0.415 * side, 0.165, 0)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trim)

		for rz in [-0.28, 0.28]:
			var roller := Node3D.new()
			roller.position = Vector3(0.468 * side, 0.085, rz)
			var wheel := MeshInstance3D.new()
			wheel.mesh = roller_mesh
			wheel.rotation.z = PI * 0.5
			wheel.material_override = _brass_mat
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			roller.add_child(wheel)
			var spoke := MeshInstance3D.new()
			spoke.mesh = hub_mesh
			spoke.material_override = rail_mat
			spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			roller.add_child(spoke)
			add_child(roller)
			_rollers.append(roller)

	_build_steampunk_slats()


func _build_steampunk_slats() -> void:
	# 4 块锻铁履带板 + 精巧镶铜箭头（与哥特蒸汽画风 100% 统一，清晰可读流向且告别刺眼机场霓虹大箭头）
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.66, 0.020, 0.15)
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.15, 0.018, 0.038)
	var gem_mesh := BoxMesh.new()
	gem_mesh.size = Vector3(0.065, 0.022, 0.065)
	for i in _count:
		var slat := Node3D.new()
		var plate := MeshInstance3D.new()
		plate.mesh = plate_mesh
		plate.material_override = _slat_mat
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slat.add_child(plate)

		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			wing.mesh = wing_mesh
			wing.material_override = _brass_mat if _brass_mat != null else _tip_mat
			wing.position = Vector3(0.062 * side, 0.012, -0.012)
			wing.rotation.y = 0.64 * side
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			slat.add_child(wing)

		var gem := MeshInstance3D.new()
		gem.mesh = gem_mesh
		gem.material_override = _tip_mat
		gem.position = Vector3(0.0, 0.014, 0.032)
		gem.rotation.y = PI * 0.25
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slat.add_child(gem)

		add_child(slat)
		_slats.append(slat)


func _build_elevator(base_color: Color) -> void:
	# 垂直升降井底盘
	var base := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.86, 0.10, 0.86)
	base.mesh = bmesh
	base.material_override = _base_mat
	base.position = Vector3(0, 0.05, 0)
	add_child(base)

	# 四根垂直锻铁导轨立柱 + 做旧黄铜箍环（沉稳暗铁框架，不再做刺眼发光塑料块）
	var rail_mat := Palette.Solid(base_color.lightened(0.05), 0.78, 0.36)
	var brass_mat := Palette.Solid(Color(0.68, 0.52, 0.26), 0.84, 0.30)
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.075, _layer_h - 0.04, 0.075)
	var collar_mesh := BoxMesh.new()
	collar_mesh.size = Vector3(0.11, 0.06, 0.11)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			post.mesh = rmesh
			post.material_override = rail_mat
			post.position = Vector3(0.32 * sx, (_layer_h - 0.04) * 0.5, 0.32 * sz)
			add_child(post)

			for cy in [0.14, _layer_h * 0.5, _layer_h - 0.12]:
				var collar := MeshInstance3D.new()
				collar.mesh = collar_mesh
				collar.material_override = brass_mat
				collar.position = Vector3(0.32 * sx, cy, 0.32 * sz)
				collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(collar)

	# 顶部锻铁黄铜出料框（TorusMesh 默认水平位于 XZ 平面）
	var cap := MeshInstance3D.new()
	var cmesh := TorusMesh.new()
	cmesh.inner_radius = 0.28
	cmesh.outer_radius = 0.35
	cmesh.rings = 16
	cmesh.ring_segments = 6
	cap.mesh = cmesh
	cap.position = Vector3(0, _layer_h - 0.04, 0)
	cap.material_override = brass_mat
	add_child(cap)

	# 向上循环滚动的锻铁升降托架 + 中央幽青微光引晶珠（克制通透，不遮挡视野）
	var bead_mat := Palette.Glow(Color(0.26, 0.86, 0.78), 0.45)
	_tip_mat = bead_mat
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.54, 0.028, 0.09)
	var bead_mesh := BoxMesh.new()
	bead_mesh.size = Vector3(0.14, 0.036, 0.14)
	for i in _count:
		var rung := Node3D.new()
		var bar := MeshInstance3D.new()
		bar.mesh = bar_mesh
		bar.material_override = rail_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rung.add_child(bar)
		var bead := MeshInstance3D.new()
		bead.mesh = bead_mesh
		bead.material_override = bead_mat
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rung.add_child(bead)
		add_child(rung)
		_slats.append(rung)


func Sync(sim: Sim, now: float, dt: float) -> void:
	var b: SimBelt = sim.belts.get(id)
	if b == null:
		visible = false
		return
	visible = true
	position = Vector3(b.base.x, sim.grid.LayerY(b.layer), b.base.y)
	var dir := b.PushDir()
	rotation.y = atan2(dir.x, dir.y)

	# 放置弹跳手感
	if _pop_t < 1.0:
		_pop_t = minf(1.0, _pop_t + dt / 0.18)
		var sc := lerpf(0.72, 1.0, _ease_out_back(_pop_t))
		scale = Vector3(sc, lerpf(0.35, 1.0, _pop_t), sc)
	else:
		scale = Vector3.ONE

	# 周期检查闭环状态（低频缓存，每 0.25s 更新一次）
	if not _is_elevator:
		_loop_check_cd -= dt
		if _loop_check_cd <= 0.0:
			_loop_check_cd = 0.25
			_in_loop = not sim.BeltLoopIds(id).is_empty()
	if _loop_flash > 0.0:
		_loop_flash = maxf(0.0, _loop_flash - dt * 1.45)

	var raw_mult: Variant = sim.get("upg_belt_speed_mult")
	var speed_mult := float(raw_mult) if raw_mult != null else 1.0
	var eff_speed := b.speed * speed_mult
	_offset = fmod(_offset + dt * eff_speed, 1.0)
	if _is_elevator:
		var span_y := maxf(0.4, _layer_h - 0.24)
		for i in _slats.size():
			var t := fmod(float(i) / float(_slats.size()) + _offset, 1.0)
			var slat: Node3D = _slats[i]
			slat.position = Vector3(0, 0.14 + span_y * t, 0)
	else:
		var span := 0.88
		for i in _slats.size():
			var t := fmod(float(i) / float(_slats.size()) + _offset, 1.0)
			var slat: Node3D = _slats[i]
			slat.position = Vector3(0, _slat_y, -span * 0.5 + span * t)
		var wheel_spin := dt * eff_speed * 5.2
		for r in _rollers:
			(r as Node3D).rotation.x += wheel_spin

	var loaded := not b.items.is_empty()
	if _conduit_mat != null:
		if _in_loop or _loop_flash > 0.0:
			var wave := 0.5 + 0.5 * sin(now * 4.2 + float(b.cell.x + b.cell.y) * 0.85)
			var col := Color(0.28, 0.90, 0.82).lerp(Color(0.98, 0.82, 0.40), clampf(_loop_flash * 0.85 + wave * 0.22, 0.0, 1.0))
			_conduit_mat.albedo_color = col
			_conduit_mat.emission = col
			_conduit_mat.emission_energy_multiplier = 0.42 + wave * 0.26 + (0.25 if loaded else 0.0) + _loop_flash * 1.15
		else:
			_conduit_mat.albedo_color = Color(0.20, 0.22, 0.28)
			_conduit_mat.emission = Color(0.28, 0.62, 0.62)
			_conduit_mat.emission_energy_multiplier = 0.24 if loaded else 0.06
	if _tip_mat != null:
		if _is_elevator:
			_tip_mat.emission_energy_multiplier = 0.72 if loaded else 0.36
		elif _in_loop or _loop_flash > 0.0:
			var tcol := Color(0.36, 0.96, 0.88).lerp(Color(1.0, 0.88, 0.44), clampf(_loop_flash, 0.0, 1.0))
			_tip_mat.albedo_color = tcol
			_tip_mat.emission = tcol
			_tip_mat.emission_energy_multiplier = 0.52 + (0.30 if loaded else 0.0) + _loop_flash * 1.05
		else:
			_tip_mat.albedo_color = Color(0.84, 0.66, 0.34)
			_tip_mat.emission = Color(0.84, 0.66, 0.34)
			_tip_mat.emission_energy_multiplier = 0.45 if loaded else 0.18
	for gm in _art_glow_mats:
		(gm as StandardMaterial3D).emission_energy_multiplier = (0.75 if _in_loop else 0.35) + _loop_flash * 0.9
	if _art_anim != null:
		_art_anim.speed_scale = clampf(eff_speed, 0.4, 3.0)
