## HeartVignette heart 特效的屏幕边缘血色光晕
##
## 整屏覆盖一层"边缘浓、往中心淡出"的血色, 走手绘纸感: 外缘深血红 → 内缘暖红,
## 边界被低频噪声扰成不规则的渗色轮廓, 再叠一层高频纸纹。
## 强度由三部分合成后分开写给 shader:
##   - 底子 (intensity): EffectManager 每帧写 (效果的整体淡入淡出 × 呼吸脉动)
##   - 命中 (flash): 打中一个音符时 flash_once() 踩出来的一记, 累加封顶后指数衰减
##     (密集连打时连成一层微光, 而不是逐音符频闪)
##   - 漏键 (strain): 漏掉一个音符时 strain_once() 把外边界向内收紧并压暗墨色,
##     按 STRAIN_RECOVER_MS 恢复 (克制的一下, 不做全屏后处理)
##
## 相位一律取自 Global.master_time -- 暂停 / 继续倒计时期间会跟着一起冻结。
## 外观参数 (血色 / 带子的宽窄 / 最浓多少) 都在 Shader/heart_vignette.gdshader 里,
## 这里只管强度, 以及让四周带子等宽所需的宽高比


class_name HeartVignette extends ColorRect


## 光晕用的 shader
const VIGNETTE_SHADER: Shader = preload("res://Shader/heart_vignette.gdshader")

## 一次性闪动的衰减尺度 (毫秒; 越大余辉越长)
const FLASH_DECAY_MS: float = 220.0

## 每次命中给闪动加的幅度 (累加并封顶到 1)
## INFO: 不直接置 1 —— 单次命中只亮一截, 连打才会堆起来, 避免逐音符频闪
const FLASH_GAIN: float = 0.45

## 漏键收紧的恢复时长尺度 (毫秒; 越大收得越久)
const STRAIN_RECOVER_MS: float = 200.0

## 一次性闪动 / 收紧衰减到这个值以下就收工 (免得永远每帧写 shader)
const FLASH_END_THRESHOLD: float = 0.01


## 光晕材质 (自己建一份, 不与别的节点共享)
var _material: ShaderMaterial = null

## 底子强度 (由 EffectManager 每帧写入, 已包含呼吸脉动)
var _base_intensity: float = 0.0

## 命中闪动的当前强度 (0 ~ 1)
var _flash: float = 0.0

## 本次闪动的峰值 (累加封顶时用)
var _flash_peak: float = 0.0

## 本次闪动的起始 master_time (毫秒)
var _flash_start_ms: float = 0.0

## 是否正在跑一次闪动
var _flash_active: bool = false

## 漏键收紧的当前强度 (0 ~ 1)
var _strain: float = 0.0

## 本次收紧的起始 master_time (毫秒)
var _strain_start_ms: float = 0.0

## 是否正在跑收紧
var _strain_active: bool = false


# ---------- 节点重载函数 ----------
func _ready() -> void:
	# 纯视觉覆盖层, 不能挡住底下的触屏 (与 HeartLine / Pulse 一致)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_material = ShaderMaterial.new()
	_material.shader = VIGNETTE_SHADER
	material = _material

	# 宽高比按实际控件尺寸算, 窗口 / 分辨率一变就要重算
	resized.connect(_update_aspect)
	_update_aspect()

	# 平时不跑 _process —— 只有闪动 / 收紧在跑的时候才需要每帧推进
	set_process(false)
	set_intensity(0.0)
	pass


func _process(_delta: float) -> void:
	var now: float = Global.master_time

	if _flash_active:
		var flash_elapsed: float = now - _flash_start_ms
		# 时钟倒流 (重开 / 切歌) 时这一记已经过期, 直接收掉
		if flash_elapsed < 0.0:
			_end_flash()
		else:
			_flash = _flash_peak * exp(-flash_elapsed / FLASH_DECAY_MS)
			if _flash < FLASH_END_THRESHOLD:
				_end_flash()
				pass
			pass
		pass

	if _strain_active:
		var strain_elapsed: float = now - _strain_start_ms
		if strain_elapsed < 0.0:
			_end_strain()
		else:
			_strain = exp(-strain_elapsed / STRAIN_RECOVER_MS)
			if _strain < FLASH_END_THRESHOLD:
				_end_strain()
				pass
			pass
		pass

	_push_params()
	pass


# ---------- 对外接口 ----------
## 设置底子强度 (0 ~ 1); 由 EffectManager 每帧写入
func set_intensity(value: float) -> void:
	_base_intensity = clampf(value, 0.0, 1.0)
	_push_params()
	pass


## 漏掉一个音符: 边缘收紧并压暗一下 (由 EffectManager 调用)
## INFO: 已经在恢复中也照常重置 —— 连丢时每次都收到底, 读起来就是"一路在挫"
func strain_once() -> void:
	_strain = 1.0
	_strain_start_ms = Global.master_time
	_strain_active = true
	_update_process_state()
	_push_params()
	pass


## 打中一个音符: 内缘闪一下 (由 EffectManager 调用)
## INFO: 与底子相加; 每次命中只加 FLASH_GAIN, 连打会累加并封顶, 不是频闪
## @param strength: 这一记的强度 (0 ~ 1, 判定等级); <= 0 直接忽略
func flash_once(strength: float = 1.0) -> void:
	if strength <= 0.0:
		# INFO: 不能拿 0 强度去"闪" —— 那会把正在衰减的那一记直接掐掉
		return

	var now: float = Global.master_time
	var current: float = 0.0
	if _flash_active:
		var elapsed: float = now - _flash_start_ms
		if elapsed >= 0.0:
			current = _flash_peak * exp(-elapsed / FLASH_DECAY_MS)
			pass
		pass

	_flash_peak = minf(current + FLASH_GAIN * clampf(strength, 0.0, 1.0), 1.0)
	_flash = _flash_peak
	_flash_start_ms = now
	_flash_active = true
	_update_process_state()
	_push_params()
	pass


# ---------- 内部 ----------
## 把底子 / 命中 / 收紧三个强度分别写给 shader
func _push_params() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("intensity", _base_intensity)
	_material.set_shader_parameter("flash", clampf(_flash, 0.0, 1.0))
	_material.set_shader_parameter("strain", clampf(_strain, 0.0, 1.0))
	pass


## 收掉一次闪动
func _end_flash() -> void:
	_flash = 0.0
	_flash_peak = 0.0
	_flash_active = false
	_update_process_state()
	pass


## 收掉一次收紧
func _end_strain() -> void:
	_strain = 0.0
	_strain_active = false
	_update_process_state()
	pass


## 闪动与收紧两条都停了, 才把 _process 关掉
func _update_process_state() -> void:
	set_process(_flash_active or _strain_active)
	pass


## 把当前控件的宽高比写给 shader, 让四周的带子像素宽度一致
func _update_aspect() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	pass
