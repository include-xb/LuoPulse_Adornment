## FinishMenu 结算页面
##
## 节点结构定义在 FinishMenu.tscn 中, 本脚本只负责把 Global.gameplay_result 的数据填入对应节点


extends Control

## 等级 ∞ Infinity A B C D
@export var grade_label: Label # = $Card/Padding/VBox/Header/Grade

## 歌曲标题
@export var title_label: Label # = $Card/Padding/VBox/Header/Title

## 准度
@export var acc_label: Label # = $Card/Padding/VBox/Body/LeftGrid/AccCount

## 和一
@export var harmonious_count: Label # = $Card/Padding/VBox/Body/RightGrid/HarmoniousCount
## 共鸣
@export var sympathetic_count: Label # = $Card/Padding/VBox/Body/RightGrid/SympatheticCount
## 觉醒
@export var aware_count: Label # = $Card/Padding/VBox/Body/RightGrid/AwareCount
## 丢失
@export var lost_count: Label # = $Card/Padding/VBox/Body/RightGrid/LostCount

## 最大连击数
@export var combo_label: Label # = $Card/Padding/VBox/Body/LeftGrid/ComboCount

## 音符总数
@export var notes_label: Label # = $Card/Padding/VBox/Body/LeftGrid/NotesCount

## 获得水晶数
@export var crystal_label: Label # = $Card/Padding/VBox/Crystal

## 继续按钮
@export var continue_button: Button # = $Card/Padding/VBox/ContinueButton

## 左侧相片卡片里的歌曲曲绘
@export var cover_rect: TextureRect # = $PhotoLayer/PhotoCard/CoverMargin/Cover

## 相片卡片滑入时的音效播放器 (leave.wav)
@export var slide_sound: AudioStreamPlayer # = $SlideSound

## 曲绘卡片滑入动画的名字 (定义在 FinishMenu.tscn 的 AnimationPlayer 里)
const SLIDE_IN_ANIMATION: String = "slide_in"

## 各个数值从 0 增长到最终值的时长 (秒)
## 设为 0 则不做动画, 直接显示最终值
@export var count_up_duration: float = 0.8

## 评级 (∞ Infinity / A / B / C / D) 淡入的时长 (秒)
## 评级在数值增长期间保持隐藏, 等增长结束后才开始淡入
## 设为 0 则不做淡入, 增长一结束就直接显示
@export var grade_fade_duration: float = 1.25

## 继续按钮淡入的时长 (秒)
## 按钮在评级淡入结束后才开始淡入
## 设为 0 则不做淡入, 评级淡入一结束就直接显示
@export var button_fade_duration: float = 0.75


## 数值开始增长时播放的音效 (铅笔写字声)
## 只在"数值开始增长"这一个时间点播放一次 (曲绘卡片滑入结束后);
## 所以要覆盖整段入场动画的话音效本身得足够长
## (入场动画总长 = 滑入 + 增长 + 评级淡入 + 按钮淡入)
const COUNT_UP_SOUND: AudioStream = preload("res://Asset/Audio/pencil.wav")


func _ready() -> void:
	# 结算时曲目已经停了, 背景音乐淡入回来
	Global.fade_in_bgm()
	
	_show_results()
	pass


## 将 Global.gameplay_result 的数据填入结算界面, 并发放水晶奖励
func _show_results() -> void:
	var result: Dictionary = Global.gameplay_result

	_update_song_info()
	_update_cover()

	# 评级 (颜色随评级动态变化; 它是文字不是数字, 不参与增长动画)
	grade_label.text = result.get("grade", "-")
	grade_label.add_theme_color_override("font_color", result.get("grade_color", Color.GRAY))
	# 评级与继续按钮要等滑入 / 数值增长结束后才淡入, 先藏起来, 免得跟着统计卡片一起出现
	grade_label.modulate.a = 0.0
	continue_button.modulate.a = 0.0

	# 水晶: 奖励立即入账, 显示上等滑入结束后做增长动画
	var crystal_earned: int = result.get("crystal_earned", 0)
	Global.crystal += crystal_earned
	# 记录最大准度
	_record_max_accuracy(result)
	Global.save_user_data()

	# ---- 入场动画: 曲绘卡片滑入 (关键帧在 FinishMenu.tscn 的 AnimationPlayer 里) ----
	# 滑入结束后由 _on_animation_finished 开始数值增长
	slide_sound.volume_linear = float(Global.volume_ui) * Global.VOLUME_FACTOR
	slide_sound.play()
	$AnimationPlayer.play(SLIDE_IN_ANIMATION)
	pass


## 滑入动画播完: 开始 count up 文字 (铅笔声) → 评级淡入 → 继续按钮淡入
func _on_animation_finished(anim_name: String) -> void:
	if anim_name != SLIDE_IN_ANIMATION:
		return

	_start_count_up_sequence()
	pass


## 滑入结束后的数值增长与淡入时序
func _start_count_up_sequence() -> void:
	var result: Dictionary = Global.gameplay_result

	# 以下数值都从 0 增长到最终值, 值为 0 的不产生动画
	_count_up(acc_label, 		 float(result.get("accuracy", 0.0) * 100),  _format_percent)
	_count_up(harmonious_count,  float(result.get("harmonious", 0)), 		_format_int)
	_count_up(sympathetic_count, float(result.get("sympathetic", 0)), 		_format_int)
	_count_up(aware_count, 		 float(result.get("aware", 0)), 			_format_int)
	_count_up(lost_count, 		 float(result.get("lost", 0)), 				_format_int)
	_count_up(combo_label, 		 float(result.get("max_combo", 0)), 		_format_int)
	_count_up(notes_label, 		 float(result.get("total_notes", 0)), 		_format_int)

	var crystal_earned: int = result.get("crystal_earned", 0)
	_count_up(crystal_label, float(crystal_earned), _format_crystal)

	# 数值开始增长的同时播放铅笔声
	_play_count_up_sound()

	var grade_fade_start: float = count_up_duration
	_fade_in_after(grade_label, grade_fade_start, grade_fade_duration)
	_fade_in_after(continue_button, grade_fade_start + grade_fade_duration, button_fade_duration)
	pass


## 在数值开始增长的那一刻播放音效
## 用一次性的播放器节点: 播放期间挂在场景树上, 场景销毁时一并释放
func _play_count_up_sound() -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = "CountUpSound"
	player.stream = COUNT_UP_SOUND
	player.volume_linear = float(Global.volume_ui) * Global.VOLUME_FACTOR * 4
	add_child(player)
	player.play()
	pass


# ---------- 入场动画 ----------
## 让一个标签的数值从 0 增长到目标值
## @param label: 要更新的标签
## @param target: 目标数值
## @param formatter: 把当前数值转成显示文本的函数
func _count_up(label: Label, target: float, formatter: Callable) -> void:
	# 目标为 0 或时长为 0 → 不走动画, 直接落到最终值
	if is_zero_approx(target) or count_up_duration <= 0.0:
		label.text = formatter.call(target)
		return

	# 增长开始前先显示 0, 避免闪一下场景里的占位数值
	label.text = formatter.call(0.0)

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(
		func(value: float) -> void:
			label.text = formatter.call(value)
			pass,
		0.0,
		target,
		count_up_duration
	)
	pass


## 让一个控件在等待一段时间后淡入
## 用 modulate.a 而不是 visible —— 控件始终占着布局位置, 淡入时不会引起排版跳动
## @param target: 要淡入的控件
## @param delay: 开始淡入前的等待时长 (秒)
## @param duration: 淡入时长 (秒), 为 0 则等时间点到达后直接显示
func _fade_in_after(target: CanvasItem, delay: float, duration: float) -> void:
	if target == null:
		push_error("_fade_in_after: 目标控件未绑定")
		return

	target.modulate.a = 0.0

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_interval(delay)

	if duration > 0.0:
		tween.tween_property(target, "modulate:a", 1.0, duration)
	else:
		# 不做淡入, 但仍在时间点到达后才出现
		tween.tween_callback(func() -> void: target.modulate.a = 1.0)
		pass
	pass


## 百分比 (四位小数), 例: 98.4218%
func _format_percent(value: float) -> String:
	return "%.4f%%" % value


## 整数
func _format_int(value: float) -> String:
	return str(int(round(value)))


## 水晶, 例: ◇ +14
func _format_crystal(value: float) -> String:
	return "◇ +" + str(int(round(value)))


## 记录本曲的历史最高准度 (只增不减)
## INFO: 按歌曲稳定 ID 记录 (Gameplay 写入 Global.current_song_id); 拿不到 ID 时不记录
func _record_max_accuracy(result: Dictionary) -> void:
	var song_id: String = Global.current_song_id
	if song_id.is_empty():
		return
	Global.record_song_max_accuracy(song_id, float(result.get("accuracy", 0.0)))
	pass


## 填入歌曲标题
## 标题由 Gameplay.load_list() 从谱面的 General 里取出后写入 Global
func _update_song_info() -> void:
	var song_title: String = Global.current_song_title
	if song_title.is_empty():
		# 拿不到标题时不要留一个孤零零的 =
		title_label.text = ""
		return

	title_label.text = "& " + song_title
	pass


## 填入歌曲曲绘 (Gameplay 从曲包 cover.png 读出来后存进 Global)
func _update_cover() -> void:
	if cover_rect == null:
		return
	cover_rect.texture = Global.current_song_cover
	pass


# ---------- 按钮信号绑定 ----------
func _on_continue_pressed() -> void:
	Global.play_ui_click_audio()

	var scene_manager: Node = get_parent()
	if scene_manager and scene_manager.has_method("back_to_previous_scene"):
		scene_manager.back_to_previous_scene()
		pass
	pass
