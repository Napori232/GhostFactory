class_name EnemyView
extends Node3D
## 魅的表现层：普通 / 疾魅 / 甲魅 / 魅王各有鲜明剪影，带受伤血条、受击闪光与啃食告警。

var id: int = -1
var _body_mat: StandardMaterial3D
var _body: MeshInstance3D
var _spawn_t: float = 0.0
var _body_scale: float = 1.0
var _base_albedo: Color = Color(0.09, 0.05, 0.12)
var _base_emission: float = 0.35
var _hit_flash: float = 0.0
var _is_boss: bool = false
var _boss_crown: Node3D
var _boss_shards: Node3D
var _hp_root: Node3D
var _hp_fill: MeshInstance3D
var _hp_fill_mat: StandardMaterial3D
var _art_anim: AnimationPlayer
var _art_glow_mats: Array = []
var _art_sprite: Sprite3D
var _pivot: Node3D
var _base_sprite_scale: Vector3 = Vector3.ONE
var _pop_t: float = 0.0


func Bind(sim: Sim, enemy_id: int) -> void:
	id = enemy_id
	_build(sim)
	var e: SimEnemy = sim.enemies.get(id)
	if e != null:
		position = Vector3(e.pos.x, 0.05, e.pos.y)
		rotation.y = atan2(-e.pos.x, -e.pos.y)
		scale = Vector3.ONE * (0.35 * _body_scale)


## 外部触发一次受击高光闪（由 WorldView 监听 EnemyDamaged 调用）。
func FlashHit() -> void:
	_hit_flash = 0.16


func _build(sim: Sim) -> void:
	var e: SimEnemy = sim.enemies.get(id)
	var tank := 0.0
	var fast := 0.0
	var armored := false
	var boss := false
	if e != null:
		tank = clampf((e.max_hp - 40.0) / 130.0, 0.0, 1.0)
		fast = clampf((e.speed - 0.5) / 0.45, 0.0, 1.0)
		armored = e.IsArmored()
		boss = e.IsBoss()
	var raw_tier: Variant = e.get("tier") if e != null else null
	var tier_val: int = int(raw_tier) if raw_tier != null else 1
	_is_boss = boss
	_body_scale = 0.9 + tank * 0.35 + (0.18 if armored else 0.0)
	if boss:
		_body_scale = 2.0
	_body_scale *= (1.0 + clampf(float(tier_val - 1) * 0.07, 0.0, 0.65))

	var archetype := "normal"
	if boss:
		archetype = "boss"
	elif armored:
		archetype = "armored"
	elif fast > 0.45:
		archetype = "fast"

	var art := ArtRegistry.InstantiateVisual("enemy", archetype, 1.02)
	if bool(art.get("ok", false)):
		add_child(art["root"] as Node3D)
		_pivot = art.get("pivot") as Node3D
		_art_anim = art.get("anim") as AnimationPlayer
		_art_glow_mats = art.get("glow_mats", [])
		_art_sprite = art.get("sprite") as Sprite3D
		_pop_t = 0.0
		if _art_sprite != null:
			_base_sprite_scale = _art_sprite.scale
			if _pivot != null:
				_pivot.rotation.x = -1.45
		ArtRegistry.PlayAnim(_art_anim, "move")
		if boss:
			if _art_sprite == null:
				_boss_crown = Node3D.new()
				_boss_crown.position = Vector3(0, 1.02, 0)
				add_child(_boss_crown)
				var crown := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 0.27
				torus.outer_radius = 0.35
				torus.rings = 28
				torus.ring_segments = 8
				crown.mesh = torus
				crown.rotation.x = PI * 0.5
				crown.material_override = Palette.Glow(Color(1.0, 0.80, 0.35), 2.5)
				_boss_crown.add_child(crown)

			var aura := MeshInstance3D.new()
			var at := TorusMesh.new()
			at.inner_radius = 0.46
			at.outer_radius = 0.54
			at.rings = 28
			at.ring_segments = 6
			aura.mesh = at
			aura.rotation.x = PI * 0.5
			aura.position = Vector3(0, 0.04, 0)
			aura.material_override = Palette.Additive(Color(1.0, 0.55, 0.25), 0.45)
			add_child(aura)
		else:
			_build_hp_bar()
			var hp_anchor := art.get("sockets", {}).get("HpAnchor") as Node3D
			if hp_anchor != null and _hp_root != null:
				_hp_root.position = hp_anchor.position
		return

	_base_albedo = Color(0.09, 0.05, 0.12)
	_body_mat = Palette.Rim(_base_albedo, Palette.ENEMY, 0.9)
	if armored:
		_base_albedo = Color(0.11, 0.12, 0.16)
		_body_mat = Palette.Rim(_base_albedo, Color(0.90, 0.58, 0.24), 1.15)
		_body_mat.metallic = 0.72
		_body_mat.roughness = 0.34
	if boss:
		_base_albedo = Color(0.07, 0.05, 0.10)
		_body_mat = Palette.Rim(_base_albedo, Color(1.0, 0.76, 0.32), 1.35)
		_body_mat.metallic = 0.58
		_body_mat.roughness = 0.38
	_base_emission = 0.38 + fast * 0.52
	_body_mat.emission_energy_multiplier = _base_emission

	_body = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.20 + tank * 0.07
	capsule.height = 0.74 + tank * 0.18
	capsule.radial_segments = 14
	capsule.rings = 6
	_body.mesh = capsule
	_body.material_override = _body_mat
	_body.position = Vector3(0, 0.52, 0)
	add_child(_body)

	# 疾魅：掠翼尖鳍，一眼认出冲脸速度怪
	if fast > 0.45 and not armored and not boss:
		for side in [-1.0, 1.0]:
			var fin := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.06, 0.36, 0.24)
			fin.mesh = fm
			fin.position = Vector3(0.20 * side, 0.56, 0.08)
			fin.rotation = Vector3(0.22, -0.35 * side, -0.30 * side)
			fin.material_override = Palette.Glow(Color(1.0, 0.45, 0.28), 0.7)
			add_child(fin)

	# 甲魅：厚重护甲环 + 双侧肩甲
	if armored:
		var shell := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.25
		torus.outer_radius = 0.34
		torus.rings = 24
		torus.ring_segments = 8
		shell.mesh = torus
		shell.rotation.x = PI * 0.5
		shell.position = Vector3(0, 0.55, 0)
		shell.material_override = Palette.Solid(Color(0.20, 0.17, 0.14), 0.9, 0.28)
		add_child(shell)
		for side in [-1.0, 1.0]:
			var plate := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.11, 0.34, 0.26)
			plate.mesh = pm
			plate.position = Vector3(0.25 * side, 0.58, 0.0)
			plate.material_override = Palette.Solid(Color(0.26, 0.22, 0.18), 0.85, 0.32)
			add_child(plate)

	var eye_color := Color(1.0, 0.62, 0.25) if fast > 0.35 else Color(1.0, 0.28, 0.38)
	if armored:
		eye_color = Color(1.0, 0.82, 0.35)
	if boss:
		eye_color = Color(1.0, 0.90, 0.55)
		_boss_crown = Node3D.new()
		_boss_crown.position = Vector3(0, 0.96, 0)
		add_child(_boss_crown)
		var crown := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.27
		torus.outer_radius = 0.35
		torus.rings = 28
		torus.ring_segments = 8
		crown.mesh = torus
		crown.rotation.x = PI * 0.5
		crown.material_override = Palette.Glow(Color(1.0, 0.80, 0.35), 2.5)
		_boss_crown.add_child(crown)

		_boss_shards = Node3D.new()
		_boss_shards.position = Vector3(0, 0.52, 0)
		add_child(_boss_shards)
		for k in 3:
			var a := TAU * float(k) / 3.0
			var shard := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.08, 0.26, 0.08)
			shard.mesh = sm
			shard.position = Vector3(cos(a) * 0.44, 0.0, sin(a) * 0.44)
			shard.rotation.z = 0.3
			shard.material_override = Palette.Glow(Color(1.0, 0.72, 0.28), 1.6)
			_boss_shards.add_child(shard)

		var aura := MeshInstance3D.new()
		var at := TorusMesh.new()
		at.inner_radius = 0.46
		at.outer_radius = 0.54
		at.rings = 28
		at.ring_segments = 6
		aura.mesh = at
		aura.rotation.x = PI * 0.5
		aura.position = Vector3(0, 0.04, 0)
		aura.material_override = Palette.Additive(Color(1.0, 0.55, 0.25), 0.45)
		add_child(aura)

	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.042 + fast * 0.008 + (0.022 if boss else 0.0)
		eye_mesh.height = eye_mesh.radius * 2.0
		eye_mesh.radial_segments = 8
		eye_mesh.rings = 4
		eye.mesh = eye_mesh
		eye.material_override = Palette.Glow(eye_color, 3.0)
		eye.position = Vector3(0.07 * side, 0.63, -0.19)
		add_child(eye)

	# 受伤时的极简头顶血条（满血隐藏，魅王走 HUD 顶部大血条）
	if not boss:
		_build_hp_bar()


func _build_hp_bar() -> void:
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0, 1.12, 0)
	_hp_root.visible = false
	add_child(_hp_root)

	var bg := MeshInstance3D.new()
	var bgm := QuadMesh.new()
	bgm.size = Vector2(0.54, 0.075)
	bg.mesh = bgm
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.04, 0.05, 0.08, 0.85)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bg.material_override = bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(bg)

	_hp_fill = MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(0.50, 0.05)
	_hp_fill.mesh = fm
	_hp_fill_mat = StandardMaterial3D.new()
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill_mat.albedo_color = Palette.DANGER
	_hp_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_fill_mat.no_depth_test = true
	_hp_fill.material_override = _hp_fill_mat
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(_hp_fill)


func Sync(sim: Sim, now: float, dt: float) -> void:
	var e: SimEnemy = sim.enemies.get(id)
	if e == null:
		visible = false
		return
	visible = true
	_spawn_t = minf(1.0, _spawn_t + dt * 4.0)
	_hit_flash = maxf(0.0, _hit_flash - dt)
	var bob := sin(now * 2.6 + float(id) * 0.7) * 0.05
	var jitter := Vector3.ZERO
	if e.attack_timer > 0.0:
		jitter = Vector3(sin(now * 42.0), 0.0, cos(now * 37.0)) * 0.045
	position = Vector3(e.pos.x, 0.05 + bob, e.pos.y) + jitter
	rotation.y = atan2(-e.pos.x, -e.pos.y)
	var s := (0.35 + 0.65 * _spawn_t) * _body_scale
	scale = Vector3.ONE * s

	if _boss_crown != null:
		_boss_crown.rotation.y = now * 1.4
		_boss_crown.rotation.z = sin(now * 1.8) * 0.16
	if _boss_shards != null:
		_boss_shards.rotation.y = -now * 1.9

	var hp := e.HealthRatio()
	var flash := clampf(_hit_flash / 0.16, 0.0, 1.0)
	if _body_mat != null:
		var dmg_col := _base_albedo.lerp(Color(0.45, 0.08, 0.14), (1.0 - hp) * 0.75)
		_body_mat.albedo_color = dmg_col.lerp(Color(0.95, 0.90, 0.75), flash * 0.6)
		_body_mat.emission_energy_multiplier = _base_emission + (1.0 - hp) * 1.1 + flash * 1.8
	for gm in _art_glow_mats:
		(gm as StandardMaterial3D).emission_energy_multiplier = 0.18 + (1.0 - hp) * 1.15 + flash * 1.9
	if _art_sprite != null:
		_pop_t = minf(1.0, _pop_t + dt / 0.28)
		if _pivot != null:
			var c1 := 1.70158
			var c3 := c1 + 1.0
			var x := _pop_t - 1.0
			var eased := 1.0 + c3 * x * x * x + c1 * x * x
			_pivot.rotation.x = lerpf(-1.45, 0.0, eased) if _pop_t < 1.0 else 0.0
		_art_sprite.rotation.z = sin(now * 8.0 + float(id)) * 0.09
		_art_sprite.scale = _base_sprite_scale * Vector3(1.0 + flash * 0.22, 1.0 + flash * 0.12, 1.0)
		_art_sprite.modulate = Color.WHITE.lerp(Color(1.0, 0.42, 0.48), (1.0 - hp) * 0.45).lerp(Color(1.0, 0.96, 0.80), flash * 0.82)
	if _art_anim != null:
		ArtRegistry.PlayAnim(_art_anim, "chew" if e.attack_timer > 0.0 else "move")

	if _hp_root != null:
		_hp_root.visible = hp < 0.995
		if _hp_root.visible:
			_hp_fill.scale = Vector3(maxf(0.04, hp), 1.0, 1.0)
			_hp_fill_mat.albedo_color = Palette.WARN if e.IsArmored() else Palette.DANGER
