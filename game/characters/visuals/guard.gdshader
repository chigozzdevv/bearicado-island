shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D locks : repeat_disable, filter_linear_mipmap;
void fragment() {
	vec4 strand = texture(locks, UV);
	vec3 color = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		color = mix(color * 12.92, 1.055 * pow(color, vec3(1.0/2.4)) - 0.055, step(vec3(0.0031308), color));
	}
	ALBEDO = color * (0.65 + strand.r * 0.86);
	float grazing = 1.0 - smoothstep(0.10, 0.72, abs(dot(normalize(NORMAL), normalize(VIEW))));
	float edge = smoothstep(0.0, 0.49, UV.y) * smoothstep(0.0, 0.13, min(UV.x, 1.0-UV.x));
	ALPHA = strand.a * grazing * edge;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	ROUGHNESS = 0.87;
	SPECULAR = 0.2;
	EMISSION = ALBEDO * 0.05;
}
