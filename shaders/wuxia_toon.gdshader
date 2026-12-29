shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;
uniform bool use_normal_tex = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.32, 0.42, 0.62, 1.0);
uniform vec4 rim_color : source_color = vec4(0.92, 0.96, 0.88, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.16;
uniform float rim_power : hint_range(1.0, 8.0) = 3.4;
uniform float specular_strength : hint_range(0.0, 1.5) = 0.14;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.72;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform float wind_sway : hint_range(0.0, 0.5) = 0.0;
uniform float wind_speed : hint_range(0.1, 6.0) = 1.8;

void vertex() {
	if (wind_sway > 0.001) {
		float h = clamp(VERTEX.y * 0.35, 0.0, 1.0);
		float phase = TIME * wind_speed + NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.5;
		VERTEX.x += sin(phase) * wind_sway * h;
		VERTEX.z += cos(phase * 0.8) * wind_sway * 0.6 * h;
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 base_col = albedo_color.rgb;
	if (use_albedo_tex) {
		base_col *= texture(albedo_tex, uv).rgb;
	}
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = 0.65;
	}
	ALBEDO = base_col;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	EMISSION = emission_color.rgb * emission_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float atten = clamp(ATTENUATION, 0.0, 1.0);
	float lit_val = clamp((ndl * 0.5 + 0.5) * mix(0.42, 1.0, atten), 0.0, 1.0);
	float band1 = smoothstep(0.32, 0.42, lit_val);
	float band2 = smoothstep(0.64, 0.74, lit_val);
	vec3 shadow_col = mix(shadow_tint.rgb * 0.68, vec3(0.46, 0.48, 0.52), 0.25);
	vec3 mid_col = mix(shadow_tint.rgb * 0.90, vec3(0.76, 0.75, 0.72), 0.58);
	vec3 lit_col = vec3(0.92, 0.90, 0.84);
	vec3 ramp = mix(shadow_col, mix(mid_col, lit_col, band2), band1);
	DIFFUSE_LIGHT += ramp * (LIGHT_COLOR / 3.14159265) * 0.52;

	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h), 0.0), 36.0);
	float crisp_spec = smoothstep(0.48, 0.60, spec) * atten * specular_strength;
	SPECULAR_LIGHT += (LIGHT_COLOR / 3.14159265) * crisp_spec * 0.38;

	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), rim_power);
	float rim = smoothstep(0.45, 0.72, fres) * rim_strength * (0.35 + 0.65 * band1);
	SPECULAR_LIGHT += rim_color.rgb * rim * 0.22;
}
