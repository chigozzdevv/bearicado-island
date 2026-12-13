shader_type canvas_item;
uniform float distress = 0.;
uniform float pulse = 0.;
void fragment() {
	vec2 edge = abs(UV - 0.5) * 2.;
	float falloff = smoothstep(.43,1.02,max(edge.x,edge.y));
	float ripple = .37 + .42 * pulse;
	COLOR = vec4(.48,.023,.017,falloff * distress * ripple);
}
