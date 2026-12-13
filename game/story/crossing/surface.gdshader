shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D boards : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local_pos;
varying vec3 local_n;
void vertex(){
	local_pos = VERTEX;
	local_n = NORMAL;
}
void fragment(){
	vec3 col = COLOR.rgb;
	if (OUTPUT_IS_SRGB){
		col = mix(col*12.92,1.055*pow(max(col,vec3(0.0)),vec3(1.0/2.4))-0.055,step(vec3(0.0031308),col));
	}
	vec3 axis = abs(local_n);
	vec2 grain_uv = axis.y > axis.x && axis.y > axis.z ? local_pos.xz : (axis.x > axis.z ? local_pos.zy : local_pos.xy);
	float grain = dot(texture(boards,grain_uv * vec2(0.79,0.48)).rgb,vec3(0.26,0.57,0.17));
	bool wood = col.r > col.g*1.13 && col.g > col.b*1.07;
	ALBEDO = col * (wood ? 0.66+0.64*grain : 0.94+0.12*grain);
	ROUGHNESS = wood ? 0.85 : 0.67;
	SPECULAR = wood ? 0.20 : 0.36;
}
