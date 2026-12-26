class_name MechanismView
extends Node3D
## 鬼能机关表现层：顶足 / 长撬 / 节拍 / 共鸣腔 / 传声筒各有清晰剪影，
## 并带缺电/空槽脉动提醒环，玩家一眼就能看出哪台机关快断电。

var id: int = -1
var _rod: MeshInstance3D
var _head: MeshInstance3D
var _lift_rod: MeshInstance3D
var _lift_head: MeshInstance3D
var _lift_beam_mat: StandardMaterial3D
var _lift_len: float = 0.34
var _layer_h: float = 1.65
var _slot: MeshInstance3D
var _slot_mat: StandardMaterial3D
var _base_mat: StandardMaterial3D
var _rod_len: float = 0.22
var _reach: float = 0.62
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _warn_ring: MeshInstance3D
var _warn_mat: StandardMaterial3D
var _charge_pips: Array = []  # 4 颗实体魂能晶格（纯视觉指示电量，零浮字）
var _pip_root: Node3D
var _effect: String = "push"
var _art_anim: AnimationPlayer
var _art_glow_mats: Array = []
var _art_sprite: Sprite3D
var _pivot: Node3D
var _base_sprite_scale: Vector3 = Vector3.ONE
var _base_sprite_pos: Vector3 = Vector3.ZERO
var _pop_t: float = 0.0


func Bind(sim: Sim, mech_id: int) -> void:
	id = mech_id
	_layer_h = sim.grid.layer_height
	var m: SimMechanism = sim.mechanisms.get(mech_id)
	if m != null:
		_build(m)
		position = Vector3(m.base.x, sim.grid.LayerY(m.layer), m.base.y)


func _build(m: SimMechanism) -> void:
	var geo: Dictionary = m.def.get("geometry", {})
	var base_color := Color(String(geo.get("color", "#c9a06a")))
	var slot_color := Color(String(geo.get("slot_color", "#5be0c0")))
	var base_arr: Array = geo.get("base", [0.78, 0.32, 0.78])
	_reach = m.reach
	_effect = m.effect

	var art := ArtRegistry.InstantiateVisual("mechanism", m.type_id, 0.72)
	if bool(art.get("ok", false)):
		add_child(art["root"] as Node3D)
		_pivot = art.get("pivot") as Node3D
		_art_anim = art.get("anim") as AnimationPlayer
		_art_glow_mats = art.get("glow_mats", [])
		_art_sprite = art.get("sprite") as Sprite3D
		_pop_t = 0.0
		if _art_sprite != null:
			_base_sprite_scale = _art_sprite.scale
			_base_sprite_pos = _art_sprite.position
			if _pivot != null:
				_pivot.rotation.x = -1.45
			_build_floor_arrow(slot_color)
			# 垂直顶升机保留穿架液压柱；水平推/撬机由 2.5D 立绘镜像朝向 + 整体冲刺推击表达，绝不出现背向穿模棍！
			if m.IsVerticalLift():
				_build_lift_parts(base_color, slot_color, 0.22)
		_build_warn_ring(float(base_arr[1]) + 0.06)
		_build_slot(float(base_arr[1]), slot_color)
		_build_charge_pips(slot_color)
		return

	_base_mat = Palette.Solid(base_color.darkened(0.35), 0.7, 0.35)
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(float(base_arr[0]), float(base_arr[1]), float(base_arr[2]))
	base.mesh = base_mesh
	base.material_override = _base_mat
	base.position = Vector3(0, float(base_arr[1]) * 0.5, 0)
	add_child(base)

	var collar := MeshInstance3D.new()
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.16
	collar_mesh.bottom_radius = 0.2
	collar_mesh.height = 0.16
	collar_mesh.radial_segments = 16
	collar.mesh = collar_mesh
	collar.material_override = Palette.Solid(base_color, 0.8, 0.3)
	collar.position = Vector3(0, float(base_arr[1]) + 0.06, 0)
	add_child(collar)

	_build_warn_ring(float(base_arr[1]) + 0.04)

	if m.IsVerticalLift():
		_build_lift_parts(base_color, slot_color, float(base_arr[1]))
		_build_slot(float(base_arr[1]), slot_color)
		_build_charge_pips(slot_color)
		return

	if m.ModifiesGhosts():
		_build_modifier_parts(m, base_color, slot_color, float(base_arr[1]))
		_build_slot(float(base_arr[1]), slot_color)
		_build_charge_pips(slot_color)
		return

	# 顶杆沿本地 +Z（长撬更粗且带横梁，一眼分辨单点顶足 vs 整段长撬）
	var is_crank := m.effect == "crank"
	_rod = MeshInstance3D.new()
	var rod_mesh := BoxMesh.new()
	rod_mesh.size = Vector3(0.16 if is_crank else 0.12, 0.12, 1.0)
	_rod.mesh = rod_mesh
	_rod.material_override = Palette.Solid(base_color.lightened(0.20 if is_crank else 0.15), 0.85, 0.25)
	_rod.position = Vector3(0, float(base_arr[1]) * 0.8, 0.22 * 0.5)
	_rod.scale = Vector3(1, 1, 0.22)
	add_child(_rod)

	var housing := MeshInstance3D.new()
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(0.28 if is_crank else 0.26, 0.24, 0.36)
	housing.mesh = housing_mesh
	housing.material_override = Palette.Solid(base_color.darkened(0.2), 0.75, 0.3)
	housing.position = Vector3(0, float(base_arr[1]) * 0.8 + 0.04, 0.16)
	add_child(housing)

	_head = MeshInstance3D.new()
	if is_crank:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.46, 0.12, 0.14)
		_head.mesh = bar
	else:
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.105
		head_mesh.height = 0.21
		head_mesh.radial_segments = 12
		head_mesh.rings = 6
		_head.mesh = head_mesh
	_head.material_override = Palette.Solid(base_color.lightened(0.32), 0.9, 0.2)
	_head.position = Vector3(0, float(base_arr[1]) * 0.8, 0.22)
	add_child(_head)

	# 底座前端发光推向指示箭头（即使未插电也一眼看出发力朝向）
	var dir_mat := Palette.Glow(slot_color, 0.95)
	var dm := BoxMesh.new()
	dm.size = Vector3(0.20, 0.03, 0.055)
	for side in [-1.0, 1.0]:
		var dw := MeshInstance3D.new()
		dw.mesh = dm
		dw.material_override = dir_mat
		dw.position = Vector3(0.07 * side, float(base_arr[1]) + 0.02, float(base_arr[2]) * 0.42)
		dw.rotation.y = 0.66 * side
		add_child(dw)

	_build_slot(float(base_arr[1]), slot_color)
	_build_charge_pips(slot_color)


func _build_actuator_rod(m: SimMechanism, base_color: Color, y_pos: float) -> void:
	var is_crank := m.effect == "crank"
	_rod = MeshInstance3D.new()
	var rod_mesh := BoxMesh.new()
	rod_mesh.size = Vector3(0.14 if is_crank else 0.10, 0.10, 1.0)
	_rod.mesh = rod_mesh
	_rod.material_override = Palette.Glow(base_color.lightened(0.24), 0.35)
	_rod.position = Vector3(0, y_pos, 0.11)
	_rod.scale = Vector3(1, 1, 0.22)
	_rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rod)

	_head = MeshInstance3D.new()
	if is_crank:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.44, 0.11, 0.12)
		_head.mesh = bar
	else:
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.095
		head_mesh.height = 0.19
		head_mesh.radial_segments = 10
		head_mesh.rings = 5
		_head.mesh = head_mesh
	_head.material_override = Palette.Glow(Palette.SPIRIT, 0.75)
	_head.position = Vector3(0, y_pos, 0.22)
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_head)


func _build_charge_pips(slot_color: Color) -> void:
	# 紧贴底座前缘的 4 颗精巧实体魂能晶格（一眼读出剩余电量，绝不用丑陋系统字浮空挡画！）
	_charge_pips.clear()
	_pip_root = Node3D.new()
	_pip_root.position = Vector3(0.0, 0.068, -0.34)
	add_child(_pip_root)
	var tray := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.56, 0.032, 0.11)
	tray.mesh = tm
	tray.material_override = Palette.Solid(Color(0.10, 0.085, 0.13), 0.72, 0.40)
	tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pip_root.add_child(tray)
	var pm := BoxMesh.new()
	pm.size = Vector3(0.095, 0.048, 0.068)
	for i in 4:
		var pip := MeshInstance3D.new()
		pip.mesh = pm
		var mat := Palette.Glow(slot_color, 0.0)
		pip.material_override = mat
		pip.position = Vector3(-0.18 + float(i) * 0.12, 0.022, 0.0)
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pip_root.add_child(pip)
		_charge_pips.append(mat)


## 顶升机关（effect="lift"）：垂直向上伸出液压顶柱与发光托盘，穿透龙门机架顶起上一层的鬼。
func _build_lift_parts(base_color: Color, slot_color: Color, bh: float) -> void:
	# 外套筒
	var sleeve := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.14
	sm.bottom_radius = 0.18
	sm.height = 0.32
	sm.radial_segments = 16
	sleeve.mesh = sm
	sleeve.material_override = Palette.Solid(base_color.darkened(0.18), 0.75, 0.32)
	sleeve.position = Vector3(0, bh + 0.16, 0)
	add_child(sleeve)

	# 伸缩垂直活塞杆
	_lift_rod = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.075
	rm.bottom_radius = 0.085
	rm.height = 1.0
	rm.radial_segments = 14
	_lift_rod.mesh = rm
	_lift_rod.material_override = Palette.Solid(base_color.lightened(0.24), 0.88, 0.22)
	_lift_rod.position = Vector3(0, bh + 0.18, 0)
	_lift_rod.scale = Vector3(1.0, 0.34, 1.0)
	add_child(_lift_rod)

	# 顶部做旧黄铜托举压盘 + 细青光边环（拒绝过曝惨白大白饼！）
	_lift_head = MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.22
	hm.bottom_radius = 0.15
	hm.height = 0.09
	hm.radial_segments = 16
	_lift_head.mesh = hm
	_lift_head.material_override = Palette.Solid(Color(0.56, 0.44, 0.24), 0.82, 0.30)
	_lift_head.position = Vector3(0, bh + 0.36, 0)
	add_child(_lift_head)

	var lift_rim := MeshInstance3D.new()
	var lrm := TorusMesh.new()
	lrm.inner_radius = 0.18
	lrm.outer_radius = 0.23
	lrm.rings = 18
	lrm.ring_segments = 6
	lift_rim.mesh = lrm
	lift_rim.position.y = 0.02
	_lift_beam_mat = Palette.Glow(slot_color, 0.20)
	lift_rim.material_override = _lift_beam_mat
	lift_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lift_head.add_child(lift_rim)


func _build_modifier_parts(m: SimMechanism, base_color: Color, slot_color: Color, bh: float) -> void:
	match m.effect:
		"tune":
			# 节拍机关：双音叉立柱 + 顶部节拍环
			for side in [-1.0, 1.0]:
				var prong := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = Vector3(0.08, 0.56, 0.08)
				prong.mesh = box
				prong.material_override = Palette.Solid(base_color.lightened(0.18), 0.85, 0.25)
				prong.position = Vector3(0.22 * side, bh + 0.28, 0)
				add_child(prong)
		"amp":
			# 共鸣腔：双环共鸣罩
			var drum := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.30
			cyl.bottom_radius = 0.24
			cyl.height = 0.24
			cyl.radial_segments = 16
			drum.mesh = cyl
			drum.material_override = Palette.Solid(base_color, 0.6, 0.32)
			drum.position = Vector3(0, bh + 0.12, 0)
			add_child(drum)
		"reach":
			# 传声筒：向上张开的号角
			var horn := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.34
			cone.bottom_radius = 0.14
			cone.height = 0.34
			cone.radial_segments = 18
			horn.mesh = cone
			horn.material_override = Palette.Solid(base_color.lightened(0.1), 0.75, 0.3)
			horn.position = Vector3(0, bh + 0.18, 0)
			add_child(horn)

	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.33
	torus.rings = 28
	torus.ring_segments = 8
	_ring.mesh = torus
	_ring.rotation.x = PI * 0.5
	_ring.position = Vector3(0, bh + 0.36, 0)
	_ring_mat = Palette.Glow(slot_color, 0.0)
	_ring.material_override = _ring_mat
	add_child(_ring)


func _build_warn_ring(y: float) -> void:
	_warn_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.43
	torus.rings = 24
	torus.ring_segments = 6
	_warn_ring.mesh = torus
	_warn_ring.rotation.x = PI * 0.5
	_warn_ring.position = Vector3(0, y, 0)
	_warn_mat = Palette.Additive(Palette.WARN, 0.0)
	_warn_ring.material_override = _warn_mat
	_warn_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warn_ring.visible = false
	add_child(_warn_ring)


func _build_slot(base_height: float, slot_color: Color) -> void:
	_slot = MeshInstance3D.new()
	var slot_mesh := SphereMesh.new()
	slot_mesh.radius = 0.11
	slot_mesh.height = 0.22
	slot_mesh.radial_segments = 6
	slot_mesh.rings = 3
	_slot.mesh = slot_mesh
	_slot_mat = Palette.Glow(slot_color, 0.0)
	_slot.material_override = _slot_mat
	_slot.position = Vector3(0, base_height + 0.26, 0)
	_slot.visible = false
	add_child(_slot)


func _build_floor_arrow(slot_color: Color) -> void:
	var brass_mat := Palette.Solid(Color(0.831, 0.635, 0.329), 0.85, 0.28)
	var glow_mat := Palette.Glow(slot_color, 1.35)
	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.08, 0.025, 0.30)
	shaft.mesh = sm
	shaft.material_override = brass_mat
	shaft.position = Vector3(0.0, 0.032, 0.34)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	var dm := BoxMesh.new()
	dm.size = Vector3(0.22, 0.03, 0.06)
	for side in [-1.0, 1.0]:
		var dw := MeshInstance3D.new()
		dw.mesh = dm
		dw.material_override = glow_mat
		dw.position = Vector3(0.075 * side, 0.038, 0.45)
		dw.rotation.y = 0.68 * side
		dw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dw)


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var x := t - 1.0
	return 1.0 + c3 * x * x * x + c1 * x * x


func Sync(sim: Sim, now: float, dt: float) -> void:
	var m: SimMechanism = sim.mechanisms.get(id)
	if m == null:
		visible = false
		return
	visible = true
	position = Vector3(m.base.x, sim.grid.LayerY(m.layer), m.base.y)
	var dir := m.PushDir()
	rotation.y = atan2(dir.x, dir.y)

	var beat_phase := fposmod(now * TAU / maxf(0.35, m.push_period), TAU)
	var thrust_kick := pow(maxf(0.0, sin(beat_phase)), 3.0) if m.pushing else 0.0
	var target_len := (m.reach * (0.76 + 0.28 * thrust_kick)) if m.pushing else 0.22
	if _rod != null:
		_rod_len = lerpf(_rod_len, target_len, clampf(dt * 18.0, 0.0, 1.0))
		_rod.scale = Vector3(1, 1, _rod_len)
		_rod.position.z = _rod_len * 0.5
		_head.position.z = _rod_len
	if _lift_rod != null:
		var target_y := ((_layer_h - 0.18) * (0.82 + 0.20 * thrust_kick)) if m.pushing else 0.34
		_lift_len = lerpf(_lift_len, target_y, clampf(dt * 16.0, 0.0, 1.0))
		_lift_rod.scale = Vector3(1.0, maxf(0.15, _lift_len), 1.0)
		_lift_rod.position.y = 0.24 + _lift_len * 0.5
		if _lift_head != null:
			_lift_head.position.y = 0.24 + _lift_len + 0.04
		if _lift_beam_mat != null:
			_lift_beam_mat.emission_energy_multiplier = (0.48 + 0.18 * sin(now * 8.0)) if m.pushing else 0.08
	if _ring != null:
		_ring.visible = true
		var s := 1.0 if not m.pushing else (1.0 + 0.11 * sin(now * 4.5))
		_ring.scale = Vector3.ONE * s
		_ring_mat.emission_energy_multiplier = 0.05 if not m.pushing else (0.85 + 0.55 * sin(now * 4.5))

	var charge := 0.0
	var cap := 4.0
	var has_crystal := false
	if m.crystal_id >= 0 and sim.crystals.has(m.crystal_id):
		var c: SimCrystal = sim.crystals[m.crystal_id]
		has_crystal = true
		charge = c.charge
		cap = maxf(1.0, c.capacity)
		_slot.visible = true
		var ratio := clampf(c.charge / cap, 0.0, 1.0)
		_slot_mat.emission_energy_multiplier = 0.22 + ratio * 2.2
		_slot.scale = Vector3.ONE * (0.82 + 0.18 * ratio)
	else:
		_slot.visible = false

	# 底座 4 颗物理魂能晶格（纯视觉指示：亮青=满电格、琥珀闪烁=快空、暗红闪烁=缺电）
	if not _charge_pips.is_empty():
		var lit_count := clampi(int(ceil(clampf(charge / cap, 0.0, 1.0) * 4.0 - 0.01)), 0, 4) if has_crystal and charge >= 1.0 else 0
		for i in _charge_pips.size():
			var pm: StandardMaterial3D = _charge_pips[i]
			if lit_count > i:
				var low := lit_count == 1
				var col := Color(1.0, 0.72, 0.28) if low else Color(0.36, 0.96, 0.88)
				pm.albedo_color = col
				pm.emission = col
				pm.emission_energy_multiplier = (1.35 + 0.55 * sin(now * 7.0)) if low else 1.45
			elif has_crystal and charge < 1.0:
				var pulse_r := 0.35 + 0.55 * (0.5 + 0.5 * sin(now * 7.0))
				pm.albedo_color = Color(0.85, 0.24, 0.28)
				pm.emission = Color(1.0, 0.28, 0.32)
				pm.emission_energy_multiplier = pulse_r
			else:
				pm.albedo_color = Color(0.16, 0.14, 0.20)
				pm.emission = Color(0.16, 0.14, 0.20)
				pm.emission_energy_multiplier = 0.02

	# 缺电 / 即将耗尽告警环：空槽微亮琥珀，<=1 单位且在耗尽前闪红橙
	if _warn_ring != null:
		if not has_crystal:
			_warn_ring.visible = true
			var blink := 0.18 + 0.16 * (0.5 + 0.5 * sin(now * 3.0))
			_warn_mat.albedo_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, blink)
		elif charge < 1.0:
			_warn_ring.visible = true
			var blink2 := 0.30 + 0.35 * (0.5 + 0.5 * sin(now * 7.5))
			_warn_mat.albedo_color = Color(Palette.DANGER.r, Palette.DANGER.g, Palette.DANGER.b, blink2)
		elif charge <= 1.05:
			_warn_ring.visible = true
			var blink3 := 0.20 + 0.25 * (0.5 + 0.5 * sin(now * 5.5))
			_warn_mat.albedo_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, blink3)
		else:
			_warn_ring.visible = false

	var glow := 0.0
	if m.pushing:
		glow = 0.45 + 0.35 * sin(now * 18.0)
	if _base_mat != null:
		_base_mat.emission_enabled = glow > 0.0
		_base_mat.emission = Palette.MECH
		_base_mat.emission_energy_multiplier = glow
	for gm in _art_glow_mats:
		(gm as StandardMaterial3D).emission_energy_multiplier = glow * 1.4
	if _art_sprite != null:
		_pop_t = minf(1.0, _pop_t + dt / 0.28)
		if _pivot != null:
			_pivot.rotation.x = lerpf(-1.45, 0.0, _ease_out_back(_pop_t)) if _pop_t < 1.0 else 0.0
		# 2.5D 纸片立绘按相机屏幕左右自动镜像翻转，让画上的黄铜推板/长撬臂真正朝向被推动的鬼！
		if not m.IsVerticalLift():
			var vp := get_viewport()
			var cam := vp.get_camera_3d() if vp != null else null
			var cam_right := Vector2(1.0, 0.0)
			if cam != null:
				var cr := cam.global_transform.basis.x
				var cr2 := Vector2(cr.x, cr.z)
				if cr2.length_squared() > 0.0001:
					cam_right = cr2.normalized()
			var sdot := cam_right.dot(dir)
			if absf(sdot) > 0.08:
				# pusher.png 与 crank.png 原始绘稿均朝向屏幕左侧，故目标在屏幕右侧时 flip_h = true
				_art_sprite.flip_h = sdot > 0.0
		if m.pushing:
			var lunge := thrust_kick * 0.24
			_art_sprite.scale = _base_sprite_scale * Vector3(1.0 + thrust_kick * 0.14, 1.0 - thrust_kick * 0.10, 1.0)
			_art_sprite.position = _base_sprite_pos + Vector3(0.0, thrust_kick * 0.08, lunge)
		else:
			_art_sprite.scale = _art_sprite.scale.lerp(_base_sprite_scale, clampf(dt * 12.0, 0.0, 1.0))
			_art_sprite.position = _art_sprite.position.lerp(_base_sprite_pos, clampf(dt * 12.0, 0.0, 1.0))
	if _art_anim != null:
		ArtRegistry.PlayAnim(_art_anim, "push" if m.pushing else "idle")
