shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.16, 0.13, 0.14, 1.0);
uniform float outline_width : hint_range(0.0, 0.06) = 0.012;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(CAMERA_POSITION_WORLD - world_pos);
	float scale_clamp = clamp(dist * 0.055, 0.45, 2.0);
	VERTEX += NORMAL * outline_width * scale_clamp;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
