shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, vertex_lighting;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float grain = texture(snow_scan,ground * 0.62).r;
	float drifts = texture(snow_scan,ground * 0.076 + vec2(0.20,0.49)).r;
	float glaze = smoothstep(0.27,0.65,drifts) * smoothstep(0.26,0.63,grain);
	ALBEDO = mix(vec3(0.49,0.53,0.56),vec3(0.74,0.78,0.81),glaze*0.34 + drifts*0.52);
	ROUGHNESS = 0.85;
}
