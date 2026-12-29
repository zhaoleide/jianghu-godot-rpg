shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flagstone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_textures = false;
uniform float grass_scale : hint_range(0.02, 1.0) = 0.14;
uniform float stone_scale : hint_range(0.02, 1.0) = 0.22;
uniform float town_radius : hint_range(10.0, 50.0) = 29.5;
uniform vec4 grass_tint : source_color = vec4(0.76, 0.90, 0.68, 1.0);
uniform vec4 road_color : source_color = vec4(0.70, 0.56, 0.38, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 rot_uv(vec2 uv, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec3 grass_col = vec3(0.24, 0.54, 0.20);
	vec3 stone_col = vec3(0.72, 0.64, 0.52);

	// Macro anti-tiling weights
	float macro_a = value_noise(wp * 0.042);
	float macro_b = value_noise(wp * 0.095 + vec2(17.3, 9.1));
	float blend_t = smoothstep(0.25, 0.75, macro_b);

	if (use_textures) {
		vec2 g_uv1 = wp * grass_scale;
		vec2 g_uv2 = rot_uv(wp * grass_scale * 0.61, 0.82) + vec2(3.7, 5.3);
		vec3 g1 = texture(grass_tex, g_uv1).rgb;
		vec3 g2 = texture(grass_tex, g_uv2).rgb;
		grass_col = mix(g1, g2, blend_t * 0.55) * grass_tint.rgb;

		vec2 s_uv1 = wp * stone_scale;
		vec2 s_uv2 = rot_uv(wp * stone_scale * 0.53, 0.41) + vec2(1.9, 4.2);
		vec3 s1 = texture(flagstone_tex, s_uv1).rgb;
		vec3 s2 = texture(flagstone_tex, s_uv2).rgb;
		stone_col = mix(s1, s2, smoothstep(0.35, 0.80, macro_b) * 0.28) * vec3(0.68, 0.62, 0.55);

		vec3 gn1 = texture(grass_normal, g_uv1).rgb;
		vec3 gn2 = texture(grass_normal, g_uv2).rgb;
		NORMAL_MAP = normalize(mix(gn1, gn2, blend_t * 0.45));
		NORMAL_MAP_DEPTH = 0.52;
	}

	// Sunlit emerald & warm meadow variation across rolling hills
	float warm_patch = smoothstep(0.32, 0.76, macro_a);
	grass_col = mix(grass_col * vec3(0.76, 0.90, 0.78), grass_col * vec3(1.04, 1.00, 0.74), warm_patch);
	// Darken subtle lush dips using micro noise
	float micro = value_noise(wp * 0.34);
	grass_col *= mix(0.88, 1.08, micro);

	// Town plaza mask (square with softly rounded corners inside Xuanbo walls)
	vec2 ad = abs(wp);
	float plaza_dist = max(ad.x, ad.y);
	float edge_jitter = (value_noise(wp * 0.35) - 0.5) * 1.4;
	float town_mask = 1.0 - smoothstep(town_radius - 2.0, town_radius + 0.8, plaza_dist + edge_jitter);

	// Subtle weathered stone shading near perimeter walls for grounded contact
	float wall_ao = smoothstep(town_radius - 5.2, town_radius - 0.4, plaza_dist);
	stone_col = mix(stone_col, stone_col * vec3(0.78, 0.72, 0.64), wall_ao * 0.48);
	// Warm golden center courtyard medallion tint
	float center_d = length(wp - vec2(0.0, 2.0));
	float medallion_glow = 1.0 - smoothstep(3.2, 5.2, center_d);
	stone_col = mix(stone_col, stone_col * vec3(1.08, 1.01, 0.86), medallion_glow * 0.42);
	// Brighter main processional avenue from Main Hall (-20) to South Gate (+29)
	float avenue = (1.0 - smoothstep(3.8, 5.8, abs(wp.x))) * step(-21.0, wp.y) * step(wp.y, 31.0);
	stone_col = mix(stone_col, stone_col * vec3(1.06, 1.03, 0.96), avenue * 0.35);

	// Sunlit packed-earth roads leading out of all 4 cardinal gates (S / N / E / W)
	float road_curve = sin((wp.y - 28.0) * 0.06) * 1.8;
	float road_noise = (value_noise(wp * 0.28) - 0.5) * 1.3;
	float s_road = (1.0 - smoothstep(2.6, 5.2, abs(wp.x - road_curve) + road_noise))
		* smoothstep(26.0, 30.0, wp.y) * (1.0 - smoothstep(95.0, 125.0, wp.y));
	float n_road = (1.0 - smoothstep(2.6, 5.2, abs(wp.x) + road_noise))
		* smoothstep(26.0, 30.0, -wp.y) * (1.0 - smoothstep(95.0, 125.0, -wp.y));
	float ew_road = (1.0 - smoothstep(2.6, 5.2, abs(wp.y) + road_noise))
		* smoothstep(26.0, 30.0, abs(wp.x)) * (1.0 - smoothstep(82.0, 110.0, abs(wp.x)));
	float road_mask = clamp(max(max(s_road, n_road), ew_road), 0.0, 1.0);
	vec3 path_col = mix(road_color.rgb * 0.84, road_color.rgb * 1.06, value_noise(wp * 0.55));
	float gate_stone = smoothstep(39.0, 29.0, plaza_dist);
	path_col = mix(path_col, stone_col * 0.96, gate_stone * 0.70);

	vec3 final_col = mix(grass_col, path_col, road_mask * 0.90);
	final_col = mix(final_col, stone_col, town_mask);

	// Distant sunlit atmospheric mountain hue grading (expanded for 4x world)
	float far_tint = smoothstep(115.0, 185.0, length(wp));
	final_col = mix(final_col, mix(final_col * vec3(0.72, 0.86, 0.95), vec3(0.42, 0.62, 0.72), 0.28), far_tint * 0.52);

	ALBEDO = final_col;
	ROUGHNESS = mix(0.90, 0.78, town_mask);
	SPECULAR = mix(0.12, 0.24, town_mask);
	METALLIC = 0.0;
}
