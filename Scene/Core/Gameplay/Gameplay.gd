## Gameplay 游戏界面
##
## 可以切换到这里的场景:
## 		- Sympathy 共鸣主线
## 		- Album 专辑主线
## 		- FinshMenu 结算界面
## 		- CardMenu 资料卡界面
## 从这里可以前往: 
## 		- Sympathy 共鸣主线
## 		- Album 专辑主线
## 		- FinshMenu 结算界面
## 		- CardMenu 资料卡界面


extends Control


## 重要播放器, 播放音频
@export var audio_system: AudioStreamPlayer # = $AudioSystem

## 谱面音符加载器
@export var note_loader: NoteLoader # = $NoteLoader

## 谱面效果管理器 (轨道换位等)
@export var effect_manager: EffectManager # = $EffectManager

## 心电图折线 (heart 谱面效果期间淡入)
@export var heart_line: HeartLine # = $UI/HeartLine

## 屏幕边缘的血色光晕 (heart 谱面效果期间随心跳闪动, 与心电图同相位)
@export var heart_vignette: HeartVignette # = $UI/HeartVignette

## 心跳颤动 —— 让 3D 演奏区跟着命中向下沉一下再弹回
@export var heart_pulse: HeartPulse # = $UI/TextureRect

## 进度条
@export var progress_bar: ProgressBar # = $UI/ProgressBar

## 背景图
@export var background: TextureRect # = $UI/Background

## PV 播放器
@export var video_stream_player: VideoStreamPlayer # = $UI/VideoStreamPlayer

## 3D 视图窗口
@export var _subviewport: SubViewport # = $UI/TextureRect/SubViewport

## 3D 场景中的摄像机
@export var _camera: Camera3D # = $UI/TextureRect/SubViewport/Node3D/Camera3D

## 轨道部分
@export var _track: Node3D # = $UI/TextureRect/SubViewport/Node3D/Track

## UI 节点
# @export var _ui: Control # = $UI

## 连击数标签
@export var _combo_label: Label # = $UI/Combo

## 暂停按钮
@export var _pause_button: Button # = $"UI/PauseButton"

## 暂停界面
@export var _pause_panel: PanelContainer # = $"UI/PausePanel"

## autoplay 标签
@export var autoplay: Label # = $UI/MarginContainer/HBoxContainer/Autoplay

## username 标签
@export var username: Label # = $UI/MarginContainer/HBoxContainer/Username

## 音符流速大小标签 (-20 ~ 20)
@export var speed_label: Label # = $UI/PausePanel/CenterContainer/VBoxContainer/Speed/HBoxContainer/SpeedLabel

## 音符流速大小滑动条
@export var speed_scroll_bar: HSlider # = $UI/PausePanel/CenterContainer/VBoxContainer/Speed/HBoxContainer/SpeedScrollBar

## 第一个音符到达判定线倒计时标签
@export var tick: Label # = $UI/Tick

## 结束按钮
@export var finish_button_mask: ColorRect # = $UI/Mask

## 判定反馈容器 (反馈标签的父节点)
@export var judgment_container: Control # = $UI/JudgmentContainer

## 暂停后继续的倒计时标签
@export var countdown_label: Label # = $UI/CountdownLabel


## 解析完成的谱面数据
var chart: Array = [ ]

## 谱面效果列表 (chart.lp 的 Effects 段)
var effect_list: Array = [ ]

## 主时间 (ms), 基于音频播放位置, 是判定和音符定位的唯一时钟源
var master_time: float = -3000.0

## 开始计时的时间, 与 Time.get_ticks_msec() 相减得到运行时间
var start_time: int = 0

## 总音符数
var total_notes: int = 0

## 当前加载的音符索引
var current_note_index: int = 0

## 音符时间列表
var time_list: Array = [ ]

## 音符类型列表
var type_list: Array = [ ]

## 音符持续时间列表
var duration_list: Array = [ ]

## 音符所在列列表
var column_list: Array = [ ]

## 是否正在加载
var is_loading_note: bool = true

## 音频是否开始播放
var is_audio_start: bool = false

## 音频总时长 (毫秒)
var audio_length: int = 0

# 四类判定等级
## 和一
var harmonious: int = 0
## 共鸣
var sympathetic: int = 0
## 觉醒
var aware: int = 0
## 丢失
var lost: int = 0

## 是否正在游戏
var is_gaming: bool = true

## 暂停时记录的音频播放位置 (秒)
var _pause_playback_position: float = 0.0

## 暂停时记录的 tick (用于补偿非音频阶段的暂停时间)
var _pause_frozen_tick: int = 0

## 暂停面板是否正在显示
var _is_pause_panel_visible: bool = false

## 继续后的倒计时状态
var _is_counting_down: bool = false
var _countdown_remaining: float = 0.0
## 继续后的倒计时时间
const COUNTDOWN_DURATION: float = 3.0

## 各列的 InputProcesser 引用
var input_processers: Array = [ ]

## 触屏状态追踪: touch_index -> { "slot": int, "tracks": Array[int] }
## INFO: slot 是按下位置量化出的槽位号 (0-based), tracks 是当前压着的轨道号数组
##       (轨道重叠时一次按下会同时命中多根)。换位效果改变槽位归属时, tracks 会按 slot
##       重新同步 (见 _resync_held_inputs) —— 按住状态跟着手指所在的槽位走, 不是跟着轨道走
var active_touches: Dictionary = { }

## 键盘按住状态追踪: keycode -> { "slot": int, "tracks": Array[int] }
## INFO: 结构同 active_touches; 换位期间同样按 slot 重新同步
var _active_keys: Dictionary = { }

## 上一次同步时 EffectManager 的布局版本号 (布局变化时据此转移按住中的输入)
var _last_layout_generation: int = 0

## 轨道在屏幕空间的 X 范围 (通过摄像机投影计算)
var _track_screen_min: float = 0.0
var _track_screen_max: float = 0.0

## 第一个音符到达判定线时间
var first_note_time: int = 0

## 最后一个音符到达判定线时间
var last_note_time: int = 0

## 多押提示
var mulit_tap: bool = false

## 反馈信息标签对象池
var _feedback_labels: Array[Label] = [ ]
## 反馈信息标签索引, 用于在对象池中循环复用标签的索引
var _feedback_index: int = 0
## 反馈信息标签数量 (从场景中的标签节点统计, 用于对象池轮转)
var _max_feedback_labels: int = 0

## 打击音播放池 (轮转使用, 避免快速连打互相截断)
var _hit_sound_players: Array[AudioStreamPlayer] = [ ]

## 播放池轮转索引
var _hit_sound_index: int = 0

## 上一帧的连击数 (只在变化时触发动效, 避免每帧重写)
var _last_combo: int = 0

## 连击数字当前的动效 tween
var _combo_tween: Tween = null


## ---- 判定视觉反馈 ----
const JUDGMENT_TEXT: Dictionary = {
	"harmonious": "和一",
	"sympathetic": "共鸣",
	"aware": "觉醒",
	"lost": "丢失",
}

## 不同判定反馈词颜色
const JUDGMENT_COLORS: Dictionary = {
	"harmonious": Color("6bca6bff"),
	"sympathetic": Color("66b3ffff"),
	"aware": Color("ffd94dff"),
	"lost": Color("999999ff"),
}

## 过早点击反馈词颜色
const EARLY_COLOR: Color = Color(0.4, 0.7, 1.0, 1.0)
## 过晚点击反馈词颜色
const LATE_COLOR: Color = Color(1.0, 0.4, 0.4, 1.0)

## 显示反馈词时长
const FEEDBACK_DURATION: float = 0.2
## 显示反馈词的 Y 轴偏移
const FEEDBACK_FLOAT_Y: float = 35.0

## 桌面键盘按键映射 (开发调试用)
const KEY_COLUMN_MAP: Dictionary = {
	KEY_D: 0,
	KEY_F: 1,
	KEY_J: 2,
	KEY_K: 3,
}

## ---- 打击音效 ----
## 打击音效 (Asset/Audio/note.wav)
## INFO: 原来是 HitSoundFactory 现场合成的占位音, 现在换成正式素材;
##       共享同一个 AudioStream 给池里所有播放器, 各播放器各自持有播放位置
const HIT_SOUND: AudioStream = preload("res://Asset/Audio/note.wav")

## 打击音播放池大小 (要能盖住最密的连打: 200BPM 的 16 分音符约 13 次/秒)
const HIT_SOUND_POOL_SIZE: int = 8

## ---- 连击动效 ----
## 触发放大动效的最小连击数
const COMBO_PULSE_MIN: int = 2

## 普通连击的放大动效时长
const COMBO_PULSE_DURATION: float = 0.18

## 普通连击的放大峰值
const COMBO_PULSE_SCALE: float = 1.25

## 每达到该连击数的整数倍时播放一次更强的动效
const COMBO_MILESTONE: int = 50

## 里程碑连击的放大峰值
const COMBO_MILESTONE_SCALE: float = 1.6

## 里程碑连击的字色
const COMBO_MILESTONE_COLOR: Color = Color(1.0, 0.85, 0.35, 1.0)

## 连击中断时的字色
const COMBO_BREAK_COLOR: Color = Color(1.0, 0.4, 0.4, 1.0)

## 普通连击的字色 (与场景中的初始值一致)
const COMBO_BASE_COLOR: Color = Color(0.7246, 0.7246, 0.7246, 1.0)

## 连击中断后红字停留的时长
const COMBO_BREAK_HOLD: float = 0.35

## ---- 背景高亮 ----
## 背景高亮完全由连击数驱动 (连击越高越亮)
## INFO: 曾经每次命中还会叠加一个很小的瞬时增量, 但那在密集谱面下就是逐音符频闪,
##       既不安全也干扰读谱, 已去掉
## 背景高亮的亮度上限
const BACKGROUND_FLASH_COMBO_MAX: float = 0.10

## 达到亮度上限所需的连击数
const BACKGROUND_FLASH_COMBO_FULL: float = 150.0


# ---------- 测试场景 ----------
## 用于测试
var default_chart: Array = [
		{
			"type": "release",
			"time": 1071,
			"column": 2
		},
		{
			"type": "tap",
			"time": 1071,
			"column": 4
		},
		{
			"type": "tap",
			"time": 1368,
			"column": 1
		},
		{
			"type": "tap",
			"time": 1368,
			"column": 3
		},
		{
			"type": "tap",
			"time": 1664,
			"column": 2
		},
		{
			"type": "tap",
			"time": 1664,
			"column": 4
		},
		{
			"type": "release",
			"time": 1861,
			"column": 1
		},
		{
			"type": "release",
			"time": 2058,
			"column": 3
		},
		{
			"type": "drag",
			"time": 2256,
			"column": 2
		},
		{
			"type": "drag",
			"time": 2453,
			"column": 4
		},
		{
			"type": "tap",
			"time": 2650,
			"column": 1
		},
		{
			"type": "tap",
			"time": 2650,
			"column": 3
		},
		{
			"type": "tap",
			"time": 2946,
			"column": 2
		},
		{
			"type": "tap",
			"time": 2946,
			"column": 4
		},
		{
			"type": "tap",
			"time": 3243,
			"column": 1
		},
		{
			"type": "tap",
			"time": 3243,
			"column": 3
		},
		{
			"type": "tap",
			"time": 3440,
			"column": 4
		},
		{
			"type": "tap",
			"time": 3637,
			"column": 4
		},
		{
			"type": "tap",
			"time": 3835,
			"column": 1
		},
		{
			"type": "tap",
			"time": 4032,
			"column": 1
		},
		{
			"type": "tap",
			"time": 4229,
			"column": 2
		},
		{
			"type": "tap",
			"time": 4229,
			"column": 4
		},
		{
			"type": "tap",
			"time": 4525,
			"column": 1
		},
		{
			"type": "tap",
			"time": 4525,
			"column": 3
		},
		{
			"type": "tap",
			"time": 4821,
			"column": 2
		},
		{
			"type": "tap",
			"time": 4821,
			"column": 4
		},
		{
			"type": "tap",
			"time": 5019,
			"column": 1
		},
		{
			"type": "tap",
			"time": 5216,
			"column": 3
		},
		{
			"type": "tap",
			"time": 5414,
			"column": 2
		},
		{
			"type": "tap",
			"time": 5611,
			"column": 4
		},
		{
			"type": "tap",
			"time": 5808,
			"column": 1
		},
		{
			"type": "tap",
			"time": 5808,
			"column": 3
		},
		{
			"type": "tap",
			"time": 6104,
			"column": 2
		},
		{
			"type": "tap",
			"time": 6104,
			"column": 4
		},
		{
			"type": "tap",
			"time": 6400,
			"column": 1
		},
		{
			"type": "tap",
			"time": 6400,
			"column": 3
		},
		{
			"type": "tap",
			"time": 6598,
			"column": 4
		},
		{
			"type": "tap",
			"time": 6795,
			"column": 4
		},
		{
			"type": "tap",
			"time": 6993,
			"column": 1
		},
		{
			"type": "tap",
			"time": 7190,
			"column": 1
		},
		{
			"type": "tap",
			"time": 7387,
			"column": 2
		},
		{
			"type": "tap",
			"time": 7387,
			"column": 4
		},
		{
			"type": "tap",
			"time": 7683,
			"column": 1
		},
		{
			"type": "tap",
			"time": 7683,
			"column": 3
		},
		{
			"type": "tap",
			"time": 7979,
			"column": 2
		},
		{
			"type": "tap",
			"time": 7979,
			"column": 4
		},
		{
			"type": "tap",
			"time": 8374,
			"column": 3
		},
		{
			"type": "tap",
			"time": 8571,
			"column": 2
		},
		{
			"type": "tap",
			"time": 8769,
			"column": 4
		},
		{
			"type": "hold",
			"time": 9050,
			"duration": 1000,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9000,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9100,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9200,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9300,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9400,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9500,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9600,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9700,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9800,
			"column": 1
		},
		{
			"type": "drag",
			"time": 9900,
			"column": 1
		},
		{
			"type": "drag",
			"time": 10000,
			"column": 1
		},
		{
			"type": "drag",
			"time": 10100,
			"column": 1
		}
		,
		{
			"type": "drag",
			"time": 10200,
			"column": 1
		}
		,
		{
			"type": "drag",
			"time": 10300,
			"column": 1
		}
		,
		{
			"type": "release",
			"time": 10400,
			"column": 1
		}
	]
## 是否处于测试模式, 若为 true, 则可以直接运行 Gameplay 场景
@export var is_test: bool = false

## 测试用的谱面效果 —— default_chart 里没有 Effects 段, 单跑本场景时靠这两条看效果
## INFO: heart 故意安排得比 change 晚开始、晚结束 —— 覆盖"换位槽先收尾、heart 仍在
##       收紧判定"那条路径 (那条路径要是被 tick 的早退拦住, 判定窗口会永久留在收紧状态)
var default_effects: Array = [
		{
			"type": "change",
			"time": 3000,
			"changed": [ 2, 3, 4, 1 ],
			"duration": 4000,
		},
		{
			"type": "heart",
			"time": 6000,
			"changed": [ 1, 3, 2, 4 ],
			"duration": 24000,
		}]


## 测试画面
func test() -> void:
	var audio_stream: AudioStream = audio_system.stream
	audio_length = int(audio_stream.get_length() * 1000)
	print("audio_stream: " + str(audio_system.stream == null))
	chart = default_chart
	effect_list = default_effects
	total_notes = len(chart)
	pass


# ---------- 节点重载函数 ----------
func _ready() -> void:
	# 游玩时背景音乐必须完全静音, 否则会盖住正在演奏的曲目
	Global.mute_bgm()

	# 3D 演奏区纹理在运行时直接从 SubViewport 取, 不在场景里存 ViewportTexture 子资源
	heart_pulse.texture = _subviewport.get_texture()

	_calculate_track_screen_bounds()
	_reset_judging_stats()
	_setup_judgment_feedback()
	_setup_hit_sound_pool()
	_collect_input_processers()
	reset_speed()

	autoplay.visible = Global.is_autoplay
	audio_system.volume_linear = Global.song_target_volume()
	username.text = Global.user_name
	
	
	if is_test == false:
		# 从当前选择的曲包中加载谱面数据
		load_list()
		# 将谱面数据写入到各数组中
		write_in_list()
		pass
	else:
		# 测试功能
		test()
		write_in_list()
		pass
	# 获取头尾音符时间
	get_first_last_note_time()

	# 谱面效果 —— 必须在 _collect_input_processers 之后, 它要复用那个数组
	_setup_effects()
	
	# 若第一个音符到达判定线所需时间超过 2500ms, 则显示
	if first_note_time >= 1000:
		tick.visible = true
		pass

	# 记录程序起始时间 (仅用于预加载段的计时)
	start_time = Time.get_ticks_msec()
	pass


func _process(delta: float) -> void:
	if not _is_counting_down:
		_update_master_time()
		pass

	if not is_gaming:
		if _is_counting_down:
			_countdown_tick(delta)
			pass
		return

	# 谱面效果 (轨道换位) —— 与音符共用 master_time, 所以暂停与倒计时期间会自动冻结
	if effect_manager:
		effect_manager.tick(master_time)
		# 槽位归属变了 (换位触发 / 复原 / 复位): 把按住中的输入转移到新占用该槽位的轨道上
		if effect_manager.layout_generation != _last_layout_generation:
			_last_layout_generation = effect_manager.layout_generation
			_resync_held_inputs(master_time)
			pass
		pass

	# 音视频启动
	if is_audio_start == false && master_time >= 0.0:
		audio_system.play()
		if video_stream_player.stream != null && Global.is_pvplay:
			video_stream_player.play()
			pass
		else:
			video_stream_player.visible = false
			pass
		is_audio_start = true
		_pause_button.disabled = false
		pass

	# 加载音符
	if is_loading_note:
		load_note_process()
		pass
	
	# 首个音符倒计时
	if tick.visible:
		tick.text = "%.2fs" % ((master_time - first_note_time) / 1000)
		if master_time >= first_note_time:
			tick.visible = false
			pass
		pass

	# 背景色彩变化
	var current_progress: float = clampf(master_time / float(audio_length), 0.0, 1.0)
	progress_bar.value = current_progress * 100.0
	video_stream_player.material.set_shader_parameter(
		"gray_scale",
		(1.0 - current_progress) * 0.85
	)
	background.material.set_shader_parameter(
		"gray_scale",
		(1.0 - current_progress) * 0.85
	)

	# 结束游戏 # NOTICE 修改为手动结束游戏
	

	if master_time >= last_note_time + 1000 && is_gaming:
		show_finish_btn()
		pass

	# 追踪最大连击数
	if Global.combo > Global.max_combo:
		Global.max_combo = Global.combo
		pass

	# 连击只在变化时刷新, 并触发放大动效 (不再每帧重写文本)
	if Global.combo != _last_combo:
		_on_combo_changed()
		pass

	# 背景高亮: 只由连击数驱动 (gray_scale 负责整体灰度, flash 负责高亮, 两者互不影响)
	background.material.set_shader_parameter("flash", _combo_background_level())
	pass


func _input(event: InputEvent) -> void:
	if not is_gaming:
		return

	# "点击屏幕任意位置结束" 的提示出现后, 整段轨道输入都不再处理
	# (ESC 暂停 / Q 结束这类控制键不受影响, 它们在下面单独判断)
	var is_track_input_blocked: bool = finish_button_mask.visible

	# 获取当前时刻的主时间 (解决 _input 比 _process 先执行的延迟问题)
	var input_time: float = _compute_master_time()

	# 触屏事件处理
	if event is InputEventScreenTouch:
		if is_track_input_blocked:
			return
		var btn_rect: Rect2 = _pause_button.get_global_rect()
		if btn_rect.has_point(event.position):
			return
		
		if event.pressed:
			# 按下位置可能同时压着多根重叠的轨道 —— 一起按下、一起判定
			var slot: int = _get_slot_from_x(event.position.x)
			if slot >= 0:
				var cols: Array[int] = _get_columns_from_x(event.position.x)
				active_touches[event.index] = { "slot": slot, "tracks": cols }
				for col: int in cols:
					_on_column_touch_pressed(col, input_time)
					pass
				pass
		else:
			# 松手释放的是这个指针"当前压着的轨道" (换位时已在 _resync_held_inputs 里同步过)
			if active_touches.has(event.index):
				var entry: Dictionary = active_touches[event.index]
				active_touches.erase(event.index)
				var released_cols: Array = entry.get("tracks", [ ])
				for col: Variant in released_cols:
					_on_column_touch_released(int(col), input_time)
					pass
			pass

	# 桌面键盘输入 (开发调试用)
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _pause_button.disabled == true:
			return
		if _is_counting_down:
			return
		
		if _is_pause_panel_visible:
			_on_continue_button_pressed()
			pass
		else:
			_on_pause_button_pressed()
			pass
		return
	
	if event is InputEventKey and event.pressed and event.keycode == KEY_Q:
		_on_finish_button_pressed()
		pass

	if event is InputEventKey and event.pressed and not event.echo:
		if is_track_input_blocked:
			return
		if KEY_COLUMN_MAP.has(event.keycode):
			# 记下槽位与当前压着的轨道; 换位时会按槽位重新同步 (见 _resync_held_inputs)
			var slot: int = KEY_COLUMN_MAP[event.keycode]
			var cols: Array[int] = _get_columns_from_key(event)
			_active_keys[event.keycode] = { "slot": slot, "tracks": cols }
			for col: int in cols:
				_on_column_touch_pressed(col, input_time)
				pass
			pass
		pass

	if event is InputEventKey and not event.echo and not event.pressed:
		if is_track_input_blocked:
			return
		# 释放该键"当前压着的轨道" (换位时已在 _resync_held_inputs 里同步过)
		if _active_keys.has(event.keycode):
			var entry: Dictionary = _active_keys[event.keycode]
			_active_keys.erase(event.keycode)
			var released_cols: Array = entry.get("tracks", [ ])
			for col: Variant in released_cols:
				_on_column_touch_released(int(col), input_time)
				pass
			pass
		pass
	pass


# ---------- 工具函数 ----------
## 通过轨道编号获取相应的轨道 Column
func get_input_processor(column: int) -> Node3D:
	if column >= 0 and column < input_processers.size():
		return input_processers[column]
	return null


# ---------- 轨道反馈 ----------
## 命中时的轨道与判定线反馈 (column 为 1-based 音符列)
## @param strength: 高亮强度 (0.0 ~ 1.0), 由判定等级决定
func flash_track_feedback(column: int, strength: float = 1.0) -> void:
	var processor: Node3D = get_input_processor(column - 1)
	if processor and processor.has_method("flash_track"):
		processor.flash_track(strength)
		pass
	pass


# ---------- 打击音效 ----------
## 播放一记打击音 (音量接 Global.volume_note)
## 从池中轮转取播放器, 避免快速连打时后一记截断前一记
func play_hit_sound() -> void:
	if _hit_sound_players.is_empty():
		return

	var player: AudioStreamPlayer = _hit_sound_players[_hit_sound_index]
	_hit_sound_index = (_hit_sound_index + 1) % _hit_sound_players.size()
	player.volume_linear = float(Global.volume_note) * Global.VOLUME_FACTOR
	player.play()
	pass


## 建立打击音播放池
func _setup_hit_sound_pool() -> void:
	for i: int in HIT_SOUND_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "HitSound%d" % i
		player.stream = HIT_SOUND
		add_child(player)
		_hit_sound_players.append(player)
		pass
	pass


# ---------- 画面反馈 ----------
## 玩家打中一个音符时的 heart 特效反馈: 屏幕边缘闪动 + 心电图往前画一段
## INFO: 只有 heart 特效期间才看得见 (由谱面效果的 EffectManager 把关), 漏键不该调它
## @param strength: 闪动强度 (0 ~ 1), 由判定等级决定
func on_note_hit(strength: float = 1.0) -> void:
	if effect_manager:
		effect_manager.on_note_hit(strength)
	pass


## 玩家漏掉一个音符时的 heart 特效反馈: 心电图往回退半步 + 边缘血色底子暗一下
## INFO: 只有 heart 特效期间才看得见 (由谱面效果的 EffectManager 把关), 命中路径不该调它
func on_note_miss() -> void:
	if effect_manager:
		effect_manager.on_note_miss()
	pass


## 由连击数驱动的背景高亮基准值 (连击越高背景越亮)
## 刻意用连击而不是逐音符脉冲: 密集谱面下逐音符强闪会变成频闪
func _combo_background_level() -> float:
	var ratio: float = clampf(float(Global.combo) / BACKGROUND_FLASH_COMBO_FULL, 0.0, 1.0)
	return ratio * BACKGROUND_FLASH_COMBO_MAX


# ---------- 连击动效 ----------
## 连击数变化时刷新标签与动效 (由 _process 在数值变化时调用, 不再每帧重写)
func _on_combo_changed() -> void:
	var combo: int = Global.combo

	if combo == 0:
		if _last_combo > 0:
			_flash_combo_break()
			pass
		else:
			_combo_label.visible = false
			pass
		_last_combo = 0
		return

	_combo_label.visible = true
	_combo_label.text = str(combo) + " COMBO"

	var is_milestone: bool = combo % COMBO_MILESTONE == 0
	_pulse_combo_label(is_milestone)

	_last_combo = combo
	pass


## 连击数字的放大动效
func _pulse_combo_label(is_milestone: bool) -> void:
	_kill_combo_tween()

	var peak: float = COMBO_MILESTONE_SCALE if is_milestone else COMBO_PULSE_SCALE
	var color: Color = COMBO_MILESTONE_COLOR if is_milestone else COMBO_BASE_COLOR

	_combo_label.add_theme_color_override("font_color", color)
	# 以中心为缩放基准, 否则标签会往右下角"长"
	_combo_label.pivot_offset = _combo_label.size * 0.5
	_combo_label.scale = Vector2(peak, peak)

	_combo_tween = create_tween()
	_combo_tween.set_trans(Tween.TRANS_BACK)
	_combo_tween.set_ease(Tween.EASE_OUT)
	_combo_tween.tween_property(_combo_label, "scale", Vector2.ONE, COMBO_PULSE_DURATION)
	pass


## 连击中断: 保留旧数字并染红短暂停留, 让"断连"这件事被看见
func _flash_combo_break() -> void:
	_kill_combo_tween()

	_combo_label.visible = true
	_combo_label.scale = Vector2.ONE
	_combo_label.add_theme_color_override("font_color", COMBO_BREAK_COLOR)

	_combo_tween = create_tween()
	_combo_tween.tween_interval(COMBO_BREAK_HOLD)
	_combo_tween.tween_callback(_hide_combo_label)
	pass


## 隐藏连击标签
func _hide_combo_label() -> void:
	_combo_label.visible = false
	pass


## 结束连击数字的动效
func _kill_combo_tween() -> void:
	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
		pass
	_combo_tween = null
	pass


# ---------- 自动播放 ----------
## 自动播放 hold: 设置轨道按住状态 (column 为 1-based 音符列)
func set_track_autoplay_hold(column: int, is_active: bool) -> void:
	var processor: Node3D = get_input_processor(column - 1)
	if processor and processor.has_method("set_autoplay_hold"):
		processor.set_autoplay_hold(is_active)
		pass
	pass


# ---------- 计时器 ----------
## 更新主时间, 同步到 Global
func _update_master_time() -> void:
	master_time = _compute_master_time()
	# NOTICE: 为什么已经将 master_time 传入 Global 了, 还需要引用 root_node 获取 master_time
	Global.master_time = master_time + (Global.chart_offset * 1000)
	pass


## 计算主时间
func _compute_master_time() -> float:
	if is_audio_start:
		return audio_system.get_playback_position() * 1000.0 + float(Global.chart_offset)
	return float(Time.get_ticks_msec() - start_time) - float(Global.start_duration)


# ---------- 捕捉轨道点击 ----------
## 获取每个轨道的 Column 引用
func _collect_input_processers() -> void:
	for i in range(Global.COLUMN_NUM):
		var column_node: Node3D = _track.get_node("Column" + str(i + 1))
		input_processers.append(column_node)
		pass
	pass


## 把当前谱面的效果列表交给 EffectManager (同时让它记下轨道的初始槽位)
## INFO: 轨道数组复用 input_processers, 而不是让 EffectManager 自己按名字再找一遍 ——
##       "下标 ↔ 轨道" 这个不变量是判定能打中的前提, 不能存在第二份
func _setup_effects() -> void:
	if effect_manager == null:
		return

	# 心电图节点: 优先用导出变量, 没在检视器里接上就按名字找一次
	# (它只影响视觉, 找不到也不影响本局照常进行)
	var line: HeartLine = heart_line
	# if line == null and _ui:
	# 	line = _ui.get_node_or_null("HeartLine") as HeartLine
	# 	pass

	# 屏幕边缘的血色光晕: 同样的两段式查找。
	# 查到之后写回导出变量 —— 别处想单独闪一下 (HeartVignette.flash_once) 就靠它取节点
	var vignette: HeartVignette = heart_vignette
	# if vignette == null and _ui:
	# 	vignette = _ui.get_node_or_null("HeartVignette") as HeartVignette
	# 	pass
	heart_vignette = vignette

	# 心跳颤动: 同样的两段式查找 (脚本挂在 UI/TextureRect 上)
	var pulse: HeartPulse = heart_pulse
	# if pulse == null and _ui:
	# 	pulse = _ui.get_node_or_null("HeartPulse") as HeartPulse
	# 	pass
	heart_pulse = pulse

	effect_manager.setup(input_processers, effect_list, line, vignette, pulse)
	# setup 里的 reset 会把布局复位, 这里记下基线版本
	_last_layout_generation = effect_manager.layout_generation
	pass


## 计算轨道在屏幕上的边界
func _calculate_track_screen_bounds() -> void:
	var col_count: int = Global.COLUMN_NUM
	var half_width: float = float(col_count) / 2.0

	var left_point: Vector3 = Vector3(-half_width, 0.0, 0.0)
	var right_point: Vector3 = Vector3(half_width, 0.0, 0.0)

	var left_vp: Vector2 = _camera.unproject_position(left_point)
	var right_vp: Vector2 = _camera.unproject_position(right_point)

	if is_inf(left_vp.x) or is_inf(right_vp.x):
		_track_screen_min = 0.0
		_track_screen_max = get_viewport().get_visible_rect().size.x
		return

	var vp_w: float = float(_subviewport.size.x)
	var screen_w: float = get_viewport().get_visible_rect().size.x
	var _scale: float = screen_w / vp_w

	_track_screen_min = left_vp.x * _scale
	_track_screen_max = right_vp.x * _scale
	pass


## 点击位置的 X 坐标量化出的槽位号 (0-based); 落在轨道区域外返回 -1
## INFO: 这个槽位是"手指压着哪一格"的锚点, 换位时按住状态按它重新归属到轨道
func _get_slot_from_x(x: float) -> int:
	var col_count: int = Global.COLUMN_NUM
	var _range: float = _track_screen_max - _track_screen_min
	if _range <= 0.0:
		_range = get_viewport().get_visible_rect().size.x
	var normalized: float = (x - _track_screen_min) / _range

	# 越界判断沿用旧写法: 略微超出左边界仍算第 1 条, 免得改变边缘点击的手感
	var slot: int = int(normalized * float(col_count))
	if slot < 0 or slot >= col_count:
		return -1
	return slot


## 根据点击位置的 X 坐标获取被点击的轨道编号 (0-based, 可能多根)
## INFO: 换位效果生效时返回的是"此刻实际占据该位置"的轨道, 而不是槽位号 ——
##       按下哪里就判定哪里, 与玩家眼睛看到的画面一致。
##       轨道重叠时它们会被一起返回, 由调用方共同按下 / 共同判定
func _get_columns_from_x(x: float) -> Array[int]:
	var slot: int = _get_slot_from_x(x)
	if slot < 0:
		return [ ]

	if effect_manager == null:
		return [ slot ]

	# 用连续的位置而不是槽位号换算 —— 换位动画途中轨道不在槽心上, 先量化到槽位会判错
	var col_count: int = Global.COLUMN_NUM
	var half_width: float = float(col_count) / 2.0
	var _range: float = _track_screen_max - _track_screen_min
	if _range <= 0.0:
		_range = get_viewport().get_visible_rect().size.x
	var normalized: float = (x - _track_screen_min) / _range
	var world_x: float = -half_width + normalized * float(col_count)
	return effect_manager.track_indices_for_world_x(world_x)


## 根据键盘按键获取被点击的轨道编号 (0-based, 可能多根)
## INFO: D/F/J/K 对应四个固定槽位; 重叠槽位上站着的所有轨道一起响应
func _get_columns_from_key(event: InputEventKey) -> Array[int]:
	if not KEY_COLUMN_MAP.has(event.keycode):
		return [ ]
	var slot: int = KEY_COLUMN_MAP[event.keycode]
	if effect_manager == null:
		return [ slot ]
	return effect_manager.track_indices_for_slot(slot)


## 取得某条轨道当前在屏幕上的 x (判定反馈文字用它定位)
## INFO: 换位效果下轨道会离开原槽位, 所以必须问"这根轨道现在在哪", 不能再按序号均分
func _get_column_screen_x(column: int) -> float:
	var col_count: int = Global.COLUMN_NUM
	var half_width: float = float(col_count) / 2.0
	var viewport_width: float = get_viewport().get_visible_rect().size.x
	var track_width: float = _track_screen_max - _track_screen_min
	if track_width <= 0.0:
		track_width = viewport_width * 0.5
		_track_screen_min = (viewport_width - track_width) * 0.5
		pass

	var processor: Node3D = get_input_processor(column - 1)
	if processor == null:
		return _track_screen_min
	# 没有换位效果时 position.x 就是槽心, 结果与旧公式逐像素相同
	var col_norm: float = (processor.position.x + half_width) / float(col_count)
	return _track_screen_min + col_norm * track_width


## 获取判定线在屏幕上的 Y 坐标
func _get_judgment_line_y() -> float:
	var viewport_height: float = get_viewport().get_visible_rect().size.y
	return viewport_height * 0.78


## 触屏事件: 按下
func _on_column_touch_pressed(column: int, input_time: float) -> void:
	var processor: Node3D = get_input_processor(column)
	if processor and processor.has_method("on_touch_pressed"):
		processor.on_touch_pressed(input_time)
		pass
	pass


## 触屏事件: 释放
## @param is_synthetic: 内部合成的松手 (暂停路径) —— 转发给 processor 用于跳过红键结算
func _on_column_touch_released(column: int, input_time: float, is_synthetic: bool = false) -> void:
	var processor: Node3D = get_input_processor(column)
	if processor and processor.has_method("on_touch_released"):
		processor.on_touch_released(input_time, is_synthetic)
		pass
	pass


## 槽位归属布局变化后, 把所有按住中的指针同步到新的轨道归属
## INFO: 按下状态跟着"手指压着的槽位"(entry["slot"])走 —— 换位后手指没动、轨道换了,
##       原来那根轨道必须松开, 换进来的那根必须按下, 否则会出现"手指按在 A 槽位上,
##       却在给已经滑走的 B 轨道保持按下"的错位
func _resync_held_inputs(input_time: float) -> void:
	if effect_manager == null:
		return
	for entry: Variant in active_touches.values():
		_resync_pointer(entry as Dictionary, input_time)
		pass
	for entry: Variant in _active_keys.values():
		_resync_pointer(entry as Dictionary, input_time)
		pass
	pass


## 同步单个按住指针: 先松开离开该槽位的轨道, 再按下新进入该槽位的轨道
func _resync_pointer(entry: Dictionary, input_time: float) -> void:
	var slot: int = int(entry.get("slot", -1))
	var old_tracks: Array = entry.get("tracks", [ ])
	var new_tracks: Array[int] = effect_manager.target_track_indices_for_slot(slot)

	for old_col: Variant in old_tracks:
		var old_index: int = int(old_col)
		if not new_tracks.has(old_index):
			_on_column_touch_released(old_index, input_time)
			pass
		pass
	for new_col: int in new_tracks:
		if not old_tracks.has(new_col):
			_on_column_touch_pressed(new_col, input_time)
			pass
		pass

	entry["tracks"] = new_tracks
	pass


# ---------- 音符加载 ----------
## 加载音符总过程
func load_note_process() -> void:
	# 结束加载
	if current_note_index >= total_notes:
		is_loading_note = false
		return

	var note_time: float = float(time_list[current_note_index])
	var load_deadline: float = note_time - float(Global.start_duration)

	if master_time < load_deadline:
		return

	# 相同时间的音符, 一并加载
	var batch_time: float = note_time

	# 统计同时间音符数量, 决定是否为多压 (避免"向后看"漏掉组内最后一个音符)
	var batch_count: int = 0
	var probe: int = current_note_index
	while probe < total_notes and float(time_list[probe]) == batch_time:
		batch_count += 1
		probe += 1
		pass
	var is_multi: bool = batch_count >= 2

	while current_note_index < total_notes and float(time_list[current_note_index]) == batch_time:
		load_note(current_note_index, current_note_index, is_multi)
		current_note_index += 1
		pass

	# 结束加载
	if current_note_index >= total_notes:
		is_loading_note = false
		pass
	pass


## 从当前选择的曲包中加载谱面数据
func load_list() -> void:
	var path: String = Global.sympath_song_path_list[Global.current_song_index]
	var lpz: Dictionary = Global._read_lpz(path)

	background.texture = lpz["cover"]
	audio_system.stream = lpz["audio"]
	audio_length = int(lpz["audio"].get_length() * 1000)
	chart = lpz["chart"].get("HitObjects")
	effect_list = lpz["chart"].get("Effects", [ ])
	video_stream_player.stream = lpz["video"]

	# 顺手把曲目信息存进 Global
	# 谱面的 General 只在这里拿得到, 而 Gameplay 场景结束后会被销毁,
	# 结算画面 (FinishMenu) 只能靠 Global 取标题 / ID
	_store_song_general(lpz["chart"].get("General", { }), path)
	pass


## 把谱面的 General 段落写入 Global, 供结算画面等后续场景使用
## @param general: chart.lp 中的 General 字典
## @param lpz_path: 当前曲包路径 (解析稳定 song_id 用)
func _store_song_general(general: Dictionary, lpz_path: String) -> void:
	# 断章模式 (Album) 自己会写这些字段, 不要覆盖它
	if Global.game_mode != Global.GameMode.Sympathy:
		return

	Global.current_song_title = str(general.get("Title", ""))
	Global.current_song_id = Global.get_song_id_from_general(general, lpz_path)
	pass


## 将谱面数据写入到各数组中
## INFO: 先按 time 升序排序 —— 整套流程 (顺序加载音符 / 取头尾音符时间 / 同时间音符的
##       批量加载) 都假定 time_list 是升序的, 而谱面编辑器可能把后加的音符直接追加在末尾。
##       实际曲包里就出现过: 226641 之后还挂着 time 6000 与 11125 的两条心键 ——
##       于是 last_note_time 被算成 11125, 结束提示在开曲 12 秒时就弹了出来
func write_in_list() -> void:
	chart.sort_custom(_sort_note_by_time)

	total_notes = len(chart)
	for i: Dictionary in chart:
		var time: int = i.get("time")
		var type: String = i.get("type")
		var column: int = i.get("column")
		var duration: int = i.get("duration", 0)
		time_list.append(time)
		type_list.append(type)
		column_list.append(column)
		duration_list.append(duration)
		pass
	pass


## 音符按 time 升序 (供 chart.sort_custom 使用)
static func _sort_note_by_time(a: Dictionary, b: Dictionary) -> bool:
	return float(a.get("time", 0)) < float(b.get("time", 0))


## 获取头尾音符时间
func get_first_last_note_time() -> void:
	first_note_time = time_list[0]
	last_note_time = time_list[-1]

	# 如果最后一个音符是 hold, 则要加上 duration
	if  type_list[-1] == "hold":
		last_note_time += duration_list[-1]
		pass
	pass


## 重置各类判定数据
func _reset_judging_stats() -> void:
	# 判定窗口是全局状态, 会被 heart 特效收紧 —— 本局开始必定回到常规
	Global.apply_judge_window(false)

	Global.harmonious = 0
	Global.sympathetic = 0
	Global.aware = 0
	Global.lost = 0
	Global.total_judged = 0
	Global.combo = 0
	Global.accuracy = 0.0
	Global.max_combo = 0
	Global.judging_area = [ ]
	Global.rendering_area = [ ]
	_feedback_index = 0
	pass


## 重新封装 load_note 方法，方便外部调用
func load_note(note_index: int, index: int, is_mulit_tap: bool = false) -> void:
	note_loader.load_note(
		type_list[note_index],
		time_list[note_index],
		duration_list[note_index],
		column_list[note_index],
		index,
		_track,
		self, 
		is_mulit_tap
	)
	pass


# ---------- 判定反馈 ----------
## 收集判定反馈标签 (场景中已经摆好, 这里只做对象池引用)
func _setup_judgment_feedback() -> void:
	_feedback_labels.clear()
	for child: Node in judgment_container.get_children():
		var label: Label = child as Label
		if label:
			_feedback_labels.append(label)
			pass
		pass
	_max_feedback_labels = _feedback_labels.size()
	pass


## 展示判定反馈信息标签
func show_judgment_feedback(time_offset: int, judgment_level: String, column: int) -> void:
	var lbl: Label = _feedback_labels[_feedback_index]
	_feedback_index = (_feedback_index + 1) % _max_feedback_labels

	# 终止旧动画
	var old_tween: Tween = null
	if lbl.has_meta("_feedback_tween"):
		old_tween = lbl.get_meta("_feedback_tween")
		if old_tween and old_tween.is_valid():
			old_tween.kill()
			pass
		pass

	# 判断文字
	var jtext: String = JUDGMENT_TEXT.get(judgment_level, "丢失")
	var jcolor: Color = JUDGMENT_COLORS.get(judgment_level, Color.GRAY)

	var early_late_text: String = ""
	var text_color: Color = jcolor

	if judgment_level != "lost":
		if time_offset < 0:
			early_late_text = "▲ EARLY"
			text_color = jcolor
			pass
		elif time_offset > 0:
			early_late_text = "▼ LATE"
			text_color = jcolor
			pass
		pass

	var display_text: String = jtext
	if early_late_text != "":
		display_text = early_late_text + "\n" + jtext
		pass

	lbl.text = display_text
	lbl.add_theme_color_override("font_color", text_color)

	var screen_x: float = _get_column_screen_x(column)
	lbl.position = Vector2(0.8 * screen_x + 60.0, _get_judgment_line_y() * 0.7)
	lbl.size = Vector2(120, 50)
	lbl.visible = true
	lbl.modulate.a = 1.0

	var tween: Tween = create_tween()
	lbl.set_meta("_feedback_tween", tween)
	tween.set_parallel(true)
	if time_offset > 0:
		tween.tween_property(lbl, "position:y", lbl.position.y + FEEDBACK_FLOAT_Y, FEEDBACK_DURATION)
		pass
	elif time_offset < 0:
		tween.tween_property(lbl, "position:y", lbl.position.y - FEEDBACK_FLOAT_Y, FEEDBACK_DURATION)
		pass
	else:
		lbl.text = "◇ " + jtext
		pass
	tween.tween_property(lbl, "modulate:a", 0.0, FEEDBACK_DURATION).set_ease(Tween.EASE_IN).set_delay(0.15)
	pass


# ---------- 结束游戏 ----------
## 显示结束按钮
func show_finish_btn() -> void:
	finish_button_mask.visible = true

	# 到此为止不再处理轨道输入, 所以顺手清掉可能还按着的触摸:
	# 否则 "松开" 事件会被输入守卫一起拦掉, 被按住的那条轨道会一直亮着
	_release_all_track_input()
	pass


## 清空所有轨道的进行中状态 (触摸计数 / 长按 / 高亮)
func _release_all_track_input() -> void:
	active_touches.clear()
	_active_keys.clear()

	for i: int in Global.COLUMN_NUM:
		var processor: Node3D = get_input_processor(i)
		if processor and processor.has_method("reset_input_state"):
			processor.reset_input_state()
		pass
	pass


## 结束
func _on_finish_button_pressed() -> void:
	Global.play_ui_click_audio()
	if not is_gaming:
		return
	is_gaming = false

	var acc: float = Global.accuracy
	var grade_info: Dictionary = Global.get_grade(acc)
	var crystal_earned: int = Global.get_crystal_reward(acc)

	# 存储结果到 Global
	Global.gameplay_result = {
		"accuracy": acc,
		"grade": grade_info["grade"],
		"grade_color": grade_info["color"],
		"harmonious": Global.harmonious,
		"sympathetic": Global.sympathetic,
		"aware": Global.aware,
		"lost": Global.lost,
		"max_combo": Global.max_combo,
		"total_notes": total_notes,
		"crystal_earned": crystal_earned,
	}

	# 同步本地计数
	harmonious = Global.harmonious
	sympathetic = Global.sympathetic
	aware = Global.aware
	lost = Global.lost

	var scene_manager: Node = get_parent()
	if scene_manager and scene_manager.has_method("start_scene_by_path"):
		scene_manager.start_scene_by_path("res://Scene/Ui/Menu/FinishMenu/FinishMenu.tscn")
		pass
	pass


# ---------- 暂停菜单 ----------
## 展示暂停菜单
func _show_pause_panel() -> void:
	if _is_pause_panel_visible:
		return
	_is_pause_panel_visible = true
	_pause_panel.visible = true
	_pause_panel.modulate.a = 0.0
	
	speed_label.text = str(Global.note_flow_speed)
	speed_scroll_bar.value = Global.note_flow_speed
	
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_pause_panel, "modulate:a", 1.0, 0.3)

	var scale_tween: Tween = create_tween()
	scale_tween.set_trans(Tween.TRANS_CUBIC)
	scale_tween.set_ease(Tween.EASE_OUT)
	_pause_panel.pivot_offset = _pause_panel.size * 0.5
	_pause_panel.scale = Vector2(0.85, 0.85)
	scale_tween.tween_property(_pause_panel, "scale", Vector2.ONE, 0.3)
	pass


## 隐藏暂停菜单
func _hide_pause_panel() -> void:
	if not _is_pause_panel_visible:
		return
	_is_pause_panel_visible = false

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(_pause_panel, "modulate:a", 0.0, 0.2)
	await tween.finished
	_pause_panel.visible = false
	_pause_panel.scale = Vector2.ONE
	pass


## 按下暂停按钮
func _on_pause_button_pressed() -> void:
	Global.play_ui_click_audio()
	if _is_pause_panel_visible or not is_gaming or _is_counting_down:
		return

	var pause_time: float = _compute_master_time()
	# INFO: 这两处是"合成"的松手 (玩家手指其实还按着), 所以传 true —— 只用来收拾长按
	#       状态, 不能拿它结算红键, 否则暂停一下就会把一个正在等的红键判掉
	for entry: Variant in active_touches.values():
		var cols: Array = (entry as Dictionary).get("tracks", [ ])
		for col: Variant in cols:
			_on_column_touch_released(int(col), pause_time, true)
			pass
		pass
	active_touches.clear()

	# 按住的键也要一并松开: _input 开头 "not is_gaming 就 return" 会吞掉暂停期间的所有
	# 松键事件, 不在这里释放的话, 那个键会一直卡在按下态 (轨道长亮, hold 也不结算)
	for entry: Variant in _active_keys.values():
		var cols: Array = (entry as Dictionary).get("tracks", [ ])
		for col: Variant in cols:
			_on_column_touch_released(int(col), pause_time, true)
			pass
		pass
	_active_keys.clear()

	is_gaming = false
	_pause_playback_position = audio_system.get_playback_position()
	_pause_frozen_tick = Time.get_ticks_msec()
	audio_system.stream_paused = true
	if video_stream_player.stream != null:
		video_stream_player.paused = true
		pass
	_show_pause_panel()
	pass


## 按下继续按钮
func _on_continue_button_pressed() -> void:
	if not _is_pause_panel_visible:
		return
	_hide_pause_panel()
	_start_countdown()
	pass


## 按下重试按钮
func _on_retry_button_pressed() -> void:
	if not _is_pause_panel_visible:
		return
	_restart_game()
	pass


## 按下退出按钮
func _on_exit_button_pressed() -> void:
	if not _is_pause_panel_visible:
		return

	audio_system.stop()
	video_stream_player.stop()
	is_gaming = false
	var scene_manager: Node = get_parent()
	if scene_manager and scene_manager.has_method("back_to_previous_scene"):
		scene_manager.back_to_previous_scene()
		pass
	pass


# ---------- 继续游戏 倒计时 ----------
## 启动继续按钮按后的倒计时
func _start_countdown() -> void:
	_is_counting_down = true
	_countdown_remaining = COUNTDOWN_DURATION
	countdown_label.visible = true
	countdown_label.modulate.a = 0.0
	_update_countdown_display()

	var tween: Tween = create_tween()
	tween.tween_property(countdown_label, "modulate:a", 1.0, 0.15)
	pass


## 继续按钮按后的倒计时
func _countdown_tick(delta: float) -> void:
	_countdown_remaining -= delta
	if _countdown_remaining <= 0.0:
		_on_countdown_ready()
		return

	var prev_second: int = ceili(_countdown_remaining + delta)
	var cur_second: int = ceili(_countdown_remaining)
	if prev_second != cur_second:
		_update_countdown_display()
		_pulse_countdown_label()
		pass
	pass


## 更新继续按钮按后的倒计时时间
func _update_countdown_display() -> void:
	var second: int = ceili(_countdown_remaining)
	countdown_label.text = str(second)
	pass


## 按下继续按钮按后的倒计时标签闪烁 (缩放)
func _pulse_countdown_label() -> void:
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	countdown_label.scale = Vector2(1.3, 1.3)
	tween.tween_property(countdown_label, "scale", Vector2.ONE, 0.3)
	pass


## 按下继续按钮按后的倒计时结束
func _on_countdown_ready() -> void:
	countdown_label.visible = false
	countdown_label.scale = Vector2.ONE
	_is_counting_down = false

	audio_system.stream_paused = false
	if video_stream_player.stream != null:
		video_stream_player.paused = false
		pass

	if not is_audio_start:
		var elapsed: int = Time.get_ticks_msec() - _pause_frozen_tick
		start_time += elapsed
		pass

	is_gaming = true
	pass


# ---------- 重新开始 ----------
## 重新开始游戏
func _restart_game() -> void:
	audio_system.stop()
	audio_system.stream_paused = false
	video_stream_player.stop()
	video_stream_player.paused = false

	_clear_notes()
	_reset_judging_stats()

	chart = [ ]
	effect_list = [ ]
	time_list = [ ]
	type_list = [ ]
	duration_list = [ ]
	column_list = [ ]
	current_note_index = 0
	is_loading_note = true
	is_audio_start = false
	master_time = -3000.0
	Global.master_time = -3000.0

	if is_test == false:
		load_list()
		write_in_list()
		pass
	else:
		test()
		write_in_list()
		pass

	# 效果要重头再放一遍, 同时把所有轨道放回原位
	_setup_effects()

	start_time = Time.get_ticks_msec()

	_hide_pause_panel()
	is_gaming = true
	
	# 若第一个音符到达判定线所需时间超过 2500ms, 则显示
	if first_note_time >= 2500:
		tick.visible = true
		pass
	
	pass


## 清除场景中现有的音符
func _clear_notes() -> void:
	
	for i: int in range(Global.COLUMN_NUM):
		var column_node: Node3D = _track.get_node("Column" + str(i + 1))
		var note_pool: Node3D = column_node.get_node("NotePool")
		for child in note_pool.get_children():
			if child is Node3D:
				child.queue_free()
				pass
			pass
		pass
	Global.judging_area = [ ]
	Global.rendering_area = [ ]

	# 重置各轨道的自动播放 hold 状态, 避免残留高亮
	for processor: Node3D in input_processers:
		if processor and processor.has_method("set_autoplay_hold"):
			processor.set_autoplay_hold(false)
			pass
		pass
	pass

# ---------- 更改音符流速 ----------
## 当音符流速滑动条被滑动时, 重新设置音符流速, 更新现有音符的位置
func _on_speed_scroll_bar_value_changed(value: float) -> void:
	Global.note_flow_speed = int(value)
	Global.save_config()
	reset_speed()
	speed_label.text = str(value)
	pass


## 设置音符流速更改后，重新计算实际音符流速
func reset_speed() -> void:
	# 速度映射公式
	Global.note_speed = Global.note_flow_speed / 2.0 + 13.0
	if Global.rendering_area.size() == 0:
		return
	for note: MeshInstance3D in Global.rendering_area:
		note.position.z = Global.note_speed * (master_time - float(note.time)) / 1000.0
		if not is_instance_valid(note):
			continue
		if note.type != "hold":
			continue
		note._hold_length = Global.note_speed * float(note.duration) / 1000.0
		pass
	pass
