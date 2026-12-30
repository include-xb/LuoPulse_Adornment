## HeartPulse 心跳收缩
##
## heart 谱面效果期间, 每打中一个音符就让 3D 演奏区 (Gameplay 的 UI/3DPort) 收一下:
## 轻微向下沉 + 极小的向内收缩 + 一点点左右倾斜, 像心脏在判定线处被敲了一记。
## 与心电图同一条逻辑: 心跳是玩家自己踩出来的, 不打不动。
##
## 物理: 一个叠加冲量的阻尼弹簧 (不是每次命中都把弹簧从头重播)。
## 每次命中把冲量加进速度, 连续命中会自然叠成一串心跳; 冲量与位移都有上限,
## 密集连打也不会把画面压死。
##
## 只动这一层: 它承载轨道与音符; 背景 PV 与 UI 文字不跟着抖。
## 幅度控制得很小 (缩放不超过 ~0.5%), 触屏 X 判定不做补偿。
##
## 相位取 Global.master_time, 暂停 / 继续倒计时期间一起冻结
## (对 master_time 做积分, 时间不动就不会推进)
## 强度由 EffectManager 在触发时写入 (判定等级 × heart 的整体 fade)

class_name HeartPulse extends TextureRect


## 满强度时向下沉的最大距离 (占控件高度的比例)
@export_range(0.0, 0.08, 0.001) var dip_ratio: float = 0.012

## 满强度时的最大倾斜角度 (度); 每次命中左右交替
@export_range(0.0, 0.6, 0.01) var tilt_degrees: float = 0.22

## 满强度时向内收缩的最大比例 (1 = 1%); 别开大, 否则轨道与触屏位置会明显错开
@export_range(0.0, 1.0, 0.01) var scale_percent: float = 0.4

## 旋转 / 缩放的支点高度 (占控件高度的比例, 0 = 顶部, 1 = 底部)
## INFO: 放在判定线附近 —— 音符落点保持稳定, 收缩感来自顶部向判定线压过来
@export_range(0.0, 1.0, 0.01) var pivot_ratio: float = 0.72

## 弹簧固有角频率 (rad/s): 约 2.2Hz, 一收一回在 400ms 内完成
const SPRING_OMEGA: float = 13.8

## 弹簧阻尼比 (0.45 左右: 回弹一次就收住, 不会来回晃)
const SPRING_DAMPING: float = 0.45

## 每次命中加到归一化速度上的冲量基准 (1.0 的命中峰值位移约等于 1.0)
const KICK_GAIN: float = 21.0

## 位移 / 速度的钳制上限 (防止密集连打把画面压到底)
const MAX_OFFSET: float = 1.15
const MAX_VELOCITY: float = 34.0

## 收敛阈值: 位移与速度都低于它就直接归位并停下
const SETTLE_OFFSET: float = 0.003
const SETTLE_VELOCITY: float = 0.03

## 单步积分的时间上限 (毫秒) —— 卡顿 / 加载的大跳不应该让弹簧炸开
const MAX_STEP_MS: float = 50.0


## 归一化位移 (0 = 原位, 正值 = 下沉; 弹簧会让它短暂冲过 0 变成负值)
var _offset: float = 0.0

## 归一化速度 (每秒)
var _velocity: float = 0.0

## 上一次推进时的 master_time (毫秒); 空闲时为 -1
var _last_time_ms: float = -1.0

## 颤动前的原始位置 / 旋转 / 缩放 (每帧在它们的基础上叠加, 收尾时精确回到原值)
var _base_position: Vector2 = Vector2.ZERO
var _base_rotation: float = 0.0
var _base_scale: Vector2 = Vector2.ONE

## 最近一次命中的倾斜方向 (每次命中翻转, 避免连续命中看起来一直在同一边歪)
var _tilt_sign: float = -1.0


# ---------- 节点重载函数 ----------
func _ready() -> void:
	_capture_base()
	resized.connect(_on_resized)
	set_process(false)
	_on_resized()
	pass


func _process(_delta: float) -> void:
	var now: float = Global.master_time
	if _last_time_ms < 0.0 or now < _last_time_ms:
		# 第一帧 / 时钟倒流 (重开 / 切歌): 重新锚定, 不积分
		_last_time_ms = now
		return

	var dt_ms: float = minf(now - _last_time_ms, MAX_STEP_MS)
	_last_time_ms = now
	var dt: float = dt_ms / 1000.0

	# 半隐式欧拉积分
	var accel: float = -SPRING_OMEGA * SPRING_OMEGA * _offset - 2.0 * SPRING_DAMPING * SPRING_OMEGA * _velocity
	_velocity = clampf(_velocity + accel * dt, -MAX_VELOCITY, MAX_VELOCITY)
	_offset = clampf(_offset + _velocity * dt, -MAX_OFFSET, MAX_OFFSET)

	if absf(_offset) < SETTLE_OFFSET and absf(_velocity) < SETTLE_VELOCITY:
		# 收住了: 精确回到原位并停下
		_settle()
		return

	_apply_transform()
	pass


# ---------- 对外接口 ----------
## 打中一个音符: 给弹簧加一记向下的冲量
## @param strength: 冲量强度 (0 ~ 1), 通常传 判定等级强度 × heart 当前的整体 fade
## INFO: 连打不会重置相位 —— 冲量累加在速度上, 弹簧自己把它揉成一串心跳
func kick(strength: float) -> void:
	if strength <= 0.0:
		return

	if not is_processing():
		# 空闲时重新记一次原位 —— 窗口尺寸 / 布局在两次心跳之间变了也不会回错地方
		_capture_base()
		_last_time_ms = Global.master_time
		pass

	_velocity = clampf(_velocity + KICK_GAIN * clampf(strength, 0.0, 1.0), -MAX_VELOCITY, MAX_VELOCITY)
	_tilt_sign = -_tilt_sign
	_apply_transform()
	set_process(true)
	pass


## 立即回到原位 (heart 结束 / 重开时由 EffectManager 调用)
func stop() -> void:
	_settle()
	pass


# ---------- 内部 ----------
## 把当前弹簧状态写到节点变换上
func _apply_transform() -> void:
	var dip: float = size.y * dip_ratio * _offset
	position = _base_position + Vector2(0.0, dip)
	rotation = _base_rotation + deg_to_rad(tilt_degrees * _offset * _tilt_sign)

	# 只在"下沉"这一半收缩; 回弹过冲的那一点负位移不再反向放大
	var shrink: float = clampf(_offset, 0.0, MAX_OFFSET) * (scale_percent * 0.01)
	scale = _base_scale * Vector2(1.0 - shrink, 1.0 - shrink)
	pass


## 归位并关掉 _process
func _settle() -> void:
	_offset = 0.0
	_velocity = 0.0
	_last_time_ms = -1.0
	position = _base_position
	rotation = _base_rotation
	scale = _base_scale
	set_process(false)
	pass


## 记录当前变换作为原位 (空闲时调用)
func _capture_base() -> void:
	_base_position = position
	_base_rotation = rotation
	_base_scale = scale
	pass


## 尺寸变化时: 把旋转 / 缩放支点挪到判定线高度; 空闲时同时记录原位
func _on_resized() -> void:
	pivot_offset = Vector2(size.x * 0.5, size.y * pivot_ratio)
	if not is_processing():
		_capture_base()
		pass
	pass
