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
var _base_trim_color: Color = Color(0.42, 0.91, 0.82)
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
	var pillar_mat := Palette.Solid(steel.darkened(0.32), 0.72, 0.38)
	var beam_mat := Palette.Solid(steel.darkened(0.12), 0.75, 0.35)
	_trim_mat = Palette.Glow(_base_trim_color, 0.32)

	# 四角立柱（紧贴格子四角 ±0.44，给下层机器留足 0.80 m 中心净空）
	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(pr * 1.8, _layer_h - thick * 0.5, pr * 1.8)
	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(pr * 3.0, 0.04, pr * 3.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var col := MeshInstance3D.new()
			col.mesh = col_mesh
			col.material_override = pillar_mat
			col.position = Vector3(0.44 * sx, (_layer_h - thick * 0.5) * 0.5, 0.44 * sz)
			add_child(col)

			var foot := MeshInstance3D.new()
			foot.mesh = foot_mesh
			foot.material_override = beam_mat
			foot.position = Vector3(0.44 * sx, 0.02, 0.44 * sz)
			foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(foot)

	# 顶部四周边框钢梁（平齐 Y = _layer_h）
	var top_y := _layer_h - thick * 0.5
	var bar_x := BoxMesh.new()
	bar_x.size = Vector3(0.98, thick, 0.085)
	var bar_z := BoxMesh.new()
	bar_z.size = Vector3(0.085, thick, 0.98)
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

	# 顶部半透明透光钢板：既能清楚读出「这里有二层台面」，又不遮死下层热力图
	var deck_plate := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.84, 0.84)
	deck_plate.mesh = pm
	_top_mat = StandardMaterial3D.new()
	_top_mat.albedo_color = Color(steel.r, steel.g, steel.b, 0.24)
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

	# 顶部微光安全边条（当前施工层与机架同层时更亮）
	var trim_x := BoxMesh.new()
	trim_x.size = Vector3(0.92, 0.022, 0.024)
	for s in [-1.0, 1.0]:
		var tx := MeshInstance3D.new()
		tx.mesh = trim_x
		tx.material_override = _trim_mat
		tx.position = Vector3(0.0, _layer_h + 0.006, 0.46 * s)
		tx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tx)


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
	if _trim_mat != null:
		_trim_mat.emission_energy_multiplier = 1.15 if is_active else 0.25
	if _top_mat != null:
		_top_mat.emission_energy_multiplier = 0.22 if is_active else 0.06
