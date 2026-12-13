shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform bool thaw = false;
uniform bool seeker = false;
uniform bool view_model = false;
uniform float surge : hint_range(0, 1);
uniform float strike : hint_range(0, 1);
uniform float finish : hint_range(0, 2);
varying vec3 point;

float hash(vec3 p) {
	p = fract(p*vec3(0.1031,0.11369,0.13787));
	p += dot(p,p.yxz+19.19);
	return fract((p.x+p.y)*p.z);
}
float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	return mix(mix(mix(hash(cell), hash(cell+vec3(1,0,0)),f.x),
		mix(hash(cell+vec3(0,1,0)),hash(cell+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(cell+vec3(0,0,1)),hash(cell+vec3(1,0,1)),f.x),
		mix(hash(cell+vec3(0,1,1)),hash(cell+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() {
	point=VERTEX;
	POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.0);
	if (view_model) POSITION.z=mix(POSITION.z,POSITION.w*0.995,0.985);
}
void fragment() {
	vec3 tint=COLOR.rgb;
	if (OUTPUT_IS_SRGB) tint=mix(tint*12.92,1.055*pow(tint,vec3(1.0/2.4))-0.055,step(vec3(0.0031308),tint));
	float broad=grain(point*34.0);
	float brushed=grain(point*vec3(580.0,68.0,410.0));
	float worn=grain(point*180.0);
	float item=UV.x;
	vec3 glacier=finish>1.5 ? vec3(1.0,0.40,0.11) : (finish>0.5 ? vec3(0.23,0.66,1.0) : vec3(0.24,0.92,0.76));
	if (seeker) glacier = mix(vec3(0.58,0.24,1.0),vec3(0.19,1.0,0.76),0.5+0.5*sin(point.y*12.0-TIME*1.9));
	float tide = thaw ? 0.74 + 0.26 * sin(15.0 * point.y - TIME * 3.5) : 0.0;
	float rim=1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	if (item < 0.5) {
		// Alternating facets and the brushed spine keep the steel legible against snow.
		vec3 coat=finish>1.5 ? vec3(1.08,0.86,0.74) : (finish>0.5 ? vec3(0.81,0.98,1.12) : vec3(1.0));
		ALBEDO=tint*coat*(0.79+0.21*brushed+0.11*broad);
		ROUGHNESS=0.24+brushed*0.20;
		METALLIC=0.67;
		SPECULAR=0.66;
		EMISSION=ALBEDO*(0.16+0.12*rim)+glacier*(0.10*surge+0.04*strike)*UV.y;
		float seam=1.0-smoothstep(0.001,0.003,abs(point.x));
		EMISSION += glacier*(0.12*tide+seam*(1.25*tide+(seeker?0.42:0.0)))*smoothstep(0.1,0.2,point.y);
	} else if (item < 1.5) {
		ALBEDO=tint*(0.70+0.33*worn+0.12*broad);
		ROUGHNESS=0.34+0.14*worn;
		METALLIC=0.55;
		if (seeker) ALBEDO = mix(ALBEDO,vec3(0.96,0.64,0.20),0.58);
		EMISSION=ALBEDO*(0.13+0.10*rim);
	} else if (item < 2.5) {
		ALBEDO=tint*(0.75+0.28*worn+0.1*broad);
		ROUGHNESS=0.66;
		METALLIC=0.04;
		EMISSION=ALBEDO*0.15;
	} else {
		float aurora=0.5+0.5*sin(point.y*13.0-TIME*8.0);
		ALBEDO=mix(tint,glacier,0.16+0.79*surge);
		METALLIC=0.20;
		ROUGHNESS=0.24;
		EMISSION=glacier*(0.07+1.5*tide+(seeker?0.54:0.0)+surge*(1.0+aurora*0.55)+strike*0.32);
	}
}
