shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.85;
uniform vec2 vessel = vec2(-200.0,-200.0);
uniform vec2 bow = vec2(0.,-1.);
uniform float headway = 0.0;
varying vec2 coast;

// Several wave trains pass through, rather than crossing the entire inlet in parallel.
vec2 slope(vec2 p, float t) {
	float bend = sin(dot(p,vec2(0.19,0.12)) + 0.23*t) + 0.6*sin(p.y*0.23 - 0.19*t);
	vec2 a = vec2(0.51,0.86), b = vec2(-0.84,0.54), c = vec2(0.94,0.33);
	float broad = dot(p,a)*0.94 + bend - t*0.92;
	float crosswind = dot(p,b)*2.35 + 0.9*bend - t*1.42;
	float chop = dot(p,c)*3.87 + 1.1*sin(crosswind*.53) - t*1.9;
	return a*cos(broad)*0.12 + b*cos(crosswind)*0.071 + c*cos(chop)*0.053;
}

void vertex() {
	coast = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	VERTEX.y += wind_strength*(0.064*sin(dot(coast,vec2(0.28,0.13))-TIME*0.68) + 0.037*sin(dot(coast,vec2(-0.17,0.31))-TIME*0.49));
}

void fragment() {
	float near_water = 1.0 - smoothstep(24.,150.,length(VERTEX));
	vec2 chop = slope(coast,TIME)*near_water*wind_strength;
	vec2 from_boat = coast-vessel;
	float stern = -dot(bow,from_boat);
	float abeam = abs(dot(vec2(-bow.y,bow.x),from_boat));
	float spread = .88 + .27*max(0.,stern);
	float trail = exp(-2.6*abs(abeam-spread))*smoothstep(0.,2.,stern)*(1.-smoothstep(5.,16.,stern))*headway;
	float ripple = .5 + .5*sin(stern*5.4 - abeam*2. + TIME*3.);
	chop += vec2(-bow.y,bow.x)*trail*ripple*.19;
	NORMAL=normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(chop.x,0.,chop.y));
	float fresnel = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),3.);
	vec3 deep = mix(vec3(.035,.088,.103),vec3(.071,.14,.158),.46+.4*sin(coast.x*.13+coast.y*.07));
	ALBEDO=mix(mix(deep,vec3(.24,.30,.36),fresnel*.63),vec3(.49,.58,.57),trail*(.24+.4*ripple));
	ROUGHNESS=mix(.32,.64,1.-near_water);
	SPECULAR=.37;
}
