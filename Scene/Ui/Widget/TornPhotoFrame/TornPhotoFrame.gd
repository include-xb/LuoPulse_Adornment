## TornPhotoFrame 破损老相片相框
##
## 卡片背景板装饰: 程序化绘制一张四周撕裂的旧相纸 —— 灰白色不规则毛边 (左/右厚、上/下薄),
## 中间是低饱和暗棕/冷灰的老照片内底, 最外圈透明, 直接露出底下的场景。
## 外观全部由 Shader/torn_photo_frame.gdshader 生成, 这里只负责在尺寸变化时把像素尺寸
## 与导出参数写进材质。
##
## 当背景板使用时: 放在内容容器之前、铺满 Card 即可 (mouse_filter = IGNORE, 不吃输入)


class_name TornPhotoFrame extends ColorRect


@export_group("边框宽度 (占控件宽 / 高的比例)")
## 左边框宽度 (相纸最厚的一侧)
@export_range(0.02, 0.30, 0.005) var frame_left: float = 0.1
## 右边框宽度
@export_range(0.02, 0.30, 0.005) var frame_right: float = 0.1
## 上边框宽度 (薄)
@export_range(0.02, 0.30, 0.005) var frame_top: float = 0.02
## 下边框宽度 (薄)
@export_range(0.02, 0.30, 0.005) var frame_bottom: float = 0.02

@export_group("破损与质感")
## 撕裂程度 (0 = 整齐的相框, 越大边缘越碎)
@export_range(0.0, 2.0, 0.05) var tear_strength: float = 0.4
## 相片内区四周的暗角强度
@export_range(0.0, 1.0, 0.01) var vignette_strength: float = 0.0

# ---------- 节点重载函数 ----------
func _ready() -> void:
	# 纯视觉背景, 不能挡住底下的卡片内容与点击
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	#_material = ShaderMaterial.new()
	#_material.shader = FRAME_SHADER
	#material = _material

	# 噪声/毛边按像素尺寸算, 尺寸一变就要重写 rect_size
	resized.connect(_push_params)
	_push_params()
	pass

# ---------- 内部 ----------
## 把像素尺寸与导出参数写给 shader
func _push_params() -> void:
	if material == null:
		return
	material.set_shader_parameter("rect_size", size)
	material.set_shader_parameter("frame_left", frame_left)
	material.set_shader_parameter("frame_right", frame_right)
	material.set_shader_parameter("frame_top", frame_top)
	material.set_shader_parameter("frame_bottom", frame_bottom)
	material.set_shader_parameter("tear_strength", tear_strength)
	material.set_shader_parameter("vignette_strength", vignette_strength)
	pass
