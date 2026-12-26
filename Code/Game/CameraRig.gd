class_name CameraRig
extends Node3D
## 相机。两种模式（§7.11.2 的双视角）：
##
##   BUILD —— 上帝视角：斜俯视、固定俯角、8 向旋转、5 档缩放、WASD 平移。
##   EYE   —— 幽灵视角：站在机关之间平视，WASD 自由移动、鼠标观察、Q/E 升降。
##   PLAN  —— 平视全景：镜头压低到 22°、一屏框住整张地图；主角是可走动的幽灵，
##            WASD 直接移动人（镜头不跟），可以走出领地、穿过机关。
##
## 三种模式都只影响「看得清」，不参与任何玩法判定。
## 视角切换不暂停世界。

enum Mode { BUILD, EYE, PLAN }

const DISTANCES := [11.5, 16.0, 21.5, 29.0, 40.0, 54.0, 72.0]
const PITCH_DEG := 44.0
const YAW_STEP := 45.0
const BUILD_FOV := 42.0
const EYE_FOV := 58.0
const EYE_HEIGHT := 1.45
const EYE_SPEED := 6.4
const EYE_SPRINT := 2.15
const EYE_TURN_SPEED := 1.85
const EYE_MIN_Y := 0.38
const EYE_MAX_Y := 14.0
const EYE_MARGIN := 8.0
# 平视全景：俯角压到 28°，镜头距离按地图尺寸自动取，保证一屏装下全部机关。
const PLAN_PITCH_DEG := 28.0
const PLAN_FOV := 40.0
const PLAN_SPEED := 5.5
const PLAN_SPRINT := 1.9
const PLAN_MARGIN := 2.5
const PLAN_AVATAR_Y := 0.45

var camera: Camera3D
var focus := Vector2.ZERO
var yaw_deg: float = 45.0
var zoom_index: int = 1
var mode: int = Mode.BUILD

# 平视全景状态：主角位置（可走出领地和地图边界）
var plan_pos: Vector3 = Vector3.ZERO
var plan_facing: float = 0.0
var _plan_dist: float = 24.0
var _plan_center: Vector3 = Vector3.ZERO
var _plan_seeded: bool = false

# 幽灵视角状态
var eye_pos: Vector3 = Vector3.ZERO
var eye_yaw: float = PI * 0.25
var eye_pitch: float = 0.0
var _eye_velocity: Vector3 = Vector3.ZERO
var _eye_seeded: bool = false

var _grid: SimGrid
var _target_yaw: float = 45.0
var _dist_current: float = 16.5
var _focus_y: float = 0.0
var _target_focus_y: float = 0.0
var _limits := Rect2(-5.0, -5.0, 10.0, 10.0)
var _shake: float = 0.0
@onready var _scene_camera: Camera3D = get_node_or_null("Camera3D")


## 平滑抬升俯视焦点高度（切换 Z 轴施工层时让镜头顺滑跟上）。
func SetFocusLayerHeight(layer_y: float) -> void:
	_target_focus_y = maxf(0.0, layer_y * 0.85)


func _eye_max_y() -> float:
	if _grid != null:
		return maxf(EYE_MAX_Y, _grid.LayerY(_grid.max_layers) + 12.0)
	return EYE_MAX_Y


## 短促的镜头震动。纯表现，不影响任何判定。
func Shake(intensity: float, _duration: float = 0.2) -> void:
	_shake = maxf(_shake, intensity)


func _ready() -> void:
	camera = _scene_camera
	if camera == null:
		camera = Camera3D.new()
		camera.near = 0.1
		camera.far = 320.0
		add_child(camera)
	else:
		camera.far = 320.0
	camera.fov = BUILD_FOV
	camera.current = true
	_apply(_dist_current)


func Bind(grid: SimGrid, start_zoom: int = 1) -> void:
	_grid = grid
	RebindLimits(grid)
	zoom_index = clampi(start_zoom, 0, DISTANCES.size() - 1)
	Reset()


## 领地扩张后重新计算可平移范围（相机能看的地方跟着地图走）。
func RebindLimits(grid: SimGrid) -> void:
	var min_w := grid.CellToWorld(Vector2i.ZERO) - Vector2(0.5, 0.5) * grid.cell_size
	var max_w := grid.CellToWorld(Vector2i(grid.width - 1, grid.height - 1)) + Vector2(0.5, 0.5) * grid.cell_size
	_limits = Rect2(min_w, max_w - min_w)
	focus.x = clampf(focus.x, _limits.position.x, _limits.end.x)
	focus.y = clampf(focus.y, _limits.position.y, _limits.end.y)


func Reset() -> void:
	mode = Mode.BUILD
	if camera != null:
		camera.fov = BUILD_FOV
	focus = Vector2.ZERO
	_target_yaw = 45.0
	_dist_current = DISTANCES[zoom_index]
	_focus_y = 0.0
	_target_focus_y = 0.0
	_eye_seeded = false
	_eye_velocity = Vector3.ZERO
	_plan_seeded = false
	plan_facing = 0.0


func Rotate(step: int) -> void:
	if mode != Mode.BUILD:
		return
	_target_yaw += YAW_STEP * float(step)


func Zoom(step: int) -> void:
	if mode != Mode.BUILD:
		return
	zoom_index = clampi(zoom_index + step, 0, DISTANCES.size() - 1)


func IsEye() -> bool:
	return mode == Mode.EYE


## 当前是不是「平视全景」模式。
func IsPlan() -> bool:
	return mode == Mode.PLAN


## 进入平视全景：镜头压低、框住整张地图；主角从当前注视点 / 幽灵位置落地。
## 这个视角不跟人，所以主角走到地图边缘时，全图仍然在一屏里。
func EnterPlan() -> void:
	if mode == Mode.EYE:
		plan_pos = Vector3(eye_pos.x, PLAN_AVATAR_Y, eye_pos.z)
	elif not _plan_seeded:
		plan_pos = Vector3(focus.x, PLAN_AVATAR_Y, focus.y)
	_plan_seeded = true
	_plan_center = _GridCenter()
	_plan_dist = PlanDistance(_grid)
	mode = Mode.PLAN
	plan_facing = 0.0
	if camera != null:
		camera.fov = PLAN_FOV
		_apply_plan()


## 退出平视全景，回到上帝视角，并把镜头落在主角刚才站的位置。
func ExitPlan() -> void:
	if mode != Mode.PLAN:
		return
	focus = Vector2(plan_pos.x, plan_pos.z)
	focus.x = clampf(focus.x, _limits.position.x, _limits.end.x)
	focus.y = clampf(focus.y, _limits.position.y, _limits.end.y)
	mode = Mode.BUILD
	if camera != null:
		camera.fov = BUILD_FOV
		_apply(_dist_current)


## 平视全景的镜头距离：地图最大边 × 1.0 + 5，至少 19。
## 23×23 取 28，13×13 取 19；地图约占屏宽的 6~7 成，机关看得清又装得下。
static func PlanDistance(grid: SimGrid) -> float:
	if grid == null:
		return 21.0
	var dim := float(maxi(grid.width, grid.height))
	return maxf(19.0, dim + 5.0)


## 主角在平视全景下的移动方向（屏幕直觉方向，与上帝视角同一口径）。
## W = 屏幕上方，S = 下方，A = 左，D = 右。
static func PlanDelta(yaw_deg_value: float, input: Vector2) -> Vector2:
	return PanDelta(yaw_deg_value, input)


## 平视全景下推进主角。独立于 Input，便于无头测试。
func StepPlan(dt: float, intent: Vector2, sprint: bool = false) -> void:
	if mode != Mode.PLAN:
		return
	var dir := PlanDelta(yaw_deg, intent)
	if dir.length() > 1.0:
		dir = dir.normalized()
	var speed := PLAN_SPEED * (PLAN_SPRINT if sprint else 1.0)
	plan_pos.x += dir.x * speed * dt
	plan_pos.z += dir.y * speed * dt
	# 可以走出领地和地图边界，只留一圈「别飘到看不见」的软边界。
	plan_pos.x = clampf(plan_pos.x, _limits.position.x - PLAN_MARGIN, _limits.end.x + PLAN_MARGIN)
	plan_pos.z = clampf(plan_pos.z, _limits.position.y - PLAN_MARGIN, _limits.end.y + PLAN_MARGIN)
	if dir.length() > 0.001:
		plan_facing = atan2(dir.x, dir.y)


## 切换上帝视角 / 幽灵视角。切到幽灵视角时，从当前注视点站起来，
## 朝向与上帝视角一致——玩家不会在切换时迷失方向。
func ToggleMode() -> void:
	if mode == Mode.EYE:
		ExitEye()
	else:
		_enter_eye()


func ExitEye() -> void:
	if mode == Mode.EYE:
		# 回到上帝视角时，落在你刚才站的位置、朝你刚才看的方向
		focus = Vector2(eye_pos.x, eye_pos.z)
		focus.x = clampf(focus.x, _limits.position.x, _limits.end.x)
		focus.y = clampf(focus.y, _limits.position.y, _limits.end.y)
		yaw_deg = rad_to_deg(eye_yaw)
		_target_yaw = yaw_deg
		mode = Mode.BUILD
		if camera != null:
			camera.fov = BUILD_FOV


func _enter_eye() -> void:
	if mode == Mode.PLAN:
		eye_pos = Vector3(plan_pos.x, EYE_HEIGHT, plan_pos.z)
		eye_yaw = deg_to_rad(yaw_deg)
		eye_pitch = deg_to_rad(-14.0)
	else:
		# 从当前上帝视角的注视点往后退一小步，略微俯视看清鬼和机关，而不是悬在中心平望黑天。
		var yaw := deg_to_rad(yaw_deg)
		var back := Vector2(sin(yaw), cos(yaw)) * 3.6
		eye_pos = Vector3(focus.x + back.x, EYE_HEIGHT, focus.y + back.y)
		eye_yaw = yaw
		eye_pitch = deg_to_rad(-16.0)
	_eye_velocity = Vector3.ZERO
	_eye_seeded = true
	mode = Mode.EYE
	if camera != null:
		camera.fov = EYE_FOV
		camera.position = eye_pos
		camera.look_at(eye_pos + EyeDir(eye_yaw, eye_pitch), Vector3.UP)


## 第一人称精准对焦到某处世界坐标（支持高层目标高度 target_y），站在近距斜前方直视它。
func FocusEyeOn(target_world: Vector2, dist: float = 3.9, height: float = 1.55, target_y: float = 0.52) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var offset := Vector2(sin(yaw), cos(yaw)) * maxf(1.8, dist)
	eye_pos = Vector3(target_world.x + offset.x, clampf(height, EYE_MIN_Y, _eye_max_y()), target_world.y + offset.y)
	var target3 := Vector3(target_world.x, target_y, target_world.y)
	var d := target3 - eye_pos
	eye_yaw = atan2(-d.x, -d.z)
	var horiz := maxf(0.01, Vector2(d.x, d.z).length())
	eye_pitch = clampf(atan2(d.y, horiz), deg_to_rad(-72.0), deg_to_rad(72.0))
	_eye_velocity = Vector3.ZERO
	_eye_seeded = true
	mode = Mode.EYE
	if camera != null:
		camera.fov = EYE_FOV
		camera.position = eye_pos
		camera.look_at(eye_pos + EyeDir(eye_yaw, eye_pitch), Vector3.UP)


## 第一人称下滚轮微调凑近 / 拉远（沿视线方向平滑步进）。
func StepEyeZoom(step: int) -> void:
	if mode != Mode.EYE:
		return
	var dir := EyeDir(eye_yaw, eye_pitch)
	eye_pos += dir * (-float(step) * 0.65)
	if _grid != null:
		eye_pos.x = clampf(eye_pos.x, _limits.position.x - EYE_MARGIN, _limits.end.x + EYE_MARGIN)
		eye_pos.z = clampf(eye_pos.z, _limits.position.y - EYE_MARGIN, _limits.end.y + EYE_MARGIN)
	eye_pos.y = clampf(eye_pos.y, EYE_MIN_Y, _eye_max_y())


## 鼠标观察。dx / dy 为相对位移（像素）。
func Look(dx: float, dy: float) -> void:
	if mode != Mode.EYE:
		return
	eye_yaw -= dx * 0.0032
	eye_pitch = clampf(eye_pitch - dy * 0.0026, deg_to_rad(-72.0), deg_to_rad(72.0))


## 走进某个格子附近（调试 / 教程用）。
func MoveEyeTo(cell: Vector2i, grid: SimGrid, height: float = EYE_HEIGHT) -> void:
	var w := grid.CellToWorld(cell)
	eye_pos = Vector3(w.x, height, w.y)
	_eye_velocity = Vector3.ZERO


func Update(dt: float) -> void:
	if mode == Mode.EYE:
		_update_eye(dt)
		return
	if mode == Mode.PLAN:
		_update_plan(dt)
		return
	_update_build(dt)


## 上帝视角平移：W 往「镜头看的方向」走（远离镜头），S 往镜头走。
## 之前 W/S 反了，就是这里把 forward 用成了反方向。
func _update_build(dt: float) -> void:
	var input := ReadIntent(
		Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
		Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT),
		Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
	if input != Vector2.ZERO:
		var speed := 7.0 * float(DISTANCES[zoom_index]) / 16.5
		focus += PanDelta(yaw_deg, input.normalized()) * speed * dt
		focus.x = clampf(focus.x, _limits.position.x, _limits.end.x)
		focus.y = clampf(focus.y, _limits.position.y, _limits.end.y)

	var k := 1.0 - exp(-9.0 * dt)
	yaw_deg = lerpf(yaw_deg, _target_yaw, k)
	_dist_current = lerpf(_dist_current, DISTANCES[zoom_index], k)
	_focus_y = lerpf(_focus_y, _target_focus_y, k)
	_shake = move_toward(_shake, 0.0, dt * 1.8)
	_apply(_dist_current)


## 把「上 / 下 / 左 / 右」四个按键读成同一个输入向量。
## W 与 ↑ 走 up，S 与 ↓ 走 down，A / ←、D / → 同理。
## 三种视角都调它，保证方向键和 WASD 不会出现两套口径。
static func ReadIntent(up: bool, down: bool, left: bool, right: bool) -> Vector2:
	var v := Vector2.ZERO
	if up:
		v.y += 1.0
	if down:
		v.y -= 1.0
	if left:
		v.x -= 1.0
	if right:
		v.x += 1.0
	return v


## 上帝视角下，输入 (x=右, y=前) 对应的世界平移方向。
static func PanDelta(yaw_deg_value: float, input: Vector2) -> Vector2:
	var yaw := deg_to_rad(yaw_deg_value)
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return right * input.x + forward * input.y


## 幽灵视角的朝向单位向量。
static func EyeDir(yaw: float, pitch: float) -> Vector3:
	var cp := cos(pitch)
	return Vector3(-sin(yaw) * cp, sin(pitch), -cos(yaw) * cp)


## 自由视角下推进相机位置（支持 Shift 加速与 Space/Ctrl 升降）。独立于 Input，便于无头测试。
func StepEye(dt: float, intent: Vector2, vertical: float, sprint: bool = false, turn: float = 0.0) -> void:
	if mode != Mode.EYE:
		return
	if absf(turn) > 0.01:
		eye_yaw += turn * EYE_TURN_SPEED * dt
	var forward := Vector2(-sin(eye_yaw), -cos(eye_yaw))
	var right := Vector2(cos(eye_yaw), -sin(eye_yaw))
	var horizontal := forward * intent.y + right * intent.x
	if horizontal.length() > 1.0:
		horizontal = horizontal.normalized()
	var target := Vector3(horizontal.x, clampf(vertical, -1.0, 1.0), horizontal.y)
	if target.length() > 1.0:
		target = target.normalized()
	target *= EYE_SPEED * (EYE_SPRINT if sprint else 1.0)
	_eye_velocity = _eye_velocity.lerp(target, 1.0 - exp(-15.0 * dt))
	eye_pos += _eye_velocity * dt

	var margin := EYE_MARGIN
	if _grid != null:
		eye_pos.x = clampf(eye_pos.x, _limits.position.x - margin, _limits.end.x + margin)
		eye_pos.z = clampf(eye_pos.z, _limits.position.y - margin, _limits.end.y + margin)
	eye_pos.y = clampf(eye_pos.y, EYE_MIN_Y, _eye_max_y())


func _update_eye(dt: float) -> void:
	if not _eye_seeded:
		_enter_eye()
	var intent := ReadIntent(
		Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
		Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT),
		Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
	var vertical := 0.0
	if Input.is_key_pressed(KEY_SPACE):
		vertical += 1.0
	if Input.is_key_pressed(KEY_CTRL):
		vertical -= 1.0
	var turn := 0.0
	if Input.is_key_pressed(KEY_Q):
		turn += 1.0
	if Input.is_key_pressed(KEY_E):
		turn -= 1.0
	StepEye(dt, intent, vertical, Input.is_key_pressed(KEY_SHIFT), turn)
	_shake = move_toward(_shake, 0.0, dt * 1.8)
	var shake_offset := Vector3.ZERO
	if _shake > 0.0005:
		shake_offset = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0)) * (_shake * 0.35)

	camera.position = eye_pos + shake_offset
	camera.look_at(eye_pos + EyeDir(eye_yaw, eye_pitch) + shake_offset * 0.25, Vector3.UP)


## 平视全景下：镜头钉在地图中心，人用 WASD 自由走；镜头不跟人，
## 所以走到任何角落都还能看见全图。走进机关里也不会被挡住（幽灵可穿墙）。
func _update_plan(dt: float) -> void:
	var intent := ReadIntent(
		Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
		Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT),
		Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))
	StepPlan(dt, intent, Input.is_key_pressed(KEY_SHIFT))
	_shake = move_toward(_shake, 0.0, dt * 1.8)
	_plan_center = _GridCenter()
	_apply_plan()


func _GridCenter() -> Vector3:
	if _grid == null:
		return Vector3(0.0, 0.6, 0.0)
	var w := _grid.CellToWorld(Vector2i(int(_grid.width * 0.5), int(_grid.height * 0.5)))
	return Vector3(w.x, 0.6, w.y)


func _apply_plan() -> void:
	if camera == null:
		return
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(PLAN_PITCH_DEG)
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	# 主角走到边缘时镜头轻微跟随，但最多跟到「地图边缘还留在画面内」为止。
	var aspect := 16.0 / 9.0
	var vp := camera.get_viewport()
	if vp != null and vp.get_visible_rect().size.y > 1.0:
		aspect = vp.get_visible_rect().size.x / vp.get_visible_rect().size.y
	var half_w := _plan_dist * tan(deg_to_rad(PLAN_FOV * 0.5)) * aspect
	var map_half := 0.0
	if _grid != null:
		map_half = float(maxi(_grid.width, _grid.height)) * 0.5
	var max_shift := maxf(0.0, half_w - map_half - 1.0)
	var shift := Vector2(
		clampf(plan_pos.x, -max_shift, max_shift),
		clampf(plan_pos.z, -max_shift, max_shift))
	var center := _plan_center + Vector3(shift.x, 0.0, shift.y)
	var shake_offset := Vector3.ZERO
	if _shake > 0.0005:
		shake_offset = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0)) * _shake
	camera.position = center + dir * _plan_dist + shake_offset
	camera.look_at(center + shake_offset * 0.4, Vector3.UP)


func _apply(dist: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(PITCH_DEG)
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	if camera == null:
		return
	var target := Vector3(focus.x, 0.4 + _focus_y, focus.y)
	var shake_offset := Vector3.ZERO
	if _shake > 0.0005:
		shake_offset = Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6), randf_range(-1.0, 1.0)) * _shake
	camera.position = Vector3(focus.x, _focus_y, focus.y) + dir * dist + shake_offset
	camera.look_at(target + shake_offset * 0.4, Vector3.UP)
