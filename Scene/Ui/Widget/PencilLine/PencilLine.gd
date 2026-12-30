## PencilLine 手绘铅笔分割线
##
## 在控件里画一条像用铅笔在纸上随手划出来的横线: 线条轻微歪斜、时粗时细,
## 两端收笔变淡, 笔芯带纸纹颗粒与淡淡石墨晕。
## 外观由 Shader/pencil_line.gdshader 生成, 这里在尺寸变化时把参数写进材质。


class_name PencilLine extends ColorRect


@export_group("笔触")
## 铅笔线颜色与基础不透明度
@export var line_color: Color = Color(0.17, 0.155, 0.14, 0.8)
## 线条粗细 (像素)
@export_range(0.5, 6.0, 0.1) var stroke_width: float = 1.8
## 手抖幅度 (像素)
@export_range(0.0, 4.0, 0.1) var wobble: float = 1.1
## 纸纹颗粒 / 断墨程度 (0 = 实线, 1 = 很碎的铅笔痕)
@export_range(0.0, 1.0, 0.05) var grain_strength: float = 0.55
## 随机种子: 不同的线用不同种子, 笔迹形状就不会重复
@export_range(0.0, 100.0, 0.1) var noise_seed: float = 0.0


func _ready() -> void:
	# 纯装饰, 不吃输入
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 笔触按像素尺寸算, 尺寸一变就要重写 rect_size
	resized.connect(_push_params)
	_push_params()
	pass


## 把像素尺寸与导出参数写给 shader
func _push_params() -> void:
	if material == null:
		return
	material.set_shader_parameter("rect_size", size)
	material.set_shader_parameter("line_color", line_color)
	material.set_shader_parameter("stroke_width", stroke_width)
	material.set_shader_parameter("wobble", wobble)
	material.set_shader_parameter("grain_strength", grain_strength)
	material.set_shader_parameter("noise_seed", noise_seed)
	pass
