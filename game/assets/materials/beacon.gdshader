shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;

void fragment() {
	// Feather the outside of the beam and let it fade as it crosses the eye.
	float edge = smoothstep(0.01, 0.62, abs(dot(NORMAL, VIEW)));
	float near_fade = smoothstep(0.32, 2.45, length(VERTEX));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * edge * (0.25 + 0.27 * near_fade);
}
