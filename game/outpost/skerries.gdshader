shader_type spatial;
// Separate the nearby air at sea level from the colder, clearer ridges.
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 haze : source_color = vec4(.38,.45,.54,1.);
uniform float snowstorm = 0.25;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec2 slope = vec2(world.x+0.46*world.z,world.y*.92+world.z*.26+.42*world.x);
	vec3 crag=texture(rock,slope*.12).rgb;
	float grit=dot(crag,vec3(.23,.66,.11));
	float height=smoothstep(-1.8,5.7,world.y+2.0*grit);
	float dist=length(VERTEX);
	float scatter=mix(.30,.73,smoothstep(41.,143.,dist));
	scatter=mix(scatter,.87,(1.-height)*.77);
	scatter=mix(scatter,.86,.51*snowstorm);
	vec3 cliff = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float snow=smoothstep(.29,.83,COLOR.r+(grit-.28)*.95-.73*(1.-abs(cliff.y)));
	vec3 basalt = mix(vec3(.055,.082,.113), vec3(.21,.28,.35),grit);
	vec3 ice=mix(vec3(.26,.30,.38),vec3(.60,.71,.80),grit);
	vec3 ridge=mix(basalt,ice,snow) * (.78+.22*dot(cliff,vec3(-.57,.82,.03)));
	if (COLOR.g>COLOR.r*1.46) { ridge=basalt*.63; }
	ALBEDO=mix(ridge,haze.rgb,scatter);
}
