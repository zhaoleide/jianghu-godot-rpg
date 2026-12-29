shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 primary_color : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.98, 0.88, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.15;
uniform float scroll_speed : hint_range(0.0, 10.0) = 3.5;
uniform float alpha_cap : hint_range(0.1, 1.0) = 0.78;

void fragment() {
	vec2 uv = UV;
	float t = TIME * scroll_speed;
	float across = sin(uv.y * 3.14159265);
	float core = pow(clamp(across, 0.0, 1.0), 1.75);
	float streak1 = sin((uv.x * 16.0) - t * 2.8 + sin(uv.y * 12.0) * 1.4) * 0.5 + 0.5;
	float streak2 = cos((uv.x * 29.0) - t * 4.2 + uv.y * 10.0) * 0.5 + 0.5;
	float arc_mask = smoothstep(0.0, 0.14, uv.x) * (1.0 - smoothstep(0.76, 1.0, uv.x));
	float fade = sin(clamp(progress, 0.0, 1.0) * 3.14159265);
	float energy = core * (0.58 + 0.42 * (streak1 * 0.65 + streak2 * 0.35)) * arc_mask * fade * intensity;
	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(pow(core, 2.4) * 0.68 + streak2 * 0.18, 0.0, 1.0));
	ALBEDO = col * min(energy, 1.45);
	ALPHA = clamp(energy * alpha_cap, 0.0, alpha_cap);
}
