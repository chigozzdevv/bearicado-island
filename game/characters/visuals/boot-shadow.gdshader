shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float spread = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.102, 0.139, 0.179);
	ALPHA = (1.0 - smoothstep(0.16, 1.0, spread)) * 0.33 * COLOR.a;
}
