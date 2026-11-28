shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// C 风格粘附血点：用灰度血点遮罩裁出边缘，再染成敌人血色。
uniform vec4 ColorParameter : source_color = vec4(0.55, 0.02, 0.02, 1.0);
uniform sampler2D spot_mask : source_color, filter_linear, repeat_disable;

void fragment() {
	float a = texture(spot_mask, UV).r;
	ALBEDO = ColorParameter.rgb;
	ALPHA = a * ColorParameter.a;
}
