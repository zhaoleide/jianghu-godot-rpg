shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D rune_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_rune_tex = false;
uniform vec4 primary_color : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.24, 0.92, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.45;
uniform float intensity : hint_range(0.0, 6.0) = 2.4;
uniform float spin_speed : hint_range(-5.0, 5.0) = 0.75;
uniform float inner_spin_speed : hint_range(-5.0, 5.0) = -1.2;
uniform float pulse_speed : hint_range(0.0, 10.0) = 4.2;

vec2 rot2d(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float r = length(centered) * 2.0;
	vec2 uv_outer = rot2d(centered, TIME * spin_speed) + vec2(0.5);
	vec2 uv_inner = rot2d(centered * 1.48, TIME * inner_spin_speed) + vec2(0.5);

	float energy = 0.0;
	vec3 col = primary_color.rgb;
	if (use_rune_tex) {
		vec4 s_out = texture(rune_tex, uv_outer);
		vec4 s_in = texture(rune_tex, uv_inner);
		float e_out = max(max(s_out.r, s_out.g), s_out.b) * s_out.a;
		float e_in = max(max(s_in.r, s_in.g), s_in.b) * s_in.a * smoothstep(0.68, 0.42, r);
		energy = e_out * 1.05 + e_in * 0.58;
		float color_mix = clamp(e_in * 0.75 + smoothstep(0.32, 0.0, r) * 0.45, 0.0, 1.0);
		vec3 raw_tint = mix(primary_color.rgb, secondary_color.rgb, color_mix);
		col = mix(raw_tint, clamp(s_out.rgb * 1.25, 0.0, 1.5), 0.32);
	} else {
		float ring = smoothstep(0.04, 0.0, abs(r - 0.85)) + smoothstep(0.03, 0.0, abs(r - 0.56));
		energy = ring;
		col = mix(primary_color.rgb, secondary_color.rgb, smoothstep(0.5, 0.2, r));
	}

	float radial_mask = 1.0 - smoothstep(0.86, 0.99, r);
	float expand = mix(0.65, 1.0, smoothstep(0.0, 0.16, progress));
	float fade_in = smoothstep(0.0, 0.14, progress);
	float fade_out = 1.0 - smoothstep(0.72, 1.0, progress);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed + r * 6.0);
	float final_e = energy * radial_mask * fade_in * fade_out * pulse * expand * intensity;
	ALBEDO = min(col * final_e, vec3(4.0));
	ALPHA = clamp(final_e * radial_mask, 0.0, 1.0);
}
