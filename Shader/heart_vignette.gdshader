shader_type canvas_item;

// ============ 可调参数 ============
// 底子强度 (0 ~ 1), 由 HeartVignette 每帧写入 (已含呼吸脉动)
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

// 命中闪动强度 (0 ~ 1): 只点亮带子靠屏幕中心一侧的内缘
uniform float flash : hint_range(0.0, 1.0) = 0.0;

// 漏键收紧强度 (0 ~ 1): 外边界往中心收、墨色压暗
uniform float strain : hint_range(0.0, 1.0) = 0.0;

// 最强的整体透明度
uniform float max_alpha : hint_range(0.0, 1.0) = 0.75;

// 外缘颜色: 贴屏幕边最浓的一圈 (深血红, 与原先一致)
uniform vec4 edge_color : source_color = vec4(0.4392157, 0.05882353, 0.05882353, 1.0);

// 内缘颜色: 带子靠中心一侧的暖红 (像红铅笔往纸里晕开)
uniform vec4 inner_color : source_color = vec4(0.6509804, 0.1333333, 0.1019608, 1.0);

// 命中闪动的颜色 (更亮更暖)
uniform vec4 flash_color : source_color = vec4(0.9529412, 0.4352941, 0.3098039, 1.0);

// 命中 / 漏键两种反馈的额外浓度倍数
uniform float flash_strength : hint_range(0.0, 2.0) = 1.1;
uniform float strain_strength : hint_range(0.0, 2.0) = 0.5;

// 边缘带的内外边界 (以屏幕高度为单位: 0 = 贴边, 越大越往屏幕中心)
// INFO: 不要开太宽 —— 顶部窄带里是心电图 (14% 屏高), 带子超过 ~0.06 就会淹没波形
uniform float band_inner : hint_range(0.0, 1.0) = 0.0;
uniform float band_outer : hint_range(0.0, 1.0) = 0.06;

// 四角额外往里铺开的边界 —— 比 band_outer 大多少, 四角就比边中点浓多少
// INFO: 四角离屏幕中心最远, 一圈等厚的框在角上反而显得"薄"; 让外边界在角上放宽,
//       暗色就顺着对角往中心多铺一段 (越接近角越明显)
uniform float corner_outer : hint_range(0.0, 1.0) = 0.12;

// 宽高比 (宽 / 高), 由 HeartVignette 在尺寸变化时写入
// INFO: 不修正的话, 按 UV 算出来的带子会左右比上下厚 1.78 倍 (16:9 屏)
uniform float aspect : hint_range(0.1, 10.0) = 1.7777778;

// ============ 手绘渗色 ============
// 边界被低频噪声扰动的幅度 (0 = 笔直边框, 越大越像水彩渗开的不规则轮廓)
uniform float bleed_strength : hint_range(0.0, 1.0) = 0.3;

// 渗色噪声的密度 (越大波形越碎)
uniform float bleed_scale : hint_range(0.5, 40.0) = 6.0;

// ============ 纸张粗糙纹理 ============
// 浓度扰动的幅度 (0 = 光滑色块, 越大纸越糙)
uniform float texture_strength : hint_range(0.0, 1.0) = 0.6;

// 纸纹密度 (越大颗粒越细)
uniform float texture_scale : hint_range(1.0, 800.0) = 180.0;


// ============ 噪声 (与 Shader/dark_manager.gdshader 同一套) ============
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}


float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


// 分形布朗运动 (多层噪声叠加)
// INFO: dark_manager 叠 4 层来铺满整张画面; 这里只是一圈边带, 2 层就够糙了 ——
//       全屏逐像素的 sin() 在移动端是实打实的开销
float fbm(vec2 p) {
	float value = 0.0;
	float amp = 0.5;
	float freq = 1.0;
	for (int i = 0; i < 2; i++) {
		value += amp * smooth_noise(p * freq);
		freq *= 2.0;
		amp *= 0.5;
	}
	return value / 0.75; // 两层幅度和是 0.75, 归一化回 0~1
}


// ============ 主函数 ============
void fragment() {
	// 到最近一条屏幕边的距离, 换算成"屏幕高度"为单位 —— 四周的带子像素宽度就一致了
	vec2 to_edge = min(UV, vec2(1.0) - UV);
	to_edge.x *= aspect;
	float dist = min(to_edge.x, to_edge.y);

	float alpha = 0.0;
	vec3 color = edge_color.rgb;

	// 比最宽的那条边界 (算上渗色扰动与收紧 / 闪动的外扩) 还靠中心的, 一定是全透明的 ——
	// 整段算下来直接跳过噪声 (移动端: 屏幕中心一大片像素就这样省下来了)
	// INFO: 这里不能靠 `return` 提前退出: Godot 的着色语言不允许在 fragment 里写裸 return
	float guard = max(band_outer, corner_outer) * (1.0 + bleed_strength) * 1.25 + 0.03;
	if (dist <= guard) {
		// "靠边程度": 0 = 该方向的中线上, 1 = 贴到边。两个方向相乘, 只有四角接近 1
		// INFO: 特意不用"到中心的径向距离" —— 宽屏的左右边离中心本就远, 会被误判成角
		vec2 toward = vec2(1.0) - min(UV, vec2(1.0) - UV) * 2.0;
		float corner = toward.x * toward.y;

		// 带子的外边界: 边中点用 band_outer, 四角放宽到 corner_outer
		float outer = mix(band_outer, corner_outer, corner);

		// ---------- 手绘渗色: 扰动边界形状 ----------
		// INFO: 以前只扰动 alpha, 轮廓仍是笔直的矩形框; 这里用低频噪声推外边界,
		//       让轮廓像水彩 / 红铅笔在纸上洇开一样略有起伏
		float bleed = fbm(vec2(UV.x * aspect, UV.y) * bleed_scale + vec2(4.1, 1.7)) - 0.5;
		float wobble = 1.0 + bleed * bleed_strength * 2.0;
		// 漏键收紧 (边界往屏幕中心收, 带子变厚) / 命中时略微外扩
		float outer_w = outer * wobble * (1.0 + 0.22 * strain + 0.05 * flash);
		outer_w = max(outer_w, band_inner + 0.01);

		// 带子形状: 贴边最浓, 往中心平滑淡出
		float band = 1.0 - smoothstep(band_inner, outer_w, dist);
		band = band * band;

		// ---------- 纸张粗糙纹理 ----------
		// INFO: 扰动的是"浓度"(alpha)而不是亮度 —— 纸糙表现在墨的厚薄不匀。
		//       噪声坐标按宽高比修正, 否则 16:9 屏上的颗粒会被横向拉长
		float grain = fbm(vec2(UV.x * aspect, UV.y) * texture_scale) - 0.5;
		float rough = 1.0 + texture_strength * grain * 2.0;

		// 内缘进度: 0 = 贴屏幕边, 1 = 带子最靠中心的一侧
		float inward = smoothstep(band_inner, outer_w, dist);

		// 颜色: 外缘深血红 → 内缘暖红; 漏键时整条压暗
		vec3 band_color = mix(edge_color.rgb, inner_color.rgb, inward * 0.85);
		band_color = mix(band_color, band_color * 0.5, strain * 0.65);

		// 命中闪动集中在靠中心的内缘一圈
		float rim = band * smoothstep(0.25, 0.95, inward);
		band_color = mix(band_color, flash_color.rgb, 0.55 * flash);

		float base_alpha = band * rough * max_alpha * intensity;
		float flash_alpha = rim * rough * max_alpha * flash * flash_strength;
		float strain_alpha = band * rough * max_alpha * strain * strain_strength;

		alpha = clamp(base_alpha + flash_alpha + strain_alpha, 0.0, 1.0);
		color = band_color;
	}

	COLOR = vec4(color, alpha);
}
