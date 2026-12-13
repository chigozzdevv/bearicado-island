shader_type spatial;
render_mode diffuse_lambert, specular_disabled, vertex_lighting;

uniform vec4 base_color : source_color;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying float dry;

void vertex() {
	UV = UV * vec2(0.84,0.59) + MODEL_MATRIX[3].xz * vec2(0.216,0.317);
	dry = 0.57 + 0.43*smoothstep(-0.1,0.62,(MODEL_MATRIX*vec4(VERTEX,1.0)).y);
}

void fragment() {
	vec3 wood = texture(grain,UV).rgb;
	float wear = dot(wood,vec3(0.299,0.587,0.114));
	ALBEDO = mix(base_color.rgb*(0.24 + wear*1.35),wood,0.11 + smoothstep(0.51,0.81,wear)*0.32)*dry;
	ROUGHNESS = 0.85;
}
