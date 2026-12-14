shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool flame = false;
uniform float offset;

float random_cell(vec2 p) {
	vec3 v = fract(p.xyx*vec3(0.1231, 0.1681, 0.1737));
	v += dot(v, v.yzx+21.72);
	return fract((v.x+v.y)*v.z);
}
float smoke(vec2 p) {
	vec2 f = fract(p);
	vec2 c = floor(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(random_cell(c),random_cell(c+vec2(1,0)),f.x),
		mix(random_cell(c+vec2(0,1)),random_cell(c+vec2(1,1)),f.x),f.y);
}

void vertex() {
	if (!flame) {
		// Each wisp drifts in world space while facing the active camera.
		mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = VIEW_MATRIX * facing;
		VERTEX *= length(MODEL_MATRIX[0].xyz);
	}
}

void fragment() {
	if (flame) {
		float height = 1.0-UV.y;
		float t = TIME*2.25+offset+(1.0-COLOR.r)*9.46;
		float gust = smoke(vec2(2.4*height-t, offset));
		float x = UV.x - 0.5 + (gust-0.59)*height*0.52;
		vec2 draft = vec2(x*6.7+offset, height*3.45-t*1.85);
		float f = smoke(draft)*0.62+smoke(draft*2.1+t*0.26)*0.26+smoke(draft*4.6)*0.12;
		float intensity = (0.86 - 1.88*abs(x) - 0.98*height) + (f-0.50)*1.16;
		float heat = clamp(1.28*intensity,0.0,1.0);
		vec3 fire = mix(vec3(0.95,0.12,0.018),vec3(1.0,0.52,0.055),smoothstep(0.02,0.40,heat));
		ALBEDO = mix(fire,vec3(1.0,0.95,0.58),smoothstep(0.45,0.89,heat));
		EMISSION = ALBEDO*heat*0.23;
		ALPHA = smoothstep(-0.095,0.14,intensity) * smoothstep(0.0,0.11,height) * (1.0 - smoothstep(0.80,0.995,height));
	} else {
		vec2 p = UV*2.0 - 1.0;
		p.x += sin(p.y*7.0+TIME*1.6)*0.084;
		float fog = 1.0-smoothstep(0.08,1.0,length(p));
		ALBEDO = vec3(0.69,0.79,0.89);
		ALPHA = fog*fog*COLOR.a*0.13;
	}
}
