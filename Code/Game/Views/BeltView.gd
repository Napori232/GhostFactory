class_name BeltView
extends Node3D
## 传送带 / 垂直升降梯表现层：
##   - 优先接入 ArtRegistry 外部 3D 模型；
##   - 水平传送带：贴地轨道 + 按 speed 滚动的发光横条；
##   - 垂直升降梯（b.IsElevator()）：四柱立体导轨 + 向上滚动的发光托杠。

var id: int = -1
var _slats: Array = []
var _slat_mat: StandardMaterial3D
var _base_mat: StandardMaterial3D
var _speed: float = 1.0
var _offset: float = 0.0
var _count: int = 5
var _is_elevator: bool = false
var _layer_h: float = 1.65
var _art_anim: AnimationPlayer
var _art_glow_mats: Array = []
var _slat_y: float = 0.115


func Bind(sim: Sim, belt_id: int) -> void:
	id = belt_id
	_layer_h = sim.grid.layer_height
	var b: SimBelt = sim.belts.get(belt_id)
	if b != null:
		_build(b)
		position = Vector3(b.base.x, sim.grid.LayerY(b.layer), b.base.y)


func _build(b: SimBelt) -> void:
	var geo: Dictionary = b.def.get("geometry", {})
	var base_color := Color(String(geo.get("color", "#6d7f96")))
	var stripe_color := Color(String(geo.get("stripe", "#a8e6ff")))
	_speed = b.speed
	_is_elevator = b.IsElevator()

	var art := ArtRegistry.InstantiateVisual("belt", b.type_id, _layer_h if _is_elevator else 0.24)
	if bool(art.get("ok", false)):
		add_child(art["root"] as Node3D)
		_art_anim = art.get("anim") as AnimationPlayer
		_art_glow_mats = art.get("glow_mats", [])
		ArtRegistry.PlayAnim(_art_anim, "run")
		if not _is_elevator:
			_slat_mat = Palette.Glow(stripe_color, 0.25)
			_slat_y = 0.165
			_build_chevrons()
		return

	_base_mat = Palette.Solid(base_color.darkened(0.35), 0.35, 0.7)
	_slat_mat = Palette.Glow(stripe_color, 0.15)
	_slat_y = 0.115

	if _is_elevator:
		_build_elevator(base_color)
		return

	# 底槽：一个浅浅的凹面，读作「轨道」
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.96, 0.10, 0.96)
	base.mesh = box
	base.material_override = _base_mat
	base.position = Vector3(0, 0.05, 0)
	add_child(base)

	# 两侧挡边
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.06, 0.12, 0.96)
		rail.mesh = rail_mesh
		rail.material_override = Palette.Solid(base_color.darkened(0.1), 0.45, 0.5)
		rail.position = Vector3(0.45 * side, 0.12, 0)
		add_child(rail)

	_build_chevrons()


func _build_chevrons() -> void:
	# 滚动方向箭头（V 形人字标沿 +Z 推进，任意视角一眼辨认传送带流向）
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.32, 0.036, 0.07)
	for i in _count:
		var chevron := Node3D.new()
		for side in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			wing.mesh = wing_mesh
			wing.material_override = _slat_mat
			wing.position = Vector3(0.12 * side, 0.0, -0.06)
			wing.rotation.y = 0.64 * side
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chevron.add_child(wing)
		add_child(chevron)
		_slats.append(chevron)


func _build_elevator(base_color: Color) -> void:
	# 垂直升降井底盘
	var base := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.86, 0.10, 0.86)
	base.mesh = bmesh
	base.material_override = _base_mat
	base.position = Vector3(0, 0.05, 0)
	add_child(base)

	# 四根垂直导轨立柱（略收于龙门机架柱内侧，绝不打架）
	var rail_mat := Palette.Solid(base_color.lightened(0.08), 0.7, 0.35)
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.065, _layer_h - 0.04, 0.065)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			post.mesh = rmesh
			post.material_override = rail_mat
			post.position = Vector3(0.32 * sx, (_layer_h - 0.04) * 0.5, 0.32 * sz)
			add_child(post)

	# 顶部出料框
	var cap := MeshInstance3D.new()
	var cmesh := TorusMesh.new()
	cmesh.inner_radius = 0.28
	cmesh.outer_radius = 0.36
	cmesh.rings = 16
	cmesh.ring_segments = 6
	cap.mesh = cmesh
	cap.rotation.x = PI * 0.5
	cap.position = Vector3(0, _layer_h - 0.04, 0)
	cap.material_override = _slat_mat
	add_child(cap)

	# 向上循环滚动的发光升降托杠
	for i in _count:
		var rung := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.56, 0.045, 0.56)
		rung.mesh = sm
		rung.material_override = _slat_mat
		rung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

	_offset = fmod(_offset + dt * b.speed, 1.0)
	if _is_elevator:
		var span_y := maxf(0.4, _layer_h - 0.24)
		for i in _slats.size():
			var t := fmod(float(i) / float(_slats.size()) + _offset, 1.0)
			var slat: MeshInstance3D = _slats[i]
			slat.position = Vector3(0, 0.14 + span_y * t, 0)
	else:
		var span := 0.86
		for i in _slats.size():
			var t := fmod(float(i) / float(_slats.size()) + _offset, 1.0)
			var slat: Node3D = _slats[i]
			slat.position = Vector3(0, _slat_y, -span * 0.5 + span * t)

	var loaded := not b.items.is_empty()
	var pulse := 0.35 if _is_elevator else 0.28
	if loaded:
		pulse = 0.72 + 0.28 * sin(now * 6.0)
	if _slat_mat != null:
		_slat_mat.emission_energy_multiplier = pulse
	if _base_mat != null:
		_base_mat.emission_enabled = loaded
		if _slat_mat != null:
			_base_mat.emission = _slat_mat.albedo_color
		_base_mat.emission_energy_multiplier = pulse * 0.35
	for gm in _art_glow_mats:
		(gm as StandardMaterial3D).emission_energy_multiplier = 0.25 + pulse * 1.4
