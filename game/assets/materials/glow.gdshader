shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform bool beam = false;
uniform bool handle = false;
uniform bool halo = false;
varying float height;

void vertex() {
	height = VERTEX.y;
	if (halo) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	} else if (!beam) {
		VERTEX += NORMAL * 0.002;
	}
}

void fragment() {
	if (beam) {
		// Feather the outside of the beam and let it fade as it crosses the eye.
		float edge = smoothstep(0.01, 0.62, abs(dot(NORMAL, VIEW)));
		float near_fade = smoothstep(0.32, 2.45, length(VERTEX));
		ALBEDO = COLOR.rgb;
		ALPHA = COLOR.a * edge * (0.25 + 0.27 * near_fade);
	} else {
		float pulse = 0.69 + 0.19 * sin(TIME * 4.0);
		float glow = handle ? smoothstep(0.076, 0.088, height) : 1.0;
		if (halo) {
			glow = pow(max(0.0, 1.0 - length(UV * 2.0 - 1.0)), 2.0);
		} else {
			glow *= 0.41 + 0.55 * (1.0 - abs(dot(NORMAL, VIEW)));
		}
		ALBEDO = vec3(1.0, 0.65, 0.19);
		ALPHA = pulse * glow;
	}
}
