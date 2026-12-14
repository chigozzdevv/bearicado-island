shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D sclera : source_color, filter_linear_mipmap;
uniform vec4 hue : source_color = vec4(.48,.35,.24,1.);
uniform vec2 focus = vec2(0.);
uniform float vergence = 0.;
uniform float alertness = 0.;
varying vec3 point;
void vertex() {
	point = VERTEX;
}
void fragment() {
	// Both eyes share the diagonal iris atlas. Move the iris beneath the
	// lids rather than sliding the entire globe through the eye socket.
	vec2 center = UV.x > UV.y ? vec2(.718,.302) : vec2(.282,.703);
	vec2 local = UV-center-vec2(focus.x-vergence*sign(point.x),-focus.y)*.205;
	vec3 base = texture(sclera,center+local).rgb;
	float r = length(local);
	float iris = 1.-smoothstep(.105,.122,r);
	float pupil = 1.-smoothstep(.046+.008*alertness,.056+.008*alertness,r);
	float ring = .44+.56*(1.-smoothstep(.081,.116,r));
	float fibers = dot(base,vec3(.30,.57,.13));
	vec3 pigment = mix(hue.rgb*(.25+fibers*1.72)*ring,vec3(.014,.009,.007),pupil);
	vec3 stained = mix(base*vec3(.86,.80,.76),pigment,iris);
	float shade = .37+.57*(1.-smoothstep(.101,.111,point.y));
	ALBEDO = stained*shade;
	float spark = 1.-smoothstep(.007,.020,length(local-vec2(-.031,-.033)));
	float sky = pow(max(dot(normalize(NORMAL),normalize(VIEW+vec3(-.33,.46,.86))),0.),142.);
	EMISSION = ALBEDO*.13 + vec3(.82,.9,1.)*(sky*.31+spark*.68);
	SPECULAR = .36;
	ROUGHNESS = .235;
}
