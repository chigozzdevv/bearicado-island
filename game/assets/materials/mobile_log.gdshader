shader_type spatial;
render_mode vertex_lighting, diffuse_lambert, specular_disabled;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform float radius;
varying vec2 wood;
varying float end_face;
varying float shade;

void vertex() {
	end_face = abs(NORMAL.y);
	float seed = fract(float(INSTANCE_ID) * 0.618);
	shade = 0.87 + 0.23 * seed;
	wood = end_face > 0.5 ? VERTEX.xz / radius : vec2(VERTEX.y * 0.46, UV.x * 1.6) + seed;
}

void fragment() {
	vec3 bark = texture(grain, wood).rgb;
	vec3 color = bark * vec3(0.68, 0.58, 0.52) + vec3(0.035, 0.018, 0.011);
	if (end_face > 0.5) {
		float edge = length(wood);
		float band = (edge + bark.r * 0.04) * 11.0;
		float aa = max(0.01, fwidth(band));
		float rings = smoothstep(0.28, 0.47, abs(fract(band) - 0.5)) * (1.0 - smoothstep(0.25, 0.85, aa));
		vec3 heart = vec3(0.44, 0.24, 0.12) * (0.82 + bark.r * 0.76 - rings * 0.32);
		color = mix(heart, color * 0.67, smoothstep(0.87, 0.9, edge + bark.r * 0.09));
	}
	ALBEDO = color * shade;
	ROUGHNESS = 0.94;
}
