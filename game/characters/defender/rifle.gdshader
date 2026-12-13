shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D wood_map : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;

void vertex() {
	local = VERTEX;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w * 0.995, 0.985);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	float wood = smoothstep(0.045, 0.15, tint.r - tint.b) * (1.0 - smoothstep(0.72, 0.88, tint.b / max(tint.r, 0.01)));
	vec2 grain_uv = vec2(local.z * 1.55, (local.x + local.y) * 4.3);
	grain_uv.y += 0.019 * sin(local.z * 22.0 + local.y * 10.0);
	float grain = texture(wood_map, grain_uv).r;
	float finish = texture(wood_map, grain_uv * vec2(1.7, 3.1)).g;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float steel_cut = sin(local.z * 850.0 + local.y * 26.0) * 0.018;
	tint *= mix(0.87 + steel_cut + 0.38 * finish, 0.46 + grain * 1.26 + finish * 0.32, wood);
	tint += vec3(0.033, 0.041, 0.05) * (1.0 - wood) * (0.22 + 1.7 * rim);
	if (OUTPUT_IS_SRGB) {
		tint = mix(12.92 * tint, 1.055 * pow(tint, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.00313), tint));
	}
	ALBEDO = tint;
	ROUGHNESS = mix(0.39 + steel_cut, 0.61 + grain * 0.15, wood);
	METALLIC = 0.66 * (1.0 - wood);
	EMISSION = tint * (0.067 + 0.15 * rim);
}
