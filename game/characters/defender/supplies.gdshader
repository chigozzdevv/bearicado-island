shader_type spatial;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	POSITION.z = mix(POSITION.z, POSITION.w * .995, .985);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		tint = mix(12.92*tint, 1.055*pow(tint, vec3(1./2.4))-.055, step(vec3(.00313),tint));
	}
	ALBEDO = tint;
	ROUGHNESS = .64;
	EMISSION = tint * .16;
}
