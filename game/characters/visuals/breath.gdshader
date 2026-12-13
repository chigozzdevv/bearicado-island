shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void vertex() {
	// Each wisp drifts in world space while facing the active camera.
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = UV*2.0 - 1.0;
	p.x += sin(p.y*7.0+TIME*1.6)*0.084;
	float fog = 1.0-smoothstep(0.08,1.0,length(p));
	ALBEDO = vec3(0.69,0.79,0.89);
	ALPHA = fog*fog*COLOR.a*0.13;
}
