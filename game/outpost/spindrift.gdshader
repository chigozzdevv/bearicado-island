shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D powder : repeat_enable, filter_linear_mipmap;
uniform float density = 0.0;
varying vec3 gust;
void vertex() {
	vec2 wind = vec2(0.968,-0.25);
	float age = TIME*(0.41+0.31*INSTANCE_CUSTOM.y);
	vec2 center = MODEL_MATRIX[3].xz;
	vec2 relative = mod(center - CAMERA_POSITION_WORLD.xz*2.0 + age*wind*4.3 + vec2(17.0),vec2(34.0)) - 17.0;
	vec2 world = relative + CAMERA_POSITION_WORLD.xz;
	float strength = 0.5+0.5*sin(age*2.4+INSTANCE_CUSTOM.w*15.0);
	float height = 0.28 + strength*0.25 + INSTANCE_CUSTOM.z*0.29;
	vec3 at = vec3(world.x,0.06,world.y);
	// A slight twist around the wind axis keeps the thin plumes
	// visible when looking down the river.
	at.xz += wind*VERTEX.x*(3.8+INSTANCE_CUSTOM.x*3.2);
	at.xz += vec2(0.25,0.968)*VERTEX.y*0.53;
	at.y += (VERTEX.y+0.44)*height;
	float d = length(relative);
	gust = vec3(age,INSTANCE_CUSTOM.z,strength*smoothstep(2.0,4.8,d)*(1.0-smoothstep(12.0,16.5,d)));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at,1.0);
}
void fragment() {
	vec2 uv = UV*vec2(0.48,0.082)+vec2(-gust.x*0.14,gust.y);
	float noise = texture(powder,uv).r;
	float curl = texture(powder,uv*1.9+vec2(gust.x*0.045,0.021*gust.x)).g;
	float mist = smoothstep(0.31,0.73,noise*0.59+curl*0.41);
	vec2 p = UV*2.0-1.0;
	p.y += 0.38*(noise-0.55);
	ALBEDO = vec3(0.68,0.78,0.9);
	ALPHA = (1.0-smoothstep(0.09,1.0,dot(p,p)))*gust.z*mist*density*0.29;
}
