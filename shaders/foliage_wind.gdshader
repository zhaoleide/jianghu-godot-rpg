shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_albedo_tex = false;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.42;
uniform float sway_strength : hint_range(0.0, 0.45) = 0.14;
uniform float sway_speed : hint_range(0.2, 6.0) = 1.9;

void vertex() {
	float h = clamp(VERTEX.y * 1.4, 0.0, 1.0);
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = TIME * sway_speed + world_origin.x * 0.65 + world_origin.z * 0.55;
	VERTEX.x += sin(phase) * sway_strength * h * h;
	VERTEX.z += cos(phase * 0.78) * sway_strength * 0.65 * h * h;
}

void fragment() {
	vec4 tex = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	ALPHA = tex.a * tint_color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	vec3 col = tex.rgb * tint_color.rgb;
	// Subtle vertical sunlight gradient from darker root to bright sunlit tip
	float root_ao = mix(0.76, 1.12, clamp(1.0 - UV.y, 0.0, 1.0));
	ALBEDO = col * root_ao;
	ROUGHNESS = 0.80;
	SPECULAR = 0.12;
	BACKLIGHT = col * 0.28;
}
