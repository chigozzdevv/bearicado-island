shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void vertex() {
	POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0);
	POSITION.z=mix(POSITION.z,POSITION.w*0.995,0.985);
}
void fragment() {
	ALBEDO=COLOR.rgb;
	ALPHA=COLOR.a;
}
