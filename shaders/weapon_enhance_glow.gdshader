shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 0 = off, 1 = faint (+4/+5), 2 = cyan (+6/+7), 3 = gold-violet (+8/+9), 4 = flame dragon (+10)
uniform float tier : hint_range(0.0, 4.0) = 0.0;
uniform vec4 primary_color : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform vec4 secondary_color : source_color = vec4(0.85, 0.98, 1.0, 1.0);
uniform float inflate : hint_range(0.0, 0.12) = 0.028;
uniform float scroll_speed : hint_range(0.2, 6.0) = 2.2;
uniform float glow_intensity : hint_range(0.0, 5.0) = 1.6;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	float wave = sin(VERTEX.y * 10.0 - TIME * scroll_speed * 2.4) * 0.35 + 0.65;
	float boost = 1.0;
	if (tier >= 3.5) {
		boost = 1.65;
	} else if (tier >= 2.5) {
		boost = 1.3;
	}
	VERTEX += NORMAL * inflate * boost * (0.75 + 0.45 * wave);
}

void fragment() {
	if (tier < 0.5) {
		ALPHA = 0.0;
		ALBEDO = vec3(0.0);
	} else {
		float t = TIME * scroll_speed;
		float stream_a = sin(v_local_pos.y * 14.0 - t * 3.2 + sin(v_local_pos.x * 16.0 + t) * 1.4) * 0.5 + 0.5;
		float stream_b = sin(v_local_pos.y * 23.0 - t * 4.8 - v_local_pos.z * 18.0) * 0.5 + 0.5;
		float veins = smoothstep(0.32, 0.92, stream_a * 0.62 + stream_b * 0.38);

		float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
		float pulse = 0.82 + 0.28 * sin(t * 2.3 + v_local_pos.y * 3.5);
		float edge_fade = smoothstep(-0.08, 0.22, v_local_pos.y);

		float energy = (fres * 0.78 + veins * 0.68) * pulse * edge_fade * glow_intensity;
		vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(veins * 0.85 + fres * 0.35, 0.0, 1.0));
		ALBEDO = col * energy;
		ALPHA = clamp(energy * 0.72, 0.0, 1.0);
	}
}
