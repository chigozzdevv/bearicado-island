shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float flow_time = 0.0;
varying vec2 river;
void vertex(){river=VERTEX.xz;}
float noise_at(vec2 p){
	vec2 f=fract(p); f=f*f*(3.0-2.0*f); vec2 i=floor(p);
	vec4 h=fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1,0),vec2(127.1,311.7)),dot(i+vec2(0,1),vec2(127.1,311.7)),dot(i+vec2(1),vec2(127.1,311.7))))*43758.5453);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
void fragment(){
	vec2 p=river-vec2(17.72,-17.7);
	float bends=noise_at(p*vec2(0.78,0.44)+vec2(0,-flow_time*0.15));
	float shear=noise_at(p*vec2(4.8,0.69)+vec2(4.6*bends,-flow_time*0.67));
	float ribs=sin(21.0*p.x+4.8*p.y-2.55*flow_time+12.0*bends);
	float glints=smoothstep(0.915,0.998,shear*0.70+0.30*ribs);
	float foam=smoothstep(0.73,0.84,shear)*smoothstep(0.13,0.92,bends);
	ALBEDO=mix(vec3(0.035,0.15,0.19),vec3(0.18,0.37,0.42),bends*0.68+shear*0.24)+vec3(0.39,0.46,0.48)*(foam*0.61+glints);
	ROUGHNESS=0.24+foam*0.30;
	SPECULAR=0.62;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(0.093*ribs,0.0,0.059*cos(6.4*p.y-flow_time*1.8+shear*4.5)));
}
