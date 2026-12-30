## HeartLine 手绘心电图纸条
##
## heart 谱面效果的视觉载体: 一条经典心电图 (P-QRS-T) 折线, 像监护仪一样从右往左滚动。
## 笔尖固定在条带右侧, 随玩家打击一段段往前"画"出去 —— 打不中就不往前画,
## 心跳是玩家自己踩出来的。每次命中正好推进一个完整心搏 (尖峰必定画出来),
## 画满不再"从右瞬移回左": 旧波形顺着左边缘滚出去。
##
## 视觉走手绘纸感: 每个心搏的点位带确定性小抖动, 三层描边 (洇墨底层 / 红铅笔主线 /
## 深色笔芯), 笔尖是一枚会随命中亮一下的墨点。
##
## 相位取自 Global.master_time —— 与音符判定用的是同一个时钟, 暂停 / 继续倒计时
## 期间它会一起冻结 (笔尖的推进动画也一起冻住)。
##
## 对外接口 (EffectManager 是当前唯一的主人):
##   beat = true  (set_beat(true))  —— 上场: 清空并从最左边起笔
##   beat = false (set_beat(false)) —— 退场: 停笔 (整体淡出由 EffectManager 写 modulate.a)
##   advance(strength)              —— 玩家打中一个音符, 笔尖往前画一个心搏
##   rewind()                       —— 玩家漏掉一个音符, 笔尖往回退半个心搏
##   reset_now()                    —— 立即清空 (重开游戏时用)


class_name HeartLine extends Control


@export_group("外观")
## 折线颜色 (整体亮度由 EffectManager 写 modulate.a 控制)
@export var line_color: Color = Color(0.78, 0.18, 0.15, 0.95)

## 折线宽度 (像素)
@export_range(0.5, 12.0, 0.5) var line_width: float = 2.4

## 波形半高占控件高度的比例
@export_range(0.01, 0.5, 0.01) var amplitude_ratio: float = 0.32

## 基线位置 (0 = 贴控件顶部, 1 = 贴底部)
@export_range(0.0, 1.0, 0.01) var baseline_ratio: float = 0.62

## 笔尖离右边缘的距离 (占控件宽度的比例)
@export_range(0.0, 0.3, 0.005) var tip_margin_ratio: float = 0.06

@export_group("推进")
## 笔尖推到新位置的时长 (秒)
## INFO: 打击是瞬时的, 但笔尖要"走"过去 —— 直接跳过去会像掉帧; 0 就是瞬移。
##       密集连打时后一次推进是从笔尖当前位置接着走的 (见 advance), 所以不会积压
@export_range(0.0, 0.5, 0.01) var advance_glide: float = 0.08

## 条带内同时显示几个心搏
@export_range(1, 32, 1) var beat_count: int = 8

@export_group("状态")
## 是否在场 —— true 时笔尖随打击往前走; false 时停笔 (什么都不显示)
@export var beat: bool = false:
	set(value):
		# INFO: 同值早退 —— 两个 heart 效果重叠时 EffectManager 会重复置 true,
		#       不早退的话心电图会从半途重新起笔
		if beat == value:
			return
		beat = value
		if beat:
			# 上场: 清空, 从最左边起笔
			_is_running = true
			_target_beats = 0.0
			_drawn_beats = 0.0
			_glide_from = 0.0
			_glide_start_ms = Global.master_time
			_dab_peak = 0.0
			queue_redraw()
			pass
		else:
			# 退场: 停笔 (画面上留着最后那一笔, 整体淡出由 EffectManager 的 modulate.a 负责)
			_is_running = false
			pass
		pass


## 一段心电图的归一化模板 (x: 0~1, y: -1~1)
## INFO: 屏幕坐标 y 向下, 所以向上的波峰写负值。顺序: 基线 → P 波 → 基线 →
##       QRS 波群 → 基线 → T 波 → 基线; 首尾两点都必须落在基线上,
##       否则相邻两趟之间会多出一条竖直连线
const HEART_TEMPLATE: Array[Vector2] = [
	Vector2(0.00, 0.0),
	Vector2(0.10, 0.0),
	Vector2(0.14, -0.18),
	Vector2(0.18, 0.0),
	Vector2(0.26, 0.0),
	Vector2(0.30, 0.10),
	Vector2(0.33, -1.0),
	Vector2(0.36, 0.55),
	Vector2(0.40, 0.0),
	Vector2(0.52, 0.0),
	Vector2(0.60, -0.30),
	Vector2(0.68, 0.0),
	Vector2(0.80, 0.0),
	Vector2(1.00, 0.0),
]

## 洇墨底层相对主线的宽度倍数与透明度
const SMUDGE_WIDTH_SCALE: float = 3.4
const SMUDGE_ALPHA: float = 0.16

## 笔芯相对主线的宽度倍数与压暗程度
const CORE_WIDTH_SCALE: float = 0.45
const CORE_DARKEN: float = 0.28

## 每个心搏的点位手抖幅度 (占控件高度的比例)
const JITTER_RATIO: float = 0.016

## 命中后笔尖墨点的衰减时间常数 (毫秒)
const DAB_DECAY_MS: float = 160.0

## 笔尖平时保留的最低墨点亮度 (完全熄灭会像线断了)
const DAB_IDLE: float = 0.25

## 漏掉一个音符时笔尖往回退多少 (单位: 心搏)
## INFO: 半步而不是一整步 —— 一次失误不该把一次命中完全抹平, 否则准度刚好一半的
##       玩家会让心电图长期贴在零点, 特效等于没画
const REWIND_BEATS: float = 0.5


## 本帧实际要画的点 —— 复用同一个数组, 避免每帧新建
var _visible: PackedVector2Array = PackedVector2Array()

## 目标笔尖位置 (单位: 心搏数, 0 = 还没画)
var _target_beats: float = 0.0

## 实际画到哪 —— 平滑地追 _target_beats, 不会瞬移
var _drawn_beats: float = 0.0

## 本次推进的起点
var _glide_from: float = 0.0

## 本次推进的起始时刻 (取 Global.master_time)
var _glide_start_ms: float = 0.0

## 是否在场 (beat 为真时才画)
var _is_running: bool = false

## 笔尖墨点本次命中踩出来的峰值 (0 ~ 1)
var _dab_peak: float = 0.0

## 本次墨点的起始时刻
var _dab_start_ms: float = 0.0


# ---------- 节点重载函数 ----------
func _ready() -> void:
	# 纯视觉组件, 不能挡住底下的按钮 (与 Pulse 一致)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 布局按实际尺寸现算, 尺寸一变重画一次即可
	resized.connect(queue_redraw)
	pass


func _process(_delta: float) -> void:
	if not _is_running:
		return
	if _drawn_beats <= 0.0 and _target_beats <= 0.0:
		# 还没画过东西, 不必每帧重算
		return

	var now: float = Global.master_time
	# 重开游戏时 master_time 会跳回负数, 锚点必须跟着退, 否则笔尖会僵在半路
	if now < _glide_start_ms:
		_glide_start_ms = now
		pass

	# 笔尖平滑地追到目标
	var glide_ms: float = maxf(advance_glide, 0.0) * 1000.0
	var t: float = 1.0
	if glide_ms > 0.0:
		t = clampf((now - _glide_start_ms) / glide_ms, 0.0, 1.0)
		pass
	_drawn_beats = lerpf(_glide_from, _target_beats, _ease_out(t))

	queue_redraw()
	pass


func _draw() -> void:
	if _drawn_beats <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return

	_collect_visible_points()
	if _visible.size() < 2:
		return

	# 三层描边: 先一层宽而淡的洇墨, 再画红铅笔主线, 最后压一道细笔芯
	var smudge: Color = Color(line_color, line_color.a * SMUDGE_ALPHA)
	draw_polyline(_visible, smudge, line_width * SMUDGE_WIDTH_SCALE, true)
	draw_polyline(_visible, line_color, line_width, true)
	var core_color: Color = line_color.darkened(CORE_DARKEN)
	core_color.a = line_color.a
	draw_polyline(_visible, core_color, maxf(line_width * CORE_WIDTH_SCALE, 1.0), true)

	_draw_tip_dab(_visible[_visible.size() - 1])
	pass


# ---------- 对外接口 ----------
## 玩家打中一个音符: 笔尖往前画一个完整心搏 (由 EffectManager 调用)
## @param strength: 判定强度 (0 ~ 1), 只影响笔尖墨点亮一下的幅度
func advance(strength: float = 1.0) -> void:
	if not _is_running:
		return

	# 后一次从笔尖当前所在位置接着走, 而不是从上一个目标跳过去
	_glide_from = _drawn_beats
	_glide_start_ms = Global.master_time
	_target_beats += 1.0

	_dab_peak = clampf(strength, 0.0, 1.0)
	_dab_start_ms = Global.master_time
	queue_redraw()
	pass


## 玩家漏掉一个音符: 笔尖往回退半个心搏 (由 EffectManager 调用)
func rewind() -> void:
	if not _is_running:
		return

	_glide_from = _drawn_beats
	_glide_start_ms = Global.master_time

	# 退到 0 就打住 (已经空了之后再漏也不会变成负数)
	_target_beats = maxf(_target_beats - REWIND_BEATS, 0.0)
	queue_redraw()
	pass


## 设置 beat —— 与直接写 beat 属性等价, 给外部调用用
func set_beat(value: bool) -> void:
	beat = value
	pass


## 立即清空 (重开游戏 / 退出时由 EffectManager 调用)
func reset_now() -> void:
	beat = false
	_is_running = false
	_target_beats = 0.0
	_drawn_beats = 0.0
	_glide_from = 0.0
	_dab_peak = 0.0
	queue_redraw()
	pass


# ---------- 内部 ----------
## 0~1 的缓出映射 (笔尖快起慢收, 看起来像"啪"地一下画出去)
func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


## 笔尖横坐标 (像素)
func _tip_x() -> float:
	return size.x * (1.0 - tip_margin_ratio)


## 一个心搏占的像素宽度
func _beat_width() -> float:
	return _tip_x() / float(maxi(beat_count, 1))


## 按当前笔尖位置生成可见的心电点 (从左边窗口缘一直到笔尖)
func _collect_visible_points() -> void:
	_visible.resize(0)

	var beat_w: float = _beat_width()
	var tip_x: float = _tip_x()
	var baseline_y: float = size.y * baseline_ratio
	var amplitude: float = size.y * amplitude_ratio
	var jitter: float = size.y * JITTER_RATIO

	var window_start: float = maxf(_drawn_beats - float(maxi(beat_count, 1)), 0.0)
	var drawn: float = _drawn_beats

	# 可见窗口覆盖到第几个心搏
	var first_beat: int = int(floor(window_start))
	var last_beat: int = int(floor(drawn))

	for beat_index: int in range(first_beat, last_beat + 1):
		for point_index: int in HEART_TEMPLATE.size():
			var template: Vector2 = HEART_TEMPLATE[point_index]
			var beat_pos: float = float(beat_index) + template.x
			if beat_pos < window_start - 0.0001:
				continue
			if beat_pos > drawn + 0.0001:
				# 心搏模板的 x 单调递增, 后面的点也一定越界
				break

			var x: float = tip_x - (drawn - beat_pos) * beat_w
			var y: float = baseline_y + template.y * amplitude
			y += _jitter(beat_index, point_index, 0) * jitter
			_visible.append(Vector2(x, y))
			pass
		pass

	# 笔尖要精确落在折线上: 按 _drawn_beats 的小数部分插值出当前点
	if drawn > 0.0:
		var phase_beat: int = int(floor(drawn))
		var phase: float = drawn - float(phase_beat)
		var tip_y: float = baseline_y + _template_y_at(phase) * amplitude
		tip_y += _jitter(phase_beat, -1, 0) * jitter
		var tip_point: Vector2 = Vector2(tip_x, tip_y)
		if _visible.is_empty() or _visible[_visible.size() - 1].distance_to(tip_point) > 0.01:
			_visible.append(tip_point)
			pass
		pass
	pass


## 模板在相位 phase (0~1) 处的归一化 y
func _template_y_at(phase: float) -> float:
	var p: float = clampf(phase, 0.0, 1.0)
	for i: int in HEART_TEMPLATE.size() - 1:
		var a: Vector2 = HEART_TEMPLATE[i]
		var b: Vector2 = HEART_TEMPLATE[i + 1]
		if p >= a.x and p <= b.x:
			var t: float = (p - a.x) / maxf(b.x - a.x, 0.0001)
			return lerpf(a.y, b.y, t)
		pass
	return 0.0


## 确定性手抖: 同一心搏同一点每次绘制都偏到同一处 (不会抖成噪点)
## @return: -1 ~ 1
func _jitter(beat_index: int, point_index: int, salt: int) -> float:
	var n: float = sin(float(beat_index) * 12.9898 + float(point_index) * 78.233 + float(salt) * 37.719) * 43758.5453
	return fposmod(n, 2.0) - 1.0


## 笔尖墨点: 平时留一点微光, 命中时短促亮一下
func _draw_tip_dab(tip: Vector2) -> void:
	var now: float = Global.master_time
	var elapsed: float = maxf(now - _dab_start_ms, 0.0)
	var kick: float = _dab_peak * exp(-elapsed / DAB_DECAY_MS)
	var dab: float = clampf(DAB_IDLE + kick, 0.0, 1.0)

	var warm: Color = line_color.lightened(0.25)
	warm.a = line_color.a
	var bright: Color = Color(1.0, 0.87, 0.78, line_color.a)

	# 外圈光晕 → 墨点本体 → 中心亮点
	draw_circle(tip, line_width * (2.6 + 2.2 * dab), Color(warm, 0.10 + 0.16 * dab))
	draw_circle(tip, line_width * (1.2 + 0.4 * dab), Color(warm, 0.55 + 0.35 * dab))
	draw_circle(tip, line_width * (0.45 + 0.25 * dab), Color(bright, 0.65 + 0.3 * dab))
	pass
