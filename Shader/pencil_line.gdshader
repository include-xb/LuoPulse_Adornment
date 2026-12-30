shader_type canvas_item;

// ============ 布局 ============
// 控件像素尺寸 (由 PencilLine 在尺寸变化时写入)
uniform vec2 rect_size = vec2(440.0, 10.0);

// ============ 笔触 ============
// 铅笔线颜色与基础不透明度
uniform vec4 line_color : source_color = vec4(0.17, 0.155, 0.14, 0.8);
// 线条粗细 (像素)
uniform float stroke_width : hint_range(0.5, 6.0) = 1.8;
// 手抖幅度 (像素): 越大线越歪歪扭扭
uniform float wobble : hint_range(0.0, 4.0) = 1.1;
// 纸纹颗粒 / 断墨程度 (0 = 实线, 1 = 很碎的铅笔痕)
uniform float grain_strength : hint_range(0.0, 1.0) = 0.55;
// 随机种子: 不同的分割线用不同的种子, 笔迹形状就不会一样
uniform float noise_seed : hint_range(0.0, 100.0) = 0.0;


// ============ 噪声 (与 torn_photo_frame.gdshader 同一套 hash without sine) ============
float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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


// ============ 主函数 ============
void fragment() {
	vec2 p = UV * rect_size;
	float x = p.x;
	float t = UV.x;

	// ---------- 中心线: 慢速漂移 + 手抖 + 整条线轻微倾斜 ----------
	float seed = noise_seed;
	float drift = (smooth_noise(vec2(x * 0.012 + seed * 1.3, seed * 3.1 + 5.0)) - 0.5) * 2.0;
	float tremor = (smooth_noise(vec2(x * 0.06 + seed * 2.1, seed * 1.7 + 11.0)) - 0.5) * 2.0;
	float slope = (t - 0.5) * 0.55;
	float center_y = rect_size.y * 0.5 + (drift * 0.85 + tremor * 0.35 + slope) * wobble;

	// ---------- 下笔 / 收笔: 两端逐渐变细变淡 ----------
	float taper = smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.96, 1.0, t));

	// ---------- 压力变化: 笔画时轻时重 ----------
	float press = 0.72 + 0.55 * smooth_noise(vec2(x * 0.018 + seed * 1.7, 5.0));
	float radius = stroke_width * 0.5 * press * taper;

	// 到笔芯的距离 + 边缘被纸纹咬出的细碎起伏
	float d = abs(p.y - center_y);
	float edge_noise = (smooth_noise(vec2(x * 0.35, p.y * 0.9 + seed * 3.0)) - 0.5) * 0.9;
	float core = 1.0 - smoothstep(radius - 0.55, radius + 0.75, d + edge_noise);

	// 铅笔笔芯在纸纹上的颗粒感: 有的地方实, 有的地方透出纸色
	float tooth = smooth_noise(vec2(x * 0.22, p.y * 1.8 + seed * 5.0)) * 0.6
		+ hash(floor(p) + vec2(seed * 7.0, 17.0)) * 0.4;
	float grain = mix(1.0, 0.35 + tooth * 0.9, grain_strength);

	// 笔芯外侧一点淡淡的石墨晕
	float halo = 1.0 - smoothstep(radius, radius + 2.4, d);

	float alpha = clamp(core * grain + halo * 0.10 * taper, 0.0, 1.0);
	COLOR = vec4(line_color.rgb, alpha * line_color.a);
}
