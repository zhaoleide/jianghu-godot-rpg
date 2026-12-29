shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D mask_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_mask_tex = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_scroll = vec2(0.0, 0.0);
uniform vec2 uv_scroll_2 = vec2(0.0, 0.0);
uniform vec4 primary_color : source_color = vec4(0.18, 0.85, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float intensity : hint_range(0.0, 8.0) = 2.2;
uniform float edge_softness : hint_range(0.01, 0.5) = 0.14;
uniform float fresnel_power : hint_range(0.0, 6.0) = 0.0;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_boost : hint_range(0.2, 3.0) = 1.1;

void fragment() {
	vec2 base_uv = UV * uv_scale;
	vec2 uv1 = base_uv + uv_scroll * TIME;
	vec2 uv2 = base_uv * vec2(1.35, 1.15) + uv_scroll_2 * TIME;

	float mask_val = 1.0;
	vec3 tex_tint = vec3(1.0);
	if (use_mask_tex) {
		vec4 t1 = texture(mask_tex, uv1);
		vec4 t2 = texture(mask_tex, uv2);
		float lum1 = max(max(t1.r, t1.g), t1.b) * t1.a;
		float lum2 = max(max(t2.r, t2.g), t2.b) * t2.a;
		mask_val = clamp(lum1 * 0.72 + lum2 * 0.48, 0.0, 1.25);
		tex_tint = mix(vec3(1.0), clamp(t1.rgb * 0.8 + t2.rgb * 0.35, 0.0, 1.4), 0.35);
	} else {
		float wave1 = sin(uv1.x * 18.0 + sin(uv1.y * 10.0) * 1.4) * 0.5 + 0.5;
		float wave2 = cos(uv2.x * 26.0 - uv2.y * 8.0) * 0.5 + 0.5;
		mask_val = 0.55 + 0.45 * (wave1 * 0.65 + wave2 * 0.35);
	}

	float u_fade = smoothstep(0.0, edge_softness, UV.x) * (1.0 - smoothstep(1.0 - edge_softness, 1.0, UV.x));
	float v_fade = smoothstep(0.0, edge_softness, UV.y) * (1.0 - smoothstep(1.0 - edge_softness, 1.0, UV.y));
	float life_fade = sin(clamp(progress, 0.0, 1.0) * 3.14159265);
	life_fade = pow(clamp(life_fade, 0.0, 1.0), 0.72);

	float fres = 1.0;
	if (fresnel_power > 0.01) {
		fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), fresnel_power);
		fres = clamp(fres * 1.45 + 0.16, 0.0, 1.5);
	}

	float erosion = smoothstep(dissolve_amount * 0.85, dissolve_amount * 0.85 + 0.25, mask_val + 0.08);
	float energy = mask_val * u_fade * v_fade * life_fade * fres * erosion;
	float core = smoothstep(0.38, 0.92, mask_val * (u_fade * 0.5 + 0.5));
	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(core * 0.82, 0.0, 1.0)) * tex_tint;
	vec3 hdr_col = col * energy * intensity;
	ALBEDO = min(hdr_col, vec3(4.2));
	ALPHA = clamp(energy * alpha_boost, 0.0, 1.0);
}
