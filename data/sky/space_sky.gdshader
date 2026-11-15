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

// ===== 景观：火星 =====
// 所有地图共用同一份天空资源，所以这里的方向/大小/颜色都是全局固定值。
uniform bool planet_enabled = true;
uniform vec3 planet_direction = vec3(0.34, 0.1, -0.94);   // 火星在天球上的方向
uniform float planet_size : hint_range(0.02, 0.6) = 0.21; // 角半径（rad）
uniform vec3 planet_color_light : source_color = vec3(0.86, 0.47, 0.29);
uniform vec3 planet_color_dark : source_color = vec3(0.36, 0.16, 0.09);
uniform vec3 planet_cap_color : source_color = vec3(0.92, 0.88, 0.84);
uniform vec3 planet_atmosphere_color : source_color = vec3(1.0, 0.62, 0.38);
uniform float planet_atmosphere_strength : hint_range(0.0, 3.0) = 0.9;
uniform vec3 sun_direction = vec3(-0.15, 0.22, -0.96);     // 太阳方向（决定火星明暗面）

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

// 火星：返回覆盖不透明度，颜色写入 out_color
float planet_shade(vec3 dir, out vec3 out_color) {
	out_color = vec3(0.0);
	if (!planet_enabled) {
		return 0.0;
	}
	vec3 pd = normalize(planet_direction);
	float cos_ang = clamp(dot(dir, pd), -1.0, 1.0);
	float ang = acos(cos_ang);
	float t = ang / max(planet_size, 0.001);

	// 球体边缘之外的大气辉光
	if (t > 1.0) {
		float halo = exp(-pow((t - 1.0) / 0.055, 2.0));
		out_color = planet_atmosphere_color * halo * planet_atmosphere_strength * 0.55;
		return clamp(halo * 0.85, 0.0, 1.0);
	}

	// 盘面坐标：0 中心，1 边缘
	float rho = clamp(t, 0.0, 1.0);
	vec3 tangent = dir - pd * cos_ang;
	float tangent_len = length(tangent);
	vec3 tangent_dir = tangent_len > 0.0001 ? tangent / tangent_len : vec3(0.0, 1.0, 0.0);
	vec3 surf_normal = normalize(pd * sqrt(max(1.0 - rho * rho, 0.0)) + tangent_dir * rho);

	// 光照：太阳方向
	vec3 sd = normalize(sun_direction);
	float lambert = clamp(dot(surf_normal, sd), 0.0, 1.0);
	float day = smoothstep(-0.08, 0.32, dot(surf_normal, sd));

	// 地表：条纹 + 噪声 + 极冠
	float lat = surf_normal.y;
	float noise_a = fbm(surf_normal * 3.4);
	float noise_b = fbm(surf_normal * 9.0 + noise_a * 2.0);
	float bands = sin(lat * 16.0 + noise_a * 5.0) * 0.5 + 0.5;
	vec3 surface = mix(planet_color_dark, planet_color_light, clamp(bands * 0.55 + noise_b * 0.6, 0.0, 1.0));
	float cap = smoothstep(0.74, 0.93, abs(lat) + noise_b * 0.08);
	surface = mix(surface, planet_cap_color, cap * 0.85);

	// 明暗面 + 边缘渐暗
	vec3 lit = surface * (0.12 + lambert * 1.3) * (0.45 + day * 0.55);
	float limb = smoothstep(1.0, 0.72, rho);
	lit *= 0.55 + limb * 0.45;

	// 受光侧大气边缘
	float rim = smoothstep(0.62, 1.0, rho) * day;
	lit += planet_atmosphere_color * rim * planet_atmosphere_strength * 0.35;

	out_color = lit;
	return 1.0;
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

	// 火星（挡住背后的星云/星点）
	vec3 planet_color_out;
	float planet_alpha = planet_shade(dir, planet_color_out);
	col = mix(col, planet_color_out, planet_alpha);

	// 星点：只画在火星之外
	float stars = 0.0;
	stars += star_layer(dir, 140.0, 1.0 - star_density * 0.020, 0.55);
	stars += star_layer(dir, 320.0, 1.0 - star_density * 0.010, 0.45) * 0.6;
	stars += star_layer(dir, 640.0, 1.0 - star_density * 0.006, 0.40) * 0.35;
	col += vec3(0.92, 0.95, 1.0) * stars * star_brightness * (1.0 - planet_alpha);

	COLOR = col;
}
