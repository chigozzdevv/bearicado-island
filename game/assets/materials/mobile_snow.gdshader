shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, vertex_lighting;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D shade : hint_default_black, repeat_disable, filter_linear_mipmap;
varying vec2 ground;
varying float surface;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground = world.xz;
	surface = 1.0 - smoothstep(0.06,0.64,world.y);
}

void fragment() {
	float grain = texture(snow_scan,ground * 0.62).r;
	float drifts = texture(snow_scan,ground * 0.076 + vec2(0.20,0.49)).r;
	float glaze = smoothstep(0.27,0.65,drifts) * smoothstep(0.26,0.63,grain);
	float contact = texture(shade,ground/64.0+0.5).r * surface;
	ALBEDO = mix(vec3(0.41,0.48,0.57),vec3(0.81,0.87,0.92),glaze*0.34 + drifts*0.52);
	ALBEDO *= 1.0 - vec3(0.62,0.56,0.45)*contact;
	ROUGHNESS = 0.85;
}
