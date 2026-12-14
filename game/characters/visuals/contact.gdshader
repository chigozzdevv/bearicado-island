shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool animal = false;
uniform vec2 paw_a;
uniform vec2 paw_b;
uniform vec2 paw_c;
uniform vec2 paw_d;
uniform vec4 footfall;
uniform float collapse = 0.0;
uniform vec2 torso = vec2(0.06, 0.625);

float contact(vec2 point, vec2 paw, float pressure) {
	return pressure * (1.0-smoothstep(0.05,1.0,length((point-paw)/vec2(0.32,0.395))));
}
void fragment() {
	if (animal) {
		vec2 point = (UV-vec2(0.5))*vec2(2.45,3.65);
		float belly = 1.0-smoothstep(0.1,1.0,length(vec2(point.x*0.91743,(point.y-torso.x)*torso.y)));
		float paws = max(max(contact(point,paw_a,footfall.x),contact(point,paw_b,footfall.y)),
			max(contact(point,paw_c,footfall.z),contact(point,paw_d,footfall.w)));
		ALBEDO = vec3(0.023,0.039,0.054);
		ALPHA = mix(0.29,0.66,collapse)*belly + 0.47*paws*(1.0-collapse);
	} else {
		float spread = length(UV * 2.0 - 1.0);
		ALBEDO = vec3(0.021, 0.029, 0.039);
		ALPHA = (1.0 - smoothstep(0.11, 1.0, spread)) * 0.64 * COLOR.a;
	}
}
