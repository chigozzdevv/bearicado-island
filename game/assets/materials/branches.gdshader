shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled;
uniform sampler2D needles : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 0.68;

void vertex() {
	vec2 at = MODEL_MATRIX[3].xz;
	float phase = TIME * 1.48 + dot(at,vec2(.73,.41));
	float gust = (.56 + .4*sin(phase*.477) + .21*sin(phase));
	float leader = VERTEX.y*VERTEX.y;
	// Part the low boughs as the keeper brushes past.
	float size = length(MODEL_MATRIX[1].xyz);
	float gap = length(CAMERA_POSITION_WORLD.xz-at);
	float sweep = 1.-smoothstep(.24*size,.49*size+.51,gap);
	VERTEX.xz *= 1.-.56*sweep;
	VERTEX.y += .068*sweep*UV2.x;
	float tip = UV2.x;
	vec2 sway = vec2(.85,-.37)*wind;
	VERTEX.xz += (leader*.024 + tip*.018)*sway*gust;
	VERTEX.y -= wind*tip*(.012*gust+.004*sin(3.13*phase+VERTEX.y*17.));
}

void fragment() {
	vec4 tex = texture(needles,UV);
	ALBEDO = tex.rgb*COLOR.rgb*vec3(1.,1.,1.054);
	// Branches over the shoulder should never block a close interaction.
	ALPHA = tex.a*smoothstep(.86,1.74,-VERTEX.z);
	ALPHA_SCISSOR_THRESHOLD = .247;
	ROUGHNESS = .968;
}
