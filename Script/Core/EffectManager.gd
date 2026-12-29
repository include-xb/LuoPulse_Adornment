## EffectManager 谱面效果管理器
##
## 负责 chart.lp 的 Effects 段。目前支持两种效果 (参数与校验完全一致):
##   change —— 轨道换位: 把整根 Column 沿 x 挪到别的槽位, duration 到期后复原。
##   heart  —— change 的超集: 换位之外, 还整组收紧判定窗口, 并淡入两样同相位的视觉反馈:
##             心电图 (HeartLine) 与屏幕边缘的血色光晕 (HeartVignette, 随心跳闪动)。
##             changed 传恒等排列 (如 [ 1, 2, 3, 4 ]) 就是"只收紧判定 + 这两样视觉, 不换位"。
##
## changed 允许重复 / 留空: 每个槽位写一根轨道号 (changed[槽位] = 轨道号), 重复值取第一次
## 出现的位置, 没出现的轨道留在原位 —— 因此可能有两根轨道落在同一槽位 (重叠)。
## 例如 [1,2,4,4]: 槽位 3 与槽位 4 都写了轨道 4, 轨道 4 去槽位 3; 轨道 3 没出现,
## 留在原位 (也是槽位 3), 于是轨道 3 / 4 重叠。重叠的轨道在判定时共同响应
## (与 LPEditor 预览窗口的 slot_mapping 一致)。
##
## 换位挪的是 Column 节点本身; 轨道面 / 判定线 / 粒子 / 音符 (NotePool) 都是它的子节点,
## 会整体跟着走, 所以"看到的轨道在哪"与"音符在哪"永远是同一处。
##
## INFO: 换位与 heart 是两条独立的时间线 —— 换位槽会被后来的效果顶掉并提前收尾
##       (见 _active_index), 而 heart 的判定收紧 / 心电图必须跑到它自己的结束时间
##       (见 _heart_start_ms / _heart_end_ms)。少任何一条都会留下"判定窗口永久收紧"。

extends Node

class_name EffectManager

## 换位动画的单程时长 (秒), 换位与复原都用它
@export var effect_change_time: float = 0.2

## heart 特效期间屏幕边缘血色光晕的底子强度 (0 = 平时全暗, 只在打中音符时才亮)
## INFO: 底子只表示"这个效果正开着"; 打击闪动是叠加在它上面的, 调得接近 1 就看不见闪了
@export_range(0.0, 1.0, 0.01) var heart_vignette_base: float = 0.3

## 无音符时心电图自动前进的速度 (占整屏/秒)
@export_range(0.0, 0.2, 0.001) var heart_auto_advance_speed: float = 0.18

## 停手多久后开始自动前进 (秒); 0 = 立即
@export_range(0.0, 10.0, 0.1) var heart_auto_advance_delay: float = 0.5

## 动画时长的下限 (秒) —— 防止导出变量被设成 0 导致除零
const MIN_CHANGE_TIME: float = 0.001

## 判定"两根轨道重叠"的 x 容差 (槽位间距为 1.0)
## INFO: 5% 槽宽 —— 换位动画收敛到 0.2s 附近时两根轨迹的间距已经小于它, 视觉上就是重合了
const OVERLAP_EPSILON: float = 0.05

## 点击位置到最近轨道的最大判定距离 (世界坐标)
## INFO: 槽位间距 1.0, 空槽位到相邻轨道的距离是 1.0, 必须排除;
##       换位途中轨道最多偏离槽心 0.5, 取 0.55 留一点浮点余量
const MAX_JUDGE_DISTANCE: float = 0.55

## 换位动画的指数收敛: 与 LPEditor 预览窗口的轨道切换一致, 起步快、尾部柔和
## 名义时长 = effect_change_time × POSITION_RAMP_SCALE —— 指数收敛的理论终点在无穷远,
## 取 3 倍时结束时残差只有 1 - e^-9 ≈ 0.01%, _finish_active 的精确归位看不出跳变
const POSITION_RAMP_SCALE: float = 3.0

## 名义时长内走过的指数幂次 (3 × POSITION_RAMP_SCALE)
## INFO: 由它反推的收敛速率仍是每 effect_change_time 走完 95% —— 与预览窗口的 CHANGE_RAMP 同义
const POSITION_EASE_POWER: float = 3.0 * POSITION_RAMP_SCALE

## 参与换位的轨道 (下标必须与 Gameplay.get_input_processor 一致, 由 Gameplay 注入)
var _tracks: Array = [ ]

## 各轨道的原始 x (出生槽位), 下标 = 轨道号
var _origin_x: PackedFloat32Array = PackedFloat32Array()

## 槽位坐标 (升序): _slot_x[slot] 就是从左数第 slot 个槽位的世界 x
var _slot_x: PackedFloat32Array = PackedFloat32Array()

## 校验通过的 change 效果 (按 time 升序)
var _effects: Array = [ ]

## 下一个待触发的效果在 _effects 中的下标
var _cursor: int = 0

## 当前生效的效果下标 (-1 表示没有)
var _active_index: int = -1

## 布局版本号: "槽位 → 轨道" 的目标布局每变化一次就 +1
## INFO: 换位触发 / 复原完成 / 复位时递增。Gameplay 在 tick 后比较它来同步按住中的输入 ——
##       按住状态必须跟着槽位走, 不能跟着轨道身份走 (见 Gameplay._resync_held_inputs)
var layout_generation: int = 0

## 心电图折线节点 (Gameplay 注入; 没接上时为 null, 此时 heart 只收紧判定窗口)
var _heart_line: HeartLine = null

## 屏幕边缘的血色光晕节点 (Gameplay 注入; 可缺)
## INFO: 特效期间它只有一层底子 (heart_vignette_base), 闪动由玩家打中音符时踩出来
##       (见 on_note_hit)
var _heart_vignette: HeartVignette = null

## 心跳颤动节点 (Gameplay 注入; 可缺) —— 触发时让 3D 演奏区向下沉再弹回
var _heart_pulse: HeartPulse = null

## 当前 heart 效果的起止时刻 (毫秒), _heart_end_ms < 0 表示没有 heart 生效
## INFO: 特意只记时刻、不记下标 —— 效果在 _effects 里的生命周期与它的存续时间无关
var _heart_start_ms: float = -1.0
var _heart_end_ms: float = -1.0

## heart 当前的整体淡入淡出 (0 ~ 1) —— 命中触发心跳颤动时作为幅度
var _heart_fade: float = 0.0

## 距上一次命中/漏键的空闲时间 (毫秒) —— 达到延迟后开始自动推进
var _heart_idle_ms: float = 0.0

## 上一次 tick 的 master_time (毫秒); < 0 表示还没开始累计
var _heart_last_tick_ms: float = -1.0

## 当前效果: 各轨道在触发瞬间的 x (上升段的起点)
var _from_x: PackedFloat32Array = PackedFloat32Array()

## 当前效果: 各轨道的目标 x
var _to_x: PackedFloat32Array = PackedFloat32Array()


# ---------- 对外接口 ----------
## 载入效果列表并复位 (Gameplay 在 _ready 与重开时调用)
## @param tracks: Column 节点数组, 下标必须与 Gameplay.get_input_processor 一致
## @param raw_effects: chart.lp 的 Effects 段原文 (缺失或非法时传空数组)
## @param heart_line: 心电图节点; 不传则 heart 只收紧判定窗口
## @param heart_vignette: 屏幕边缘的血色光晕节点; 不传则只出心电图
## @param heart_pulse: 心跳颤动节点; 不传则只出心电图与光晕
func setup(tracks: Array, raw_effects: Variant, heart_line = null, heart_vignette = null, heart_pulse = null) -> void:
	_tracks = tracks
	_heart_line = heart_line
	_heart_vignette = heart_vignette
	_heart_pulse = heart_pulse

	# 槽位坐标只记一次: 重开时轨道可能正被效果挪着, 那时读到的不是原位
	if _origin_x.size() != _tracks.size():
		_capture_origin()
		pass

	_effects = _parse_effects(raw_effects)
	reset()
	pass


## 复位: 清空进度并把所有轨道放回原始槽位 (重开游戏时调用)
func reset() -> void:
	_cursor = 0
	_active_index = -1
	layout_generation += 1
	for i: int in _tracks.size():
		var track: Node3D = _tracks[i]
		if is_instance_valid(track):
			track.position.x = _origin_x[i]
			pass
		pass

	# heart 的状态必须一起复位: 收紧的判定窗口是静默的全局状态, 泄漏了不会有任何报错
	_heart_start_ms = -1.0
	_heart_end_ms = -1.0
	_heart_fade = 0.0
	_heart_idle_ms = 0.0
	_heart_last_tick_ms = -1.0
	Global.apply_judge_window(false)
	if _heart_line:
		_heart_line.modulate.a = 0.0
		_heart_line.reset_now()
		pass
	if _heart_vignette:
		_heart_vignette.set_intensity(0.0)
		pass
	if _heart_pulse:
		_heart_pulse.stop()
		pass
	pass


## 每帧推进 (由 Gameplay 在游戏进行中调用)
## @param master_time: 主时间 (ms), 与音符判定用的是同一个时钟
func tick(master_time: float) -> void:
	if _effects.is_empty():
		return

	# 触发所有已到期的效果 —— 同一帧内可以连触发多个
	while _cursor < _effects.size() and master_time >= float(_effects[_cursor]["time"]):
		_activate(_cursor)
		_cursor += 1
		pass

	# INFO: 两个槽位各推进各的, 不能因为换位槽空了就提前 return ——
	#       换位会被后来的效果顶掉并先收尾, 而 heart 必须跑到它自己的结束时间
	if _active_index >= 0:
		_apply_positions(master_time)
		pass

	if _heart_end_ms >= 0.0:
		_apply_heart(master_time)
		# _apply_heart 到期时可能已经调用 _finish_heart(), 结束后不要再自动推进
		if _heart_end_ms >= 0.0:
			_update_heart_auto_advance(master_time)
			pass
		pass
	pass


## 玩家打中一个音符: 心电图往前画一段, 同时让演奏区向下颤一下
## INFO: 只在 heart 特效期间起作用 —— 特效没开时这里直接返回, 所以打击路径可以无脑调它。
##       强度按判定等级给 (与轨道闪光同一张表), "丢失"档是 0, 双重保证 miss 什么都不触发
## @param strength: 闪动强度 (0 ~ 1)
func on_note_hit(strength: float = 1.0) -> void:
	if strength <= 0.0 or _heart_start_ms < 0.0:
		# 判定为"丢失"的打击不算打中; 或者当前不在 heart 特效期间
		return

	# 有真实命中: 重新开始空闲计时, 自动步进只填充停手后的空档
	_heart_idle_ms = 0.0

	if _heart_vignette:
		# _heart_vignette.flash_once(strength)
		pass

	if _heart_line:
		# 心电图不按判定等级区分 —— 打中了就往前画一段
		_heart_line.advance()
		pass

	# 心跳与心电图同一条逻辑: 打中了才跳; 幅度吃 heart 的整体 fade
	if _heart_pulse:
		_heart_pulse.beat_once(_heart_fade)
		pass
	pass


## 玩家漏掉一个音符: 心电图往回退半步, 屏幕边缘那层血色底子暗一下
## INFO: 与 on_note_hit 相对 (命中推进, 漏键倒退), 同样只在 heart 特效期间起作用。
##       注意长键"按了一半松手"的尾判丢失**不走这里** —— 那一条长键的头部已经推进过了,
##       一条长键的净收益仍是 +1
func on_note_miss() -> void:
	if _heart_start_ms < 0.0:
		# 当前不在 heart 特效期间
		return

	# 漏键也重新开始空闲计时, 让这次后退完整显示出来
	_heart_idle_ms = 0.0

	if _heart_line:
		_heart_line.rewind()
		pass

	if _heart_vignette:
		_heart_vignette.dim_once()
		pass
	pass


## 找出当前所有"站在一起"的轨道 (0-based, 升序)
## INFO: changed 允许重复 / 留空, 换位后可能有两根轨道落在同一个槽位 (视觉上完全重合),
##       判定时应当一起响应。判据是"与最近轨道的 x 相差不超过 OVERLAP_EPSILON" ——
##       不能直接用"离点击位置同样近": 点击位置是连续世界坐标, 相邻槽位本来就相距 1.0
## @param world_x: 点击位置换算出的世界 x
## @return: 轨道下标数组; 点击位置附近没有轨道 (例如空槽位) 时返回空数组
func track_indices_for_world_x(world_x: float) -> Array[int]:
	var result: Array[int] = [ ]
	if _tracks.is_empty():
		return result

	var best_index: int = -1
	var best_distance: float = INF
	for i: int in _tracks.size():
		var track: Node3D = _tracks[i]
		if not is_instance_valid(track):
			continue
		var distance: float = absf(track.position.x - world_x)
		# 用 < 而非 <=: 两根轨道对称地分居点击位置两侧时取小下标, 保证结果确定
		if distance < best_distance:
			best_distance = distance
			best_index = i
			pass
		pass

	# 空槽位: 最近的轨道在相邻槽位 (相距 1.0), 不能算进来
	if best_index < 0 or best_distance > MAX_JUDGE_DISTANCE:
		return result

	var best_x: float = _tracks[best_index].position.x
	for i: int in _tracks.size():
		var track: Node3D = _tracks[i]
		if not is_instance_valid(track):
			continue
		if absf(track.position.x - best_x) <= OVERLAP_EPSILON:
			result.append(i)
			pass
		pass
	return result


## 兼容旧调用: 只取最近的一根 (没有就近轨道时 -1)
func track_index_for_world_x(world_x: float) -> int:
	var indices: Array[int] = track_indices_for_world_x(world_x)
	return indices[0] if not indices.is_empty() else -1


## 槽位号 → 当前站在该槽位上的所有轨道号 (键盘 D/F/J/K 走这条)
func track_indices_for_slot(slot: int) -> Array[int]:
	if slot < 0 or slot >= _slot_x.size():
		return [ ]
	return track_indices_for_world_x(_slot_x[slot])


## 目标布局下站在 slot 槽位上的所有轨道号 (0-based)
## INFO: 按各轨道换位后的"终点"算, 而不是动画中途的实时位置 ——
##       Gameplay 在布局切换的那一刻就据此转移按住中的输入 (见 _resync_held_inputs)
func target_track_indices_for_slot(slot: int) -> Array[int]:
	var result: Array[int] = [ ]
	if slot < 0 or slot >= _slot_x.size():
		return result

	var target_x: float = _slot_x[slot]
	for i: int in _tracks.size():
		var track_x: float = _to_x[i] if _active_index >= 0 else _origin_x[i]
		if absf(track_x - target_x) <= OVERLAP_EPSILON:
			result.append(i)
			pass
		pass
	return result


## 兼容旧调用
func track_index_for_slot(slot: int) -> int:
	var indices: Array[int] = track_indices_for_slot(slot)
	return indices[0] if not indices.is_empty() else -1


# ---------- 内部: 状态推进 ----------
## 触发一个效果: 记下各轨道此刻的位置, 算出各自的目标槽位
## INFO: 起点按效果自己的 time 求, 不按当前帧的 master_time ——
##       万一这一帧卡顿导致触发迟到, 起点也不会把迟到的这段算进去, 视觉上不会多跳一下
func _activate(index: int) -> void:
	var effect: Dictionary = _effects[index]
	var start: float = float(effect["time"])
	var changed: PackedInt32Array = effect["changed"]

	_from_x.resize(_tracks.size())
	_to_x.resize(_tracks.size())
	for i: int in _tracks.size():
		_from_x[i] = _track_x_at(i, start)
		# changed[槽位] 存的是轨道号 (1-based), 反查本轨道该去哪个槽位。
		# INFO: 重复值取第一次出现的位置 (与 LPEditor 预览一致); 某个轨道号没出现
		#       就把它的目标设成原位 —— 于是可能有两根轨道落到同一槽位 (重叠)
		var slot: int = changed.find(i + 1)
		_to_x[i] = _slot_x[slot] if slot >= 0 else _origin_x[i]
		pass

	_active_index = index
	layout_generation += 1

	# heart = change 的超集: 换位之外, 再收紧判定窗口并点亮心电图
	if str(effect["type"]) == "heart":
		_start_heart(start, float(effect["duration"]))
		pass
	pass


## 把当前效果的位置写进各轨道
## INFO: 上升与下降两条 ramp 同时推进, 不用 if/else 分段 ——
##       duration 短于动画时长时它会自然退化成平滑的帐篷形, 不会跳变
func _apply_positions(master_time: float) -> void:
	var effect: Dictionary = _effects[_active_index]
	var start: float = float(effect["time"])
	var change: float = _position_change_ms()
	var restore_end: float = start + float(effect["duration"]) + change

	# 复原完毕: 精确归位并结束本次效果
	if master_time >= restore_end:
		_finish_active()
		return

	var up: float = clampf((master_time - start) / change, 0.0, 1.0)
	var down: float = clampf((restore_end - master_time) / change, 0.0, 1.0)

	for i: int in _tracks.size():
		var track: Node3D = _tracks[i]
		if not is_instance_valid(track):
			continue
		track.position.x = _position_at(i, up, down)
		pass
	pass


## 结束当前效果并归位
func _finish_active() -> void:
	_active_index = -1
	layout_generation += 1
	for i: int in _tracks.size():
		var track: Node3D = _tracks[i]
		if is_instance_valid(track):
			track.position.x = _origin_x[i]
			pass
		pass
	pass


# ---------- 内部: heart ----------
## 开始 heart: 整组收紧判定窗口 + 点亮心电图 (换位部分已由 _activate 完成)
## @param start: 效果触发时刻 (毫秒)
## @param duration: 效果持续时间 (毫秒)
func _start_heart(start: float, duration: float) -> void:
	_heart_start_ms = start
	# 结束时刻与换位一致: 复原 ramp 的时长也算在持续时间内
	_heart_end_ms = start + duration + _change_time_ms()
	_heart_fade = 0.0
	_heart_idle_ms = 0.0
	_heart_last_tick_ms = -1.0
	Global.apply_judge_window(true)
	if _heart_line:
		_heart_line.set_beat(true)
		pass
	if _heart_pulse:
		_heart_pulse.stop()
		pass
	pass


## 每帧推进 heart: 心电图 / 血色光晕按与换位同款的一对 ramp 淡入淡出, 到期收尾
## INFO: 心跳颤动不在这里推进 —— 它由 on_note_hit 触发, 这里只把当前的 fade 记下来
##       当作下一次跳动的幅度
func _apply_heart(master_time: float) -> void:
	if master_time >= _heart_end_ms:
		_finish_heart()
		return

	var change: float = _change_time_ms()
	var up: float = clampf((master_time - _heart_start_ms) / change, 0.0, 1.0)
	var down: float = clampf((_heart_end_ms - master_time) / change, 0.0, 1.0)
	# 取两条 ramp 的较小值: 开头淡入、结尾淡出, 中段恒为 1
	var fade: float = minf(_ease(up), _ease(down))
	_heart_fade = fade

	if _heart_line:
		_heart_line.modulate.a = fade
		pass

	# 光晕平时只留一层底子, 闪动由玩家打中音符时踩出来 (见 on_note_hit)
	if _heart_vignette:
		_heart_vignette.set_intensity(fade * heart_vignette_base)
		pass
	pass


## 无音符时平滑推进心电图: 每帧只前进一小段
## INFO: 只在 tick() 被调用时累计 —— 暂停 / 继续倒计时期间 Gameplay 不会调 tick,
##       所以自动前进会跟心电图一起冻结
func _update_heart_auto_advance(master_time: float) -> void:
	if _heart_line == null:
		return
	if heart_auto_advance_speed <= 0.0:
		return

	if _heart_last_tick_ms < 0.0 or master_time < _heart_last_tick_ms:
		_heart_last_tick_ms = master_time
		_heart_idle_ms = 0.0
		return

	# 时间步长夹一下: 卡顿 / 加载造成的大跳不应该让笔尖瞬移
	var dt_ms: float = minf(master_time - _heart_last_tick_ms, 100.0)
	_heart_last_tick_ms = master_time

	var delay_ms: float = heart_auto_advance_delay * 1000.0
	_heart_idle_ms = minf(_heart_idle_ms + dt_ms, delay_ms)
	if _heart_idle_ms < delay_ms:
		return

	_heart_line.advance_auto(heart_auto_advance_speed * dt_ms / 1000.0)
	pass


## 结束 heart: 恢复常规判定窗口 + 收起心电图
## INFO: 心电图置 false 后不会立刻消失 —— 它会画完当前这一趟再清空 (见 HeartLine)
func _finish_heart() -> void:
	_heart_start_ms = -1.0
	_heart_end_ms = -1.0
	_heart_fade = 0.0
	_heart_idle_ms = 0.0
	_heart_last_tick_ms = -1.0
	Global.apply_judge_window(false)
	if _heart_line:
		_heart_line.modulate.a = 0.0
		_heart_line.set_beat(false)
		pass
	if _heart_vignette:
		_heart_vignette.set_intensity(0.0)
		pass
	if _heart_pulse:
		_heart_pulse.stop()
		pass
	pass


## 第 i 根轨道在给定主时间下的 x (按当前生效的效果推算; 没有效果时就是原始 x)
## 只给"新效果接管"时取起点用
func _track_x_at(track_index: int, master_time: float) -> float:
	if _active_index < 0:
		return _origin_x[track_index]

	var effect: Dictionary = _effects[_active_index]
	var start: float = float(effect["time"])
	var change: float = _position_change_ms()
	var restore_end: float = start + float(effect["duration"]) + change
	if master_time >= restore_end:
		return _origin_x[track_index]

	var up: float = clampf((master_time - start) / change, 0.0, 1.0)
	var down: float = clampf((restore_end - master_time) / change, 0.0, 1.0)
	return _position_at(track_index, up, down)


## 第 i 根轨道在两条 ramp 进度下的 x
## INFO: 上升与下降都用指数收敛, 与 LPEditor 预览窗口的轨道切换一致
func _position_at(track_index: int, up: float, down: float) -> float:
	var risen: float = lerpf(_from_x[track_index], _to_x[track_index], _rise_ease(up))
	return lerpf(risen, _origin_x[track_index], _fall_weight(down))


## 换位的名义单程时长 (毫秒)
## INFO: 指数收敛的尾部无限长, 这里取"走到 95% 的时间"的 POSITION_RAMP_SCALE 倍,
##       结束时残差已经看不出来
func _position_change_ms() -> float:
	return _change_time_ms() * POSITION_RAMP_SCALE


## 单程动画时长 (毫秒) —— heart 的淡入淡出仍用它 (0.2s 的定长渐变)
func _change_time_ms() -> float:
	return maxf(effect_change_time, MIN_CHANGE_TIME) * 1000.0


## 上升段: 0 -> 1 的指数收敛 (起步快、尾部柔和)
func _rise_ease(up: float) -> float:
	return 1.0 - exp(-POSITION_EASE_POWER * up)


## 下降段: 朝原位走了多少 (down: 1 = 效果刚结束, 0 = 名义终点)
## INFO: 取 1 - exp(-k × 已过时间比例), 所以同样是"起步快、尾部柔和";
##       等价于把目标换成原位后继续指数收敛
func _fall_weight(down: float) -> float:
	return 1.0 - exp(-POSITION_EASE_POWER * (1.0 - down))


## 0~1 的缓动映射 (heart 的淡入淡出用)
func _ease(progress: float) -> float:
	return smoothstep(0.0, 1.0, progress)


# ---------- 内部: 解析与校验 ----------
## 记录轨道初始位置, 并据此推出槽位坐标
func _capture_origin() -> void:
	var count: int = _tracks.size()
	_origin_x.resize(count)

	var sorted_x: Array = [ ]
	for i: int in count:
		var track: Node3D = _tracks[i]
		_origin_x[i] = track.position.x
		sorted_x.append(track.position.x)
		pass
	sorted_x.sort()

	# 槽位 = 排序后的初始 x: 第 s 个槽位就是从屏幕左边数第 s 条轨道的位置
	_slot_x.resize(count)
	for i: int in count:
		_slot_x[i] = sorted_x[i]
		pass
	pass


## 解析并校验 Effects 段; 非法项 push_error 后跳过, 不影响其余效果
func _parse_effects(raw_effects: Variant) -> Array:
	var result: Array = [ ]
	if raw_effects == null:
		return result
	if not raw_effects is Array:
		push_error("Effects 段必须是数组: %s" % str(raw_effects))
		return result
	
	var order: int = 0
	for raw: Variant in raw_effects:
		if not raw is Dictionary:
			push_error("效果项必须是字典: %s" % str(raw))
			continue
		
		# 不同谱面效果
		var type: String = str((raw as Dictionary).get("type", ""))
		match type:
			"change", "heart":
				# heart 是 change 的超集: 参数与校验完全一致, 差别只在 _activate 的额外行为
				var parsed: Dictionary = _parse_change(raw, order, type)
				if parsed.is_empty():
					continue
				result.append(parsed)
				order += 1
			_:
				push_error("未知的效果类型: %s" % type)
			pass
		pass

	result.sort_custom(_sort_by_time)
	return result


## 解析一条换位类效果 (change / heart); 非法时返回空字典
## @param order: 原文顺序, 用于 time 相同时的稳定排序
## @param type_name: 效果类型名, 只用于报错文案与结果字典的 "type" 字段
func _parse_change(raw: Dictionary, order: int, type_name: String) -> Dictionary:
	if not raw.has("time") or not raw.has("duration") or not raw.has("changed"):
		push_error("%s 效果缺少 time / duration / changed 字段: %s" % [ type_name, str(raw) ])
		return { }

	# JSON 里的数字解析出来全是 float, 这里统一转成 int
	var time: int = int(raw.get("time"))
	var duration: int = int(raw.get("duration"))
	if time < 0 or duration < 0:
		push_error("%s 效果的 time / duration 不能为负: %s" % [ type_name, str(raw) ])
		return { }

	var raw_changed: Variant = raw.get("changed")
	if not raw_changed is Array:
		push_error("%s 效果的 changed 必须是数组: %s" % [ type_name, str(raw) ])
		return { }

	var count: int = _tracks.size()
	var changed: PackedInt32Array = PackedInt32Array()
	for value: Variant in raw_changed:
		changed.append(int(value))
		pass

	if changed.size() != count:
		push_error("%s 效果的 changed 长度必须是 %d, 实际是 %d" % [ type_name, count, changed.size() ])
		return { }

	# 只要求每一项落在 1~count 内; 允许重复 (多根轨道去同一槽位 -> 重叠),
	# 也允许某些轨道号不出现 (那根轨道留在原位, 与 Editor 预览一致)
	for value: int in changed:
		if value < 1 or value > count:
			push_error("%s 效果的 changed 每一项必须在 1~%d 内: %s" % [ type_name, count, str(raw_changed) ])
			return { }
		pass

	return {
		"type": type_name,
		"time": time,
		"duration": duration,
		"changed": changed,
		"order": order,
	}


## 按 time 升序排列; time 相同时按原文顺序, 保证触发次序确定
static func _sort_by_time(a: Dictionary, b: Dictionary) -> bool:
	if int(a["time"]) != int(b["time"]):
		return int(a["time"]) < int(b["time"])
	return int(a["order"]) < int(b["order"])
