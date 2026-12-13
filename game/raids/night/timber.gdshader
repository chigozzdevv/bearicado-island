shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float radius = 0.14;
varying vec3 local;
varying float end_face;
uniform float seed;

void vertex() {
	local = VERTEX;
	end_face = abs(NORMAL.y);
}

void fragment() {
	vec2 board = vec2(local.y * 0.46, UV.x * 1.6) + seed;
	vec3 bark = texture(grain, board).rgb;
	vec3 detail = texture(bumps, board).rgb;
	float wear = smoothstep(0.16, 0.48, bark.r);
	vec3 color = bark * vec3(0.68, 0.58, 0.52) + vec3(0.035, 0.018, 0.011);
	if (end_face > 0.5) {
		vec2 xy = local.xz / radius;
		vec2 p = xy - 0.13 * vec2(sin(seed * 27.0), cos(seed * 42.0));
		float edge = length(xy);
		float grain_value = texture(grain, xy * 0.42 + seed).r;
		float dist = length(p) + 0.026 * sin(p.x * 9.0 + seed) + 0.027 * grain_value;
		float band = dist * (11.0 + seed * 5.0) + 0.26 * sin(dist * 15.0);
		float aa = max(fwidth(band), 0.01);
		float ring = smoothstep(0.28, 0.47, abs(fract(band) - 0.5)) * (1.0 - smoothstep(0.25, 0.85, aa));
		float angle = seed * 23.0;
		vec2 axis = vec2(cos(angle), sin(angle));
		float width = abs(dot(p, vec2(-axis.y, axis.x)) + sin(47.0 * dist) * 0.009);
		float split = (1.0 - smoothstep(0.004, 0.02 + fwidth(width), width)) * smoothstep(0.24, 0.88, dot(p, axis));
		vec3 heart = mix(vec3(0.33, 0.16, 0.074), vec3(0.54, 0.32, 0.155), smoothstep(0.39, 0.81, dist));
		heart *= (0.82 + grain_value * 0.76 - ring * 0.32) * (1.0 - 0.86 * split);
		color = mix(heart, color * 0.67, smoothstep(0.87, 0.9, edge + grain_value * 0.09));
	}
	ALBEDO = color * (0.86 + seed * 0.23);
	NORMAL_MAP = detail;
	NORMAL_MAP_DEPTH = mix(1.14, 0.19, end_face);
	ROUGHNESS = 0.97 - 0.14 * wear;
	SPECULAR = 0.19;
}
