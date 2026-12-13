shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 world;

float random_at(vec2 p) {
	return fract(sin(dot(p, vec2(123.92, 875.43))) * 46820.19);
}

float seam(vec2 p) {
	vec2 id = floor(p);
	vec2 f = fract(p);
	float near_edge = 2.0;
	float next_edge = 2.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 tile = vec2(float(i), float(j));
			vec2 seed = vec2(random_at(id + tile), random_at(id + tile + 137.0));
			vec2 d = tile + seed - f;
			float current = dot(d, d);
			if (current < near_edge) {
				next_edge = near_edge;
				near_edge = current;
			} else {
				next_edge = min(next_edge, current);
			}
		}
	}
	return 1.0 - smoothstep(0.009, 0.026, next_edge - near_edge);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 pressure = world * vec2(0.56, 0.32);
	pressure += vec2(sin(world.y * 0.89) * 0.21, sin(world.x * 1.48) * 0.15);
	float rime = texture(snow_scan, world * vec2(0.73, 0.41)).r;
	float wind = texture(snow_scan, world * 0.11 + vec2(0.21, 0.38)).r;
	float bank = smoothstep(1.6, 3.61, abs(world.x - 17.8));
	float frost = smoothstep(0.32, 0.82, rime * 0.47 + wind * 0.51 + bank * 0.23);
	float fracture = seam(pressure) * (1.0 - frost) * smoothstep(0.26, 0.65, wind);
	vec3 ice = mix(vec3(0.11, 0.18, 0.205), vec3(0.30, 0.39, 0.42), wind);
	ALBEDO = mix(ice, vec3(0.60, 0.66, 0.68), frost * 0.96 + fracture * 0.20);
	ROUGHNESS = mix(0.29, 0.81, frost);
	SPECULAR = 0.30;
}
