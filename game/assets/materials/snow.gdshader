shader_type spatial;
render_mode cull_back, diffuse_burley;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shade : hint_default_black, repeat_disable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 meters = world.xz;
	vec2 close_uv = meters * 0.66;
	vec2 drift_uv = mat2(vec2(0.72, 0.69), vec2(-0.69, 0.72)) * meters * 0.077;
	float crystals = texture(snow_scan, close_uv).r;
	float drifts = texture(snow_scan, drift_uv + vec2(0.2, 0.49)).r;
	float glaze = smoothstep(0.27, 0.65, drifts) * smoothstep(0.26, 0.63, crystals);
	vec3 fresh = vec3(0.84, 0.90, 0.94);
	vec3 compacted = vec3(0.39, 0.48, 0.58);
	ALBEDO = mix(compacted, fresh, glaze * 0.34 + drifts * 0.52);
	float contact = texture(shade,meters/64.0+0.5).r * (1.0-smoothstep(0.05,0.57,world.y));
	ALBEDO *= 1.0 - vec3(0.62,0.56,0.45)*contact;
	ROUGHNESS = mix(0.89, 0.66, glaze);
	SPECULAR = 0.23;
	vec2 slope = texture(snow_normal, close_uv).rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(slope.x, 0.0, -slope.y) * 0.21);
}
