class_name HeatmapView
extends MeshInstance3D
## 共振热力图：把 Sim.heat（每格的合成振幅）以 32 位浮点贴图送入 shader，
## 完整保留高倍共振值（不被 8 位截断），并用屏幕空间导数画出锐利的清场线 / 伤害线等高线。

const SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D heat_tex : filter_linear, repeat_disable;
uniform vec3 tint_low : source_color = vec3(0.08, 0.42, 0.48);
uniform vec3 tint_mid : source_color = vec3(0.92, 0.56, 0.16);
uniform vec3 tint_clear : source_color = vec3(1.0, 0.78, 0.36);
uniform vec3 tint_peak : source_color = vec3(1.0, 0.92, 0.76);
uniform vec2 tex_size = vec2(13.0, 13.0);
uniform float damage_ratio = 0.172;

void fragment() {
	float v = texture(heat_tex, UV).r;   // 1.0 = 清场线，高倍共振可达 4.0~6.0+
	float fw = max(fwidth(v), 0.025);

	// 压缩高值用于底色过渡：单只鬼到清场线之间层次清楚，大机器也不会把画面烧成死白
	float t = v / (1.0 + v * 0.65);
	vec3 c = mix(tint_low, tint_mid, smoothstep(damage_ratio * 0.6, 0.62, t));
	c = mix(c, tint_clear, smoothstep(0.56, 0.76, t));
	c = mix(c, tint_peak, smoothstep(0.76, 1.25, t));

	float base_alpha = smoothstep(0.06, 0.25, v) * 0.13;
	float mid_alpha = smoothstep(damage_ratio, 1.0, v) * 0.10;
	float clear_fill = smoothstep(0.96, 1.06, v);
	float shimmer = 0.5 + 0.5 * sin(TIME * 2.8 - v * 2.2);
	float alpha = base_alpha + mid_alpha + clear_fill * (0.09 + 0.025 * shimmer);

	// 锐利等高线：清场线边界最亮（金白），伤害线柔和提示，2× / 3× 标出超高共振核心
	float dmg_edge = 1.0 - smoothstep(0.0, fw * 1.25, abs(v - damage_ratio));
	float clear_edge = 1.0 - smoothstep(0.0, fw * 1.45, abs(v - 1.0));
	float high_edge = (1.0 - smoothstep(0.0, fw * 1.4, abs(v - 2.0)))
		+ (1.0 - smoothstep(0.0, fw * 1.5, abs(v - 3.5))) * 0.7;

	c = mix(c, vec3(0.45, 0.95, 0.88), clamp(dmg_edge, 0.0, 1.0) * 0.45);
	c = mix(c, vec3(1.0, 0.96, 0.84), clamp(clear_edge, 0.0, 1.0) * 0.85);
	c = mix(c, vec3(1.0, 0.90, 0.65), clamp(high_edge, 0.0, 1.0) * 0.35);

	alpha += clamp(dmg_edge, 0.0, 1.0) * 0.10;
	alpha += clamp(clear_edge, 0.0, 1.0) * 0.36;
	alpha += clamp(high_edge, 0.0, 1.0) * 0.12;

	// 细格子边界：保留按格可读性
	vec2 cs = abs(fract(UV * tex_size) - 0.5);
	float grid = smoothstep(0.465, 0.5, max(cs.x, cs.y));
	alpha = max(alpha, grid * 0.08 * step(0.08, v));

	ALBEDO = c;
	ALPHA = clamp(alpha, 0.0, 0.62);
}
"""

var sim: Sim
var _texture: ImageTexture
var _material: ShaderMaterial
var _image: Image
var _timer: float = 0.0


func Bind(sim_ref: Sim) -> void:
	sim = sim_ref
	var plane := PlaneMesh.new()
	plane.size = Vector2(float(sim.grid.width), float(sim.grid.height)) * sim.grid.cell_size
	mesh = plane
	position = Vector3(0, 0.045, 0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader := Shader.new()
	shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	material_override = _material
	var clr := maxf(sim.ClearLine(), 0.001)
	_material.set_shader_parameter("damage_ratio", clampf(sim.DamageLine() / clr, 0.05, 0.9))
	_rebuild_texture()


func Update(dt: float) -> void:
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 1.0 / maxf(1.0, sim.config.heat_sample_hz)
	_refresh()


## 立刻刷新热力图（建造 / 旋转 / 挪位后零延迟反馈）。
func RefreshNow() -> void:
	_timer = 1.0 / maxf(1.0, sim.config.heat_sample_hz)
	_refresh()


func _rebuild_texture() -> void:
	var w := sim.heat_w
	var h := sim.heat_h
	if w <= 0 or h <= 0:
		return
	_image = Image.create(w, h, false, Image.FORMAT_RF)
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("heat_tex", _texture)
	_material.set_shader_parameter("tex_size", Vector2(float(w), float(h)))
	_refresh()


func _refresh() -> void:
	if _image == null or _texture == null:
		return
	var w := sim.heat_w
	var h := sim.heat_h
	if sim.heat.size() != w * h:
		return
	var clear_line := maxf(sim.ClearLine(), 0.001)
	var floats := PackedFloat32Array()
	floats.resize(w * h)
	for i in w * h:
		floats[i] = maxf(0.0, sim.heat[i] / clear_line)
	_image.set_data(w, h, false, Image.FORMAT_RF, floats.to_byte_array())
	_texture.update(_image)
