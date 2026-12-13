shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, specular_disabled;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(91.37, 47.12))) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = atan(p.y, p.x + 0.0001);
	float edge = 0.65 + 0.11 * sin(3.0 * t) + 0.08 * sin(9.0 * t + 1.0);
	float radius = length(p * vec2(1.15, 0.8));
	float snow = grain(floor(UV * 120.0));
	float pooled = 1.0 - smoothstep(edge - 0.21, edge + 0.03, radius + (snow - 0.5) * 0.13);
	float flecks = step(0.94, snow) * (1.0 - smoothstep(0.63, 0.97, radius)) * 0.33;
	ALBEDO = mix(vec3(0.054, 0.012, 0.017), vec3(0.16, 0.043, 0.052), snow);
	ROUGHNESS = 1.0;
	ALPHA = max(pooled * (0.64 + snow * 0.18), flecks);
}
