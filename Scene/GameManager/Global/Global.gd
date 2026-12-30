extends Control


@export var NOTICE_BOX: VBoxContainer # = $NoticeBox

@export var ui_click: AudioStreamPlayer # = $UiClick

## 背景音乐播放器 (常驻循环播放, 音量由 volume_bg 控制)
@export var bgm_player: AudioStreamPlayer # = $Bgm

@export var tear_player: AudioStreamPlayer


# ---------- 常量 ----------

## 版本号
const VERSION: String = "0.0.1"

## 通知消息展示时间
const NOTICE_LIFETIME: int = 2

## 通知消息组件
const NOTICE_PACKED_SCENE: PackedScene = preload("res://Scene/Ui/Widget/Notice/Notice.tscn")

## 轨道数
const COLUMN_NUM: int = 4

## 每条轨道的身份色
## INFO: 与 LPEditor 预览窗口的 ChartDefs.TRACK_COLORS 保持一致 —— 改一边就要同步另一边
const TRACK_COLORS: Array[Color] = [
	Color(0.25, 0.40, 0.70),
	Color(0.70, 0.45, 0.20),
	Color(0.25, 0.65, 0.40),
	Color(0.70, 0.25, 0.45),
]

## 轨道底色中身份色所占比例 (0 = 纯黑, 1 = 纯身份色)
const TRACK_LANE_TINT: float = 0.35

## 轨道底色的透明度
const TRACK_BASE_ALPHA: float = 0.58

## 透明物体的排序层级步长
## INFO: 换位动画时两根轨道会在同一 x 重合。透明物体不写深度, 彼此不做遮挡, 先后只按
##       "相机距离 - sorting_offset" 排序, 距离相等时先后不稳定, 高亮的那根会忽上忽下地闪。
##       给每一列一个固定的微小偏移就能打破这个并列 —— 它只参与排序, 不改变渲染位置
const SORT_LAYER_STEP: float = 0.001

## 轨道1对应键盘按键
const KEY_1: String = "D"

## 轨道2对应键盘按键
const KEY_2: String = "F"

## 轨道3对应键盘按键
const KEY_3: String = "J"

## 轨道4对应键盘按键
const KEY_4: String = "K"

## 按键列表
const KEY_LIST: Array[String] = [ KEY_1, KEY_2, KEY_3, KEY_4 ]

## 判定窗口预设: 常规 (毫秒)
## INFO: 判定窗口会被 heart 特效整组收紧, 所以六个值必须成组切换 —— 只改其中几个
##       会让相邻判定等级之间出现空洞 (例如 aware 收到 120 而 sympathetic 还是 120)
const JUDGE_WINDOW_NORMAL: Dictionary = {
	"start": -240,
	"end": 240,
	"harmonious": 60,
	"sympathetic": 120,
	"aware": 180,
	"lost": 240,
}

## 判定窗口预设: heart 特效期间 (整体收紧)
const JUDGE_WINDOW_HEART: Dictionary = {
	"start": -180,
	"end": 180,
	"harmonious": 40,
	"sympathetic": 80,
	"aware": 120,
	"lost": 180,
}



## 调节音量时的音量缩放因子
const VOLUME_FACTOR: float = 0.02

## 背景音乐淡入 / 淡出的时长 (秒)
const BGM_FADE_TIME: float = 0.8

const normal_background: Texture2D = preload("res://Asset/Image/main.png")

## INFO: 设置项仅在此处修改，控件将会动态生成
## 设置项
## 每个设置项字段:
## 	key: Global 中的变量名 (读取/写入值)
## 	config_key: config.json 中的键名 (默认与 key 相同)
## 	node_type: 控件类型 (HSlider / SpinBox)
## 	min / max / step: 控件取值范围与步进
## 	suffix: 显示在数值后的单位
## "语言": { "key": "language", "node_type": "OptionButton", "options": ["中文", "English", "日本語"] },
## "用户名": { "key": "user_name", "node_type": "LineEdit" },
const SETTINGS: Dictionary[String, Dictionary] = {
	"音频": {
		"UI音效音量": {
			"key": "volume_ui",
			"config_key": "volume_ui",
			"node_type": "HSlider",
			"min": 0,
			"max": 100,
			"step": 5,
			"suffix": "%",
		},
		"背景音乐音量": {
			"key": "volume_bg",
			"config_key": "volume_bg",
			"node_type": "HSlider",
			"min": 0,
			"max": 100,
			"step": 5,
			"suffix": "%",
		},
		"音符打击音量": {
			"key": "volume_note",
			"config_key": "volume_note",
			"node_type": "HSlider",
			"min": 0,
			"max": 100,
			"step": 5,
			"suffix": "%",
		},
		"歌曲音量": {
			"key": "volume_song",
			"config_key": "volume_song",
			"node_type": "HSlider",
			"min": 0,
			"max": 100,
			"step": 5,
			"suffix": "%",
		},
	},
	"游戏": {
		"谱面偏移": {
			"key": "chart_offset",
			"config_key": "offset",
			"node_type": "HSlider",
			"min": -200,
			"max": 200,
			"step": 5,
			"suffix": "ms",
		},
		"音符流速": {
			"key": "note_flow_speed",
			"config_key": "speed",
			"node_type": "HSlider",
			"min": -20,
			"max": 20,
			"step": 1,
			"suffix": "",
		},
		"自动更新曲包": {
			"key": "is_auto_update_package",
			"config_key": "is_auto_update_package",
			"node_type": "ToggleButton",
		},
	},
	"外观": {
		"开始动画": {
			"key": "if_play_start_animation",
			"config_key": "if_play_start_animation",
			"node_type": "ToggleButton",
		},
	},
	# INFO: 
	# 这里原本还有一组 "数据 / 用户名" (LineEdit).
	# 改用户名已经迁到主菜单的主页卡片 (点头像 → 编辑)
	# 不再走设置项这条动态生成的路; 校验也一并搬到了 Global.is_user_name_valid
}

# ---------- 主页卡片 / 用户信息 ----------

## 用户名长度上限
const USER_NAME_MAX_LENGTH: int = 6

## 可选头像的素材路径
## INFO: 头像美术还没做, 这些文件目前都不存在 —— get_avatar_texture() 会回退到
##       AVATAR_FALLBACK。美术按这个路径把文件放进来就自动生效, 场景与代码都不用改
const AVATAR_PATHS: Array[String] = [
	"res://Asset/Image/Avatar/avatar_1.png",
	"res://Asset/Image/Avatar/avatar_2.png",
	"res://Asset/Image/Avatar/avatar_3.png",
	"res://Asset/Image/Avatar/avatar_4.png",
	"res://Asset/Image/Avatar/avatar_5.png",
	"res://Asset/Image/Avatar/avatar_6.png",
]

## 头像素材缺失时的占位图
const AVATAR_FALLBACK: Texture2D = preload("res://Asset/Image/Godot-headimg.png")

## 故事碎片数据表路径 (有序列表: id / title; 正文在 fragments/fragment_<id>.bbcode)
const FRAGMENTS_JSON_PATH: String = "res://Asset/NoteBook/fragments.json"

## U 形曲线: 进度在两端 (0 和 1) 时对应的饱和度
const PROGRESS_SATURATION_EDGE: float = 0.85

## U 形曲线: 进度过半时对应的谷底饱和度
const PROGRESS_SATURATION_VALLEY: float = 0.2


# ---------- 变量 ----------

## 开始判定时间 (毫秒) —— 当前生效值, 由 apply_judge_window() 整组写入
var start_judge_time: int = -240

## 结束判定时间 (毫秒)
var end_judge_time: int = 240

## 和一 (Harmonious) 判定区间: 常规 [-60, 60], heart 期间 [-40, 40]
var harmonious_time: int = 60

## 共鸣 (Sympathetic) 判定区间: 常规 [-120, -60) U (60, 120]
var sympathetic_time: int = 120

## 觉醒 (Aware) 判定区间: 常规 [-180, -120) U (120, 180]
var aware_time: int = 180

## 丢失 (Lost) 判定区间: 常规 [-240, -180) U (180, 240]
var lost_time: int = 240

## 正在进行的背景音乐淡变
var _bgm_tween: Tween = null

## 音符速度, 这个速度是下落的实际速度准值
var note_speed: float = 10.0

## 用户名
var user_name: String = "小白"

## 游戏模式
enum GameMode {
	None,
	Album,
	Sympathy,
} 
var game_mode: GameMode = GameMode.None

## 是否自动播放
var is_autoplay: bool = false

## 是否播放 PV
var is_pvplay: bool = true

## 共鸣主线歌曲路径列表
var sympath_song_path_list: Array[String] = [ ]

## 共鸣主线歌曲的稳定 ID 列表, 与 sympath_song_path_list 一一对应
## INFO: 由 Launch 扫描曲包后填充 (见 _record_sympath_song_ids)
var sympath_song_id_list: Array[String] = [ ]

## 共鸣主线歌曲的曲名列表, 与 sympath_song_path_list 一一对应
## INFO: 仅用于老存档迁移 (把按曲名记录的 max_accuracy 换成按 song_id 记录)
var sympath_song_title_list: Array[String] = [ ]

## 共鸣主线歌曲数 (自然计数)
var sympath_song_num: int = 17

## 专辑主线歌曲路径列表
var album_song_path_list: Array[String] = [ ]

## 专辑主线歌曲数 (自然计数)
var album_song_num: int = 0

## 当前歌曲
var current_song: String = ""

## 当前歌曲标题
var current_song_title: String = ""

## 当前歌曲制作人 (P主)
var current_song_artist: String = ""

## 当前歌曲 BPM
var current_song_bpm: String = ""

## 笔记返回场景 (home / results)
var notebook_return_scene: String = "home"

## 笔记返回的歌曲标题
var notebook_return_song_title: String = ""

## 当前歌曲的索引 (从 0 开始计数)
var current_song_index: int = 0

## 当前歌曲的稳定 ID (由 Gameplay 从谱面 General 解析后写入)
var current_song_id: String = ""

## 当前歌曲曲绘 (由 Gameplay 从曲包 cover.png 读出后写入, 供结算画面使用)
var current_song_cover: Texture2D = null

# 四类判定等级
## 和一
var harmonious: int = 0
## 共鸣
var sympathetic: int = 0
## 觉醒
var aware: int = 0
## 丢失
var lost: int = 0

## 已判定音符总数 (用于计算准度)
var total_judged: int = 0

## 连击数
var combo: int = 0

## 准度
var accuracy: float = 0.0

## 当前主时间 (由 Gameplay 每帧更新, 基于音频播放位置)
var master_time: float = -3000.0

## 处在判定区间中的音符
var judging_area: Array = [ ]

## 被绘制到屏幕上的音符
var rendering_area: Array = [ ]

## 开始前的延时，这个时间也反应着同一时间内场景中音符最大数量。
## 相当于当前时间，到当前时间 + start_duration这段时间内的音符会被加载到场景中
var start_duration: int = 3000


# ---------- 用户数据 (user.json) ----------

## 已解锁的共鸣曲目 ID 列表 (无序集合语义, 存 ID 不存数量/下标)
## INFO: 曲目在主线中的位置只由文件名序号前缀决定, 与这里的记录无关 ——
##       以后在前面插入或删除曲目, 已解锁的仍是原来那几首
var unlocked_song_ids: Array[String] = [ ]

## 水晶数 (自然计数)
var crystal: int = 0

## 已解锁的故事碎片 ID 列表 (无序集合语义, 存稳定的 fragment id 不存编号/数量)
var unlocked_fragment_ids: Array[String] = [ ]

## 是否初次打开游戏
var is_first_open: bool = true

## 当前选用的头像序号 (AVATAR_PATHS 的下标)
var avatar_index: int = 0

## 每首歌的历史最高准度 (键: song_id, 值: 0 ~ 1)
var song_max_accuracy: Dictionary = { }


# ---------- 老存档迁移 (临时状态) ----------

## 老存档里按"已解锁数量"记的曲目数; -1 表示无需迁移
var _legacy_unlocked_song_count: int = -1

## 老存档里按数字编号记的已解锁碎片
var _legacy_unlocked_fragment_ids: Array = [ ]

## 新存档 / 解锁记录为空时, 需要在曲包扫描完成后赠送初始解锁
var _needs_initial_unlock_seed: bool = false

## fragments.json 的解析结果缓存 (只读一次)
var _fragments_json_cache: Dictionary = { }
var _is_fragments_json_loaded: bool = false


# ---------- 游戏配置 (config.json) ----------

## 游戏配置版本号
var config_version: String = "0.0.0.1"

## 歌曲播放音量
var volume_song: int = 90

## 音符打击音量
var volume_note: int = 70

## UI 音量
var volume_ui: int = 60

## 背景音乐音量
var volume_bg: int = 60

## 谱面偏移
var chart_offset: int = 0

## 音符流速，这个速度是将音符实际速度映射到 1-20 的区间， 方便玩家调节
var note_flow_speed: int = 0

## 是否播放开始动画
var if_play_start_animation: bool = true

## 是否自动更新曲包
var is_auto_update_package: bool = true


## 最后一场游戏的结果数据
var gameplay_result: Dictionary = {
	"accuracy": 0.0,
	"grade": "",
	"grade_color": Color.GRAY,
	"harmonious": 0,
	"sympathetic": 0,
	"aware": 0,
	"lost": 0,
	"max_combo": 0,
	"total_notes": 0,
	"crystal_earned": 0,
}
## 当前最大连击 (由 Gameplay 每帧更新)
var max_combo: int = 0


# ---------- 工具函数 ----------

## 把主线进度 (0~1) 换算成界面灰度
## INFO: 这条曲线不是线性的, 而是 U 形 —— 两端最鲜艳、过半时最灰, 对应
##       "压抑 → 崩溃 → 蜕变"的情绪走向: 越接近故事中段, 颜色掉得越厉害。
##       背景 shader 只吃一个数, 所以这里返回灰度, 饱和度 = 1 - 返回值
func get_progress_gray_scale(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	# (p - 0.5)^2 在两端恰为 0.25, 乘 4 归一化成 0~1 的"离中点有多远"
	var shape: float = 4.0 * pow(p - 0.5, 2.0)
	var saturation: float = PROGRESS_SATURATION_VALLEY + (PROGRESS_SATURATION_EDGE - PROGRESS_SATURATION_VALLEY) * shape
	return 1.0 - saturation


## 主线进度 (0~1) —— 已解锁曲数 / 共鸣主线曲数
## INFO: 原先内联写在 get_current_gray_scale 里, 抽出来给主页卡片的"共鸣值"共用。
##       分子只数"当前曲包里仍存在且已解锁"的曲目 (已下架曲目的残留 ID 不计入),
##       分母用 sympath_song_num (Launch 实际扫到的曲包数), 而不是设计文档里的 17 ——
##       否则会出现"显示 /17 但实际只有 3 首能玩"的错位
func get_main_line_progress() -> float:
	return float(get_unlocked_song_count()) / float(maxi(sympath_song_num, 1))


## 共鸣值 (0~100 的整数)
func get_main_line_progress_percent() -> int:
	return int(round(get_main_line_progress() * 100.0))


## 主菜单背景的灰度 —— 进度按"已解锁的曲目数量"算
func get_current_gray_scale() -> float:
	return get_progress_gray_scale(get_main_line_progress())


## 第 column 条轨道 (1-based) 的底色: 黑底叠一点该轨道的身份色
## INFO: 颜色跟着轨道走 (所以换位时能一眼看出谁挪到了哪儿), 与 LPEditor 预览窗口一致
func get_track_lane_color(column: int) -> Color:
	var index: int = (maxi(column, 1) - 1) % TRACK_COLORS.size()
	var color: Color = Color(0.0, 0.0, 0.0).lerp(TRACK_COLORS[index], TRACK_LANE_TINT)
	color.a = TRACK_BASE_ALPHA
	return color


## 选歌界面某一首的背景灰度 —— 进度按"这是第几首"算
## INFO: 与上面那个的区别是它看的是单曲在主线的位置, 而不是总解锁进度,
##       所以同一时刻主菜单与选歌页的背景成色是不一样的
func get_song_gray_scale(song_index: int) -> float:
	var total: float = float(maxi(sympath_song_num, 1))
	return get_progress_gray_scale(float(song_index + 1) / total)


## 按曲包文件名的序号前缀排序: "1-Step-on-your-heart.lpz" → 1
## INFO: 主线 (Sympathy) 的曲目顺序由文件名前缀决定。必须按数值比较 ——
##       字符串排序会把 10-... 排到 2-... 前面。没有 "序号-" 前缀的文件排到最后,
##       同序号按文件名稳定排序。
func sort_song_package_paths(paths: Array[String]) -> Array[String]:
	var sorted_paths: Array[String] = paths.duplicate()
	sorted_paths.sort_custom(_is_song_path_before)
	return sorted_paths


## sort_custom 用: a 是否应排在 b 前面
func _is_song_path_before(a: String, b: String) -> bool:
	var order_a: int = _song_path_order(a.get_file())
	var order_b: int = _song_path_order(b.get_file())
	if order_a != order_b:
		return order_a < order_b
	return a.get_file().naturalnocasecmp_to(b.get_file()) < 0


## 从 "12-曲包名.lpz" 里取出 12; 不符合格式时返回一个很大的数 (排到最后)
func _song_path_order(file_name: String) -> int:
	var dash_index: int = file_name.find("-")
	if dash_index <= 0:
		return 2147483647
	var prefix: String = file_name.substr(0, dash_index)
	if not prefix.is_valid_int():
		return 2147483647
	return int(prefix)


# ---------- 稳定 ID ----------
## 取一首共鸣曲目的稳定 ID (只依赖曲包内容, 与排序 / 下标 / 已解锁数量无关)
## 优先级: General.ID → General.Title → 文件名去掉 "<序号>-" 前缀
## INFO: General.ID 是推荐写法 (谱师显式指定的不可变 ID); 没有该字段的旧曲包退回曲名,
##       与 cards.json / 旧 max_accuracy 的键一致; 曲名也没有时退回曲包文件名。
func get_song_id_from_general(general: Dictionary, lpz_path: String) -> String:
	var explicit_id: String = str(general.get("ID", "")).strip_edges()
	if not explicit_id.is_empty():
		return explicit_id

	var title: String = str(general.get("Title", "")).strip_edges()
	if not title.is_empty():
		return title

	return _song_id_from_path(lpz_path)


## 从曲包路径取兜底 ID: "1-Step-on-Your-Heart.lpz" → "Step-on-Your-Heart"
## INFO: 序号前缀只表示顺序, 重新编号不应改变身份, 所以这里把它去掉
func _song_id_from_path(lpz_path: String) -> String:
	var file_name: String = lpz_path.get_file().get_basename()
	var dash_index: int = file_name.find("-")
	if dash_index > 0:
		var prefix: String = file_name.substr(0, dash_index)
		if prefix.is_valid_int():
			return file_name.substr(dash_index + 1)
		pass
	return file_name


## 读曲包 chart.lp 的 General 后取稳定 ID (扫描阶段已缓存到 sympath_song_id_list, 优先用它)
func get_song_id_from_path(lpz_path: String) -> String:
	var chart: Dictionary = _read_chart_from_lpz(lpz_path)
	return get_song_id_from_general(chart.get("General", { }), lpz_path)


# ---------- 曲目解锁 ----------
## 某首歌是否已解锁
func is_song_unlocked(song_id: String) -> bool:
	return not song_id.is_empty() and unlocked_song_ids.has(song_id)


## 第 index 首共鸣曲目是否未解锁
## INFO: 下标只用于取当前列表里的那一首, 身份由 sympath_song_id_list[index] 决定
func is_sympath_song_locked(index: int) -> bool:
	if index < 0 or index >= sympath_song_id_list.size():
		return true
	return not is_song_unlocked(sympath_song_id_list[index])


## 第 index 首是否允许解锁 (主线顺序解锁: 前面的曲目必须全部已解锁)
func can_unlock_sympath_song(index: int) -> bool:
	if index < 0 or index >= sympath_song_id_list.size():
		return false
	if not is_sympath_song_locked(index):
		return false
	for i: int in range(index):
		if is_sympath_song_locked(i):
			return false
		pass
	return true


## 解锁第 index 首共鸣曲目 (只改记录, 不写盘、不弹提示; 由调用方 save_user_data)
func unlock_sympath_song(index: int) -> void:
	if index < 0 or index >= sympath_song_id_list.size():
		return
	var song_id: String = sympath_song_id_list[index]
	if song_id.is_empty() or unlocked_song_ids.has(song_id):
		return
	unlocked_song_ids.append(song_id)


## 当前已解锁的共鸣曲目数 (只数当前曲包里仍存在的曲目)
func get_unlocked_song_count() -> int:
	var count: int = 0
	var counted: Dictionary = { }
	for song_id: String in sympath_song_id_list:
		if counted.has(song_id):
			continue
		counted[song_id] = true
		if is_song_unlocked(song_id):
			count += 1
			pass
		pass
	return count


# ---------- 故事碎片数据 ----------
## 读 fragments.json 原始对象 (带缓存, 整个进程只解析一次)
## 结构: { "version": 2, "fragments": [ { "id": ..., "title": ... } ], "legacy_id_map": { ... } }
func _load_fragments_json() -> Dictionary:
	if _is_fragments_json_loaded:
		return _fragments_json_cache
	_is_fragments_json_loaded = true

	if not FileAccess.file_exists(FRAGMENTS_JSON_PATH):
		push_error("找不到故事碎片表: %s" % FRAGMENTS_JSON_PATH)
		return _fragments_json_cache

	var file: FileAccess = FileAccess.open(FRAGMENTS_JSON_PATH, FileAccess.READ)
	if file == null:
		push_error("无法打开故事碎片表: %s" % FRAGMENTS_JSON_PATH)
		return _fragments_json_cache

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("故事碎片表格式不对 (应为对象): %s" % FRAGMENTS_JSON_PATH)
		return _fragments_json_cache

	_fragments_json_cache = parsed as Dictionary
	return _fragments_json_cache


## 故事碎片定义 (数组顺序 = 解锁顺序 = 笔记页侧栏顺序)
## 每项: { "id": String, "title": String }
## INFO: 增删碎片只需改数组顺序/条目并给新碎片分配一个从未用过的新 id, 已有 id 永远不变
func get_fragments() -> Array[Dictionary]:
	var fragments: Array[Dictionary] = [ ]
	var raw_entries: Variant = _load_fragments_json().get("fragments", [ ])
	if not raw_entries is Array:
		push_error("故事碎片表格式不对 (fragments 应为数组): %s" % FRAGMENTS_JSON_PATH)
		return fragments

	for raw_entry: Variant in raw_entries:
		if not raw_entry is Dictionary:
			continue
		var entry: Dictionary = raw_entry as Dictionary
		var fragment_id: String = str(entry.get("id", "")).strip_edges()
		if fragment_id.is_empty():
			push_warning("故事碎片缺少 id, 已跳过: %s" % FRAGMENTS_JSON_PATH)
			continue
		fragments.append({
			"id": fragment_id,
			"title": str(entry.get("title", "")),
		})
		pass
	return fragments


## 老存档数字编号 (fragments.json 旧版的键) -> 新 fragment id 的映射
func get_fragment_legacy_id_map() -> Dictionary:
	var raw_map: Variant = _load_fragments_json().get("legacy_id_map", { })
	if raw_map is Dictionary:
		return raw_map as Dictionary
	return { }


## 故事碎片总数 (数据表里的条目数)
## INFO: 直接数数据表, 不写死设计文档里的 10 —— 与笔记页看到的条目数保持一致
func get_story_fragment_total() -> int:
	return get_fragments().size()


## 某块故事碎片是否已解锁
func is_fragment_unlocked(fragment_id: String) -> bool:
	return not fragment_id.is_empty() and unlocked_fragment_ids.has(fragment_id)


## 当前已解锁的故事碎片数 (只数数据表里仍存在的碎片)
func get_unlocked_fragment_count() -> int:
	var count: int = 0
	for fragment: Dictionary in get_fragments():
		if is_fragment_unlocked(str(fragment["id"])):
			count += 1
			pass
		pass
	return count


## 解锁下一块故事碎片 (按 fragments.json 的数组顺序), 返回提示文案; 没有可解锁的碎片时返回空串
## INFO: 与曲目解锁一一对应 —— 每解锁一首歌顺次解锁一块。
##       这里只改 unlocked_fragment_ids, 不写盘、不弹提示:
##       调用方 (Sympathy.unlock) 与曲目解锁共用一次 save_user_data(), 再 display_notice()
func unlock_next_story_fragment() -> String:
	var fragments: Array[Dictionary] = get_fragments()
	for i: int in range(fragments.size()):
		var fragment_id: String = str(fragments[i]["id"])
		if is_fragment_unlocked(fragment_id):
			continue

		unlocked_fragment_ids.append(fragment_id)
		var title: String = str(fragments[i].get("title", ""))
		# 提示里的序号按当前顺序算 (仅供显示, 与持久化的 id 无关)
		if title.is_empty():
			return "碎片#%d 已解锁" % (i + 1)
		return "碎片#%d <%s> 已解锁" % [ i + 1, title ]
	return ""


# ---------- 历史最高准度 ----------
## 取一首歌的历史最高准度
## @return: 0 ~ 1; 没有记录时返回 -1
func get_song_max_accuracy(song_id: String) -> float:
	if song_id.is_empty() or not song_max_accuracy.has(song_id):
		return -1.0
	return float(song_max_accuracy[song_id])


## 记录一首歌的最高准度, 只在新纪录时写入
## @return: 是否刷新了纪录
## 调用方与水晶奖励等一起走一次 save_user_data()
func record_song_max_accuracy(song_id: String, new_accuracy: float) -> bool:
	if song_id.is_empty():
		return false
	if new_accuracy <= get_song_max_accuracy(song_id):
		return false
	song_max_accuracy[song_id] = new_accuracy
	return true


# ---------- 老存档迁移 ----------
## 暂存老存档的解锁记录, 必须在曲包扫描之前调用 (见 Launch._load_user_data)
## INFO: 老存档只存了"解锁数量"和碎片数字编号, 必须先扫描出 sympath_song_id_list / 读出新碎片表,
##       才能换算成稳定 ID —— 真正的换算在 finalize_user_data_migration()
func prepare_user_data_migration(parsed: Dictionary, is_new_file: bool) -> void:
	_legacy_unlocked_song_count = -1
	_legacy_unlocked_fragment_ids = [ ]
	_needs_initial_unlock_seed = is_new_file

	# 曲目: 没有新字段 unlocked_song_ids 的老存档按旧计数迁移
	if parsed.has("unlocked_song_ids"):
		if unlocked_song_ids.is_empty():
			# 新格式但一首都没解锁 (例如上次启动时还没有曲包): 补送初始解锁
			_needs_initial_unlock_seed = true
			pass
	elif parsed.has("main_line_unlocked"):
		_legacy_unlocked_song_count = int(parsed.get("main_line_unlocked", 1))
	else:
		_needs_initial_unlock_seed = true
		pass

	# 碎片: 没有新字段 unlocked_fragment_ids 的老存档按旧数字编号迁移
	if not parsed.has("unlocked_fragment_ids"):
		var raw_fragments: Variant = parsed.get("story_fragments_unlocked", [ ])
		if raw_fragments is Array:
			_legacy_unlocked_fragment_ids = (raw_fragments as Array).duplicate()
			pass
		pass
	pass


## 老存档迁移 / 新存档赠送初始解锁 —— 必须在曲包扫描并填好 sympath_song_id_list 之后调用
## @return: 是否改动了数据 (调用方据此决定要不要立刻 save_user_data)
func finalize_user_data_migration() -> bool:
	# 还没有任何曲包: 保留旧字段不写盘, 等下次启动有曲包了再迁移
	if sympath_song_id_list.is_empty():
		return false

	var is_changed: bool = false

	# 1) 曲目: 旧版"已解锁数量 N" → 当前排序的前 N 首曲目的 ID
	#    INFO: 这是老格式唯一能表达的信息; 迁移只在升级后第一次启动时发生,
	#          此时顺序仍是旧顺序, 换算结果与老版本玩家看到的一致
	if _legacy_unlocked_song_count >= 0:
		var unlock_count: int = clampi(_legacy_unlocked_song_count, 0, sympath_song_id_list.size())
		for i: int in range(unlock_count):
			_append_unique_id(unlocked_song_ids, sympath_song_id_list[i])
			pass
		_legacy_unlocked_song_count = -1
		is_changed = true
		pass

	# 2) 碎片: 旧版数字编号 → 新 fragment id
	if not _legacy_unlocked_fragment_ids.is_empty():
		var legacy_map: Dictionary = get_fragment_legacy_id_map()
		for raw_id: Variant in _legacy_unlocked_fragment_ids:
			var new_id: String = str(legacy_map.get(str(raw_id), ""))
			if new_id.is_empty():
				continue
			_append_unique_id(unlocked_fragment_ids, new_id)
			pass
		_legacy_unlocked_fragment_ids = [ ]
		is_changed = true
		pass

	# 3) 新存档: 赠送第一首歌与第一块碎片 (与旧版默认值一致)
	if _needs_initial_unlock_seed:
		_needs_initial_unlock_seed = false
		var first_song_id: String = sympath_song_id_list[0]
		if not is_song_unlocked(first_song_id):
			_append_unique_id(unlocked_song_ids, first_song_id)
			pass
		var fragments: Array[Dictionary] = get_fragments()
		if unlocked_fragment_ids.is_empty() and not fragments.is_empty():
			_append_unique_id(unlocked_fragment_ids, str(fragments[0]["id"]))
			pass
		is_changed = true
		pass

	# 4) max_accuracy 的键从曲名换成 song_id (已经是 song_id 的保持不变)
	var is_accuracy_remapped: bool = _remap_max_accuracy_keys()
	if is_accuracy_remapped:
		is_changed = true
		pass

	return is_changed


## 往数组里追加一个非空且不重复的 ID
func _append_unique_id(target: Array[String], value: String) -> void:
	if value.is_empty() or target.has(value):
		return
	target.append(value)
	pass


## 把 song_max_accuracy 里按曲名记录的键换成对应曲目的 song_id
## INFO: 新存档本就按 song_id 记录, 对不上的键原样保留 —— 重复调用安全
func _remap_max_accuracy_keys() -> bool:
	if song_max_accuracy.is_empty():
		return false

	var title_to_id: Dictionary = { }
	var pair_count: int = mini(sympath_song_title_list.size(), sympath_song_id_list.size())
	for i: int in range(pair_count):
		var title: String = sympath_song_title_list[i].strip_edges()
		if not title.is_empty():
			title_to_id[title] = sympath_song_id_list[i]
			pass
		pass

	var remapped: Dictionary = { }
	var is_changed: bool = false
	for old_key: Variant in song_max_accuracy:
		var key_string: String = str(old_key)
		var value: Variant = song_max_accuracy[old_key]
		if sympath_song_id_list.has(key_string):
			remapped[key_string] = value
			continue
		if title_to_id.has(key_string):
			remapped[str(title_to_id[key_string])] = value
			is_changed = true
			continue
		remapped[key_string] = value
		pass

	if is_changed:
		song_max_accuracy = remapped
		pass
	return is_changed


## 取第 index 个头像的贴图
## INFO: 越界或文件不存在都回退到占位图 —— 头像素材还没做, 现在每个槽位拿到的
##       都是同一张 Godot 头像 (见 AVATAR_PATHS 的说明)
func get_avatar_texture(index: int) -> Texture2D:
	if index < 0 or index >= AVATAR_PATHS.size():
		return AVATAR_FALLBACK
	if not ResourceLoader.exists(AVATAR_PATHS[index]):
		return AVATAR_FALLBACK
	return load(AVATAR_PATHS[index]) as Texture2D


## 用户名是否合法 (空 / 超过长度上限都不合法)
## INFO: 只判定, 不出提示 —— 提示文案由调用方给
func is_user_name_valid(candidate: String) -> bool:
	return not candidate.is_empty() and candidate.length() <= USER_NAME_MAX_LENGTH


## ui 点击音效
func play_ui_click_audio() -> void:
	ui_click.volume_linear = volume_ui * VOLUME_FACTOR
	ui_click.play()
	pass


# ---------- 背景音乐 ----------
## 音频流在这里挂上 (见 bgm_stream 的说明), 并在启动时就开始循环播放
## 之后各场景只调整它的音量, 播放本身不会被中断;
## UI 音效走的是另一个播放器, 所以不会影响背景音乐
func _ready() -> void:
	bgm_player.stream.loop = true
	# bgm_player.stream = bgm_stream
	bgm_player.volume_linear = _bgm_target_volume()
	bgm_player.play()
	pass


## 淡入背景音乐 (回到 volume_bg 设定的音量)
func fade_in_bgm() -> void:
	_fade_bgm_to(_bgm_target_volume(), BGM_FADE_TIME)
	pass


## 淡出背景音乐 (淡到听不见, 但仍在循环播放)
func fade_out_bgm() -> void:
	_fade_bgm_to(0.0, BGM_FADE_TIME)
	pass


## 立刻静音背景音乐 (用于游戏界面, 避免和被演奏的曲目混在一起)
func mute_bgm() -> void:
	_fade_bgm_to(0.0, 0.0)
	pass


## 立刻把背景音乐音量刷成 volume_bg 设定的值 (不做淡变)
## 配置刚加载完、或设置界面改动音量时用这个, 不要用带补间的 fade_in_bgm
func apply_bgm_volume() -> void:
	_fade_bgm_to(_bgm_target_volume(), 0.0)
	pass


## volume_bg 对应的线性音量
func _bgm_target_volume() -> float:
	return float(volume_bg) * VOLUME_FACTOR


## volume_song 对应的线性音量
## INFO: 歌曲音量有两个消费者 —— 游戏内播放 (Gameplay) 与 选歌界面试听 (Sympathy),
##       统一从这里取。试听原先直接淡到 0 dB, 于是设置里怎么调它都不变
func song_target_volume() -> float:
	return float(volume_song) * VOLUME_FACTOR


## 把背景音乐的音量补间到目标值
## @param target: 目标线性音量
## @param duration: 补间时长 (秒), 为 0 则立刻生效
func _fade_bgm_to(target: float, duration: float) -> void:
	# INFO: bgm_player 由 @onready 解析, 而自动加载节点的 _ready 传播要等主场景 add_child 之后 ——
	#       所以把某个会调本函数的场景当主场景单独运行时 (例如在编辑器里 F6 直接跑 Sympathy),
	#       在它的 _enter_tree 里这里拿到的还是 null。直接返回即可 ——
	#       那种情况下背景音乐本来也还没开始播, 没有"淡出/淡入"可言
	if bgm_player == null:
		return

	# 先掐掉正在进行的淡变, 否则两条 tween 会抢同一个音量属性
	if _bgm_tween and _bgm_tween.is_valid():
		_bgm_tween.kill()
		pass
	_bgm_tween = null

	if duration <= 0.0:
		bgm_player.volume_linear = target
		return

	_bgm_tween = create_tween()
	_bgm_tween.set_trans(Tween.TRANS_CUBIC)
	_bgm_tween.set_ease(Tween.EASE_OUT)
	_bgm_tween.tween_property(bgm_player, "volume_linear", target, duration)
	pass


# ---------- 判定窗口 ----------
## 整组切换判定窗口 (heart 特效开始 / 结束时由 EffectManager 调用)
## INFO: 收紧的窗口是静默的全局状态 —— 泄漏了不会报错, 只会一直难打。所以
##       EffectManager 的结束 / 复位路径与 Gameplay._reset_judging_stats() 都会调它
## @param is_strict: true = heart 的收紧窗口, false = 常规窗口
func apply_judge_window(is_strict: bool) -> void:
	var preset: Dictionary = JUDGE_WINDOW_HEART if is_strict else JUDGE_WINDOW_NORMAL
	start_judge_time = int(preset["start"])
	end_judge_time = int(preset["end"])
	harmonious_time = int(preset["harmonious"])
	sympathetic_time = int(preset["sympathetic"])
	aware_time = int(preset["aware"])
	lost_time = int(preset["lost"])
	pass


## 根据准度计算评级
## 返回 Dictionary { "grade": String, "color": Color }
func get_grade(acc: float) -> Dictionary:
	if acc >= 0.95:
		return { "grade": "∞ Infinity", "color": Color.GOLDENROD }
	elif acc >= 0.85:
		return { "grade": "A - Harmonious", "color": Color.ORANGE }
	elif acc >= 0.70:
		return { "grade": "B - Sympathetic", "color": Color.YELLOW }
	elif acc >= 0.50:
		return { "grade": "C - Aware", "color": Color.CORNFLOWER_BLUE }
	return { "grade": "D - Lost", "color": Color.GRAY }


## 根据准度计算水晶奖励
func get_crystal_reward(acc: float) -> int:
	var result: float = 0.0
	if acc <= 0.0:
		result = 0.0
	elif acc < 0.75:
		result = 10.0
	elif acc < 0.91:
		result = 20.0 * acc - 4.0
	elif acc < 0.95:
		result = 40.0 * acc - 22.0
	elif acc < 1.0:
		result = 60.0 * acc - 41.0
	else:
		result = 20.0
	return int(round(result))


## 弹出消息
func display_notice(info: String) -> void:
	var notice: RichTextLabel = NOTICE_PACKED_SCENE.instantiate()
	notice.text = info
	NOTICE_BOX.add_child(notice)
	notice.born()
	pass


# ============================================================
# LPZ 文件读取
# ============================================================

## 一次性从 .lpz 文件中读取所有资源 (cover/audio/chart/video)
## 相比分别调用 _read_*_from_lpz, 只打开一次 ZIP 文件, 避免重复解压
## 返回 Dictionary: { "cover": ImageTexture, "audio": AudioStream, "chart": Dictionary, "video": VideoStream }
func _read_lpz(lpz_path: String) -> Dictionary:
	var result: Dictionary = {
		"cover": null,
		"audio": null,
		"chart": { },
		"video": null,
	}

	var zip := ZIPReader.new()
	var err := zip.open(lpz_path)
	if err != OK:
		zip.close()
		push_error("无法打开 .lpz 文件: %s" % lpz_path)
		return result

	var files: Dictionary = { }
	for f in zip.get_files():
		files[f.get_file()] = f

	# 封面
	if files.has("cover.png"):
		var img := Image.new()
		if img.load_png_from_buffer(zip.read_file(files["cover.png"])) == OK:
			result["cover"] = ImageTexture.create_from_image(img)

	# 音频
	if files.has("audio.ogg"):
		var audio_stream := AudioStreamOggVorbis.load_from_buffer(zip.read_file(files["audio.ogg"]))
		if audio_stream == null:
			push_error("无法解码音频文件: audio.ogg")
		else:
			result["audio"] = audio_stream

	# 谱面
	if files.has("chart.lp"):
		var json_str := zip.read_file(files["chart.lp"]).get_string_from_utf8()
		var json := JSON.new()
		if json.parse(json_str) == OK:
			var data: Variant = json.get_data()
			if data is Dictionary:
				result["chart"] = data

	# 视频 (VideoStreamTheora 无 load_from_buffer, 需写入临时文件)
	if files.has("video.ogv"):
		var temp_dir := OS.get_user_data_dir().path_join("temp")
		if not DirAccess.dir_exists_absolute(temp_dir):
			DirAccess.make_dir_recursive_absolute(temp_dir)

		var temp_path := temp_dir.path_join("_video_temp.ogv")
		var file := FileAccess.open(temp_path, FileAccess.WRITE)
		if file == null:
			push_error("无法创建临时视频文件: %s" % temp_path)
		else:
			file.store_buffer(zip.read_file(files["video.ogv"]))
			file.close()

			var video_stream := VideoStreamTheora.new()
			video_stream.file = temp_path
			result["video"] = video_stream

	zip.close()
	return result


## 从 .lpz 文件中读取封面图片，返回 ImageTexture
func _read_cover_from_lpz(lpz_path: String) -> ImageTexture:
	var zip := ZIPReader.new()
	var err := zip.open(lpz_path)
	if err != OK:
		zip.close()
		push_error("无法打开 .lpz 文件: %s" % lpz_path)
		return null

	var cover_path := ""
	for f in zip.get_files():
		if f.get_file() == "cover.png":
			cover_path = f
			break

	if cover_path == "":
		zip.close()
		push_error("在 .lpz 中找不到 cover.png: %s" % lpz_path)
		return null

	var img_bytes := zip.read_file(cover_path)
	zip.close()

	var img := Image.new()
	var load_err := img.load_png_from_buffer(img_bytes)
	if load_err != OK:
		push_error("无法解码封面图片: %s" % cover_path)
		return null

	return ImageTexture.create_from_image(img)


## 从 .lpz 文件中读取音频，返回 AudioStream
func _read_audio_from_lpz(lpz_path: String) -> AudioStream:
	var zip := ZIPReader.new()
	var err := zip.open(lpz_path)
	if err != OK:
		zip.close()
		push_error("无法打开 .lpz 文件: %s" % lpz_path)
		return null

	var audio_path := ""
	for f in zip.get_files():
		if f.get_file() == "audio.ogg":
			audio_path = f
			break

	if audio_path == "":
		zip.close()
		push_error("在 .lpz 中找不到 audio.ogg: %s" % lpz_path)
		return null

	var audio_bytes := zip.read_file(audio_path)
	zip.close()

	var audio_stream := AudioStreamOggVorbis.load_from_buffer(audio_bytes)
	if audio_stream == null:
		push_error("无法解码音频文件: %s" % audio_path)
		return null
	return audio_stream


## 从 .lpz 文件中读取 chart.lp
func _read_chart_from_lpz(lpz_path: String) -> Dictionary:
	var zip := ZIPReader.new()
	var err := zip.open(lpz_path)
	if err != OK:
		zip.close()
		return { }

	var chart_path := ""
	for f in zip.get_files():
		if f.get_file() == "chart.lp":
			chart_path = f
			break

	if chart_path == "":
		zip.close()
		return {}

	var json_bytes := zip.read_file(chart_path)
	zip.close()

	var json_str := json_bytes.get_string_from_utf8()

	var json := JSON.new()
	var parse_err := json.parse(json_str)
	if parse_err != OK:
		push_error("无法解析 chart.lp: %s" % lpz_path)
		return { }

	var data = json.get_data()
	#if data is Dictionary and data.has("General"):
		#return data["General"]
	#return {}
	return data


## 从 .lpz 文件中读取 video.ogv
func _read_video_from_lpz(lpz_path: String) -> VideoStream:
	var zip := ZIPReader.new()
	var err := zip.open(lpz_path)
	if err != OK:
		zip.close()
		push_error("无法打开 .lpz 文件: %s" % lpz_path)
		return null

	var video_path := ""
	for f in zip.get_files():
		if f.get_file() == "video.ogv":
			video_path = f
			break

	if video_path == "":
		zip.close()
		return null

	var video_bytes := zip.read_file(video_path)
	zip.close()

	# VideoStreamTheora 没有 load_from_buffer 方法，需要先写入临时文件再加载
	var temp_dir := OS.get_user_data_dir().path_join("temp")
	if not DirAccess.dir_exists_absolute(temp_dir):
		DirAccess.make_dir_recursive_absolute(temp_dir)

	var temp_path := temp_dir.path_join("_video_temp.ogv")
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		file.close()
		push_error("无法创建临时视频文件: %s" % temp_path)
		return null
	file.store_buffer(video_bytes)
	file.close()

	var video_stream := VideoStreamTheora.new()
	video_stream.file = temp_path
	return video_stream


# ---------- 永久化配置数据 ----------
## 将当前设置写入 config.json
## 遍历 SETTINGS, 按 config_key 组装数据, 立即保存
func save_config() -> void:
	var data: Dictionary = { "version": config_version }

	for group_key: String in SETTINGS:
		var group: Dictionary = SETTINGS[group_key]
		for setting_name: String in group:
			var setting: Dictionary = group[setting_name]
			var config_key: String = setting.get("config_key", setting["key"])
			data[config_key] = get(setting["key"])
			pass
		pass

	var path: String = OS.get_user_data_dir().path_join("config.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		pass
	file.close()
	pass


## 将用户数据写入 user.json
func save_user_data() -> void:
	var data: Dictionary = {
		"username": user_name,
		"crystal": crystal,
		"unlocked_song_ids": unlocked_song_ids,
		"unlocked_fragment_ids": unlocked_fragment_ids,
		"avatar_index": avatar_index,
		"max_accuracy": song_max_accuracy,
	}
	var path: String = OS.get_user_data_dir().path_join("user.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))
		pass
	file.close()
	pass
