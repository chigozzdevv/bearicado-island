shader_type spatial;
render_mode cull_back, diffuse_lambert, vertex_lighting;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 river;

void vertex() {
	river = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	float rime = texture(snow_scan,river * vec2(0.73,0.41)).r;
	float drifts = texture(snow_scan,river * 0.11 + vec2(0.21,0.38)).r;
	float bank = smoothstep(1.6,3.61,abs(river.x - 17.8));
	float frost = smoothstep(0.32,0.82,rime*0.47 + drifts*0.51 + bank*0.23);
	float seam = 1.0-smoothstep(0.008,0.026,abs(fract(river.y*0.33 + river.x*0.084 + 0.07*drifts)-0.5));
	ALBEDO = mix(mix(vec3(0.11,0.18,0.205),vec3(0.30,0.39,0.42),drifts),vec3(0.60,0.66,0.68),frost*0.96 + seam*(1.0-frost)*0.18);
	ROUGHNESS = mix(0.29,0.81,frost);
	SPECULAR = 0.30;
}
