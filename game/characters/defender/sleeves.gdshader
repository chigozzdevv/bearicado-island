shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float world_contact = 0.0;
uniform sampler2D fiber_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 seam_local;
varying vec3 surface_direction;

void vertex() {
	seam_local = VERTEX;
	surface_direction = NORMAL;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	POSITION.z = mix(POSITION.z,POSITION.w*0.995,0.985*(1.0-world_contact));
}
void fragment() {
	vec3 project = pow(abs(normalize(surface_direction)),vec3(4.0));
	project /= max(dot(project,vec3(1.0)),0.001);
	vec3 base = COLOR.rgb;
	if (OUTPUT_IS_SRGB) base = mix(base*12.92,1.055*pow(base,vec3(1.0/2.4))-0.055,step(vec3(0.0031308),base));
	float leather = UV.y;
	float knit = UV2.x;
	float metal = UV2.y;
	vec3 warp = seam_local*6.0;
	vec3 yarn = texture(fiber_map,warp.zy).rgb*project.x + texture(fiber_map,warp.xz).rgb*project.y + texture(fiber_map,warp.xy).rgb*project.z;
	vec3 wide = seam_local * 0.95;
	vec3 wear = texture(fiber_map,wide.zy).rgb*project.x + texture(fiber_map,wide.xz).rgb*project.y + texture(fiber_map,wide.xy).rgb*project.z;
	float thread = dot(yarn-vec3(0.5),vec3(UV.x*0.52,leather*0.74,knit*0.68));
	float variation = (wear.g-0.5) * (0.25+leather*0.3);
	float angle = atan(seam_local.z,0.000001-seam_local.x);
	float along = seam_local.y;
	float cuff = leather * smoothstep(0.048,0.052,along) * (1.0-smoothstep(0.086,0.090,along));
	float rolled = min(abs(along - 0.056), abs(along - 0.080));
	float loop = (1.0-smoothstep(0.0005,0.0016,rolled)) * smoothstep(-0.6,0.28,sin(angle*73.0));
	float imprint = 1.0-smoothstep(0.0009,0.003,rolled);
	float light_edge = 1.0 - smoothstep(0.0008,0.002,abs(rolled-0.0035));
	base *= 1.0-cuff*imprint*0.48+cuff*light_edge*0.19;
	base = mix(base,vec3(0.82,0.66,0.45),0.62*cuff*loop);
	// Alternating rows of rib knit between glove and storm cuff.
	float rib = cos(angle*53.0 + 0.45 * sin(along * 690.0));
	float under = 1.0 - smoothstep(0.0,0.008,abs(along-0.042));
	base *= 1.0+knit*(0.18*rib-0.08-0.44*under);
	base *= 1.0-knit*0.41*(1.0-smoothstep(0.0016,0.0024,abs(along-0.023)));
	// Parka piping, arm seam and double row of thread sewn to the coat.
	float jacket = UV.x;
	float x = (angle - 0.28)*0.078 + sin(along*35.0)*0.003;
	float d = abs(x);
	float row = 1.0-smoothstep(0.0004,0.0015,abs(d-0.006));
	float stitch = smoothstep(-0.35,0.3,sin(990.0*along)) * row;
	float groove = 1.0-smoothstep(0.0008,0.004,d);
	float jacket_edge = 1.0-smoothstep(0.001,0.0026,abs(d-0.003));
	base *= 1.0+jacket*(0.22*jacket_edge-0.51*groove-0.18*row);
	base = mix(base,vec3(0.73,0.72,0.59),jacket*stitch*0.55);
	float tape = 1.0-smoothstep(0.005,0.0065,abs(along-0.145+0.005*sin(2.0*angle)));
	float line = 1.0-smoothstep(0.0015,0.0023,abs(along-0.157+0.005*sin(2.0*angle)));
	base = mix(base,vec3(0.72,0.52,0.265),jacket*(tape+line)*0.86);
	float rim = 1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	ALBEDO = base * (0.95+thread+variation);
	EMISSION = ALBEDO*(0.12 + rim*rim*(0.06+knit*0.13));
	ROUGHNESS = 0.90 - leather*(0.28+wear.g*0.12) - metal*0.54;
	METALLIC = metal*0.43;
	SPECULAR = 0.21+leather*0.20+metal*0.22;
}
