shader_type canvas_item;

// ============ 布局 ============
// 画框的像素尺寸 (由 TornPhotoFrame 在尺寸变化时写入)
// INFO: 用像素坐标而不是 UV 做噪声, 边缘毛边 / 纤维 / 颗粒在任意宽高比下都是同一尺度
uniform vec2 rect_size = vec2(720.0, 600.0);

// 相纸边框宽度 (占控件宽 / 高的比例): 默认左右厚、上下薄
uniform float frame_left : hint_range(0.02, 0.30) = 0.1;
uniform float frame_right : hint_range(0.02, 0.30) = 0.1;
uniform float frame_top : hint_range(0.02, 0.30) = 0.02;
uniform float frame_bottom : hint_range(0.02, 0.30) = 0.02;

// ============ 破损与质感 ============
// 撕裂程度 (0 = 整齐的相框, 越大边缘越碎)
uniform float tear_strength : hint_range(0.0, 2.0) = 0.4;
// 相片内区四周的暗角强度
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.45;

// ============ 颜色 ============
// 相纸灰白底色
uniform vec4 paper_color : source_color = vec4(0.79, 0.775, 0.74, 1.0);
// 刮痕
uniform vec4 scratch_color : source_color = vec4(0.66, 0.64, 0.58, 1.0);


// ============ 噪声 (与 dark_manager.gdshader 同一套 hash without sine) ============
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


// 2 层 fbm (0 ~ 1)
float fbm2(vec2 p) {
	float value = 0.0;
	value += 0.65 * smooth_noise(p);
	value += 0.35 * smooth_noise(p * 2.0 + vec2(17.0, 9.0));
	return value;
}


// 沿一条边的撕裂扰动 (-1 ~ 1): 大波纹 + 锯齿 + 细纤维
float edge_tear(float along, float seed) {
	float n = smooth_noise(vec2(along, seed));
	n += 0.45 * smooth_noise(vec2(along * 2.7 + 11.3, seed * 1.7 + 5.0));
	n += 0.2 * smooth_noise(vec2(along * 7.1 + 4.2, seed * 2.3 + 9.0));
	return (n / 1.65 - 0.5) * 2.0;
}


// 刮痕: 两组稀疏斜线, 用低频噪声切成一段一段
float scratches(vec2 p) {
	float s1 = 1.0 - smoothstep(0.0, 0.008, abs(fract((p.x * 0.55 + p.y) / 150.0 + 0.27) - 0.5));
	s1 *= smoothstep(0.50, 0.78, smooth_noise(vec2(p.y * 0.025, 31.0)));
	float s2 = 1.0 - smoothstep(0.0, 0.008, abs(fract((p.x - p.y * 0.35) / 190.0 + 0.63) - 0.5));
	s2 *= smoothstep(0.55, 0.80, smooth_noise(vec2(p.x * 0.020, 47.0)));
	return clamp(s1 + s2, 0.0, 1.0);
}


// ============ 主函数 ============
void fragment() {
	vec2 p = UV * rect_size;
	float w = rect_size.x;
	float h = rect_size.y;
	float min_dim = min(w, h);

	// ---------- 撕裂边缘 ----------
	// 四条边各一组噪声 (外轮廓与内洞口共用, 内洞口再叠一点独立小锯齿)
	float ny_left = edge_tear(p.y * 0.07, 1.0);
	float ny_right = edge_tear(p.y * 0.07, 11.0);
	float nx_top = edge_tear(p.x * 0.07, 21.0);
	float nx_bottom = edge_tear(p.x * 0.07, 31.0);

	float inner_l = smooth_noise(vec2(p.y * 0.14, 7.0)) - 0.5;
	float inner_r = smooth_noise(vec2(p.y * 0.14, 17.0)) - 0.5;
	float inner_t = smooth_noise(vec2(p.x * 0.14, 27.0)) - 0.5;
	float inner_b = smooth_noise(vec2(p.x * 0.14, 37.0)) - 0.5;

	float outer_margin = min_dim * 0.010;
	float outer_tear = min_dim * 0.028 * tear_strength;
	float inner_tear = min_dim * 0.020 * tear_strength;

	float out_left = outer_margin + ny_left * outer_tear;
	float out_right = w - outer_margin + ny_right * outer_tear;
	float out_top = outer_margin + nx_top * outer_tear;
	float out_bottom = h - outer_margin + nx_bottom * outer_tear;

	float in_left = w * frame_left + (ny_left * 0.55 + inner_l * 2.0) * inner_tear;
	float in_right = w - w * frame_right + (ny_right * 0.55 + inner_r * 2.0) * inner_tear;
	float in_top = h * frame_top + (nx_top * 0.55 + inner_t * 2.0) * inner_tear;
	float in_bottom = h - h * frame_bottom + (nx_bottom * 0.55 + inner_b * 2.0) * inner_tear;

	// 到外纸边 / 内洞口的距离 (正 = 在里面)
	float d_outer = min(min(p.x - out_left, out_right - p.x), min(p.y - out_top, out_bottom - p.y));
	float d_inner = min(min(p.x - in_left, in_right - p.x), min(p.y - in_top, in_bottom - p.y));

	// 外轮廓羽化: 高频纤维噪声把边缘咬成粗糙的毛边
	float edge_grain = hash(floor(p) + vec2(3.0, 17.0)) - 0.5;
	float fiber_edge = smooth_noise(vec2(p.x * 0.9, p.y * 0.9) + vec2(5.0, 23.0)) - 0.5;
	float outer_mask = smoothstep(-3.5, 2.5, d_outer + fiber_edge * 4.0 + edge_grain * 1.5);
	float photo_mask = smoothstep(-1.2, 1.2, d_inner);

	// ---------- 相纸边框 ----------
	float p_stain = fbm2(p * 0.012 + vec2(4.0, 9.0));
	vec3 paper = mix(paper_color.rgb, paper_color.rgb, smoothstep(0.35, 0.80, p_stain) * 0.5);

	// 纸纤维: 横 / 竖两个方向的拉长噪声
	float fiber_v = smooth_noise(vec2(p.x * 0.6, p.y * 0.12)) - 0.5;
	float fiber_h = smooth_noise(vec2(p.x * 0.12, p.y * 0.6)) - 0.5;
	paper *= 1.0 + (fiber_v + fiber_h) * 0.20;
	paper += (hash(floor(p) + vec2(3.0, 8.0)) - 0.5) * 0.05;

	// 相片洞口压在纸上的阴影 (纸在洞口外, 所以用 -d_inner 量到洞口的距离)
	float hole_near = 1.0 - smoothstep(0.0, min_dim * 0.04, -d_inner);
	paper *= 1.0 - hole_near * 0.32;
	// 内洞口边缘一条细的灰白相纸留边
	float trim = 1.0 - smoothstep(0.0, 2.2, abs(d_inner + 3.0));
	paper = mix(paper, vec3(0.88, 0.86, 0.80), trim * 0.35);
	// 纸边靠外略微发脏
	paper *= mix(0.86, 1.0, smoothstep(0.0, min_dim * 0.03, d_outer));

	// ---------- 相片内区 ----------
	float c_big = fbm2(p * 0.010 + vec2(21.0, 5.0));
	float c_mid = fbm2(p * 0.032 + vec2(7.0, 13.0));
	vec3 photo = mix(paper_color.rgb, paper_color.rgb, smoothstep(0.35, 0.70, c_big));
	photo = mix(photo, paper_color.rgb, smoothstep(0.50, 0.85, c_mid) * 0.50);

	// 雾气: 上部偏中一片朦胧亮区
	vec2 fog_d = (UV - vec2(0.55, 0.34)) * vec2(1.0, 1.5);
	float fog = (1.0 - smoothstep(0.0, 0.60, length(fog_d))) * 0.20;
	photo = mix(photo, paper_color.rgb, fog);

	// 暗角: 靠内洞口边缘变暗
	float vig = smoothstep(0.0, min_dim * 0.24, d_inner);
	photo *= mix(1.0 - vignette_strength, 1.0, vig);

	// 颗粒: 低分辨率粗粒 + 细粒
	float coarse = hash(floor(p * 0.35) + vec2(1.0, 5.0)) - 0.5;
	float fine = hash(floor(p * 1.1) + vec2(7.0, 3.0)) - 0.5;
	photo += (coarse * 0.055 + fine * 0.035);

	// 刮痕与灰尘点
	float sc = scratches(p);
	photo = mix(photo, scratch_color.rgb, sc * 0.12);
	paper = mix(paper, scratch_color.rgb + vec3(0.10), sc * 0.20);
	float dust = smoothstep(0.995, 1.0, hash(floor(p * 0.8) + vec2(31.0, 17.0)));
	photo = mix(photo, scratch_color.rgb * 0.8, dust * 0.25);

	// ---------- 合成 ----------
	float pm = clamp(photo_mask * outer_mask, 0.0, 1.0);
	float paper_mask = clamp(outer_mask * (1.0 - photo_mask), 0.0, 1.0);
	vec3 color = mix(paper, photo, pm);
	float alpha = paper_mask * 0.95 + pm * 0.96;
	COLOR = vec4(color, clamp(alpha, 0.0, 1.0));
}
