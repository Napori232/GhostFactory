class_name DeckView
extends Node3D
## 龙门承重机架表现层（1.0 × layer_height × 1.0 m 工业钢架平台）。
##
## 优先通过 ArtRegistry 加载 Assets/Art/models/decks/gantry.glb/.tscn；
## 未提供外部模型时绘制镂空工业钢格龙门架（四角细柱 + 顶部斜撑 + 透光钢格栅），
## 保证下层机关与热力图清晰可见，上层落脚面一目了然。

var id: int = -1
var deck_layer: int = 1

var _top_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _corner_lamp_mat: StandardMaterial3D
var _struct_mats: Array = []
var _was_faded: bool = false
var _base_trim_color: Color = Color(0.31, 0.941, 0.847)
var _art_root: Node3D
var _layer_h: float = 1.65


func Bind(sim: Sim, deck_id: int) -> void:
	id = deck_id
	var dk: SimDeck = sim.decks.get(deck_id)
	if dk == null:
		return
	deck_layer = dk.layer
	_layer_h = sim.grid.layer_height
	position = Vector3(dk.base.x, sim.grid.LayerY(dk.layer - 1), dk.base.y)
	_build(dk)


func _build(dk: SimDeck) -> void:
	var geo: Dictionary = dk.def.get("geometry", {})
	var steel := Color(String(geo.get("color", "#587892")))
	_base_trim_color = Color(String(geo.get("trim", "#6be8d2")))

	var art := ArtRegistry.InstantiateVisual("deck", dk.type_id, _layer_h)
	if bool(art.get("ok", false)):
		_art_root = art["root"] as Node3D
		add_child(_art_root)
		return

	var pr := float(geo.get("pillar_radius", 0.055))
	var thick := float(geo.get("deck_thickness", 0.09))
	# 蒸汽朋克鬼铁锻造厂：暗色铆接锻铁立柱 + 做旧拉丝黄铜护角与底座 + 青色信号角灯
	var iron_col := Color(0.153, 0.165, 0.20)
	var brass_col := Color(0.788, 0.612, 0.306)
	var lamp_col := Color(0.31, 0.949, 0.863)
	var pillar_mat := Palette.Solid(iron_col, 0.78, 0.36)
	var beam_mat := Palette.Solid(iron_col.lightened(0.06), 0.78, 0.34)
	var brass_mat := Palette.Solid(brass_col, 0.84, 0.29)
	_struct_mats = [pillar_mat, beam_mat, brass_mat]
	_trim_mat = Palette.Glow(brass_col, 0.18)
	_corner_lamp_mat = Palette.Glow(lamp_col, 0.55)

	# 四角锻铁立柱（紧贴格子四角 ±0.44，给下层机器留足中心净空）+ 黄铜包角柱脚与上托
	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(pr * 1.8, _layer_h - thick * 0.5, pr * 1.8)
	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(pr * 3.1, 0.055, pr * 3.1)
	var bracket_mesh := BoxMesh.new()
	bracket_mesh.size = Vector3(pr * 2.6, 0.12, pr * 2.6)
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.075, 0.075, 0.075)
	var top_y := _layer_h - thick * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col := MeshInstance3D.new()
			col.mesh = col_mesh
			col.material_override = pillar_mat
			col.position = Vector3(0.44 * sx, (_layer_h - thick * 0.5) * 0.5, 0.44 * sz)
			add_child(col)

			var foot := MeshInstance3D.new()
			foot.mesh = foot_mesh
			foot.material_override = brass_mat
			foot.position = Vector3(0.44 * sx, 0.0275, 0.44 * sz)
			foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(foot)

			var bracket := MeshInstance3D.new()
			bracket.mesh = bracket_mesh
			bracket.material_override = brass_mat
			bracket.position = Vector3(0.44 * sx, _layer_h - thick - 0.06, 0.44 * sz)
			bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(bracket)

			var lamp := MeshInstance3D.new()
			lamp.mesh = lamp_mesh
			lamp.material_override = _corner_lamp_mat
			lamp.position = Vector3(0.45 * sx, top_y + 0.055, 0.45 * sz)
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(lamp)

	# 顶部四周边框锻铁钢梁（平齐 Y = _layer_h）+ 做旧黄铜外饰边
	var bar_x := BoxMesh.new()
	bar_x.size = Vector3(0.98, thick, 0.085)
	var bar_z := BoxMesh.new()
	bar_z.size = Vector3(0.085, thick, 0.98)
	var brass_x := BoxMesh.new()
	brass_x.size = Vector3(0.96, 0.026, 0.024)
	var brass_z := BoxMesh.new()
	brass_z.size = Vector3(0.024, 0.026, 0.96)
	for s in [-1.0, 1.0]:
		var bx := MeshInstance3D.new()
		bx.mesh = bar_x
		bx.material_override = beam_mat
		bx.position = Vector3(0.0, top_y, 0.45 * s)
		add_child(bx)

		var bz := MeshInstance3D.new()
		bz.mesh = bar_z
		bz.material_override = beam_mat
		bz.position = Vector3(0.45 * s, top_y, 0.0)
		add_child(bz)

		var tx := MeshInstance3D.new()
		tx.mesh = brass_x
		tx.material_override = _trim_mat
		tx.position = Vector3(0.0, _layer_h + 0.008, 0.48 * s)
		tx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tx)

		var tz := MeshInstance3D.new()
		tz.mesh = brass_z
		tz.material_override = _trim_mat
		tz.position = Vector3(0.48 * s, _layer_h + 0.008, 0.0)
		tz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tz)

	# 侧面工业锻铁攀爬梯（+X 边：双竖轨 + 5 根横杠，让 5~10 层机架堆叠读作蒸汽朋克摩天工场）
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.032, _layer_h, 0.032)
	var rung_mesh := BoxMesh.new()
	rung_mesh.size = Vector3(0.028, 0.028, 0.30)
	for sz in [-0.15, 0.15]:
		var lrail := MeshInstance3D.new()
		lrail.mesh = rail_mesh
		lrail.material_override = brass_mat
		lrail.position = Vector3(0.495, _layer_h * 0.5, sz)
		lrail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lrail)
	for ri in 5:
		var rung := MeshInstance3D.new()
		rung.mesh = rung_mesh
		rung.material_override = pillar_mat
		rung.position = Vector3(0.495, _layer_h * (float(ri) + 0.5) / 5.0, 0.0)
		rung.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rung)

	# 镂空十字钢格栅条
	var cross_x := BoxMesh.new()
	cross_x.size = Vector3(0.84, 0.035, 0.045)
	var cross_z := BoxMesh.new()
	cross_z.size = Vector3(0.045, 0.035, 0.84)
	for off in [-0.16, 0.16]:
		var cx := MeshInstance3D.new()
		cx.mesh = cross_x
		cx.material_override = pillar_mat
		cx.position = Vector3(0.0, _layer_h - 0.03, off)
		cx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cx)

		var cz := MeshInstance3D.new()
		cz.mesh = cross_z
		cz.material_override = pillar_mat
		cz.position = Vector3(off, _layer_h - 0.03, 0.0)
		cz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cz)

	# 顶部半透明透光钢板：既能清楚读出「这里有上层台面」，又不遮死下层热力图
	var deck_plate := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.84, 0.84)
	deck_plate.mesh = pm
	_top_mat = StandardMaterial3D.new()
	_top_mat.albedo_color = Color(steel.r, steel.g, steel.b, 0.22)
	_top_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_top_mat.metallic = 0.45
	_top_mat.roughness = 0.42
	_top_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_top_mat.emission_enabled = true
	_top_mat.emission = _base_trim_color
	_top_mat.emission_energy_multiplier = 0.08
	deck_plate.material_override = _top_mat
	deck_plate.position = Vector3(0.0, _layer_h - 0.005, 0.0)
	deck_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck_plate)


func Sync(sim: Sim, active_layer: int, slice_mode: bool) -> void:
	var dk: SimDeck = sim.decks.get(id)
	if dk == null:
		visible = false
		return
	deck_layer = dk.layer
	visible = (not slice_mode) or dk.layer <= active_layer
	if not visible:
		return
	position = Vector3(dk.base.x, sim.grid.LayerY(dk.layer - 1), dk.base.y)
	var is_active := dk.layer == active_layer
	var above_active := dk.layer > active_layer
	if above_active != _was_faded:
		_was_faded = above_active
		for sm in _struct_mats:
			var m := sm as StandardMaterial3D
			if m == null:
				continue
			if above_active:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color.a = 0.20
			else:
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				m.albedo_color.a = 1.0
	if _trim_mat != null:
		_trim_mat.emission_energy_multiplier = 0.92 if is_active else (0.06 if above_active else 0.16)
	if _corner_lamp_mat != null:
		var t_ms := float(Time.get_ticks_msec()) * 0.005
		_corner_lamp_mat.emission_energy_multiplier = (1.65 + 0.65 * sin(t_ms + float(id))) if is_active else (0.15 if above_active else 0.45)
	if _top_mat != null:
		_top_mat.albedo_color.a = 0.06 if above_active else 0.22
		_top_mat.emission_energy_multiplier = 0.22 if is_active else (0.02 if above_active else 0.06)
