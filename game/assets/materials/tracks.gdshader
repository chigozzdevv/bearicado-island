shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 yard;

void vertex() {
	yard = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float rough_snow = texture(snow_scan, yard * 0.74).r;
	float crust = texture(snow_scan, yard * 1.68 + vec2(0.35, 0.18)).r;
	float grit = smoothstep(0.20, 0.65, rough_snow * 0.62 + crust * 0.38);
	ALBEDO = mix(vec3(0.25, 0.23, 0.2), vec3(0.53, 0.51, 0.47), grit);
	ALPHA = clamp(COLOR.a * mix(0.34, 1.20, grit), 0.0, 0.81);
	ROUGHNESS = mix(0.82, 0.96, grit);
	SPECULAR = 0.24;
}
