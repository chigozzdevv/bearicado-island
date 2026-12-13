shader_type canvas_item;
render_mode unshaded;
uniform float veil = 0.0;
uniform float edge = 0.68;
void fragment(){
	vec2 p = UV;
	float left = 1.0-smoothstep(0.03,edge,p.x);
	float rim = smoothstep(0.32,0.77,length((p-0.5)*vec2(1.0,0.95)));
	float foot = smoothstep(0.74,1.04,p.y);
	float alpha = 0.86*left + rim*0.22 + foot*0.21 + veil;
	COLOR = vec4(vec3(0.012,0.041,0.06),clamp(alpha,0.0,0.97));
}
