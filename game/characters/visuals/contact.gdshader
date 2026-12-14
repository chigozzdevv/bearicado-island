shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool animal = false;
uniform vec2 paw_a;
uniform vec2 paw_b;
uniform vec2 paw_c;
uniform vec2 paw_d;
uniform vec4 footfall;
uniform float collapse = 0.0;

float contact(vec2 point, vec2 paw, float pressure) {
	return pressure * (1.0-smoothstep(0.05,1.0,length((point-paw)/vec2(0.28,0.34))));
}
void fragment() {
	if (animal) {
		vec2 point = (UV-vec2(0.5))*vec2(2.45,3.65);
		float belly = 1.0-smoothstep(0.1,1.0,length((point-vec2(0.0,0.06))/vec2(0.93,1.44)));
		float paws = max(max(contact(point,paw_a,footfall.x),contact(point,paw_b,footfall.y)),
			max(contact(point,paw_c,footfall.z),contact(point,paw_d,footfall.w)));
		ALBEDO = vec3(0.10,0.13,0.16);
		ALPHA = mix(0.16,0.55,collapse)*belly + 0.28*paws*(1.0-collapse);
	} else {
		float spread = length(UV * 2.0 - 1.0);
		ALBEDO = vec3(0.102, 0.139, 0.179);
		ALPHA = (1.0 - smoothstep(0.16, 1.0, spread)) * 0.33 * COLOR.a;
	}
}
