shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool view_model = false;
varying vec3 casting;
void vertex() {
	casting = VERTEX;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	if (view_model) POSITION.z = mix(POSITION.z, POSITION.w * 0.995, 0.985);
}
void fragment() {
	vec3 base = COLOR.rgb;
	if(OUTPUT_IS_SRGB) base = mix(base*12.92,1.055*pow(base,vec3(1.0/2.4))-0.055,step(vec3(0.0031308),base));
	float glass = UV.x;
	float sheen = pow(1.0-max(0.0,dot(normalize(NORMAL),normalize(VIEW))),2.);
	float patina = sin(casting.y*1060.)*sin(casting.x*871.)*0.029;
	ALBEDO = base*(1.+patina)*(1.-glass*(0.50-sheen*0.42));
	ROUGHNESS = mix(0.37+patina,0.17,glass);
	METALLIC = mix(0.67,0.21,glass);
	SPECULAR = 0.72;
	EMISSION = base * (0.05 + glass*(0.12+sheen*0.21));
}
