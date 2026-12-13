shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float phase;
varying float crease;
void vertex(){
	float w=UV.x;
	float angle=phase + 10.0*w - 3.0*TIME + UV.y*1.2;
	crease=sin(angle);
	VERTEX.z+=w*(0.095*crease + 0.12*sin(TIME*1.35+phase));
	VERTEX.y-=w*(0.09 + 0.04*cos(angle));
	NORMAL=normalize(vec3(-1.18*w*cos(angle),0.0,1.0));
}
void fragment(){
	vec2 p=abs((UV-vec2(0.49,0.50))*vec2(1.51,1.0));
	float hem=min(UV.y,1.0-UV.y);
	float end=1.0-0.18*(1.0-2.0*abs(UV.y-0.5))-UV.x;
	if(end<0.0) discard;
	float edge=min(hem,end);
	float border=1.0-smoothstep(0.009,0.016,abs(edge-0.047));
	float star=1.0-smoothstep(0.246,0.266,max(p.x,p.y)+min(p.x,p.y)*2.6);
	float diamond=1.0-smoothstep(0.009,0.018,abs(p.x+p.y-0.32));
	vec3 silk=mix(vec3(0.068,0.028,0.22),vec3(0.021,0.22,0.22),UV.y+crease*0.12);
	vec3 embroidery=mix(vec3(0.97,0.63,0.26),vec3(0.29,1.0,0.82),star);
	float stitch=max(border,max(diamond,star));
	ALBEDO=mix(silk,embroidery,stitch)*(0.88+0.12*crease);
	EMISSION=embroidery*stitch*0.68;
	ROUGHNESS=0.76;
	if(!FRONT_FACING) NORMAL=-NORMAL;
}
