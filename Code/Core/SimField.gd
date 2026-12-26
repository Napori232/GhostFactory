class_name SimField
extends RefCounted
## 脉冲场：把「正在发脉冲的鬼」当成波源，算出任意一点的合成振幅。
##
## 物理口径（见 docs/ARCHITECTURE.md）：
##   - 每个源有固有周期 period、当前相位 phase、振幅 amplitude、有效半径 range。
##   - 距离衰减：线性衰减到 range 处归零。
##   - 传播延迟：相位随距离滞后 2π·d/(speed·period)。
##   - 同周期（同一频率）的源相干叠加：复数相量相加，反相即抵消。
##   - 不同周期不锁相：按能量相加（RMS），即 sqrt(Σ|S|²)。
## 这样「同频同相变强 / 同频反相变冷 / 异频拍频」都能自动涌现，
## 不需要任何写死的组合规则表。

var speed: float = 6.0
## 垂直高差对三维波传播距离的权重（默认 0.55，使上下两层同频鬼可在正下方自然相干叠加越清场线）。
var vertical_weight: float = 0.55
## 纯正相叠加模式（增量模式开启）：所有在射程内的波源幅值直接相加，永不反相抵消。
var positive_only: bool = false

var _pos: PackedVector2Array = PackedVector2Array()
var _height: PackedFloat64Array = PackedFloat64Array()
var _period: PackedFloat64Array = PackedFloat64Array()
var _phase: PackedFloat64Array = PackedFloat64Array()
var _amp: PackedFloat64Array = PackedFloat64Array()
var _range: PackedFloat64Array = PackedFloat64Array()


## 清空所有波源（每 tick 由 Sim 重建，源数量很小）。
func Clear() -> void:
	_pos.clear()
	_height.clear()
	_period.clear()
	_phase.clear()
	_amp.clear()
	_range.clear()


## 追加一个波源（height 默认 0.0，与旧 2D 口径完全一致）。
func AddSource(pos: Vector2, period: float, phase: float, amplitude: float, range_units: float, height: float = 0.0) -> void:
	if period <= 0.0 or amplitude <= 0.0 or range_units <= 0.0:
		return
	_pos.append(pos)
	_height.append(height)
	_period.append(period)
	_phase.append(phase)
	_amp.append(amplitude)
	_range.append(range_units)


## 波源数量。
func SourceCount() -> int:
	return _pos.size()


## 复制一份独立脉冲场（用于放置预览，不改动当前规则场）。
func Clone() -> SimField:
	var copy := SimField.new()
	copy.speed = speed
	copy.vertical_weight = vertical_weight
	copy.positive_only = positive_only
	copy._pos = _pos.duplicate()
	copy._height = _height.duplicate()
	copy._period = _period.duplicate()
	copy._phase = _phase.duplicate()
	copy._amp = _amp.duplicate()
	copy._range = _range.duplicate()
	return copy


## 采样某点的合成振幅（峰值包络口径；height 默认 0.0 即地面层）。
func EnvelopeAt(p: Vector2, height: float = 0.0) -> float:
	var count := _pos.size()
	if count == 0:
		return 0.0
	if positive_only:
		var sum_amp := 0.0
		for i in count:
			var dz_p := (height - _height[i]) * vertical_weight
			var d_p := p.distance_to(_pos[i]) if absf(dz_p) <= 0.00001 else sqrt(p.distance_squared_to(_pos[i]) + dz_p * dz_p)
			var r_p := _range[i]
			if d_p >= r_p:
				continue
			var a_p := _amp[i] * (1.0 - d_p / r_p)
			if a_p > 0.0:
				sum_amp += a_p
		return sum_amp
	# 以周期为键分组：只有同周期的波才相干叠加。
	var real := {}
	var imag := {}
	for i in count:
		var dz := (height - _height[i]) * vertical_weight
		var d := p.distance_to(_pos[i]) if absf(dz) <= 0.00001 else sqrt(p.distance_squared_to(_pos[i]) + dz * dz)
		var r := _range[i]
		if d >= r:
			continue
		var a := _amp[i] * (1.0 - d / r)
		if a <= 0.0:
			continue
		var wavelength_factor := speed * _period[i]
		var angle := _phase[i]
		if wavelength_factor > 0.0:
			angle -= TAU * d / wavelength_factor
		var key := int(round(_period[i] * 1000.0))
		real[key] = float(real.get(key, 0.0)) + cos(angle) * a
		imag[key] = float(imag.get(key, 0.0)) + sin(angle) * a
	var power := 0.0
	for key in real:
		var re: float = real[key]
		var im: float = imag[key]
		power += re * re + im * im
	return sqrt(power)
