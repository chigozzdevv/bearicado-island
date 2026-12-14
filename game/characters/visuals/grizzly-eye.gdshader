shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 focus = vec4(0.,0.,0.,1.);

void fragment() {
	vec2 lens = vec2(UV.x*1.73, UV.y*sqrt(max(.001,1.-UV.x*UV.x)));
	vec2 pupil = lens-focus.xy*vec2(.52,.38);
	float r = length(pupil);
	float depth = clamp(1.-UV.y*.53,.2,1.3);
	float rim = abs(UV.y) + .15*pow(abs(UV.x),4.);
	float opening = 1.-smoothstep(.68,.95,rim);
	float iris = (1.-smoothstep(.72,.93,r))*smoothstep(.32,.44,r);
	float sky = smoothstep(.08,.47,lens.y) * .047;
	float wet = smoothstep(.63,.77,-UV.y)*.048;
	vec3 amber = vec3(.137,.079,.036)*iris*depth;
	vec3 reflection = vec3(.52,.75,.93)*(sky+wet);
	float fleck = distance(lens,vec2(-.28,.27)+focus.xy*.25);
	reflection += vec3(.62,.71,.78)*(1.-smoothstep(.024,.178,fleck));
	float shine = focus.z*(1.-smoothstep(.32,.91,r));
	vec3 eye = amber+reflection+vec3(.42,.29,.12)*shine;
	ALBEDO = vec3(.023,.013,.009)*(1.-opening*.68)+eye*opening*focus.w;
}
