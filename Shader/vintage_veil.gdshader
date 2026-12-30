shader_type canvas_item;

// 全屏「老旧胶片」遮罩: 暗暖灰半透明罩 + 四周暗角 + 中央雾气 + 粗/细颗粒
// INFO: 不采样 screen texture, 也不依赖 TIME —— 只叠一层颜色与噪声, 开销很低。
//       用于 ProfilePanel 的 Mask 以及 FinishMenu 的 BackdropVeil, 统一相框外围的氛围。

uniform vec4 veil_color : source_color = vec4(0.06, 0.055, 0.05, 1.0);
uniform float veil_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.55;
uniform float fog_strength : hint_range(0.0, 1.0) = 0.18;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fog_color : source_color = vec4(0.28, 0.27, 0.24, 1.0);


float hash(vec2 p) {
	vec3 p3 = fract(p.xyx * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}


void fragment() {
	vec2 uv = UV;

	// 四周暗角 (压扁一点, 适配横屏)
	vec2 d = (uv - 0.5) * vec2(1.15, 1.0);
	float vig = smoothstep(0.30, 0.85, length(d));

	// 中央偏上的一团雾气
	vec2 f = (uv - vec2(0.5, 0.40)) * vec2(1.0, 1.35);
	float fog = (1.0 - smoothstep(0.05, 0.55, length(f))) * fog_strength;

	// 粗颗粒 + 细粒 (低分辨率噪点)
	float coarse = hash(floor(uv * vec2(960.0, 540.0))) - 0.5;
	float fine = hash(floor(uv * vec2(1920.0, 1080.0)) + vec2(7.0, 3.0)) - 0.5;
	float grain = (coarse * 0.65 + fine * 0.35) * grain_strength;

	vec3 col = mix(veil_color.rgb, fog_color.rgb, fog);
	col += grain * 0.06;

	float alpha = veil_alpha + vig * vignette_strength * 0.55 + fog * 0.22 + grain * 0.08;
	COLOR = vec4(col, clamp(alpha, 0.0, 0.96));
}
