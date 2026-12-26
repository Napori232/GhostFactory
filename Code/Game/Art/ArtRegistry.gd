class_name ArtRegistry
extends RefCounted
## 美术资产零代码接入与自动回退注册表（仅表现层与 UI 使用，Code/Core 绝不引用）。
##
## 约定大于配置：
##   1. 优先读 Data/art.json 的 overrides；
##   2. 按约定路径自动探测 Assets/Art/models/<category>/<id>.(tscn|scn|glb|gltf)；
##   3. 若无 3D 模型，继续探测 Assets/Art/sprites/<category>/<id>.(png|webp|svg)（2.5D 纸片立绘模式）；
##   4. 均不存在时返回 mode="procedural"，由各 View 无缝回退到程序化占位网格。
##
## 同理支持 UI 蓝图图标（Assets/Art/ui/icons/<id>.png）与音效覆盖（Assets/Art/audio/<name>.wav|.ogg）。

const MANIFEST_PATH := "res://Data/art.json"
const MODEL_EXTS := [".tscn", ".scn", ".glb", ".gltf"]
const IMAGE_EXTS := [".png", ".webp", ".svg", ".jpg"]
const AUDIO_EXTS := [".wav", ".ogg", ".mp3"]

static var _manifest_cache: Dictionary = {}
static var _manifest_loaded: bool = false
static var _scene_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}
static var _resolve_cache: Dictionary = {}


## 读取并缓存 Data/art.json。
static func Manifest() -> Dictionary:
	if _manifest_loaded:
		return _manifest_cache
	_manifest_loaded = true
	if not FileAccess.file_exists(MANIFEST_PATH):
		_manifest_cache = {}
		return _manifest_cache
	var text := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_manifest_cache = parsed
	else:
		_manifest_cache = {}
	return _manifest_cache


## 清空全部缓存（热重载 / 单元测试隔离用）。
static func ClearCache() -> void:
	_manifest_loaded = false
	_manifest_cache.clear()
	_scene_cache.clear()
	_tex_cache.clear()
	_audio_cache.clear()
	_resolve_cache.clear()


## 解析 (category, id) 对应的视觉来源，不实例化节点。
## 返回 {"mode": "scene"|"sprite"|"procedural", "path": String, "override": Dictionary}。
static func ResolveVisual(category: String, id: String) -> Dictionary:
	var cache_key := category + "/" + id
	if _resolve_cache.has(cache_key):
		return _resolve_cache[cache_key]
	var mf := Manifest()
	var root := String(mf.get("root", "res://Assets/Art/"))
	var cats: Dictionary = mf.get("categories", {})
	var cat_cfg: Dictionary = cats.get(category, {})
	var overrides: Dictionary = mf.get("overrides", {})
	var ov: Dictionary = {}
	if overrides.has(cache_key) and overrides[cache_key] is Dictionary:
		ov = overrides[cache_key]

	var result := {"mode": "procedural", "path": "", "override": ov}
	# 1. 显式 override scene
	var ov_scene := String(ov.get("scene", ""))
	if not ov_scene.is_empty():
		var full_s := ov_scene if ov_scene.begins_with("res://") else root + ov_scene
		if ResourceLoader.exists(full_s):
			result["mode"] = "scene"
			result["path"] = full_s
			_resolve_cache[cache_key] = result
			return result
	# 2. 显式 override sprite
	var ov_sprite := String(ov.get("sprite", ""))
	if not ov_sprite.is_empty():
		var full_sp := ov_sprite if ov_sprite.begins_with("res://") else root + ov_sprite
		if ResourceLoader.exists(full_sp):
			result["mode"] = "sprite"
			result["path"] = full_sp
			_resolve_cache[cache_key] = result
			return result

	# 3. 约定目录自动发现 3D 模型
	var model_dir := String(cat_cfg.get("model_dir", "models/" + category + "s/"))
	for ext in MODEL_EXTS:
		var cand: String = root + model_dir + id + String(ext)
		if ResourceLoader.exists(cand):
			result["mode"] = "scene"
			result["path"] = cand
			_resolve_cache[cache_key] = result
			return result

	# 4. 约定目录自动发现 2.5D 精灵图
	var sprite_dir := String(cat_cfg.get("sprite_dir", "sprites/" + category + "s/"))
	for ext in IMAGE_EXTS:
		var cand2: String = root + sprite_dir + id + String(ext)
		if ResourceLoader.exists(cand2):
			result["mode"] = "sprite"
			result["path"] = cand2
			_resolve_cache[cache_key] = result
			return result

	_resolve_cache[cache_key] = result
	return result


## 实例化美术视觉节点，并自动解析标准挂点（Socket / Pivot / AnimationPlayer / Glow 材质）。
## 若该资产尚未提供外部美术，返回 {"ok": false, "mode": "procedural"}，由 View 回退程序化模型。
static func InstantiateVisual(category: String, id: String, fallback_height: float = 1.05) -> Dictionary:
	var info := ResolveVisual(category, id)
	var mode := String(info.get("mode", "procedural"))
	if mode == "procedural":
		return {"ok": false, "mode": "procedural"}

	var path := String(info.get("path", ""))
	var ov: Dictionary = info.get("override", {})
	var wrapper := Node3D.new()
	wrapper.name = "ArtVisual_" + id

	var pivot := Node3D.new()
	pivot.name = "BodyPivot"
	wrapper.add_child(pivot)

	var anim_player: AnimationPlayer = null
	var glow_mats: Array = []
	var sockets: Dictionary = {}
	var sprite_node: Sprite3D = null

	if mode == "scene":
		var packed: PackedScene = _load_scene(path)
		if packed == null:
			wrapper.queue_free()
			return {"ok": false, "mode": "procedural"}
		var inst: Node = packed.instantiate()
		if not (inst is Node3D):
			inst.queue_free()
			wrapper.queue_free()
			return {"ok": false, "mode": "procedural"}
		var inst3 := inst as Node3D
		_apply_override_transform(inst3, ov)
		# 如果模型自带 BodyPivot，直接用它；否则放到统一 BodyPivot 下让倾角/摆动生效
		var found_pivot := _find_node_recursive(inst3, "BodyPivot")
		if found_pivot is Node3D:
			wrapper.add_child(inst3)
			pivot.queue_free()
			pivot = found_pivot as Node3D
		else:
			pivot.add_child(inst3)
		anim_player = _find_anim_player(inst3)
		if anim_player != null:
			var amap: Variant = ov.get("anim_map", {})
			if amap is Dictionary and not (amap as Dictionary).is_empty():
				anim_player.set_meta("anim_map", amap)
		_collect_sockets(inst3, sockets)
		_apply_override_material(inst3, ov, glow_mats)
		_collect_glow_materials(inst3, glow_mats)
	elif mode == "sprite":
		var tex := _load_texture(path)
		if tex == null:
			wrapper.queue_free()
			return {"ok": false, "mode": "procedural"}
		var mf := Manifest()
		var cats: Dictionary = mf.get("categories", {})
		var target_h := float(ov.get("billboard_height", float(cats.get(category, {}).get("default_height", fallback_height))))
		var tex_h := maxf(1.0, float(tex.get_height()))
		sprite_node = Sprite3D.new()
		sprite_node.name = "Sprite25D"
		sprite_node.texture = tex
		sprite_node.pixel_size = target_h / tex_h
		sprite_node.centered = true
		sprite_node.position = Vector3(0.0, target_h * 0.5, 0.0)
		var billboard_on := bool(ov.get("billboard", true))
		sprite_node.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if billboard_on else BaseMaterial3D.BILLBOARD_DISABLED
		sprite_node.shaded = false
		sprite_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sprite_node.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sprite_node.alpha_scissor_threshold = 0.22
		sprite_node.double_sided = true
		sprite_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if bool(ov.get("pixel_art", bool(mf.get("pixel_art_sprites", false)))):
			sprite_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		else:
			sprite_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_apply_override_transform(sprite_node, ov)
		pivot.add_child(sprite_node)

		# 弹丸论破 / 纸片微缩模型底座：让 2.5D 立绘稳稳插在暗铁黄铜圆盘上
		if category in ["ghost", "mechanism", "swapper", "enemy"]:
			var stand_base := MeshInstance3D.new()
			stand_base.name = "StandBase"
			var disc := CylinderMesh.new()
			disc.top_radius = 0.34
			disc.bottom_radius = 0.36
			disc.height = 0.045
			disc.radial_segments = 24
			stand_base.mesh = disc
			stand_base.material_override = Palette.Solid(Color(0.153, 0.165, 0.20), 0.78, 0.36)
			stand_base.position = Vector3(0.0, 0.0225, 0.0)
			stand_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wrapper.add_child(stand_base)

			var brass_rim := MeshInstance3D.new()
			brass_rim.name = "StandBaseRim"
			var rim_mesh := TorusMesh.new()
			rim_mesh.inner_radius = 0.325
			rim_mesh.outer_radius = 0.36
			rim_mesh.rings = 24
			rim_mesh.ring_segments = 8
			brass_rim.mesh = rim_mesh
			brass_rim.rotation.x = PI * 0.5
			brass_rim.position = Vector3(0.0, 0.028, 0.0)
			brass_rim.material_override = Palette.Solid(Color(0.788, 0.612, 0.306), 0.85, 0.28)
			brass_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wrapper.add_child(brass_rim)

		wrapper.set_meta("is_standee", true)

	return {
		"ok": true,
		"mode": mode,
		"path": path,
		"root": wrapper,
		"pivot": pivot,
		"sockets": sockets,
		"anim": anim_player,
		"glow_mats": glow_mats,
		"sprite": sprite_node,
	}


## 加载 UI 蓝图图标（Assets/Art/ui/icons/<type_id>.png|.webp|.svg）。缺失返回 null，UI 自动回退矢量剪影。
static func LoadIcon(_kind: String, type_id: String) -> Texture2D:
	var cache_key := "icon:" + type_id
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var root := String(Manifest().get("root", "res://Assets/Art/"))
	for ext in IMAGE_EXTS:
		var cand: String = root + "ui/icons/" + type_id + String(ext)
		if ResourceLoader.exists(cand):
			var tex := _load_texture(cand)
			if tex != null:
				_tex_cache[cache_key] = tex
				return tex
	_tex_cache[cache_key] = null
	return null


## 加载背景图（Assets/Art/ui/backdrop/<name>.png|.jpg|.webp）。缺失返回 null，回退程序化背景。
static func LoadBackdrop(name: String = "title_bg") -> Texture2D:
	var cache_key := "backdrop:" + name
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var root := String(Manifest().get("root", "res://Assets/Art/"))
	for ext in IMAGE_EXTS:
		var cand: String = root + "ui/backdrop/" + name + String(ext)
		if ResourceLoader.exists(cand):
			var tex := _load_texture(cand)
			if tex != null:
				_tex_cache[cache_key] = tex
				return tex
	_tex_cache[cache_key] = null
	return null


## 加载音效覆盖（Assets/Art/audio/<sfx_name>.wav|.ogg|.mp3）。缺失返回 null，Sfx 自动回退合成音。
static func LoadAudio(sfx_name: String) -> AudioStream:
	if _audio_cache.has(sfx_name):
		return _audio_cache[sfx_name]
	var root := String(Manifest().get("root", "res://Assets/Art/"))
	for ext in AUDIO_EXTS:
		var cand: String = root + "audio/" + sfx_name + String(ext)
		if ResourceLoader.exists(cand):
			var res := ResourceLoader.load(cand)
			if res is AudioStream:
				_audio_cache[sfx_name] = res
				return res as AudioStream
	_audio_cache[sfx_name] = null
	return null


## 若美术模型自带 AnimationPlayer 且包含目标动画名（支持 Data/art.json 的 anim_map 别名），则安全触发播放。
static func PlayAnim(anim: AnimationPlayer, anim_name: String, force: bool = false) -> bool:
	if anim == null or not is_instance_valid(anim):
		return false
	var target := anim_name
	if not anim.has_animation(target) and anim.has_meta("anim_map"):
		var amap: Variant = anim.get_meta("anim_map")
		if amap is Dictionary and (amap as Dictionary).has(anim_name):
			target = String((amap as Dictionary)[anim_name])
	if not anim.has_animation(target):
		return false
	var ares := anim.get_animation(target)
	if ares != null and ares.loop_mode == Animation.LOOP_NONE:
		ares.loop_mode = Animation.LOOP_LINEAR
	if not force and anim.is_playing() and anim.current_animation == target:
		return true
	anim.play(target)
	return true


## 全量美术接入自检报告：扫描所有实体、魅类型、环境件、UI 图标与音效的接入状态。
static func AuditReport() -> Dictionary:
	var items: Array = []
	var counts := {"scene": 0, "sprite": 0, "procedural": 0, "ui_icons": 0, "ui_icons_total": 0, "audio": 0}
	for entry in GameData.Catalog():
		if not (entry is Dictionary):
			continue
		var kind := String(entry.get("kind", ""))
		var id := String(entry.get("id", ""))
		var v := ResolveVisual(kind, id)
		var mode := String(v.get("mode", "procedural"))
		counts[mode] = int(counts.get(mode, 0)) + 1
		var has_icon := LoadIcon(kind, id) != null
		counts["ui_icons_total"] = int(counts["ui_icons_total"]) + 1
		if has_icon:
			counts["ui_icons"] = int(counts["ui_icons"]) + 1
		items.append({
			"category": kind,
			"id": id,
			"name": GameData.DisplayName(id),
			"mode": mode,
			"path": String(v.get("path", "")),
			"has_icon": has_icon,
		})
	for enemy_kind in ["normal", "fast", "armored", "boss"]:
		var ve := ResolveVisual("enemy", enemy_kind)
		var me := String(ve.get("mode", "procedural"))
		counts[me] = int(counts.get(me, 0)) + 1
		items.append({"category": "enemy", "id": enemy_kind, "name": "魅·" + enemy_kind, "mode": me, "path": String(ve.get("path", "")), "has_icon": false})
	for env_id in ["floor_tile", "altar", "pylon"]:
		var vn := ResolveVisual("environment", env_id)
		var mn := String(vn.get("mode", "procedural"))
		counts[mn] = int(counts.get(mn, 0)) + 1
		items.append({"category": "environment", "id": env_id, "name": "场景·" + env_id, "mode": mn, "path": String(vn.get("path", "")), "has_icon": false})
	var va := ResolveVisual("avatar", "player_ghost")
	var ma := String(va.get("mode", "procedural"))
	counts[ma] = int(counts.get(ma, 0)) + 1
	items.append({"category": "avatar", "id": "player_ghost", "name": "主角幽灵", "mode": ma, "path": String(va.get("path", "")), "has_icon": false})
	for sfx_name in ["pulse", "stand", "fall", "push", "build", "remove", "rotate", "pickup", "insert", "strike", "belt", "clear", "resonance", "wave", "win", "fail", "ambient"]:
		if LoadAudio(sfx_name) != null:
			counts["audio"] = int(counts["audio"]) + 1
	return {"counts": counts, "items": items}


## 生成供控制台 / Debug 面板阅读的美术接入摘要文本。
static func FormatAuditReport() -> String:
	var r := AuditReport()
	var c: Dictionary = r.get("counts", {})
	var lines: Array = []
	lines.append("=== 美术资产接入自检（ArtRegistry）===")
	lines.append("3D 模型: %d | 2.5D 立绘: %d | 程序化占位: %d | UI 图标: %d/%d | 音频覆盖: %d" % [
		int(c.get("scene", 0)), int(c.get("sprite", 0)), int(c.get("procedural", 0)),
		int(c.get("ui_icons", 0)), int(c.get("ui_icons_total", 0)), int(c.get("audio", 0)),
	])
	for item in r.get("items", []):
		var tag := "[PROC]"
		if item["mode"] == "scene":
			tag = "[3D  ]"
		elif item["mode"] == "sprite":
			tag = "[2.5D]"
		var icon_tag := " +ICON" if bool(item.get("has_icon", false)) else ""
		lines.append("  %s %-11s / %-12s (%s)%s %s" % [
			tag, String(item["category"]), String(item["id"]), String(item["name"]), icon_tag, String(item["path"])
		])
	return "\n".join(lines)


# ---------------------------------------------------------------------------
# 内部加载与挂点扫描
# ---------------------------------------------------------------------------

static func _load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	var res := ResourceLoader.load(path)
	var packed := res as PackedScene
	_scene_cache[path] = packed
	return packed


static func _load_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var res := ResourceLoader.load(path)
	var tex := res as Texture2D
	_tex_cache[path] = tex
	return tex


static func _apply_override_transform(node: Node3D, ov: Dictionary) -> void:
	var sc: Array = ov.get("scale", [])
	if sc.size() == 3:
		node.scale = Vector3(float(sc[0]), float(sc[1]), float(sc[2]))
	var off: Array = ov.get("offset", [])
	if off.size() == 3:
		node.position += Vector3(float(off[0]), float(off[1]), float(off[2]))
	var rot: Array = ov.get("rotation_deg", [])
	if rot.size() == 3:
		node.rotation_degrees += Vector3(float(rot[0]), float(rot[1]), float(rot[2]))


static func _find_node_recursive(root: Node, target_name: String) -> Node:
	if root.name == target_name:
		return root
	for child in root.get_children():
		var hit := _find_node_recursive(child, target_name)
		if hit != null:
			return hit
	return null


static func _find_anim_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var hit := _find_anim_player(child)
		if hit != null:
			return hit
	return null


static func _collect_sockets(root: Node, out: Dictionary) -> void:
	const SOCKET_NAMES := [
		"BodyPivot", "HeadGlow", "FootAnchor", "RodPivot", "HeadAnchor",
		"SlotAnchor", "EffectRing", "ArmPivot", "ClawGlow", "Shell", "Core", "HpAnchor",
		"TrackMesh", "DeckRoot", "PillarFrame", "GrateTop",
	]
	if SOCKET_NAMES.has(String(root.name)):
		out[String(root.name)] = root
	for child in root.get_children():
		_collect_sockets(child, out)


## 按 Data/art.json 的 "material" 规范统一外部低模的暗底哑光、金属度、Rim 描边与发光通道，消除多源拼凑感。
static func _apply_override_material(root: Node, ov: Dictionary, glow_mats: Array) -> void:
	var mcfg: Variant = ov.get("material", {})
	if not (mcfg is Dictionary) or (mcfg as Dictionary).is_empty():
		return
	var cfg: Dictionary = mcfg
	var mode := String(cfg.get("mode", "tint"))
	var has_rough := cfg.has("roughness")
	var rough := float(cfg.get("roughness", 0.84))
	var has_metal := cfg.has("metallic")
	var metal := float(cfg.get("metallic", 0.15))
	var has_tint := cfg.has("tint")
	var tint_col := Color(String(cfg.get("tint", "#ffffff"))) if has_tint else Color.WHITE
	var has_albedo := cfg.has("albedo")
	var albedo_col := Color(String(cfg.get("albedo", "#121822"))) if has_albedo else Color.WHITE
	var has_rim := cfg.has("rim_color")
	var rim_col := Color(String(cfg.get("rim_color", "#c73d6b"))) if has_rim else Color.WHITE
	var rim_amt := float(cfg.get("rim", 0.9))
	var has_emis := cfg.has("emission")
	var emis_col := Color(String(cfg.get("emission", "#4fd6c0"))) if has_emis else Color.BLACK
	var emis_energy := float(cfg.get("emission_energy", 0.45))
	var alpha_val := float(cfg.get("alpha", 1.0))
	var glow_target := bool(cfg.get("glow_target", false))
	var cast_shadow := bool(cfg.get("cast_shadow", true))
	var shared_override: StandardMaterial3D = null
	if mode == "override" or mode == "crystal":
		shared_override = StandardMaterial3D.new()
		shared_override.albedo_color = Color(albedo_col.r, albedo_col.g, albedo_col.b, alpha_val)
		if alpha_val < 0.99:
			shared_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shared_override.roughness = rough
		shared_override.metallic = metal
		if has_rim:
			shared_override.rim_enabled = true
			shared_override.rim = rim_amt
			shared_override.rim_tint = 0.65
			shared_override.emission_enabled = true
			shared_override.emission = rim_col
			shared_override.emission_energy_multiplier = emis_energy
		elif has_emis:
			shared_override.emission_enabled = true
			shared_override.emission = emis_col
			shared_override.emission_energy_multiplier = emis_energy
		if glow_target and not glow_mats.has(shared_override):
			glow_mats.append(shared_override)
	_apply_mat_recursive(root, mode, shared_override, has_tint, tint_col, has_rough, rough, has_metal, metal, has_rim, rim_col, rim_amt, has_emis, emis_col, emis_energy, glow_target, cast_shadow, glow_mats)


static func _apply_mat_recursive(
	node: Node,
	mode: String,
	shared_override: StandardMaterial3D,
	has_tint: bool,
	tint_col: Color,
	has_rough: bool,
	rough: float,
	has_metal: bool,
	metal: float,
	has_rim: bool,
	rim_col: Color,
	rim_amt: float,
	has_emis: bool,
	emis_col: Color,
	emis_energy: float,
	glow_target: bool,
	cast_shadow: bool,
	glow_mats: Array,
) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not cast_shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shared_override != null:
			mi.material_override = shared_override
		elif mode == "tint":
			var src_mat := mi.get_active_material(0)
			var dup: StandardMaterial3D = null
			if src_mat is StandardMaterial3D:
				dup = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			else:
				dup = StandardMaterial3D.new()
			dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			if has_tint:
				dup.albedo_color = dup.albedo_color * tint_col
			if has_rough:
				dup.roughness = rough
			if has_metal:
				dup.metallic = metal
			if has_rim:
				dup.rim_enabled = true
				dup.rim = rim_amt
				dup.rim_tint = 0.55
			if has_emis:
				dup.emission_enabled = true
				dup.emission = emis_col
				dup.emission_energy_multiplier = emis_energy
			mi.material_override = dup
			if glow_target and not glow_mats.has(dup):
				glow_mats.append(dup)
	for child in node.get_children():
		_apply_mat_recursive(child, mode, shared_override, has_tint, tint_col, has_rough, rough, has_metal, metal, has_rim, rim_col, rim_amt, has_emis, emis_col, emis_energy, glow_target, cast_shadow, glow_mats)


static func _collect_glow_materials(root: Node, out: Array) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		var lname := String(mi.name).to_lower()
		var is_glow := lname.contains("glow") or lname.contains("head") or lname.contains("core") or lname.contains("emissive")
		if is_glow:
			var mat := mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				if dup.emission == Color.BLACK:
					dup.emission = Palette.ACCENT
				mi.material_override = dup
				if not out.has(dup):
					out.append(dup)
	for child in root.get_children():
		_collect_glow_materials(child, out)
