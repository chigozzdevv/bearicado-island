shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D granite : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D powder : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 site;
varying vec3 slope;
void vertex() {
	site=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	slope=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float noise_at(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	vec4 d=vec4(dot(i,vec2(57.3,93.1)),dot(i+vec2(1,0),vec2(57.3,93.1)),dot(i+vec2(0,1),vec2(57.3,93.1)),dot(i+vec2(1,1),vec2(57.3,93.1)));
	vec4 n=fract(sin(d)*43758.545);
	return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}
void fragment() {
	vec3 w=pow(abs(slope),vec3(3.0));
	w/=max(.001,w.x+w.y+w.z);
	vec3 tex=texture(granite,site.zy*.39).rgb*w.x+texture(granite,site.xz*.39).rgb*w.y+texture(granite,site.xy*.39).rgb*w.z;
	float coarse=noise_at(site.xz*.67+site.y*.31);
	float fleck=noise_at(site.xz*2.7+site.y*.76);
	float discolor=.50*coarse+.25*fleck+.25*dot(tex,vec3(.28,.49,.23));
	float water=site.y+2.06;
	float damp=1.-smoothstep(.04,.70,water+coarse*.30);
	float vein=1.-smoothstep(.035,.17,abs(sin(site.y*6.8+site.x*.36+site.z*.15+coarse*3.3)));
	vec3 stone=mix(vec3(.14,.16,.17),vec3(.43,.42,.40),discolor*.87);
	stone*=mix(.72,1.43,dot(tex,vec3(.26,.42,.32)));
	stone=mix(stone,vec3(.42,.41,.37),vein*fleck*.37);
	stone*=1.-damp*.29;
	float drift=smoothstep(.62,.82,slope.y+.26*(coarse-.5)+.12*(fleck-.5));
	drift*=smoothstep(.14,.85,water+coarse*.39);
	vec3 dust=texture(powder,site.xz*.37).rgb;
	vec3 snow=mix(vec3(.66,.72,.76),vec3(.91,.93,.94),dust*.68+fleck*.23);
	ALBEDO=mix(stone,snow,drift);
	ROUGHNESS=mix(.72,.94,drift)-.19*damp;
	SPECULAR=.23+.16*damp;
}
