shader_type spatial;
render_mode diffuse_burley;

uniform vec4 base_color : source_color = vec4(0.49, 0.36, 0.26, 1.0);
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 object_origin;
varying float damp;

void vertex() {
	object_origin = MODEL_MATRIX[3].xyz;
	damp = 1.0 - smoothstep(-0.1,0.62,(MODEL_MATRIX*vec4(VERTEX,1.0)).y);
}

void fragment() {
	// Offset separate beams without interrupting the grain on a continuous surface.
	vec2 board = UV * vec2(0.84, 0.59) + object_origin.xz * vec2(0.216, 0.317);
	vec3 wood = texture(grain, board).rgb;
	float wear = dot(wood, vec3(0.299, 0.587, 0.114));
	float exposed = smoothstep(0.51,0.81,wear);
	ALBEDO = mix(base_color.rgb * (0.24 + wear * 1.35),wood,0.11 + exposed * 0.32);
	ALBEDO *= 1.0 - damp*0.43;
	ROUGHNESS = mix(0.95, 0.65, wear) - 0.19*damp;
	SPECULAR = 0.25;
	NORMAL_MAP = texture(grain_normal, board).rgb;
	NORMAL_MAP_DEPTH = 0.90;
}
