shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform float wind_strength = 0.85;
uniform vec4 reflection : source_color = vec4(.53,.63,.74,1.);
uniform vec2 vessel = vec2(-200.);
uniform vec2 bow = vec2(0.,-1.);
uniform float headway = 0.;
varying vec2 coast;

void vertex() {
	coast = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	vec2 current = TIME*vec2(.026,.013);
	vec2 wave = vec2(.37*coast.x-.19*coast.y,.76*coast.y+.46*coast.x);
	vec3 swell = texture(ripples,wave*.071+current).rgb;
	vec3 chop = texture(ripples,wave.yx*.17-current.yx).rgb;
	float ridge = (swell.g-.5) + .53*(chop.r-.5);
	float angle = dot(normalize(NORMAL),normalize(VIEW));
	float sky = clamp(.45-angle*1.1 + ridge*.63*wind_strength, .05,.82);
	vec3 water = mix(vec3(.036,.103,.124),reflection.rgb,sky);
	float foam = smoothstep(.67,1.17,swell.b+chop.b*.64)*wind_strength*.31;
	if (headway > .0) {
		vec2 trail = coast-vessel;
		float stern = -dot(trail,bow);
		float edge = abs(dot(trail,vec2(-bow.y,bow.x)))-.91-max(stern,0.)*.29;
		foam += headway * (.8-smoothstep(0.,1.4,abs(edge+ridge))*.8)
			* smoothstep(0.,1.6,stern)*(1.-smoothstep(4.,15.,stern));
	}
	ALBEDO = mix(water,vec3(.76,.84,.83),min(1.,foam));
}
