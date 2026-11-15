shader_type sky;

// 太空天空盒：深空渐变 + 星云 + 多层星点。
// 纯程序化，不依赖贴图；可在 Environment 里直接调节 uniform。

uniform vec3 deep_space_color : source_color = vec3(0.004, 0.006, 0.012);
uniform vec3 horizon_color : source_color = vec3(0.035, 0.045, 0.075);
uniform vec3 nebula_color_a : source_color = vec3(0.18, 0.22, 0.62);
uniform vec3 nebula_color_b : source_color = vec3(0.42, 0.12, 0.48);
uniform float nebula_strength : hint_range(0.0, 1.5) = 0.45;
uniform float star_brightness : hint_range(0.0, 4.0) = 1.4;
uniform float star_density : hint_range(0.0, 1.0) = 0.5;
uniform float twinkle_speed : hint_range(0.0, 4.0) = 0.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += value_noise(p) * amp;
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

// 一层星点：把方向量化成网格，网格里按哈希决定是否有星
float star_layer(vec3 dir, float scale, float threshold, float size) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float rnd = hash13(cell);
	if (rnd < threshold) {
		return 0.0;
	}
	vec3 jitter = vec3(
		hash13(cell + vec3(11.0, 3.0, 7.0)),
		hash13(cell + vec3(5.0, 19.0, 2.0)),
		hash13(cell + vec3(23.0, 11.0, 13.0))
	) - 0.5;
	vec3 center = cell + 0.5 + jitter * 0.7;
	float d = length(p - center);
	float core = clamp(1.0 - d / size, 0.0, 1.0);
	return pow(core, 6.0) * (0.35 + rnd);
}

void sky() {
	vec3 dir = normalize(EYEDIR);

	// 基础渐变：地平线略亮，天顶深空
	float up = clamp(dir.y, -1.0, 1.0);
	float band = smoothstep(-0.25, 0.55, up);
	vec3 col = mix(horizon_color, deep_space_color, band);

	// 星云
	float n1 = fbm(dir * 2.4 + vec3(3.1, 7.7, 1.3));
	float n2 = fbm(dir * 5.1 + vec3(17.0, 2.0, 9.0));
	float mask = smoothstep(0.42, 0.92, n1 * 0.75 + n2 * 0.35);
	vec3 nebula = mix(nebula_color_a, nebula_color_b, clamp(n2 * 1.4, 0.0, 1.0));
	col += nebula * mask * nebula_strength;

	// 银河带：沿一条斜带增强，避免整片均匀
	float gal = 1.0 - abs(dot(dir, normalize(vec3(0.35, 0.82, -0.45))));
	gal = pow(clamp(gal, 0.0, 1.0), 6.0);
	col += nebula * gal * nebula_strength * 1.6;

	// 星点
	float stars = 0.0;
	stars += star_layer(dir, 140.0, 1.0 - star_density * 0.020, 0.55);
	stars += star_layer(dir, 320.0, 1.0 - star_density * 0.010, 0.45) * 0.6;
	stars += star_layer(dir, 640.0, 1.0 - star_density * 0.006, 0.40) * 0.35;
	col += vec3(0.92, 0.95, 1.0) * stars * star_brightness;

	COLOR = col;
}
