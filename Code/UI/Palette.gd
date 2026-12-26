class_name Palette
extends RefCounted
## 哥特蒸汽阴间重工色板（Neon 统一审美规范）：
##   黑曜天鹅绒底 + 雕花做旧鎏金黄铜主色 + 羊皮纸象牙字色 + 深绯红丝绒警示 + 幽青魂火能量。

# --- UI 哥特色系 ---
const BG := Color(0.075, 0.056, 0.098)
const PANEL := Color(0.102, 0.076, 0.122, 0.94)
const PANEL_SOLID := Color(0.118, 0.088, 0.140, 1.0)
const PANEL_DEEP := Color(0.068, 0.050, 0.086, 0.96)
const BORDER := Color(0.49, 0.37, 0.21, 0.90)
const BORDER_BRIGHT := Color(0.86, 0.68, 0.36, 0.96)
const TEXT := Color(0.953, 0.914, 0.824)
const MUTED := Color(0.686, 0.620, 0.545)
const ACCENT := Color(0.910, 0.741, 0.408)       # 哥特主色：做旧鎏金黄铜
const SPIRIT := Color(0.353, 0.941, 0.855)       # 幽青魂火（专用于鬼晶/能量/激活）
const WARN := Color(0.965, 0.690, 0.310)         # 炉火琥珀金
const DANGER := Color(0.847, 0.220, 0.290)       # 深绯天鹅绒红
const CRIMSON_BG := Color(0.28, 0.07, 0.11, 0.95)

# --- 3D 舞台色系 ---
const GROUND := Color(0.062, 0.052, 0.082)
const GROUND_LINE := Color(0.45, 0.15, 0.20)
const GHOST := Color(0.56, 0.88, 0.98)
const MECH := Color(0.847, 0.651, 0.341)
const CRYSTAL := Color(0.345, 0.949, 0.863)
const ENEMY := Color(0.86, 0.20, 0.32)
const CLEAR_LINE := Color(1.0, 0.90, 0.56)


## 哑光 / 金属实体材质（用于 3D 建筑、黄铜机架、地面底座）。
static func Solid(color: Color, metallic: float = 0.0, roughness: float = 0.65) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


## 带自发光的实体材质（用于立正鬼、发光黄铜灯珠、魂晶内芯）。
static func Glow(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


## 叠加透明材质（用于脉冲扩散环、光标提示、光柱）。
static func Additive(color: Color, alpha: float = 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## 轮廓光材质（用于暗黑魅，在暗地景里靠轮廓读出来）。
static func Rim(base: Color, rim_color: Color, rim_amount: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base
	m.roughness = 0.78
	m.rim_enabled = true
	m.rim = rim_amount
	m.rim_tint = 0.65
	m.emission_enabled = true
	m.emission = rim_color
	m.emission_energy_multiplier = 0.35
	return m
