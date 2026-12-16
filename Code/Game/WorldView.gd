class_name WorldView
extends Node3D
## 场景表现层：静态地景 + 氛围工场边饰 + 实体节点 + 光标/范围/接触预览 + 能量弧/清场光柱特效。
## 所有状态都从 Sim 读，视图不保存任何规则状态。

const GROUND_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 base_color : source_color = vec3(0.031, 0.047, 0.068);
uniform vec3 line_color : source_color = vec3(0.11, 0.18, 0.23);
uniform float cell_size = 1.0;
uniform vec2 field_size = vec2(13.0, 13.0);

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = abs(fract(wp.xz / cell_size + 0.5) - 0.5);
	float line = smoothstep(0.455, 0.5, max(g.x, g.y));
	vec2 half_size = field_size * 0.5;
	vec2 q = abs(wp.xz) / half_size;
	float inside = step(q.x, 1.0) * step(q.y, 1.0);
	float border_dist = max(q.x, q.y);
	float outer_frame = smoothstep(0.985, 1.0, border_dist) * step(border_dist, 1.025);
	float edge = 1.0 - smoothstep(0.55, 1.0, border_dist);
	vec3 col = mix(base_color * 0.32, base_color, inside);
	col = mix(col, line_color, line * inside * 0.78);
	col = mix(col, vec3(0.16, 0.30, 0.36), outer_frame * 0.65);
	col *= mix(0.42, 1.0, clamp(edge, 0.0, 1.0));
	ALBEDO = col;
}
"""

const LAYER_GRID_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 line_color : source_color = vec3(0.32, 0.86, 0.78);
uniform float cell_size = 1.0;
uniform vec2 field_size = vec2(13.0, 13.0);
uniform float opacity = 0.28;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = abs(fract(wp.xz / cell_size + 0.5) - 0.5);
	float line = smoothstep(0.468, 0.5, max(g.x, g.y));
	vec2 half_size = field_size * 0.5;
	vec2 q = abs(wp.xz) / half_size;
	float inside = step(q.x, 1.0) * step(q.y, 1.0);
	float border = smoothstep(0.975, 1.0, max(q.x, q.y)) * inside;
	float alpha = (line * 0.55 + border * 0.95) * inside * opacity;
	ALBEDO = line_color;
	ALPHA = alpha;
}
"""

var sim: Sim
var camera: Camera3D
var _codex: Codex

var _ghost_nodes: Dictionary = {}
var _mech_nodes: Dictionary = {}
var _crystal_nodes: Dictionary = {}
var _swapper_nodes: Dictionary = {}
var _belt_nodes: Dictionary = {}
var _deck_nodes: Dictionary = {}
var _enemy_nodes: Dictionary = {}
var _rings: Array = []
var _heat: HeatmapView
var _bounds_nodes: Array = []
var _outlaw_nodes: Array = []
var _select_marker: MeshInstance3D
var _select_t: float = 0.0
var _selected_cell: Vector2i = Vector2i(-999, -999)
var _selected_layer: int = 0
var _active_layer: int = 0
var _slice_mode: bool = false
var _layer_grid: MeshInstance3D
var _layer_grid_mat: ShaderMaterial
var _holo_deck: MeshInstance3D
var _holo_deck_mat: StandardMaterial3D
var _lift_preview: MeshInstance3D
var _lift_preview_mat: StandardMaterial3D
var _link_nodes: Array = []
var _link_timer: float = 0.0
var _held_preview: MeshInstance3D
var _held_preview_mat: StandardMaterial3D
var _avatar: Node3D
var _avatar_ring: MeshInstance3D
var _avatar_ring_mat: StandardMaterial3D

# 放置/选中范围、3D 全息轮廓与拖拽引导线
var _range_ring: MeshInstance3D
var _range_mat: StandardMaterial3D
var _sec_ring: MeshInstance3D
var _sec_mat: StandardMaterial3D
var _reach_bar: MeshInstance3D
var _reach_mat: StandardMaterial3D
var _holo_root: Node3D
var _holo_body: MeshInstance3D
var _holo_body_mat: StandardMaterial3D
var _holo_foot: MeshInstance3D
var _holo_foot_mat: StandardMaterial3D
var _drag_line: MeshInstance3D
var _drag_line_mat: StandardMaterial3D
var _drag_origin_ring: MeshInstance3D
var _target_rings: Array = []
var _target_mats: Array = []

# 未破译新鬼头顶的「？」探索标记
var _mystery_nodes: Dictionary = {}  # ghost_id:int -> Node3D

# 第一人称近距观察的 3D 物理受力点指示（翘脚点 / 身体点 / 倾斜向量 / 机关推杆触头）
var _obs_cell: Vector2i = Vector2i(-999, -999)
var _obs_layer: int = 0
var _dismantle_hover_active: bool = false
var _dismantle_hover_ok: bool = false
var _dismantle_hover_text: String = ""
var _obs_foot: MeshInstance3D
var _obs_foot_mat: StandardMaterial3D
var _obs_body: MeshInstance3D
var _obs_body_mat: StandardMaterial3D
var _obs_vec: MeshInstance3D
var _obs_vec_mat: StandardMaterial3D
var _obs_head: MeshInstance3D
var _obs_head_mat: StandardMaterial3D
var _obs_label: Label3D

# 能量传递弧线 / 啃食红线 / 清场光柱 / 漂浮尘埃
var _arcs: Array = []           # Array[Dictionary{node, mat, life, dur}]
var _chew_lines: Array = []     # Array[MeshInstance3D]
var _pillars: Array = []        # Array[Dictionary{node, mat, life, dur}]
var _motes: Array = []          # Array[Dictionary{node, base, phase, amp}]
var _dmg_flash_gate: Dictionary = {}

var _cursor: MeshInstance3D
var _cursor_mat: StandardMaterial3D
var _arrow: MeshInstance3D
var _arrow_mat: StandardMaterial3D
var _markers: Array = []
var _marker_mats: Array = []
var _route_lanes: Array = []
var _now: float = 0.0
var _tut_marker: Node3D
var _tut_marker_ring: MeshInstance3D
var _tut_marker_ring2: MeshInstance3D
var _tut_marker_pillar: MeshInstance3D
var _tut_marker_chevron: MeshInstance3D
var _tut_marker_label: Label3D
var _tut_marker_light: OmniLight3D
var _tut_marker_t: float = 0.0
var _tut_marker2: Node3D
var _tut_marker2_ring: MeshInstance3D
var _tut_marker2_pillar: MeshInstance3D
var _tut_marker2_chevron: MeshInstance3D
var _tut_marker2_label: Label3D
var _tut_beam: MeshInstance3D
var _tut_beam_mat: StandardMaterial3D


func Bind(sim_ref: Sim, cam: Camera3D) -> void:
	sim = sim_ref
	camera = cam
	_build_ground()
	_build_layer_grid()
	_build_atmosphere()
	_build_bounds()
	_build_center()
	_build_cursor()
	_build_preview_helpers()
	_build_spawn_markers()
	_heat = HeatmapView.new()
	add_child(_heat)
	_heat.Bind(sim)
	_build_select_marker()
	_build_held_preview()
	_build_avatar()

	sim.events.Built.connect(_on_structure_changed)
	sim.events.Removed.connect(_on_structure_changed_removed)
	sim.events.DeckChanged.connect(func(_c: Vector2i, _l: int, _b: bool): _reconcile_entities())
	sim.events.Moved.connect(_on_moved)
	sim.events.Rotated.connect(_on_rotated)
	sim.events.WorldRestored.connect(_rebuild_all)
	sim.events.TerritoryExpanded.connect(_on_territory_expanded)
	sim.events.OutlawRazed.connect(func(_cell: Vector2i, _kind: String): _rebuild_outlaw_rings())
	sim.events.EnemySpawned.connect(_on_enemy_spawned)
	sim.events.EnemyDamaged.connect(_on_enemy_damaged)
	sim.events.EnemyKilled.connect(_on_enemy_killed)
	sim.events.EnemyBreached.connect(_on_enemy_breached)
	sim.events.GhostPulse.connect(_on_pulse)
	sim.events.GhostStruck.connect(_on_ghost_struck)
	sim.events.ResonanceBurst.connect(_on_resonance_burst)
	sim.events.GhostStood.connect(_on_stood)
	sim.events.CrystalCharged.connect(_on_crystal_charged)
	sim.events.CrystalInserted.connect(_on_crystal_moved)
	sim.events.CrystalEjected.connect(_on_crystal_moved)
	sim.events.SwapperWorked.connect(_on_swapper_worked)

	_rebuild_all()


## 切换当前施工层与层切透视模式（slice_mode=true 时隐藏高于 active_layer 的所有实体与机架）。
func SetActiveLayer(layer: int, slice_mode: bool = false) -> void:
	_active_layer = clampi(layer, 0, maxi(0, sim.grid.max_layers - 1)) if sim != null else 0
	_slice_mode = slice_mode
	if _layer_grid != null and sim != null:
		_layer_grid.visible = _active_layer > 0
		_layer_grid.position.y = sim.grid.LayerY(_active_layer) + 0.015
		if _layer_grid_mat != null:
			var col := Color(0.32, 0.86, 0.78) if _active_layer == 1 else Color(0.98, 0.78, 0.36)
			_layer_grid_mat.set_shader_parameter("line_color", col)
	_apply_layer_slice()


func _apply_layer_slice() -> void:
	if sim == null:
		return
	for id in _deck_nodes:
		var dk: DeckView = _deck_nodes[id]
		if is_instance_valid(dk):
			dk.Sync(sim, _active_layer, _slice_mode)
	for id in _ghost_nodes:
		var n: GhostView = _ghost_nodes[id]
		if is_instance_valid(n) and sim.ghosts.has(id):
			n.visible = not (_slice_mode and (sim.ghosts[id] as SimGhost).layer > _active_layer)
	for id in _mech_nodes:
		var m: MechanismView = _mech_nodes[id]
		if is_instance_valid(m) and sim.mechanisms.has(id):
			m.visible = not (_slice_mode and (sim.mechanisms[id] as SimMechanism).layer > _active_layer)
	for id in _crystal_nodes:
		var c: CrystalView = _crystal_nodes[id]
		if is_instance_valid(c) and sim.crystals.has(id):
			var sc: SimCrystal = sim.crystals[id]
			if sc.id == sim.held_crystal:
				c.visible = false
			else:
				c.visible = not (_slice_mode and sc.layer > _active_layer)
	for id in _swapper_nodes:
		var s: SwapperView = _swapper_nodes[id]
		if is_instance_valid(s) and sim.swappers.has(id):
			s.visible = not (_slice_mode and (sim.swappers[id] as SimSwapper).layer > _active_layer)
	for id in _belt_nodes:
		var b: BeltView = _belt_nodes[id]
		if is_instance_valid(b) and sim.belts.has(id):
			b.visible = not (_slice_mode and (sim.belts[id] as SimBelt).layer > _active_layer)


func Sync(dt: float) -> void:
	_now += dt
	for id in _deck_nodes:
		var dk: DeckView = _deck_nodes[id]
		if is_instance_valid(dk):
			dk.Sync(sim, _active_layer, _slice_mode)
	for id in _ghost_nodes:
		var n: GhostView = _ghost_nodes[id]
		if is_instance_valid(n):
			n.Sync(sim, _now)
			if sim.ghosts.has(id):
				n.visible = not (_slice_mode and (sim.ghosts[id] as SimGhost).layer > _active_layer)
	for id in _mech_nodes:
		var m: MechanismView = _mech_nodes[id]
		if is_instance_valid(m):
			m.Sync(sim, _now, dt)
			if sim.mechanisms.has(id):
				m.visible = not (_slice_mode and (sim.mechanisms[id] as SimMechanism).layer > _active_layer)
	for id in _crystal_nodes:
		var c: CrystalView = _crystal_nodes[id]
		if is_instance_valid(c):
			c.Sync(sim, _now, dt)
			if _slice_mode and sim.crystals.has(id) and (sim.crystals[id] as SimCrystal).layer > _active_layer:
				c.visible = false
	for id in _swapper_nodes:
		var s: SwapperView = _swapper_nodes[id]
		if is_instance_valid(s):
			s.Sync(sim, _now, dt)
			if sim.swappers.has(id):
				s.visible = not (_slice_mode and (sim.swappers[id] as SimSwapper).layer > _active_layer)
	for id in _belt_nodes:
		var b: BeltView = _belt_nodes[id]
		if is_instance_valid(b):
			b.Sync(sim, _now, dt)
			if sim.belts.has(id):
				b.visible = not (_slice_mode and (sim.belts[id] as SimBelt).layer > _active_layer)
	for id in _enemy_nodes:
		var e: EnemyView = _enemy_nodes[id]
		if is_instance_valid(e):
			e.Sync(sim, _now, dt)
	_heat.Update(dt)
	_update_spawn_markers()
	_update_arcs(dt)
	_update_pillars(dt)
	_update_chew_lines()
	_update_motes()
	_update_mystery_beacons()
	_update_observe_gizmos()
	_link_timer -= dt
	if _link_timer <= 0.0:
		_link_timer = 0.1
		_update_links()
	if _held_preview != null and _held_preview.visible:
		_held_preview.rotation.y += dt * 1.8
	if _avatar != null and _avatar.visible:
		_avatar.position.y = 0.02 + sin(_now * 2.2) * 0.045
		if _avatar_ring != null:
			var pulse := 1.0 + 0.06 * sin(_now * 2.2)
			_avatar_ring.scale = Vector3(pulse, 1.0, pulse)
			_avatar_ring_mat.albedo_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b,
				0.28 + 0.10 * (0.5 + 0.5 * sin(_now * 2.2)))


## 平视全景里的「主角」：一只会飘的幽灵。visible=false 时整个隐藏。
func SetAvatar(pos: Vector3, visible: bool, facing: float = 0.0) -> void:
	if _avatar == null:
		return
	_avatar.visible = visible
	if not visible:
		return
	_avatar.position = Vector3(pos.x, 0.02, pos.z)
	_avatar.rotation.y = facing


## 鼠标悬停格与放置朝向预览（支持 Z 轴楼层）。valid=false 时显示为禁用色。
func SetCursor(cell: Vector2i, facing: int, valid: bool, show_arrow: bool, layer: int = 0) -> void:
	if _cursor == null:
		return
	var in_field := sim.grid.InField(cell)
	_cursor.visible = in_field
	_arrow.visible = in_field and show_arrow
	if not in_field:
		return
	var w := sim.grid.CellToWorld(cell)
	var ly := sim.grid.LayerY(layer)
	_cursor.position = Vector3(w.x, ly + 0.05, w.y)
	var col := Palette.ACCENT if valid else Palette.DANGER
	_cursor_mat.albedo_color = Color(col.r, col.g, col.b, 0.28 if valid else 0.34)

	var dir := _facing_dir(facing)
	_arrow.position = Vector3(w.x + dir.x * 0.38, ly + 0.08, w.y + dir.y * 0.38)
	_arrow.rotation.y = atan2(dir.x, dir.y)
	_arrow_mat.albedo_color = Color(col.r, col.g, col.b, 0.88)


## 放置前（或选中后）的 3D 范围环、顶杆/顶升柱预览、龙门机架全息预览与目标接触高亮环。
## preview 来自 Sim.PreviewPlacement()；传空字典则隐藏（若此时有选中实体则显示选中实体的范围）。
func SetPlacementPreview(preview: Dictionary, cell: Vector2i, facing: int, valid: bool, layer: int = 0) -> void:
	if _range_ring == null:
		return
	if preview.is_empty() or not bool(preview.get("valid", false)):
		if _holo_root != null:
			_holo_root.visible = false
		if _holo_deck != null:
			_holo_deck.visible = false
		if _lift_preview != null:
			_lift_preview.visible = false
		_sync_selection_range()
		return

	var w := sim.grid.CellToWorld(cell)
	var eff_layer := int(preview.get("layer", layer))
	var ly := sim.grid.LayerY(eff_layer)
	var kind := String(preview.get("kind", ""))
	var type_id := String(preview.get("type_id", ""))
	var radius := float(preview.get("radius", 0.0))
	var sec_r := float(preview.get("secondary_radius", 0.0))
	var interference := String(preview.get("interference", ""))
	var dir := _facing_dir(facing)

	# 龙门机架全息预演框（手动放机架或高层自动垫架时均显示）
	if _holo_deck != null:
		var auto_dk := bool(preview.get("auto_deck", false))
		if kind == Sim.KIND_DECK or auto_dk:
			_holo_deck.visible = true
			_holo_deck.position = Vector3(w.x, sim.grid.LayerY(maxi(0, eff_layer - 1)) + sim.grid.layer_height * 0.5, w.y)
			var dcol := Palette.ACCENT if valid else Palette.DANGER
			_holo_deck_mat.albedo_color = Color(dcol.r, dcol.g, dcol.b, 0.24 if auto_dk else (0.28 if valid else 0.32))
		else:
			_holo_deck.visible = false

	# 顶升机关垂直向上光柱预演
	var is_lift_mech := kind == Sim.KIND_MECH and String(GameData.Mechanism(type_id).get("effect", "")) == "lift"
	if _lift_preview != null:
		if is_lift_mech:
			_lift_preview.visible = true
			_lift_preview.position = Vector3(w.x, ly + sim.grid.layer_height * 0.5, w.y)
			var lcol := Palette.ACCENT if valid else Palette.DANGER
			_lift_preview_mat.albedo_color = Color(lcol.r, lcol.g, lcol.b, 0.58)
		else:
			_lift_preview.visible = false

	# 3D 放置全息轮廓：放鬼之前就一眼看清身体朝向与翘脚/砸击受力点
	if _holo_root != null:
		if kind == Sim.KIND_GHOST and not type_id.is_empty():
			_holo_root.visible = true
			_holo_root.position = Vector3(w.x, ly, w.y)
			_holo_root.rotation.y = atan2(dir.x, dir.y)
			var gdef := GameData.Ghost(type_id)
			var gkind := String(gdef.get("kind", "tilt"))
			var gcol := Palette.ACCENT if valid else Palette.DANGER
			if valid and interference == "clear":
				gcol = Palette.WARN
			elif valid and interference == "cancel":
				gcol = Palette.DANGER
			_holo_body_mat.albedo_color = Color(gcol.r, gcol.g, gcol.b, 0.34)
			# 翘脚点（+Z 方向，与 facing 对齐）；接力鬼/摆锤鬼无顶脚受力点
			_holo_foot.visible = gkind != SimGhost.KIND_RELAY and gkind != SimGhost.KIND_OSCILLATE
			var fcol := Palette.WARN if gkind == SimGhost.KIND_TOPPLE else Palette.ACCENT
			if not valid:
				fcol = Palette.DANGER
			_holo_foot_mat.albedo_color = Color(fcol.r, fcol.g, fcol.b, 0.78)
		else:
			_holo_root.visible = false

	# 顶足 / 长撬：画伸出线段而不是大圆环
	if kind == Sim.KIND_MECH and not is_lift_mech and radius > 0.0 and radius <= 3.0 and preview.has("min_reach"):
		_range_ring.visible = false
		_sec_ring.visible = false
		var min_r := float(preview.get("min_reach", 0.0))
		var length := maxf(0.25, radius - min_r)
		var mid := w + dir * (min_r + length * 0.5)
		_reach_bar.visible = true
		_reach_bar.position = Vector3(mid.x, ly + 0.16, mid.y)
		_reach_bar.rotation.y = atan2(dir.x, dir.y)
		_reach_bar.scale = Vector3(1.0, 1.0, length)
		var col_bar := Palette.ACCENT if valid else Palette.DANGER
		_reach_mat.albedo_color = Color(col_bar.r, col_bar.g, col_bar.b, 0.58)
	elif radius > 0.2:
		_reach_bar.visible = false
		_range_ring.visible = true
		_range_ring.position = Vector3(w.x, ly + 0.08, w.y)
		_range_ring.scale = Vector3(radius, 1.0, radius)
		var col := Palette.ACCENT if valid else Palette.DANGER
		if valid:
			if interference == "clear":
				col = Palette.WARN
			elif interference == "cancel":
				col = Palette.DANGER
		_range_mat.albedo_color = Color(col.r, col.g, col.b, 0.42 if valid else 0.25)
		if sec_r > 0.2:
			_sec_ring.visible = true
			_sec_ring.position = Vector3(w.x, ly + 0.075, w.y)
			_sec_ring.scale = Vector3(sec_r, 1.0, sec_r)
			_sec_mat.albedo_color = Color(Palette.CRYSTAL.r, Palette.CRYSTAL.g, Palette.CRYSTAL.b, 0.24)
		else:
			_sec_ring.visible = false
	else:
		_range_ring.visible = false
		_sec_ring.visible = false
		_reach_bar.visible = false

	var targets: Array = preview.get("targets", [])
	for i in _target_rings.size():
		var ring: MeshInstance3D = _target_rings[i]
		if i >= targets.size():
			ring.visible = false
			continue
		var t: Dictionary = targets[i]
		var tc: Vector2i = t.get("cell", Vector2i(-1, -1))
		var tl: int = int(t.get("layer", eff_layer))
		if not sim.grid.InField(tc):
			ring.visible = false
			continue
		var tw := sim.grid.CellToWorld(tc)
		ring.position = Vector3(tw.x, sim.grid.LayerY(tl) + 0.10, tw.y)
		ring.visible = true
		var good := bool(t.get("good", true))
		var tcol := Palette.ACCENT if good else Palette.WARN
		(_target_mats[i] as StandardMaterial3D).albedo_color = Color(tcol.r, tcol.g, tcol.b, 0.65)


func _sync_selection_range() -> void:
	for r in _target_rings:
		(r as MeshInstance3D).visible = false
	_reach_bar.visible = false
	_sec_ring.visible = false
	if _lift_preview != null:
		_lift_preview.visible = false
	if _selected_cell.x < 0 or sim == null:
		_range_ring.visible = false
		return
	var entry := sim.CellEntity(_selected_cell, _selected_layer)
	if entry.is_empty():
		_range_ring.visible = false
		return
	var kind := String(entry.get("kind", ""))
	var id := int(entry.get("id", -1))
	var w := sim.grid.CellToWorld(_selected_cell)
	var ly := sim.grid.LayerY(_selected_layer)
	var radius := 0.0
	var sec_r := 0.0
	var col := Palette.ACCENT
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(id)
			if g != null:
				radius = g.EffRange()
				col = Color(String(g.def.get("geometry", {}).get("glow", "#79d4ff")))
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(id)
			if m != null:
				if m.IsVerticalLift():
					if _lift_preview != null:
						_lift_preview.visible = true
						_lift_preview.position = Vector3(w.x, ly + sim.grid.layer_height * 0.5, w.y)
						_lift_preview_mat.albedo_color = Color(Palette.ACCENT.r, Palette.ACCENT.g, Palette.ACCENT.b, 0.55)
				elif m.ModifiesGhosts():
					radius = m.effect_radius
					col = Color(String(m.def.get("geometry", {}).get("slot_color", "#5be0c0")))
				else:
					var dir := m.PushDir()
					var length := maxf(0.25, m.reach - m.min_reach)
					var mid := w + dir * (m.min_reach + length * 0.5)
					_reach_bar.visible = true
					_reach_bar.position = Vector3(mid.x, ly + 0.16, mid.y)
					_reach_bar.rotation.y = atan2(dir.x, dir.y)
					_reach_bar.scale = Vector3(1.0, 1.0, length)
					_reach_mat.albedo_color = Color(Palette.MECH.r, Palette.MECH.g, Palette.MECH.b, 0.55)
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(id)
			if s != null:
				radius = s.service_radius
				sec_r = s.crystal_radius
				col = Palette.CRYSTAL
	if radius > 0.2:
		_range_ring.visible = true
		_range_ring.position = Vector3(w.x, ly + 0.08, w.y)
		_range_ring.scale = Vector3(radius, 1.0, radius)
		_range_mat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	else:
		_range_ring.visible = false
	if sec_r > 0.2:
		_sec_ring.visible = true
		_sec_ring.position = Vector3(w.x, ly + 0.075, w.y)
		_sec_ring.scale = Vector3(sec_r, 1.0, sec_r)
		_sec_mat.albedo_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.20)


# ---------------------------------------------------------------------------

func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(64, 64)
	ground.mesh = plane
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("cell_size", sim.grid.cell_size)
	mat.set_shader_parameter("field_size", Vector2(float(sim.grid.width), float(sim.grid.height)))
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)


## 上层（L1/L2）施工时的漂浮全息蓝图格网，清晰标示当前施工高度且不遮挡地面热力图。
func _build_layer_grid() -> void:
	_layer_grid = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(sim.grid.width), float(sim.grid.height)) * sim.grid.cell_size
	_layer_grid.mesh = plane
	var shader := Shader.new()
	shader.code = LAYER_GRID_SHADER
	_layer_grid_mat = ShaderMaterial.new()
	_layer_grid_mat.shader = shader
	_layer_grid_mat.set_shader_parameter("cell_size", sim.grid.cell_size)
	_layer_grid_mat.set_shader_parameter("field_size", Vector2(float(sim.grid.width), float(sim.grid.height)))
	_layer_grid_mat.set_shader_parameter("opacity", 0.30)
	_layer_grid.material_override = _layer_grid_mat
	_layer_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_layer_grid.visible = false
	add_child(_layer_grid)


## 工场外围的阴间建筑剪影与微光灯柱（纯氛围，完全在场地之外，不遮挡机关）。
func _build_atmosphere() -> void:
	var half_x := float(sim.grid.width) * 0.5 * sim.grid.cell_size + 2.2
	var half_z := float(sim.grid.height) * 0.5 * sim.grid.cell_size + 2.2
	var pillar_mat := Palette.Solid(Color(0.055, 0.085, 0.115), 0.35, 0.72)
	var cap_mat := Palette.Solid(Color(0.09, 0.14, 0.19), 0.5, 0.5)
	var lamp_mat := Palette.Glow(Color(0.28, 0.80, 0.76), 1.45)

	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = float(sx) * half_x
			var pz: float = float(sz) * half_z
			var pylon := Node3D.new()
			pylon.position = Vector3(px, 0.0, pz)
			pylon.rotation.y = atan2(-px, -pz)
			add_child(pylon)

			var pylon_art := ArtRegistry.InstantiateVisual("environment", "pylon", 3.1)
			if bool(pylon_art.get("ok", false)):
				pylon.add_child(pylon_art["root"] as Node3D)
				var lamp_orb := MeshInstance3D.new()
				var lom := SphereMesh.new()
				lom.radius = 0.16
				lom.height = 0.32
				lom.radial_segments = 10
				lom.rings = 5
				lamp_orb.mesh = lom
				lamp_orb.position = Vector3(0.0, 2.38, 0.56)
				lamp_orb.material_override = lamp_mat
				lamp_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pylon.add_child(lamp_orb)
				continue

			var shaft := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.55, 2.8, 0.55)
			shaft.mesh = sm
			shaft.position = Vector3(0, 1.4, 0)
			shaft.material_override = pillar_mat
			shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pylon.add_child(shaft)

			var cap := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.80, 0.22, 0.80)
			cap.mesh = cm
			cap.position = Vector3(0, 2.9, 0)
			cap.material_override = cap_mat
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pylon.add_child(cap)

			var lamp := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.18
			lm.height = 0.36
			lm.radial_segments = 10
			lm.rings = 5
			lamp.mesh = lm
			lamp.position = Vector3(0, 3.35, 0)
			lamp.material_override = lamp_mat
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pylon.add_child(lamp)

	# 漂浮的工场微光浮尘（16 颗轻量节点，低能耗营造空间深度）
	_motes.clear()
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.045
	mote_mesh.height = 0.09
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	var mote_mat := Palette.Additive(Color(0.45, 0.88, 0.84), 0.32)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42071
	for i in 16:
		var m := MeshInstance3D.new()
		m.mesh = mote_mesh
		m.material_override = mote_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bx := rng.randf_range(-half_x, half_x)
		var by := rng.randf_range(0.6, 3.4)
		var bz := rng.randf_range(-half_z, half_z)
		m.position = Vector3(bx, by, bz)
		add_child(m)
		_motes.append({
			"node": m,
			"base": Vector3(bx, by, bz),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.4, 1.0),
		})


func _update_motes() -> void:
	for item in _motes:
		var n: MeshInstance3D = item["node"]
		var b: Vector3 = item["base"]
		var ph: float = item["phase"]
		var sp: float = item["speed"]
		n.position = b + Vector3(sin(_now * sp + ph) * 0.35, cos(_now * sp * 0.8 + ph) * 0.22, cos(_now * sp * 0.6 + ph) * 0.35)


## 绑定工场手记，用于在未破译的新鬼头顶显示探索「？」标记。
func SetCodex(codex_ref: Codex) -> void:
	_codex = codex_ref


## 破译新鬼规律时在对应世界坐标播放金色悟道光柱与双层脉冲环。
func PlayDiscoveryBurst(pos: Vector2) -> void:
	_play_ring(pos, 3.6, Palette.WARN, 0.75)
	_play_ring(pos, 2.0, Palette.ACCENT, 0.50)
	_play_pillar(pos, Palette.WARN, 0.65)


## 拖拽挪位时的 3D 起点环与引导连线（支持同层与跨层拖拽）。from_cell 无效时隐藏。
func SetDragPreview(from_cell: Vector2i, to_cell: Vector2i, valid: bool, from_layer: int = 0, to_layer: int = 0) -> void:
	if _drag_line == null or _drag_origin_ring == null:
		return
	if from_cell.x < 0 or to_cell.x < 0 or (from_cell == to_cell and from_layer == to_layer) or not sim.grid.InField(to_cell):
		_drag_line.visible = false
		_drag_origin_ring.visible = false
		return
	var a := sim.grid.CellToWorld(from_cell)
	var b := sim.grid.CellToWorld(to_cell)
	var ay := sim.grid.LayerY(from_layer)
	var by := sim.grid.LayerY(to_layer)
	var col := Palette.ACCENT if valid else Palette.DANGER
	_drag_origin_ring.position = Vector3(a.x, ay + 0.08, a.y)
	_drag_origin_ring.visible = true
	var p0 := Vector3(a.x, ay + 0.14, a.y)
	var p1 := Vector3(b.x, by + 0.14, b.y)
	var diff := p1 - p0
	var length := maxf(0.15, diff.length())
	_drag_line.position = (p0 + p1) * 0.5
	if Vector2(diff.x, diff.z).length_squared() > 0.0001:
		_drag_line.look_at(p1, Vector3.UP)
		_drag_line.rotate_object_local(Vector3.UP, PI * 0.5)
	else:
		_drag_line.rotation = Vector3(0.0, 0.0, PI * 0.5)
	_drag_line.scale = Vector3(length, 1.0, 1.0)
	_drag_line_mat.albedo_color = Color(col.r, col.g, col.b, 0.75)
	_drag_line.visible = true


func _build_preview_helpers() -> void:
	_range_ring = MeshInstance3D.new()
	_range_ring.mesh = _ring_mesh(0.96, 1.0, 56)
	_range_mat = Palette.Additive(Palette.ACCENT, 0.38)
	_range_ring.material_override = _range_mat
	_range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_range_ring.visible = false
	add_child(_range_ring)

	_sec_ring = MeshInstance3D.new()
	_sec_ring.mesh = _ring_mesh(0.975, 1.0, 48)
	_sec_mat = Palette.Additive(Palette.CRYSTAL, 0.24)
	_sec_ring.material_override = _sec_mat
	_sec_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sec_ring.visible = false
	add_child(_sec_ring)

	_reach_bar = MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.22, 0.04, 1.0)
	_reach_bar.mesh = rb
	_reach_mat = Palette.Additive(Palette.ACCENT, 0.55)
	_reach_bar.material_override = _reach_mat
	_reach_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reach_bar.visible = false
	add_child(_reach_bar)

	# 3D 鬼放置全息轮廓 + 翘脚/方向指示球
	_holo_root = Node3D.new()
	_holo_root.visible = false
	add_child(_holo_root)
	_holo_body = MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.46, 0.92, 0.36)
	_holo_body.mesh = hbm
	_holo_body_mat = Palette.Additive(Palette.ACCENT, 0.34)
	_holo_body.material_override = _holo_body_mat
	_holo_body.position = Vector3(0.0, 0.50, 0.0)
	_holo_body.rotation.x = 0.32
	_holo_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo_root.add_child(_holo_body)

	_holo_foot = MeshInstance3D.new()
	var hfm := SphereMesh.new()
	hfm.radius = 0.14
	hfm.height = 0.28
	hfm.radial_segments = 10
	hfm.rings = 5
	_holo_foot.mesh = hfm
	_holo_foot_mat = Palette.Additive(Palette.ACCENT, 0.78)
	_holo_foot.material_override = _holo_foot_mat
	_holo_foot.position = Vector3(0.0, 0.18, 0.42)
	_holo_foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo_root.add_child(_holo_foot)

	# 龙门机架 3D 全息预览框（展示 1.0 × layer_height × 1.0 的空间占位）
	_holo_deck = MeshInstance3D.new()
	var hdm := BoxMesh.new()
	hdm.size = Vector3(0.94, sim.grid.layer_height, 0.94)
	_holo_deck.mesh = hdm
	_holo_deck_mat = Palette.Additive(Palette.ACCENT, 0.28)
	_holo_deck.material_override = _holo_deck_mat
	_holo_deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holo_deck.visible = false
	add_child(_holo_deck)

	# 顶升机关垂直向上光束预览
	_lift_preview = MeshInstance3D.new()
	var lpm := CylinderMesh.new()
	lpm.top_radius = 0.18
	lpm.bottom_radius = 0.12
	lpm.height = sim.grid.layer_height
	lpm.radial_segments = 14
	_lift_preview.mesh = lpm
	_lift_preview_mat = Palette.Additive(Palette.ACCENT, 0.55)
	_lift_preview.material_override = _lift_preview_mat
	_lift_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lift_preview.visible = false
	add_child(_lift_preview)

	# 拖拽引导线与起点环
	_drag_line = MeshInstance3D.new()
	var dlm := BoxMesh.new()
	dlm.size = Vector3(1.0, 0.05, 0.08)
	_drag_line.mesh = dlm
	_drag_line_mat = Palette.Additive(Palette.ACCENT, 0.75)
	_drag_line.material_override = _drag_line_mat
	_drag_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drag_line.visible = false
	add_child(_drag_line)

	_drag_origin_ring = MeshInstance3D.new()
	_drag_origin_ring.mesh = _ring_mesh(0.32, 0.44, 24)
	_drag_origin_ring.material_override = Palette.Additive(Palette.MUTED, 0.55)
	_drag_origin_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drag_origin_ring.visible = false
	add_child(_drag_origin_ring)

	# 第一人称近距物理观察指示器（实时标出鬼的翘脚受力点 / 身体点 / 倾斜方向 / 机关触头 + 3D 标签）
	_obs_foot = MeshInstance3D.new()
	var ofm := SphereMesh.new()
	ofm.radius = 0.21
	ofm.height = 0.42
	ofm.radial_segments = 14
	ofm.rings = 8
	_obs_foot.mesh = ofm
	_obs_foot_mat = Palette.Additive(Palette.ACCENT, 0.62)
	_obs_foot_mat.render_priority = 2
	_obs_foot.material_override = _obs_foot_mat
	_obs_foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_obs_foot.visible = false
	add_child(_obs_foot)

	_obs_body = MeshInstance3D.new()
	_obs_body.mesh = _ring_mesh(0.28, 0.36, 28)
	_obs_body_mat = Palette.Additive(Palette.WARN, 0.70)
	_obs_body.material_override = _obs_body_mat
	_obs_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_obs_body.visible = false
	add_child(_obs_body)

	_obs_vec = MeshInstance3D.new()
	var ovm := BoxMesh.new()
	ovm.size = Vector3(0.10, 0.055, 1.0)
	_obs_vec.mesh = ovm
	_obs_vec_mat = Palette.Glow(Palette.ACCENT, 2.0)
	_obs_vec.material_override = _obs_vec_mat
	_obs_vec.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_obs_vec.visible = false
	add_child(_obs_vec)

	_obs_head = MeshInstance3D.new()
	var ohm := SphereMesh.new()
	ohm.radius = 0.20
	ohm.height = 0.40
	ohm.radial_segments = 14
	ohm.rings = 8
	_obs_head.mesh = ohm
	_obs_head_mat = Palette.Additive(Palette.ACCENT, 0.72)
	_obs_head_mat.render_priority = 2
	_obs_head.material_override = _obs_head_mat
	_obs_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_obs_head.visible = false
	add_child(_obs_head)

	_obs_label = Label3D.new()
	_obs_label.text = ""
	_obs_label.font_size = 38
	_obs_label.pixel_size = 0.0036
	_obs_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_obs_label.modulate = Palette.ACCENT
	_obs_label.outline_modulate = Color(0.01, 0.025, 0.04, 0.96)
	_obs_label.outline_size = 10
	_obs_label.no_depth_test = true
	_obs_label.visible = false
	add_child(_obs_label)

	_target_rings.clear()
	_target_mats.clear()
	for i in 6:
		var tr := MeshInstance3D.new()
		tr.mesh = _ring_mesh(0.36, 0.48, 28)
		var tm := Palette.Additive(Palette.ACCENT, 0.6)
		tr.material_override = tm
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tr.visible = false
		add_child(tr)
		_target_rings.append(tr)
		_target_mats.append(tm)


## 悬停观察某个格子（含楼层）上的鬼、机关或装卸臂，在俯视与自由视角下均直接亮出 3D 受力点与方向。
func SetObserveCell(cell: Vector2i, layer: int = 0) -> void:
	_dismantle_hover_active = false
	_obs_cell = cell
	_obs_layer = layer
	_update_observe_gizmos()


## 拆除模式悬停高亮：亮起醒目红框（或阻挡提示）与返还金额标签。
func SetDismantleHover(cell: Vector2i, layer: int, can_remove: bool, label_text: String) -> void:
	_dismantle_hover_active = cell.x >= 0 and sim != null and sim.grid.InField(cell)
	_obs_cell = cell
	_obs_layer = layer
	_dismantle_hover_ok = can_remove
	_dismantle_hover_text = label_text
	_update_observe_gizmos()


func _hide_observe_gizmos() -> void:
	if _obs_foot != null:
		_obs_foot.visible = false
	if _obs_body != null:
		_obs_body.visible = false
	if _obs_vec != null:
		_obs_vec.visible = false
	if _obs_head != null:
		_obs_head.visible = false
	if _obs_label != null:
		_obs_label.visible = false


func _update_observe_gizmos() -> void:
	if _obs_foot == null or sim == null:
		return
	if _obs_cell.x < 0 or not sim.grid.InField(_obs_cell):
		_hide_observe_gizmos()
		return
	var ly := sim.grid.LayerY(_obs_layer)
	var pulse := 1.0 + 0.14 * sin(_now * 6.0)
	if _dismantle_hover_active:
		_obs_foot.visible = false
		_obs_vec.visible = false
		_obs_head.visible = false
		var dw := sim.grid.CellToWorld(_obs_cell)
		var dcol := Palette.DANGER if _dismantle_hover_ok else Palette.WARN
		_obs_body.visible = true
		_obs_body.position = Vector3(dw.x, ly + 0.14, dw.y)
		_obs_body.scale = Vector3(pulse * 1.45, 1.0, pulse * 1.45)
		_obs_body_mat.albedo_color = Color(dcol.r, dcol.g, dcol.b, 0.85)
		_obs_label.visible = not _dismantle_hover_text.is_empty()
		_obs_label.position = Vector3(dw.x, ly + 1.15, dw.y)
		_obs_label.text = _dismantle_hover_text
		_obs_label.modulate = dcol
		return
	var entry := sim.CellEntity(_obs_cell, _obs_layer)
	if entry.is_empty():
		_hide_observe_gizmos()
		return
	var kind := String(entry.get("kind", ""))
	var eid := int(entry.get("id", -1))
	match kind:
		Sim.KIND_GHOST:
			var g: SimGhost = sim.ghosts.get(eid)
			if g == null:
				_hide_observe_gizmos()
				return
			_obs_head.visible = false
			if g.IsRelay():
				_obs_foot.visible = false
				_obs_vec.visible = false
				_obs_body.visible = true
				_obs_body.position = Vector3(g.base.x, ly + 0.14, g.base.y)
				_obs_body.scale = Vector3(pulse * 1.4, 1.0, pulse * 1.4)
				_obs_body_mat.albedo_color = Color(0.72, 0.62, 1.0, 0.72)
				_obs_label.visible = true
				_obs_label.position = Vector3(g.base.x, ly + 1.28, g.base.y)
				_obs_label.text = "接力鬼 · 脉冲扫过自动接力"
				_obs_label.modulate = Color(0.78, 0.68, 1.0)
				return
			var fw := g.FootWorld()
			var bw := g.BodyWorld()
			var dir := g.LeanDir()
			_obs_foot.visible = not g.IsOscillate()
			_obs_foot.position = Vector3(fw.x, ly + 0.24, fw.y)
			_obs_foot.scale = Vector3.ONE * pulse
			var fcol := Palette.WARN if g.IsTopple() else Palette.ACCENT
			_obs_foot_mat.albedo_color = Color(fcol.r, fcol.g, fcol.b, 0.66)

			_obs_body.visible = true
			_obs_body.position = Vector3(bw.x, ly + 0.46, bw.y)
			_obs_body.scale = Vector3.ONE * (0.96 + 0.08 * sin(_now * 4.0))
			_obs_body_mat.albedo_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.56)

			var vlen := 0.84 if g.IsTopple() else 0.62
			var mid := g.base + dir * (vlen * 0.5)
			_obs_vec.visible = true
			_obs_vec.position = Vector3(mid.x, ly + 0.26, mid.y)
			_obs_vec.rotation.y = atan2(dir.x, dir.y)
			_obs_vec.scale = Vector3(1.0, 1.0, vlen)
			var vcol := Palette.WARN if g.IsTopple() else Palette.ACCENT
			_obs_vec_mat.albedo_color = vcol
			_obs_vec_mat.emission = vcol

			_obs_label.visible = true
			var ltag := ("L%d · " % g.layer) if g.layer > 0 else ""
			if g.IsOscillate():
				_obs_label.position = Vector3(g.base.x, ly + 1.32, g.base.y)
				_obs_label.text = ltag + "摆锤鬼 · 需锤鬼砸动连发"
				_obs_label.modulate = Palette.WARN
			elif g.IsTopple():
				_obs_label.position = Vector3(bw.x, ly + 1.32, bw.y)
				_obs_label.text = ltag + ("锤鬼 · 推背高空俯砸 →" if g.layer > 0 else "锤鬼 · 推背砸向前格 →")
				_obs_label.modulate = Palette.WARN
			elif g.IsMultiContact():
				_obs_label.position = Vector3(fw.x, ly + 0.84, fw.y)
				_obs_label.text = ltag + ("锚鬼 · 双支撑立正 ✓" if g.standing else "锚鬼 · 支撑 %d/%d（需双支撑）" % [g.last_contacts, g.contacts_required])
				_obs_label.modulate = Palette.ACCENT if g.standing else Palette.WARN
			else:
				_obs_label.position = Vector3(fw.x, ly + 0.72, fw.y)
				_obs_label.text = ltag + ("翘脚鬼 · 已立正 ✓" if g.standing else "翘脚鬼 · 顶绿球扶正")
				_obs_label.modulate = Palette.ACCENT
		Sim.KIND_MECH:
			var m: SimMechanism = sim.mechanisms.get(eid)
			if m == null:
				_hide_observe_gizmos()
				return
			_obs_foot.visible = false
			_obs_body.visible = false
			if m.IsVerticalLift():
				_obs_vec.visible = false
				_obs_head.visible = true
				_obs_head.position = Vector3(m.base.x, ly + sim.grid.layer_height + 0.08, m.base.y)
				_obs_head.scale = Vector3.ONE * pulse
				var lcol := Palette.ACCENT if m.pushing else Palette.WARN
				_obs_head_mat.albedo_color = Color(lcol.r, lcol.g, lcol.b, 0.72)
				_obs_label.visible = true
				_obs_label.position = Vector3(m.base.x, ly + 1.15, m.base.y)
				_obs_label.text = "垂直顶升 L%d 中 ✓" % (m.layer + 1) if m.pushing else "顶升机 · 缺电（拖晶入槽）"
				_obs_label.modulate = lcol
			elif m.ModifiesGhosts():
				_obs_vec.visible = false
				_obs_head.visible = true
				_obs_head.position = Vector3(m.base.x, ly + 0.52, m.base.y)
				_obs_head.scale = Vector3.ONE * (pulse * 1.1)
				_obs_head_mat.albedo_color = Color(Palette.CRYSTAL.r, Palette.CRYSTAL.g, Palette.CRYSTAL.b, 0.65)
				_obs_label.visible = true
				_obs_label.position = Vector3(m.base.x, ly + 1.08, m.base.y)
				_obs_label.text = "立体场域改写中" if m.pushing else "缺电（拖晶入槽）"
				_obs_label.modulate = Palette.CRYSTAL if m.pushing else Palette.WARN
			else:
				var dir := m.PushDir()
				var head := m.HeadWorld()
				var length := maxf(0.25, m.reach - m.min_reach)
				var mid := m.base + dir * (m.min_reach + length * 0.5)
				var pv := sim.PreviewPlacement(Sim.KIND_MECH, m.type_id, m.cell, m.facing, m.layer)
				var col := Palette.ACCENT
				var diag_tag := "推头 · 对空"
				var targets: Array = pv.get("targets", [])
				if targets.is_empty():
					col = Palette.MUTED
					diag_tag = "推头 · 未顶到同层鬼"
				elif not bool(targets[0].get("good", true)):
					col = Palette.DANGER
					diag_tag = String(targets[0].get("label", "顶错位置！"))
				elif m.pushing:
					col = Palette.ACCENT
					var role0 := String(targets[0].get("role", "foot"))
					diag_tag = "发力推背发锤 ✓" if role0 == "body" else "发力顶脚 ✓"
				else:
					col = Palette.WARN
					var role1 := String(targets[0].get("role", "foot"))
					if m.crystal_id >= 0:
						diag_tag = "槽内晶已耗尽 · 需换晶"
					else:
						diag_tag = "对准锤背 · 待插晶" if role1 == "body" else "对准脚部 · 待插晶"
				_obs_vec.visible = true
				_obs_vec.position = Vector3(mid.x, ly + 0.30, mid.y)
				_obs_vec.rotation.y = atan2(dir.x, dir.y)
				_obs_vec.scale = Vector3(1.25, 1.0, length)
				_obs_vec_mat.albedo_color = col
				_obs_vec_mat.emission = col
				_obs_head.visible = true
				_obs_head.position = Vector3(head.x, ly + 0.30, head.y)
				_obs_head.scale = Vector3.ONE * pulse
				_obs_head_mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
				_obs_label.visible = true
				_obs_label.position = Vector3(head.x, ly + 0.78, head.y)
				_obs_label.text = diag_tag
				_obs_label.modulate = col
		Sim.KIND_SWAPPER:
			var s: SimSwapper = sim.swappers.get(eid)
			if s == null:
				_hide_observe_gizmos()
				return
			var fdir := s.FacingDir()
			var front_pt := s.base + fdir * 0.85
			var back_pt := s.base - fdir * 0.85
			_obs_foot.visible = true
			_obs_foot.position = Vector3(front_pt.x, ly + 0.22, front_pt.y)
			_obs_foot.scale = Vector3.ONE * pulse
			_obs_foot_mat.albedo_color = Color(Palette.CRYSTAL.r, Palette.CRYSTAL.g, Palette.CRYSTAL.b, 0.72)
			_obs_body.visible = true
			_obs_body.position = Vector3(back_pt.x, ly + 0.14, back_pt.y)
			_obs_body.scale = Vector3.ONE * (0.95 + 0.08 * sin(_now * 4.5))
			_obs_body_mat.albedo_color = Color(Palette.WARN.r, Palette.WARN.g, Palette.WARN.b, 0.68)
			_obs_vec.visible = true
			_obs_vec.position = Vector3(s.base.x, ly + 0.24, s.base.y)
			_obs_vec.rotation.y = atan2(fdir.x, fdir.y)
			_obs_vec.scale = Vector3(1.1, 1.0, 1.55)
			_obs_vec_mat.albedo_color = Palette.CRYSTAL
			_obs_vec_mat.emission = Palette.CRYSTAL
			_obs_head.visible = false
			var spv := sim.PreviewPlacement(Sim.KIND_SWAPPER, s.type_id, s.cell, s.facing, s.layer)
			var smech := int(spv.get("mechs_in", 0))
			var sfront := bool(spv.get("front_belt", false))
			var sback := bool(spv.get("back_belt", false))
			var scol := Palette.ACCENT if (smech > 0 and sfront) else Palette.WARN
			var stag := "装卸臂 · 照看%d台 · 青前取/琥珀后吐" % smech
			if smech <= 0:
				stag = "装卸臂 · 半径内无机关（需贴近机关）"
				scol = Palette.WARN
			elif not sfront:
				stag = "装卸臂 · 缺青色前方来料带（按 R 旋转）"
				scol = Palette.WARN
			elif sback:
				stag = "装卸臂 · 照看%d台 · 前吃后吐已连通 ✓" % smech
				scol = Palette.ACCENT
			else:
				stag = "装卸臂 · 照看%d台 · 前带已通/后吐空地" % smech
				scol = Palette.CRYSTAL
			_obs_label.visible = true
			_obs_label.position = Vector3(s.base.x, ly + 1.08, s.base.y)
			_obs_label.text = stag
			_obs_label.modulate = scol
		_:
			_obs_foot.visible = false
			_obs_vec.visible = false
			_obs_head.visible = false
			_obs_label.visible = false
			var w := sim.grid.CellToWorld(_obs_cell)
			_obs_body.visible = true
			_obs_body.position = Vector3(w.x, ly + 0.12, w.y)
			_obs_body.scale = Vector3(pulse * 1.15, 1.0, pulse * 1.15)
			_obs_body_mat.albedo_color = Color(Palette.CRYSTAL.r, Palette.CRYSTAL.g, Palette.CRYSTAL.b, 0.55)


func _build_bounds() -> void:
	for n in _bounds_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_bounds_nodes.clear()
	var r := sim.grid.build_rect
	var min_w := sim.grid.CellToWorld(r.position) - Vector2(0.5, 0.5) * sim.grid.cell_size
	var max_w := sim.grid.CellToWorld(r.position + r.size - Vector2i.ONE) + Vector2(0.5, 0.5) * sim.grid.cell_size
	var mid := (min_w + max_w) * 0.5
	var span := max_w - min_w
	var mat := Palette.Additive(Palette.ACCENT, 0.34)
	var thick := 0.048
	_bounds_nodes.append(_add_bar(Vector3(mid.x, 0.06, min_w.y), Vector3(span.x + thick, 0.02, thick), mat))
	_bounds_nodes.append(_add_bar(Vector3(mid.x, 0.06, max_w.y), Vector3(span.x + thick, 0.02, thick), mat))
	_bounds_nodes.append(_add_bar(Vector3(min_w.x, 0.06, mid.y), Vector3(thick, 0.02, span.y + thick), mat))
	_bounds_nodes.append(_add_bar(Vector3(max_w.x, 0.06, mid.y), Vector3(thick, 0.02, span.y + thick), mat))


func _on_territory_expanded(_rect: Rect2i, _annexed: int) -> void:
	_build_bounds()
	_rebuild_outlaw_rings()
	_play_ring(Vector2.ZERO, float(maxi(sim.grid.build_rect.size.x, sim.grid.build_rect.size.y)) * 0.65, Palette.ACCENT, 0.9)
	if _heat != null:
		_heat.RefreshNow()


## 领地外的造物脚下打一圈红环：扩张的代价要看得见。
func RefreshOutlawRings() -> void:
	_rebuild_outlaw_rings()


func _rebuild_outlaw_rings() -> void:
	for n in _outlaw_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_outlaw_nodes.clear()
	if not sim.allow_outlaw:
		return
	for cell in sim.outlaw_cells:
		var w := sim.grid.CellToWorld(cell)
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_mesh(0.3, 0.52, 24)
		ring.position = Vector3(w.x, 0.09, w.y)
		ring.material_override = Palette.Glow(Palette.DANGER, 1.9)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_outlaw_nodes.append(ring)


func _build_center() -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh(maxf(0.1, sim.center_radius - 0.14), sim.center_radius, 72)
	ring.position = Vector3(0, 0.1, 0)
	var ring_mat := Palette.Glow(Color(0.85, 0.10, 0.16), 2.0)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	# 内护符环：更细腻地表达「中央圣域」
	var inner := MeshInstance3D.new()
	inner.mesh = _ring_mesh(maxf(0.08, sim.center_radius * 0.54), maxf(0.12, sim.center_radius * 0.58), 48)
	inner.position = Vector3(0, 0.095, 0)
	inner.material_override = Palette.Additive(Palette.DANGER, 0.24)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inner)

	var altar_art := ArtRegistry.InstantiateVisual("environment", "altar", 0.36)
	if bool(altar_art.get("ok", false)):
		var ar := altar_art["root"] as Node3D
		ar.position = Vector3(0, 0.02, 0)
		add_child(ar)

	for i in 8:
		var a := TAU * float(i) / 8.0
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.03, 0.22)
		tick.mesh = box
		tick.position = Vector3(cos(a) * (sim.center_radius - 0.34), 0.1, sin(a) * (sim.center_radius - 0.34))
		tick.rotation.y = -a
		tick.material_override = Palette.Glow(Palette.DANGER.darkened(0.1), 1.1)
		tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tick)

	var light := OmniLight3D.new()
	light.light_color = Palette.DANGER
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(0, 1.5, 0)
	add_child(light)


## 新手引导用：在目标格子上立起醒目的双环 + 能量光柱 + 跳动箭头 + 3D 大字标牌。
func ShowCellMarker(cell: Vector2i, color: Color, label_text: String = "") -> void:
	if not sim.grid.InField(cell):
		HideCellMarker()
		return
	if _tut_marker == null:
		_tut_marker = Node3D.new()
		_tut_marker.name = "TutorialBeaconPrimary"
		add_child(_tut_marker)

		_tut_marker_ring = MeshInstance3D.new()
		_tut_marker_ring.mesh = _ring_mesh(0.42, 0.58, 36)
		_tut_marker_ring.position.y = 0.06
		_tut_marker_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker.add_child(_tut_marker_ring)

		_tut_marker_ring2 = MeshInstance3D.new()
		_tut_marker_ring2.mesh = _ring_mesh(0.22, 0.34, 28)
		_tut_marker_ring2.position.y = 0.075
		_tut_marker_ring2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker.add_child(_tut_marker_ring2)

		_tut_marker_pillar = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.08
		cyl.bottom_radius = 0.36
		cyl.height = 3.6
		cyl.radial_segments = 16
		_tut_marker_pillar.mesh = cyl
		_tut_marker_pillar.position.y = 1.84
		_tut_marker_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker.add_child(_tut_marker_pillar)

		_tut_marker_chevron = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.28
		cone.bottom_radius = 0.02
		cone.height = 0.48
		cone.radial_segments = 4
		_tut_marker_chevron.mesh = cone
		_tut_marker_chevron.position.y = 1.78
		_tut_marker_chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker.add_child(_tut_marker_chevron)

		_tut_marker_label = Label3D.new()
		_tut_marker_label.font_size = 44
		_tut_marker_label.pixel_size = 0.0038
		_tut_marker_label.position.y = 3.05
		_tut_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tut_marker_label.outline_modulate = Color(0.015, 0.025, 0.04, 0.98)
		_tut_marker_label.outline_size = 11
		_tut_marker_label.no_depth_test = true
		_tut_marker.add_child(_tut_marker_label)

		_tut_marker_light = OmniLight3D.new()
		_tut_marker_light.position.y = 1.25
		_tut_marker_light.omni_range = 3.8
		_tut_marker_light.light_energy = 1.45
		_tut_marker.add_child(_tut_marker_light)

	var w := sim.grid.CellToWorld(cell)
	_tut_marker.position = Vector3(w.x, 0.0, w.y)
	_tut_marker_ring.material_override = Palette.Glow(color, 2.5)
	_tut_marker_ring2.material_override = Palette.Glow(color.lightened(0.28), 2.8)
	_tut_marker_pillar.material_override = Palette.Additive(color, 0.30)
	_tut_marker_chevron.material_override = Palette.Glow(color.lightened(0.20), 2.6)
	_tut_marker_light.light_color = color
	_tut_marker_label.text = label_text
	_tut_marker_label.modulate = color.lightened(0.32)
	_tut_marker_label.visible = not label_text.is_empty()
	_tut_marker.visible = true
	_tut_marker_t = 0.0


## 新手引导次级目标信标（例如同时标出「① 拿起充能晶」与「② 拖进机关槽」并画一条发光引导连线）。
func ShowSecondaryCellMarker(cell: Vector2i, color: Color, label_text: String = "", connect_from: Vector2i = Vector2i(-999, -999)) -> void:
	if not sim.grid.InField(cell):
		HideSecondaryCellMarker()
		return
	if _tut_marker2 == null:
		_tut_marker2 = Node3D.new()
		_tut_marker2.name = "TutorialBeaconSecondary"
		add_child(_tut_marker2)

		_tut_marker2_ring = MeshInstance3D.new()
		_tut_marker2_ring.mesh = _ring_mesh(0.38, 0.52, 32)
		_tut_marker2_ring.position.y = 0.06
		_tut_marker2_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker2.add_child(_tut_marker2_ring)

		_tut_marker2_pillar = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.28
		cyl.height = 2.8
		cyl.radial_segments = 14
		_tut_marker2_pillar.mesh = cyl
		_tut_marker2_pillar.position.y = 1.44
		_tut_marker2_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker2.add_child(_tut_marker2_pillar)

		_tut_marker2_chevron = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.22
		cone.bottom_radius = 0.02
		cone.height = 0.38
		cone.radial_segments = 4
		_tut_marker2_chevron.mesh = cone
		_tut_marker2_chevron.position.y = 1.55
		_tut_marker2_chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tut_marker2.add_child(_tut_marker2_chevron)

		_tut_marker2_label = Label3D.new()
		_tut_marker2_label.font_size = 42
		_tut_marker2_label.pixel_size = 0.0036
		_tut_marker2_label.position.y = 0.78
		_tut_marker2_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tut_marker2_label.outline_modulate = Color(0.015, 0.025, 0.04, 0.98)
		_tut_marker2_label.outline_size = 10
		_tut_marker2_label.no_depth_test = true
		_tut_marker2.add_child(_tut_marker2_label)

	var w := sim.grid.CellToWorld(cell)
	_tut_marker2.position = Vector3(w.x, 0.0, w.y)
	_tut_marker2_ring.material_override = Palette.Glow(color, 2.2)
	_tut_marker2_pillar.material_override = Palette.Additive(color, 0.24)
	_tut_marker2_chevron.material_override = Palette.Glow(color.lightened(0.22), 2.4)
	_tut_marker2_label.text = label_text
	_tut_marker2_label.modulate = color.lightened(0.28)
	_tut_marker2_label.visible = not label_text.is_empty()
	if sim.grid.InField(connect_from) and connect_from != cell:
		var away := (w - sim.grid.CellToWorld(connect_from)).normalized()
		_tut_marker2_label.position.x = away.x * 0.55
		_tut_marker2_label.position.z = away.y * 0.55
	else:
		_tut_marker2_label.position.x = 0.0
		_tut_marker2_label.position.z = 0.0
	_tut_marker2.visible = true

	if sim.grid.InField(connect_from) and connect_from != cell:
		if _tut_beam == null:
			_tut_beam = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 0.08, 0.12)
			_tut_beam.mesh = bm
			_tut_beam_mat = Palette.Additive(color, 0.72)
			_tut_beam.material_override = _tut_beam_mat
			_tut_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_tut_beam)
		var a := sim.grid.CellToWorld(connect_from)
		var b := w
		var d := b - a
		var mid := (a + b) * 0.5
		_tut_beam.position = Vector3(mid.x, 0.36, mid.y)
		_tut_beam.rotation.y = atan2(-d.y, d.x)
		_tut_beam.scale = Vector3(maxf(0.15, d.length()), 1.0, 1.0)
		_tut_beam_mat.albedo_color = Color(color.r, color.g, color.b, 0.72)
		_tut_beam.visible = true
	elif _tut_beam != null:
		_tut_beam.visible = false


func HideSecondaryCellMarker() -> void:
	if _tut_marker2 != null:
		_tut_marker2.visible = false
	if _tut_beam != null:
		_tut_beam.visible = false


func HideCellMarker() -> void:
	if _tut_marker != null:
		_tut_marker.visible = false
	HideSecondaryCellMarker()


func _build_select_marker() -> void:
	_select_marker = MeshInstance3D.new()
	_select_marker.mesh = _ring_mesh(0.38, 0.52, 32)
	_select_marker.material_override = Palette.Glow(Palette.ACCENT, 2.0)
	_select_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_select_marker.visible = false
	add_child(_select_marker)


## 选中某个格子（含楼层）上的实体：脚下打一个脉动青环并亮出射程 / 服务半径。
func SetSelection(cell: Vector2i, layer: int = 0) -> void:
	_selected_cell = cell
	_selected_layer = layer
	if _select_marker == null:
		return
	if cell.x < 0 or cell.y < 0:
		_select_marker.visible = false
		_sync_selection_range()
		return
	var w := sim.grid.CellToWorld(cell)
	_select_marker.position = Vector3(w.x, sim.grid.LayerY(layer) + 0.07, w.y)
	_select_marker.visible = true
	_select_t = 0.0
	_sync_selection_range()


func ClearSelection() -> void:
	_selected_cell = Vector2i(-999, -999)
	_selected_layer = 0
	if _select_marker != null:
		_select_marker.visible = false
	_sync_selection_range()


func _build_avatar() -> void:
	_avatar = Node3D.new()
	_avatar.name = "GhostAvatar"
	_avatar.visible = false
	add_child(_avatar)

	var art := ArtRegistry.InstantiateVisual("avatar", "player_ghost", 1.25)
	if bool(art.get("ok", false)):
		_avatar.add_child(art["root"] as Node3D)
		ArtRegistry.PlayAnim(art.get("anim") as AnimationPlayer, "idle")
	else:
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.34
		sphere.height = 0.78
		sphere.radial_segments = 20
		sphere.rings = 12
		body.mesh = sphere
		body.position.y = 0.62
		body.material_override = Palette.Glow(Color(0.70, 0.92, 1.0), 1.15)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_avatar.add_child(body)

		var tail := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.32
		cone.bottom_radius = 0.05
		cone.height = 0.66
		cone.radial_segments = 16
		tail.mesh = cone
		tail.position.y = 0.08
		tail.material_override = Palette.Glow(Color(0.56, 0.84, 1.0), 0.9)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_avatar.add_child(tail)

		for ex in [-0.12, 0.12]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.052
			eye_mesh.height = 0.104
			eye.mesh = eye_mesh
			eye.position = Vector3(float(ex), 0.70, 0.28)
			eye.material_override = Palette.Solid(Color(0.02, 0.05, 0.07), 0.0, 0.4)
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_avatar.add_child(eye)

	_avatar_ring = MeshInstance3D.new()
	_avatar_ring.mesh = _ring_mesh(0.44, 0.56, 32)
	_avatar_ring_mat = Palette.Additive(Palette.ACCENT, 0.34)
	_avatar_ring.material_override = _avatar_ring_mat
	_avatar_ring.position.y = 0.03
	_avatar_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_avatar.add_child(_avatar_ring)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.9, 1.0)
	glow.light_energy = 0.55
	glow.omni_range = 3.2
	glow.position.y = 0.9
	_avatar.add_child(glow)

	var tag := Label3D.new()
	tag.text = "主角"
	tag.font_size = 48
	tag.pixel_size = 0.008
	tag.position.y = 1.55
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(0.72, 0.94, 1.0, 0.9)
	tag.outline_modulate = Color(0.01, 0.03, 0.05, 0.9)
	tag.outline_size = 10
	tag.no_depth_test = true
	_avatar.add_child(tag)


func _build_held_preview() -> void:
	_held_preview = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.2
	mesh.height = 0.42
	mesh.radial_segments = 4
	mesh.rings = 2
	_held_preview.mesh = mesh
	_held_preview_mat = Palette.Additive(Palette.CRYSTAL, 0.6)
	_held_preview.material_override = _held_preview_mat
	_held_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held_preview.visible = false
	add_child(_held_preview)


func SetHeldPreview(cell: Vector2i, valid: bool, layer: int = 0) -> void:
	if _held_preview == null:
		return
	if cell.x < 0 or sim.held_crystal < 0:
		_held_preview.visible = false
		return
	var w := sim.grid.CellToWorld(cell)
	_held_preview.position = Vector3(w.x, sim.grid.LayerY(layer) + 0.58, w.y)
	var col := Palette.CRYSTAL
	var c: SimCrystal = sim.crystals.get(sim.held_crystal)
	if c != null:
		col = Color(String(c.def.get("geometry", {}).get("color", "#4fe0c4")))
	if not valid:
		col = Palette.DANGER
	_held_preview_mat.albedo_color = Color(col.r, col.g, col.b, 0.55 if valid else 0.4)
	_held_preview.visible = true


## 撑鬼的支撑连杆：每 0.1 秒从 Sim.links 同步一次（按真实楼层高度定位）。
func _update_links() -> void:
	var count: int = sim.links.size()
	for i in _link_nodes.size():
		var n: MeshInstance3D = _link_nodes[i]
		if is_instance_valid(n):
			n.visible = i < count
	for i in count:
		var link: Dictionary = sim.links[i]
		var from_g: SimGhost = sim.ghosts.get(int(link.get("from", -1)))
		var to_g: SimGhost = sim.ghosts.get(int(link.get("to", -1)))
		if from_g == null or to_g == null:
			continue
		var node := _ensure_link_node(i)
		var a := from_g.base
		var b := to_g.base
		var mid := (a + b) * 0.5
		var d := b - a
		node.position = Vector3(mid.x, sim.grid.LayerY(from_g.layer) + 0.52, mid.y)
		node.rotation.y = atan2(-d.y, d.x)
		node.scale = Vector3(maxf(0.2, d.length()), 1.0, 1.0)
		node.visible = (not _slice_mode) or from_g.layer <= _active_layer


func _ensure_link_node(index: int) -> MeshInstance3D:
	while _link_nodes.size() <= index:
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 0.05, 0.05)
		node.mesh = box
		node.material_override = Palette.Glow(Palette.ACCENT, 1.6)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_link_nodes.append(node)
	return _link_nodes[index]


## 能量传递短光束（支持同层 2D 与跨层 3D 斜向射束：鬼 → 晶充能 / 搬运手 → 机关）。
func _play_arc(from_pos: Vector2, to_pos: Vector2, color: Color, dur: float = 0.32, y: float = 0.45) -> void:
	_play_arc3(Vector3(from_pos.x, y, from_pos.y), Vector3(to_pos.x, y, to_pos.y), color, dur)


func _play_arc3(from_p: Vector3, to_p: Vector3, color: Color, dur: float = 0.32) -> void:
	var slot: Dictionary = {}
	for item in _arcs:
		if float(item["life"]) <= 0.0:
			slot = item
			break
	if slot.is_empty():
		if _arcs.size() >= 18:
			return
		var node := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 0.055, 0.055)
		node.mesh = box
		var mat := Palette.Additive(color, 0.8)
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		slot = {"node": node, "mat": mat, "life": 0.0, "dur": dur, "col": color}
		_arcs.append(slot)
	var d := to_p - from_p
	var dist := d.length()
	if dist < 0.08:
		return
	var mid := (from_p + to_p) * 0.5
	var n: MeshInstance3D = slot["node"]
	n.position = mid
	if Vector2(d.x, d.z).length_squared() > 0.0001:
		n.look_at(to_p, Vector3.UP)
		n.rotate_object_local(Vector3.UP, PI * 0.5)
	else:
		n.rotation = Vector3(0.0, 0.0, PI * 0.5)
	n.scale = Vector3(dist, 1.0, 1.0)
	n.visible = true
	slot["life"] = dur
	slot["dur"] = dur
	slot["col"] = color
	(slot["mat"] as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.85)


func _update_arcs(dt: float) -> void:
	for item in _arcs:
		var life := float(item["life"])
		if life <= 0.0:
			continue
		life -= dt
		item["life"] = life
		var n: MeshInstance3D = item["node"]
		if life <= 0.0:
			n.visible = false
		else:
			var t := clampf(life / maxf(0.01, float(item["dur"])), 0.0, 1.0)
			var c: Color = item["col"]
			(item["mat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, t * 0.85)


## 越线抹杀时的金色垂直光柱（一拱全爆的瞬时视觉重击）。
func _play_pillar(pos: Vector2, color: Color, dur: float = 0.42) -> void:
	var slot: Dictionary = {}
	for item in _pillars:
		if float(item["life"]) <= 0.0:
			slot = item
			break
	if slot.is_empty():
		if _pillars.size() >= 10:
			return
		var node := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.16
		cyl.bottom_radius = 0.34
		cyl.height = 4.6
		cyl.radial_segments = 14
		node.mesh = cyl
		var mat := Palette.Additive(color, 0.7)
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		slot = {"node": node, "mat": mat, "life": 0.0, "dur": dur, "col": color}
		_pillars.append(slot)
	var n: MeshInstance3D = slot["node"]
	n.position = Vector3(pos.x, 2.3, pos.y)
	n.scale = Vector3.ONE
	n.visible = true
	slot["life"] = dur
	slot["dur"] = dur
	slot["col"] = color
	(slot["mat"] as StandardMaterial3D).albedo_color = Color(color.r, color.g, color.b, 0.72)


func _update_pillars(dt: float) -> void:
	for item in _pillars:
		var life := float(item["life"])
		if life <= 0.0:
			continue
		life -= dt
		item["life"] = life
		var n: MeshInstance3D = item["node"]
		if life <= 0.0:
			n.visible = false
		else:
			var t := clampf(life / maxf(0.01, float(item["dur"])), 0.0, 1.0)
			var c: Color = item["col"]
			n.scale = Vector3(1.0 + (1.0 - t) * 0.9, 0.6 + t * 0.6, 1.0 + (1.0 - t) * 0.9)
			(item["mat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, t * 0.72)


## 魅正在啃食越界造物时画一条红色咬合线。
func _update_chew_lines() -> void:
	var active := 0
	for eid in sim.enemies:
		var e: SimEnemy = sim.enemies[eid]
		if e.chew_cell.x < 0 or e.attack_timer <= 0.0:
			continue
		while _chew_lines.size() <= active:
			var line := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 0.07, 0.07)
			line.mesh = bm
			line.material_override = Palette.Glow(Palette.DANGER, 2.2)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(line)
			_chew_lines.append(line)
		var tp := sim.grid.CellToWorld(e.chew_cell)
		var d := tp - e.pos
		var mid := (tp + e.pos) * 0.5
		var n: MeshInstance3D = _chew_lines[active]
		n.position = Vector3(mid.x, 0.42, mid.y)
		n.rotation.y = atan2(-d.y, d.x)
		n.scale = Vector3(maxf(0.15, d.length()), 1.0, 1.0)
		n.visible = true
		active += 1
	for i in range(active, _chew_lines.size()):
		(_chew_lines[i] as MeshInstance3D).visible = false


func _on_ghost_struck(striker_id: int, target_id: int, pos: Vector2, helps: bool) -> void:
	var sg: SimGhost = sim.ghosts.get(striker_id)
	var tg: SimGhost = sim.ghosts.get(target_id)
	var hy := (sim.grid.LayerY(tg.layer) + 0.08) if tg != null else 0.08
	var col := Palette.ACCENT if helps else Palette.WARN
	_play_ring(pos, 1.75, col, 0.40, hy)
	if sg != null and tg != null:
		var from_p := Vector3(sg.base.x, sim.grid.LayerY(sg.layer) + 0.72, sg.base.y)
		var to_p := Vector3(tg.base.x, sim.grid.LayerY(tg.layer) + 0.56, tg.base.y)
		_play_arc3(from_p, to_p, col, 0.36)


func _on_crystal_charged(ghost_id: int, crystal_id: int, from_pos: Vector2, to_pos: Vector2, _amount: float) -> void:
	var g: SimGhost = sim.ghosts.get(ghost_id)
	var c: SimCrystal = sim.crystals.get(crystal_id)
	var from_y := (sim.grid.LayerY(g.layer) + 0.65) if g != null else 0.55
	var to_p := sim.CrystalWorld3(c) if c != null else Vector3(to_pos.x, 0.42, to_pos.y)
	_play_arc3(Vector3(from_pos.x, from_y, from_pos.y), to_p, Palette.CRYSTAL, 0.36)


func _process(delta: float) -> void:
	if (_tut_marker != null and _tut_marker.visible) or (_tut_marker2 != null and _tut_marker2.visible):
		_tut_marker_t += delta
		var s := 1.0 + 0.16 * sin(_tut_marker_t * 5.0)
		var s_in := 1.0 - 0.10 * sin(_tut_marker_t * 5.0)
		var bob := 0.20 * sin(_tut_marker_t * 4.2)
		if _tut_marker != null and _tut_marker.visible:
			if _tut_marker_ring != null:
				_tut_marker_ring.scale = Vector3(s, 1.0, s)
			if _tut_marker_ring2 != null:
				_tut_marker_ring2.scale = Vector3(s_in, 1.0, s_in)
			if _tut_marker_chevron != null:
				_tut_marker_chevron.position.y = 1.78 + bob
				_tut_marker_chevron.rotation.y += delta * 2.2
			if _tut_marker_label != null:
				_tut_marker_label.position.y = 3.05 + bob * 0.45
		if _tut_marker2 != null and _tut_marker2.visible:
			if _tut_marker2_ring != null:
				_tut_marker2_ring.scale = Vector3(s, 1.0, s)
			if _tut_marker2_chevron != null:
				_tut_marker2_chevron.position.y = 1.00 - bob * 0.45
				_tut_marker2_chevron.rotation.y -= delta * 2.0
			if _tut_marker2_label != null:
				_tut_marker2_label.position.y = 0.78 - bob * 0.28
		if _tut_beam != null and _tut_beam.visible and _tut_beam_mat != null:
			_tut_beam_mat.albedo_color.a = 0.45 + 0.35 * (0.5 + 0.5 * sin(_tut_marker_t * 6.5))
	if _select_marker != null and _select_marker.visible:
		_select_t += delta
		var s2 := 1.0 + 0.08 * sin(_select_t * 4.5)
		_select_marker.scale = Vector3(s2, 1.0, s2)


func _ring_mesh(inner: float, outer: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0i := Vector3(cos(a0) * inner, 0.0, sin(a0) * inner)
		var p1i := Vector3(cos(a1) * inner, 0.0, sin(a1) * inner)
		var p0o := Vector3(cos(a0) * outer, 0.0, sin(a0) * outer)
		var p1o := Vector3(cos(a1) * outer, 0.0, sin(a1) * outer)
		_add_tri(st, p0i, p0o, p1o)
		_add_tri(st, p0i, p1o, p1i)
	return st.commit()


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.add_vertex(c)


func _build_spawn_markers() -> void:
	_markers.clear()
	_marker_mats.clear()
	_route_lanes.clear()
	for i in 12:
		var mat := Palette.Additive(Palette.DANGER, 0.38)
		var pillar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 1.15, 0.12)
		pillar.mesh = box
		pillar.material_override = mat
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var orb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.14
		sphere.height = 0.28
		sphere.radial_segments = 10
		sphere.rings = 5
		orb.mesh = sphere
		orb.material_override = mat
		orb.position = Vector3(0, 0.62, 0)
		pillar.add_child(orb)
		pillar.visible = false
		add_child(pillar)
		_markers.append(pillar)
		_marker_mats.append(mat)

		# 地面魅行进路线：从刷怪点直指中央保护区的流光轨道 + 4 组向心滑动的方向箭头
		var lane_root := Node3D.new()
		lane_root.visible = false
		add_child(lane_root)

		var line_mat := Palette.Additive(Palette.DANGER, 0.24)
		line_mat.render_priority = 1
		var line := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.12, 0.014, 1.0)
		line.mesh = lm
		line.material_override = line_mat
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane_root.add_child(line)

		var chev_mat := Palette.Additive(Palette.DANGER, 0.62)
		chev_mat.render_priority = 2
		var chevrons: Array = []
		var wing_mesh := BoxMesh.new()
		wing_mesh.size = Vector3(0.30, 0.022, 0.075)
		for k in 4:
			var ch := Node3D.new()
			for side in [-1.0, 1.0]:
				var w := MeshInstance3D.new()
				w.mesh = wing_mesh
				w.material_override = chev_mat
				w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				w.position = Vector3(0.10 * side, 0.0, -0.08)
				w.rotation.y = 0.68 * side
				ch.add_child(w)
			lane_root.add_child(ch)
			chevrons.append(ch)

		_route_lanes.append({
			"root": lane_root,
			"line": line,
			"line_mat": line_mat,
			"chev_mat": chev_mat,
			"chevrons": chevrons,
		})


func _update_spawn_markers() -> void:
	var specs: Array = []
	var is_prep := sim.waves.state == SimWaves.PREP
	var is_combat := sim.waves.state == SimWaves.SPAWNING or sim.waves.state == SimWaves.ACTIVE
	if is_prep:
		var wave := sim.NextWave()
		for grp in wave.get("groups", []):
			specs.append_array(_marker_specs(grp))
	elif is_combat and sim.waves.next_index >= 0 and sim.waves.next_index < sim.waves.defs.size():
		var active_wave: Dictionary = sim.waves.defs[sim.waves.next_index]
		for grp in active_wave.get("groups", []):
			specs.append_array(_marker_specs(grp))
	var shown := mini(specs.size(), _markers.size())
	var intensity := 1.0 if is_prep else 0.45
	var pulse := (0.28 + 0.16 * sin(_now * 3.4)) * intensity
	var outer_r := minf(sim.spawn_radius, maxf(6.7, sim.grid.FieldRadius() * 0.78))
	var inner_r := sim.center_radius + 0.22
	var lane_len := maxf(1.2, outer_r - inner_r)

	for i in _markers.size():
		var marker: MeshInstance3D = _markers[i]
		var lane: Dictionary = _route_lanes[i]
		var lane_root: Node3D = lane["root"]
		if i >= shown:
			marker.visible = false
			lane_root.visible = false
			continue
		var spec: Dictionary = specs[i]
		var angle: float = spec["angle"]
		var dir_out := Vector2(cos(angle), sin(angle))
		var is_boss := bool(spec.get("boss", false))
		var col: Color = Palette.DANGER
		if is_boss:
			col = Color(1.0, 0.86, 0.42)
		elif bool(spec["armored"]):
			col = Palette.WARN

		marker.position = Vector3(dir_out.x * outer_r, 0.56, dir_out.y * outer_r)
		marker.visible = is_prep
		marker.scale = Vector3(1.5, 1.8, 1.5) if is_boss else Vector3.ONE
		var mat: StandardMaterial3D = _marker_mats[i]
		mat.albedo_color = Color(col.r, col.g, col.b, pulse)

		# 对齐从外圈刷怪点指向中央红圈的地面行进路线
		var mid_r := (outer_r + inner_r) * 0.5
		lane_root.visible = true
		lane_root.position = Vector3(dir_out.x * mid_r, 0.048, dir_out.y * mid_r)
		# 本地 +Z 指向中央 (-dir_out)
		lane_root.rotation.y = atan2(-dir_out.x, -dir_out.y)

		var line: MeshInstance3D = lane["line"]
		line.scale = Vector3(1.6 if is_boss else 1.0, 1.0, lane_len)
		var lmat: StandardMaterial3D = lane["line_mat"]
		lmat.albedo_color = Color(col.r, col.g, col.b, (0.20 + 0.08 * sin(_now * 3.0)) * intensity)

		var cmat: StandardMaterial3D = lane["chev_mat"]
		cmat.albedo_color = Color(col.r, col.g, col.b, (0.58 + 0.22 * sin(_now * 4.2)) * intensity)
		var chevs: Array = lane["chevrons"]
		var flow_speed := 0.44 if is_boss else 0.58
		for k in chevs.size():
			var t := fmod(_now * flow_speed + float(k) / float(chevs.size()), 1.0)
			var ch: Node3D = chevs[k]
			ch.position = Vector3(0.0, 0.01, -lane_len * 0.5 + t * lane_len)
			var edge_fade := clampf(minf(t * 5.0, (1.0 - t) * 5.0), 0.25, 1.0)
			var s_sc := (1.35 if is_boss else 1.0) * edge_fade
			ch.scale = Vector3(s_sc, 1.0, s_sc)


func _marker_specs(grp: Dictionary) -> Array:
	var center := deg_to_rad(float(grp.get("center_deg", 90.0)))
	var arc := float(grp.get("arc_deg", 0.0))
	var armored := float(grp.get("armor", 1.0)) < 0.8
	var boss := bool(grp.get("boss", false))
	var out: Array = []
	if arc <= 0.1:
		out.append({"angle": center, "armored": armored, "boss": boss})
	elif arc >= 359.0:
		for k in 4:
			out.append({"angle": TAU * float(k) / 4.0, "armored": armored, "boss": boss})
	else:
		out.append({"angle": center, "armored": armored, "boss": boss})
		out.append({"angle": center - deg_to_rad(arc) * 0.5, "armored": armored, "boss": boss})
		out.append({"angle": center + deg_to_rad(arc) * 0.5, "armored": armored, "boss": boss})
	return out


func _build_cursor() -> void:
	_cursor = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.92, 0.92)
	_cursor.mesh = plane
	_cursor_mat = Palette.Additive(Palette.ACCENT, 0.3)
	_cursor.material_override = _cursor_mat
	_cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor.visible = false
	add_child(_cursor)

	_arrow = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.03, 0.34)
	_arrow.mesh = box
	_arrow_mat = Palette.Additive(Palette.ACCENT, 0.88)
	_arrow.material_override = _arrow_mat
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.visible = false
	add_child(_arrow)


func _add_bar(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	bar.mesh = box
	bar.material_override = mat
	bar.position = pos
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)
	return bar


func _facing_dir(facing: int) -> Vector2:
	match posmod(facing, 4):
		0:
			return Vector2(1, 0)
		1:
			return Vector2(0, 1)
		2:
			return Vector2(-1, 0)
	return Vector2(0, -1)


# ---------------------------------------------------------------------------
# 实体视图同步：WorldRestored 走全量重建，常规建造 / 拆 / 挪 / 换晶走增量对账，
# 绝不销毁存活节点，更绝不触碰 _enemy_nodes（避免切晶/建造导致敌人闪烁重播）。
# ---------------------------------------------------------------------------

func _rebuild_all() -> void:
	for dict in [_ghost_nodes, _mech_nodes, _crystal_nodes, _swapper_nodes, _belt_nodes, _deck_nodes, _enemy_nodes, _mystery_nodes]:
		for id in dict:
			var n = dict[id]
			if is_instance_valid(n):
				n.queue_free()
		dict.clear()
	_dmg_flash_gate.clear()

	_reconcile_entities()
	for id in sim.enemies:
		var ev := EnemyView.new()
		ev.Bind(sim, id)
		add_child(ev)
		_enemy_nodes[id] = ev


## 增量对账静态与物流实体（含龙门机架）：只新增缺失 ID、释放已删除 ID，保持已有节点与全部敌人节点原封不动。
func _reconcile_entities() -> void:
	_reconcile_dict(sim.decks, _deck_nodes, func(id: int):
		var dv := DeckView.new()
		dv.Bind(sim, id)
		return dv)
	_reconcile_dict(sim.ghosts, _ghost_nodes, func(id: int):
		var gv := GhostView.new()
		gv.Bind(sim, id)
		return gv)
	_reconcile_dict(sim.mechanisms, _mech_nodes, func(id: int):
		var mv := MechanismView.new()
		mv.Bind(sim, id)
		return mv)
	_reconcile_dict(sim.belts, _belt_nodes, func(id: int):
		var bv := BeltView.new()
		bv.Bind(sim, id)
		return bv)
	_reconcile_dict(sim.crystals, _crystal_nodes, func(id: int):
		var cv := CrystalView.new()
		cv.Bind(sim, id)
		return cv)
	_reconcile_dict(sim.swappers, _swapper_nodes, func(id: int):
		var sv := SwapperView.new()
		sv.Bind(sim, id)
		return sv)
	_rebuild_outlaw_rings()
	if _heat != null:
		_heat.RefreshNow()


func _reconcile_dict(source: Dictionary, nodes: Dictionary, factory: Callable) -> void:
	for id in nodes.keys():
		if not source.has(id):
			var old = nodes[id]
			if is_instance_valid(old):
				old.queue_free()
			nodes.erase(id)
	for id in source:
		if not nodes.has(id) or not is_instance_valid(nodes[id]):
			var node: Node3D = factory.call(id)
			add_child(node)
			nodes[id] = node


func _update_mystery_beacons() -> void:
	if sim == null or _codex == null:
		return
	var featured: Array = sim.level.get("featured_ghosts", [])
	var wanted: Dictionary = {}
	for gid in sim.ghosts:
		var g: SimGhost = sim.ghosts[gid]
		if featured.has(g.type_id) and not _codex.IsGhostDiscovered(g.type_id):
			wanted[gid] = g
	for gid in _mystery_nodes.keys():
		if not wanted.has(gid):
			var old: Node3D = _mystery_nodes[gid]
			if is_instance_valid(old):
				old.queue_free()
			_mystery_nodes.erase(gid)
	var bob := sin(_now * 3.0) * 0.12
	var pulse := 1.0 + 0.10 * sin(_now * 3.6)
	for gid in wanted:
		var g: SimGhost = wanted[gid]
		var marker: Node3D = _mystery_nodes.get(gid)
		if marker == null or not is_instance_valid(marker):
			marker = _make_mystery_beacon(g)
			add_child(marker)
			_mystery_nodes[gid] = marker
		marker.position = Vector3(g.base.x, sim.grid.LayerY(g.layer), g.base.y)
		marker.visible = (not _slice_mode) or g.layer <= _active_layer
		var lbl := marker.get_node_or_null("QLabel") as Label3D
		if lbl != null:
			lbl.position.y = 1.65 + bob
		var ring := marker.get_node_or_null("QRing") as MeshInstance3D
		if ring != null:
			ring.scale = Vector3(pulse, 1.0, pulse)


func _make_mystery_beacon(g: SimGhost) -> Node3D:
	var root := Node3D.new()
	var ring := MeshInstance3D.new()
	ring.name = "QRing"
	ring.mesh = _ring_mesh(0.46, 0.54, 28)
	ring.material_override = Palette.Glow(Palette.WARN, 1.5)
	ring.position.y = 0.06
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	var tag_map := {
		"waver": "翘脚鬼 · 顶脚立正",
		"relay": "接力鬼 · 脉冲触发",
		"hammer": "锤鬼 · 推背前砸",
		"pendulum": "摆锤鬼 · 挨砸连发",
		"anchor": "锚鬼 · 双支撑立正",
	}
	var lbl := Label3D.new()
	lbl.name = "QLabel"
	lbl.text = String(tag_map.get(g.type_id, String(g.def.get("name", g.type_id))))
	lbl.font_size = 38
	lbl.pixel_size = 0.0042
	lbl.position.y = 1.65
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1.0, 0.90, 0.56)
	lbl.outline_modulate = Color(0.02, 0.03, 0.05, 0.95)
	lbl.outline_size = 10
	lbl.no_depth_test = true
	root.add_child(lbl)
	return root


func _on_structure_changed(_kind: String, _id: int, _cell: Vector2i) -> void:
	_reconcile_entities()


func _on_structure_changed_removed(_kind: String, _id: int) -> void:
	_reconcile_entities()


func _on_moved(_kind: String, _id: int, _from_cell: Vector2i, _to_cell: Vector2i) -> void:
	_reconcile_entities()


func _on_rotated(_kind: String, _id: int, cell: Vector2i, _facing: int) -> void:
	_play_ring(sim.grid.CellToWorld(cell), 1.1, Palette.ACCENT, 0.25)
	if _heat != null:
		_heat.RefreshNow()
	if cell == _selected_cell:
		_sync_selection_range()


func _on_swapper_worked(swapper_id: int, mech_id: int, _crystal_id: int) -> void:
	var s: SimSwapper = sim.swappers.get(swapper_id)
	var m: SimMechanism = sim.mechanisms.get(mech_id)
	if s != null:
		var sy := sim.grid.LayerY(s.layer)
		_play_ring(s.base, 0.9, Palette.CRYSTAL, 0.35, sy + 0.06)
		if m != null:
			var my := sim.grid.LayerY(m.layer)
			_play_arc3(Vector3(s.base.x, sy + 0.85, s.base.y), Vector3(m.base.x, my + 0.65, m.base.y), Palette.WARN, 0.34)
	if _heat != null:
		_heat.RefreshNow()


func _on_crystal_moved(_mech_id: int, _crystal_id: int) -> void:
	# CrystalView 每帧直接同步插槽/地面/手持/带面坐标，绝不重建实体或敌人节点！
	if _heat != null:
		_heat.RefreshNow()


func _on_enemy_spawned(enemy_id: int, _pos: Vector2, _hp: float) -> void:
	if _enemy_nodes.has(enemy_id):
		return
	var ev := EnemyView.new()
	ev.Bind(sim, enemy_id)
	add_child(ev)
	_enemy_nodes[enemy_id] = ev


func _on_enemy_damaged(enemy_id: int, _hp: float) -> void:
	var last := float(_dmg_flash_gate.get(enemy_id, -10.0))
	if _now - last < 0.18:
		return
	_dmg_flash_gate[enemy_id] = _now
	var ev: EnemyView = _enemy_nodes.get(enemy_id)
	if ev != null and is_instance_valid(ev):
		ev.FlashHit()


func _on_enemy_killed(enemy_id: int, pos: Vector2, by_clear: bool) -> void:
	var ev: EnemyView = _enemy_nodes.get(enemy_id)
	if ev != null and is_instance_valid(ev):
		ev.queue_free()
	_enemy_nodes.erase(enemy_id)
	_dmg_flash_gate.erase(enemy_id)
	if by_clear:
		_play_ring(pos, 3.0, Palette.WARN, 0.52)
		_play_ring(pos, 1.55, Color(1.0, 0.98, 0.88), 0.32)
		_play_pillar(pos, Palette.WARN, 0.48)
	else:
		_play_ring(pos, 1.25, Palette.ENEMY, 0.30)


func _on_enemy_breached(enemy_id: int, _total: int) -> void:
	var ev: EnemyView = _enemy_nodes.get(enemy_id)
	var pos := Vector2.ZERO
	if ev != null and is_instance_valid(ev):
		pos = Vector2(ev.position.x, ev.position.z)
		ev.queue_free()
	_enemy_nodes.erase(enemy_id)
	_dmg_flash_gate.erase(enemy_id)
	_play_ring(pos, 1.8, Palette.DANGER, 0.45)


func _on_pulse(ghost_id: int, pos: Vector2, _amplitude: float, _period: float) -> void:
	var g: SimGhost = sim.ghosts.get(ghost_id)
	var range_units := g.EffRange() if g != null else 6.0
	var col := Palette.GHOST
	var hy := 0.055
	if g != null:
		col = Color(String(g.def.get("geometry", {}).get("glow", "#79d4ff")))
		hy = sim.grid.LayerY(g.layer) + 0.075
		# 接力鬼触发脉冲时，画出从最近活跃波源到它的紫色接力链光束
		if g.IsRelay():
			var best_src: SimGhost = null
			var best_d := INF
			for oid in sim.ghosts:
				if oid == ghost_id:
					continue
				var og: SimGhost = sim.ghosts[oid]
				if not og.standing and og.relay_active <= 0.0 and og.burst_active <= 0.0:
					continue
				var d := og.base.distance_to(g.base)
				if d <= og.EffRange() + 0.2 and d < best_d:
					best_d = d
					best_src = og
			if best_src != null:
				_play_arc3(
					Vector3(best_src.base.x, sim.grid.LayerY(best_src.layer) + 0.72, best_src.base.y),
					Vector3(g.base.x, sim.grid.LayerY(g.layer) + 0.72, g.base.y),
					Color(0.76, 0.62, 1.0), 0.42
				)
	_play_ring(pos, range_units, col, 0.82, hy)


func _on_resonance_burst(pos: Vector2, _amplitude: float, radius: float) -> void:
	_play_ring(pos, radius * 1.08, Color(1.0, 0.76, 0.28), 1.05)
	_play_ring(pos, radius * 0.68, Color(1.0, 0.96, 0.82), 0.72)
	_play_ring(pos, radius * 0.36, Color(0.68, 1.0, 0.96), 0.42)
	_play_pillar(pos, Color(1.0, 0.90, 0.52), 0.75)


func _on_stood(ghost_id: int) -> void:
	var g: SimGhost = sim.ghosts.get(ghost_id)
	if g == null:
		return
	_play_ring(g.base, 1.4, Palette.ACCENT, 0.5, sim.grid.LayerY(g.layer) + 0.065)


func _play_ring(pos: Vector2, range_units: float, color: Color, duration: float = 0.75, height_y: float = 0.055) -> void:
	var ring: PulseRing = null
	for r in _rings:
		if is_instance_valid(r) and not r.visible:
			ring = r
			break
	if ring == null:
		if _rings.size() >= 32:
			return
		ring = PulseRing.new()
		add_child(ring)
		_rings.append(ring)
	ring.Play(pos, range_units, color, duration, height_y)
