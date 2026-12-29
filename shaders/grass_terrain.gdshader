shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flagstone_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_textures = false;
uniform float grass_scale : hint_range(0.02, 1.0) = 0.14;
uniform float stone_scale : hint_range(0.02, 1.0) = 0.20;
uniform float town_radius : hint_range(10.0, 50.0) = 29.5;
uniform vec4 grass_tint : source_color = vec4(0.76, 0.88, 0.72, 1.0);
uniform vec4 road_color : source_color = vec4(0.68, 0.56, 0.40, 1.0);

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec3 grass_col = vec3(0.24, 0.54, 0.20);
	vec3 stone_col = vec3(0.72, 0.64, 0.52);
	if (use_textures) {
		grass_col = texture(grass_tex, wp * grass_scale).rgb * grass_tint.rgb;
		stone_col = texture(flagstone_tex, wp * stone_scale).rgb * vec3(0.84, 0.80, 0.76);
		NORMAL_MAP = texture(grass_normal, wp * grass_scale).rgb;
		NORMAL_MAP_DEPTH = 0.42;
	}

	// Macro meadow variation so rolling hills look painterly and vibrant
	float macro = value_noise(wp * 0.045);
	float warm_patch = smoothstep(0.35, 0.78, macro);
	grass_col = mix(grass_col * vec3(0.84, 0.94, 0.88), grass_col * vec3(1.02, 1.00, 0.78), warm_patch);

	// Town plaza mask (square with softly rounded corners inside Xuanbo walls)
	vec2 ad = abs(wp);
	float plaza_dist = max(ad.x, ad.y);
	float edge_jitter = (value_noise(wp * 0.35) - 0.5) * 1.4;
	float town_mask = 1.0 - smoothstep(town_radius - 2.2, town_radius + 0.8, plaza_dist + edge_jitter);

	// Sunlit packed-earth road leading south from Xuanbo Paifang into grinding zones
	float road_curve = sin((wp.y - 28.0) * 0.08) * 1.6;
	float road_dist = abs(wp.x - road_curve);
	float road_len = smoothstep(26.0, 30.0, wp.y) * (1.0 - smoothstep(68.0, 82.0, wp.y));
	float road_noise = (value_noise(wp * 0.28) - 0.5) * 1.2;
	float road_mask = (1.0 - smoothstep(2.6, 5.2, road_dist + road_noise)) * road_len;
	vec3 path_col = mix(road_color.rgb * 0.88, road_color.rgb * 1.04, value_noise(wp * 0.55));
	float gate_stone = smoothstep(40.0, 29.0, wp.y);
	path_col = mix(path_col, stone_col * 0.96, gate_stone * 0.72);

	vec3 final_col = mix(grass_col, path_col, road_mask * 0.90);
	final_col = mix(final_col, stone_col, town_mask);

	// Soft cool-emerald tint on distant backdrop mountains
	float far_tint = smoothstep(70.0, 108.0, length(wp));
	final_col = mix(final_col, final_col * vec3(0.76, 0.88, 0.96), far_tint * 0.5);

	ALBEDO = final_col;
	ROUGHNESS = mix(0.92, 0.82, town_mask);
	SPECULAR = 0.10;
	METALLIC = 0.0;
}
