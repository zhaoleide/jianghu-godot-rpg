shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D flame_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_flame_tex = false;
uniform float tier : hint_range(0.0, 4.0) = 0.0;
uniform vec4 primary_color : source_color = vec4(0.15, 0.85, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.96, 0.78, 1.0);
uniform float glow_intensity : hint_range(0.0, 6.0) = 1.6;
uniform float scroll_speed : hint_range(0.1, 8.0) = 2.6;
uniform float inflate : hint_range(0.0, 0.08) = 0.025;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	if (tier > 0.5) {
		float pulse = 1.0 + sin(TIME * scroll_speed * 2.1 + VERTEX.y * 5.0) * 0.14;
		VERTEX += NORMAL * (inflate * pulse);
	}
}

void fragment() {
	if (tier < 0.5) {
		discard;
	}
	float t = TIME * scroll_speed;
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fresnel = pow(1.0 - max(dot(n, v), 0.0), 1.65);

	float streak_a = sin(v_local_pos.y * 14.0 - t * 3.2 + sin(v_local_pos.x * 10.0) * 1.6) * 0.5 + 0.5;
	float streak_b = cos(v_local_pos.y * 23.0 - t * 4.4 + v_local_pos.z * 11.0) * 0.5 + 0.5;
	float flame_sample = streak_a * 0.6 + streak_b * 0.4;
	if (use_flame_tex) {
		vec2 f_uv1 = vec2(v_local_pos.x * 1.8 + v_local_pos.z * 1.8, v_local_pos.y * 1.4 - t * 0.45);
		vec2 f_uv2 = vec2(v_local_pos.x * 2.4 - v_local_pos.z * 1.5, v_local_pos.y * 2.1 - t * 0.72);
		float ft1 = max(texture(flame_tex, f_uv1).r, texture(flame_tex, f_uv1).g);
		float ft2 = max(texture(flame_tex, f_uv2).r, texture(flame_tex, f_uv2).g);
		flame_sample = mix(flame_sample, clamp(ft1 * 0.72 + ft2 * 0.52, 0.0, 1.35), 0.78);
	}

	float aura = (0.36 + 0.64 * fresnel) * (0.48 + 0.85 * flame_sample);
	float height_boost = smoothstep(-0.15, 0.65, v_local_pos.y) * 0.35 + 0.75;
	float final_e = aura * height_boost * glow_intensity;
	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(pow(flame_sample, 1.45) * 0.65 + fresnel * 0.32, 0.0, 1.0));
	ALBEDO = min(col * final_e, vec3(3.8));
	ALPHA = clamp(final_e * 0.62, 0.0, 0.92);
}
