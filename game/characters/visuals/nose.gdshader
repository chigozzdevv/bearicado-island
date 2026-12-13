shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 skin;

void vertex() {
	skin = VERTEX * 2.0;
	// Narrow the lower half and flatten the bridge where it meets the snout.
	VERTEX.x *= 0.89 + 0.23 * smoothstep(-0.90, 0.50, skin.y);
	VERTEX.y += 0.035 * abs(skin.x);
}

void fragment() {
	float x = abs(skin.x);
	vec2 nostril = vec2((x - 0.59) / 0.225, (skin.y - 0.018 - 0.27 * (x - 0.59)) / 0.21);
	float hollow = (1.0 - smoothstep(0.44, 1.05, dot(nostril, nostril))) * smoothstep(0.2, 0.5, -skin.z);
	float pores = texture(grain, skin.xy * 1.94).b;
	vec3 hide = mix(vec3(0.115,0.107,0.099), vec3(0.185,0.168,0.151), pores);
	ALBEDO = mix(hide, vec3(0.044,0.038,0.036), hollow);
	ROUGHNESS = mix(0.47 + pores * 0.13, 0.94, hollow);
	SPECULAR = mix(0.4, 0.05, hollow);
}
