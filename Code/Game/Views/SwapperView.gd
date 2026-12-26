class_name SwapperView
extends Node3D
## 搬运手 / 装卸臂的表现层。
## 装卸臂（source="belt"）明确标出「正前方来料（青色箭标）」与「背后回程（琥珀条）」，
## 解决「有朝向规则却看不出朝哪」的可读性问题。

var id: int = -1
var _arm: Node3D
var _arm_mat: StandardMaterial3D
var _claw_mat: StandardMaterial3D
var _is_belt: bool = false
var _art_anim: AnimationPlayer
var _art_glow_mats: Array = []
var _art_sprite: Sprite3D
var _status_label: Label3D
var _pivot: Node3D
var _base_sprite_scale: Vector3 = Vector3.ONE
var _base_sprite_pos: Vector3 = Vector3.ZERO
var _pop_t: float = 0.0
var _port_nodes: Array = []
var _block_ring: MeshInstance3D
var _block_mat: StandardMaterial3D


func Bind(sim: Sim, swapper_id: int) -> void:
	id = swapper_id
	var s: SimSwapper = sim.swappers.get(swapper_id)
	if s != null:
		_build(s)
		position = Vector3(s.base.x, sim.grid.LayerY(s.layer), s.base.y)


func _build(s: SimSwapper) -> void:
	var geo: Dictionary = s.def.get("geometry", {})
	var color := Color(String(geo.get("color", "#8fb7c9")))
	var claw_color := Color(String(geo.get("claw_color", "#5be0c0")))
	var base_arr: Array = geo.get("base", [0.66, 0.24, 0.66])
	var arm_len := float(geo.get("arm", 0.46))
	_is_belt = s.source == "belt"

	var art := ArtRegistry.InstantiateVisual("swapper", s.type_id, 1.05)
	if bool(art.get("ok", false)):
		add_child(art["root"] as Node3D)
		_pivot = art.get("pivot") as Node3D
		_art_sprite = art.get("sprite") as Sprite3D
		_pop_t = 0.0
		var sockets: Dictionary = art.get("sockets", {})
		_arm = sockets.get("ArmPivot", null if _art_sprite != null else _pivot) as Node3D
		_art_anim = art.get("anim") as AnimationPlayer
		_art_glow_mats = art.get("glow_mats", [])
		if _art_sprite != null:
			_base_sprite_scale = _art_sprite.scale
			_base_sprite_pos = _art_sprite.position
			if _pivot != null:
				_pivot.rotation.x = -1.45
		if _is_belt:
			_build_port_indicators(0.04, 0.68)
		_build_status_label()
		return

	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(float(base_arr[0]), float(base_arr[1]), float(base_arr[2]))
	base.mesh = base_mesh
	base.material_override = Palette.Solid(color.darkened(0.45), 0.6, 0.4)
	base.position = Vector3(0, float(base_arr[1]) * 0.5, 0)
	add_child(base)

	# 装卸臂：正前方（+Z）青色来料人字箭 + 背后（-Z）琥珀色回程吐料条，俯视远看也清晰分明
	if _is_belt:
		_build_port_indicators(float(base_arr[1]), float(base_arr[2]))

	var post := MeshInstance3D.new()
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.08
	post_mesh.bottom_radius = 0.12
	post_mesh.height = 0.72
	post_mesh.radial_segments = 12
	post.mesh = post_mesh
	post.material_override = Palette.Solid(color, 0.7, 0.35)
	post.position = Vector3(0, 0.36 + float(base_arr[1]) * 0.5, 0)
	add_child(post)

	_arm = Node3D.new()
	_arm.position = Vector3(0, 0.82 + float(base_arr[1]) * 0.5, 0)
	add_child(_arm)

	_arm_mat = Palette.Glow(color.lightened(0.1), 0.0)
	var beam := MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.08, 0.08, arm_len)
	beam.mesh = beam_mesh
	beam.material_override = _arm_mat
	beam.position = Vector3(0, 0, arm_len * 0.5)
	_arm.add_child(beam)

	_claw_mat = Palette.Glow(claw_color, 0.45)
	var claw := MeshInstance3D.new()
	var claw_mesh := SphereMesh.new()
	claw_mesh.radius = 0.105
	claw_mesh.height = 0.21
	claw_mesh.radial_segments = 10
	claw_mesh.rings = 5
	claw.mesh = claw_mesh
	claw.material_override = _claw_mat
	claw.position = Vector3(0, 0, arm_len)
	_arm.add_child(claw)
	_build_status_label()


func _build_status_label() -> void:
	# 用底座极克制的暖琥珀脉动细环提示装卸臂阻塞，不再堆砌系统浮字。
	_status_label = null
	_block_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.42
	torus.rings = 24
	torus.ring_segments = 6
	_block_ring.mesh = torus
	_block_ring.rotation.x = PI * 0.5
	_block_ring.position = Vector3(0.0, 0.055, 0.0)
	_block_mat = Palette.Additive(Palette.WARN, 0.0)
	_block_ring.material_override = _block_mat
	_block_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_block_ring.visible = false
	add_child(_block_ring)


func _build_port_indicators(bh: float, depth: float) -> void:
	_port_nodes.clear()
	var intake_mat := Palette.Glow(Palette.ACCENT, 1.85)
	var wm := BoxMesh.new()
	wm.size = Vector3(0.28, 0.045, 0.075)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		w.mesh = wm
		w.material_override = intake_mat
		w.position = Vector3(0.10 * side, bh + 0.03, depth * 0.48)
		w.rotation.y = 0.66 * side
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
		_port_nodes.append(w)

	var out_bar := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(0.46, 0.045, 0.11)
	out_bar.mesh = om
	out_bar.material_override = Palette.Glow(Palette.WARN, 1.55)
	out_bar.position = Vector3(0, bh + 0.03, -depth * 0.48)
	out_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out_bar)
	_port_nodes.append(out_bar)


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


func Sync(sim: Sim, now: float, dt: float) -> void:
	var s: SimSwapper = sim.swappers.get(id)
	if s == null:
		visible = false
		return
	visible = true
	position = Vector3(s.base.x, sim.grid.LayerY(s.layer), s.base.y)
	if _is_belt:
		var dir := s.FacingDir()
		rotation.y = atan2(dir.x, dir.y)
		# 装卸臂沿正前(+Z)↔背后(-Z)往复摆动，工作瞬间快速甩向来料侧
		var swing := sin(now * 2.2) * 0.55
		if s.work_pulse > 0.0:
			swing = lerpf(PI, 0.0, clampf(s.work_pulse / 0.5, 0.0, 1.0))
		if _arm != null:
			_arm.rotation.y = swing
	else:
		rotation.y = 0.0
		if _arm != null:
			_arm.rotation.y = now * 1.15

	var glow := 0.0
	if s.work_pulse > 0.0:
		glow = clampf(s.work_pulse / 0.5, 0.0, 1.0)
	if _arm_mat != null:
		_arm_mat.emission_energy_multiplier = glow * 1.7
	if _claw_mat != null:
		_claw_mat.emission_energy_multiplier = 0.45 + glow * 2.5
	if _arm != null:
		_arm.scale = Vector3.ONE * (1.0 + glow * 0.10)
	for gm in _art_glow_mats:
		(gm as StandardMaterial3D).emission_energy_multiplier = 0.3 + glow * 2.0
	for pn in _port_nodes:
		if is_instance_valid(pn):
			(pn as Node3D).visible = not sim.direct_belt_loop
	if _art_sprite != null:
		_pop_t = minf(1.0, _pop_t + dt / 0.28)
		if _pivot != null:
			_pivot.rotation.x = lerpf(-1.45, 0.0, _ease_out_back(_pop_t)) if _pop_t < 1.0 else 0.0
		# 机械臂 2.5D 立绘自动镜像朝向最近服务的机关（arm.png 抓爪原始朝屏幕左侧）
		var vp := get_viewport()
		var cam := vp.get_camera_3d() if vp != null else null
		var cam_right := Vector2(1.0, 0.0)
		if cam != null:
			var cr := cam.global_transform.basis.x
			var cr2 := Vector2(cr.x, cr.z)
			if cr2.length_squared() > 0.0001:
				cam_right = cr2.normalized()
		var aim := s.FacingDir()
		var best_d := INF
		for mid in sim.mechanisms:
			var mm: SimMechanism = sim.mechanisms[mid]
			if absi(mm.layer - s.layer) <= 1:
				var d := mm.base.distance_to(s.base)
				if d <= s.service_radius + 0.1 and d < best_d and d > 0.05:
					best_d = d
					aim = (mm.base - s.base).normalized()
		var sdot := cam_right.dot(aim)
		if absf(sdot) > 0.08:
			_art_sprite.flip_h = sdot > 0.0
		var work_rock := sin(now * 22.0) * 0.14 * glow + sin(now * 2.6 + float(id)) * 0.025
		_art_sprite.rotation.z = work_rock
		_art_sprite.scale = _base_sprite_scale * Vector3(1.0 - glow * 0.05, 1.0 + glow * 0.12, 1.0)
		_art_sprite.position = _base_sprite_pos + Vector3(0.0, glow * 0.08, 0.0)
	if _block_ring != null and _block_mat != null:
		var blocked := s.last_status == "no_return_belt" or s.last_status == "no_intake_crystal"
		_block_ring.visible = blocked
		if blocked:
			var col_b := Palette.WARN if s.last_status == "no_return_belt" else Palette.CRYSTAL
			var blink_b := 0.16 + 0.18 * (0.5 + 0.5 * sin(now * 5.0))
			_block_mat.albedo_color = Color(col_b.r, col_b.g, col_b.b, blink_b)
	if _art_anim != null:
		ArtRegistry.PlayAnim(_art_anim, "work" if s.work_pulse > 0.0 else "idle")
