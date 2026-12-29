shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 primary_color : source_color = vec4(1.0, 0.78, 0.22, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.22, 0.88, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.25;
uniform float intensity : hint_range(0.0, 4.0) = 1.15;
uniform float spin_speed : hint_range(-6.0, 6.0) = 1.6;
// 0 = Bagua/Taiji, 1 = Lotus petals, 2 = Expanding shockwave ring
uniform float pattern_mode : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME * spin_speed;
	float fade = sin(clamp(progress, 0.0, 1.0) * 3.14159265);
	float energy = 0.0;
	vec3 col = primary_color.rgb;

	if (pattern_mode < 0.5) {
		float outer_ring = smoothstep(0.036, 0.0, abs(r - 0.86)) + smoothstep(0.026, 0.0, abs(r - 0.69));
		float mid_ring = smoothstep(0.024, 0.0, abs(r - 0.43));
		float trigram_band = smoothstep(0.54, 0.58, r) * (1.0 - smoothstep(0.66, 0.68, r));
		float segs = smoothstep(0.25, 0.45, sin((a + t) * 8.0));
		float spokes = smoothstep(0.06, 0.0, abs(sin((a - t * 0.6) * 4.0))) * step(0.18, r) * step(r, 0.86);
		float inner_taiji = (1.0 - smoothstep(0.30, 0.34, r)) * (0.40 + 0.55 * smoothstep(-0.08, 0.08, sin(a * 2.0 + t * 2.2)));
		float glow_fill = (1.0 - smoothstep(0.0, 0.82, r)) * 0.14;
		energy = outer_ring * 1.25 + mid_ring * 1.0 + trigram_band * segs * 1.1 + spokes * 0.45 + inner_taiji * 0.72 + glow_fill;
		col = mix(primary_color.rgb, secondary_color.rgb, clamp(trigram_band + inner_taiji * 0.55, 0.0, 1.0));
	} else if (pattern_mode < 1.5) {
		float petals = 0.48 + 0.28 * cos((a + t) * 8.0);
		float petal_rim = smoothstep(0.044, 0.0, abs(r - petals));
		float inner_petals = 0.30 + 0.15 * cos((a - t * 1.4) * 8.0);
		float inner_rim = smoothstep(0.038, 0.0, abs(r - inner_petals));
		float ring = smoothstep(0.030, 0.0, abs(r - 0.84)) + smoothstep(0.022, 0.0, abs(r - 0.92));
		float core = (1.0 - smoothstep(0.0, 0.28, r)) * 0.42;
		energy = petal_rim * 1.2 + inner_rim * 1.0 + ring * 0.95 + core;
		col = mix(primary_color.rgb, secondary_color.rgb, clamp(inner_rim + core * 0.65, 0.0, 1.0));
	} else {
		float rad = mix(0.18, 0.86, progress);
		float wave = smoothstep(0.10, 0.0, abs(r - rad));
		float trail = smoothstep(rad, rad - 0.24, r) * step(r, rad) * 0.36;
		float sparks = smoothstep(0.5, 0.95, sin((a + t * 2.0) * 16.0)) * wave * 0.4;
		energy = wave * 1.35 + trail + sparks;
		col = mix(primary_color.rgb, secondary_color.rgb, clamp(wave * 0.65, 0.0, 1.0));
	}

	float mask = 1.0 - smoothstep(0.84, 0.97, r);
	float final_e = clamp(energy * mask * fade * intensity, 0.0, 1.35);
	ALBEDO = col * final_e;
	ALPHA = final_e * mask;
}
