shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool glove = false;
uniform float world_contact = 0.0;
uniform sampler2D fiber_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 seam_local;
varying vec3 surface_direction;

void vertex() {
	// The hand uses the unposed position stored in UVs so the leather moves with the fingers.
	seam_local = glove ? vec3(UV.x,UV2.x,UV.y) : VERTEX;
	surface_direction = NORMAL;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	POSITION.z = mix(POSITION.z,POSITION.w*0.995,0.985*(1.0-world_contact));
}
void fragment() {
	if (glove) {
		vec2 pattern = seam_local.xz;
		float across = pattern.x;
		float along = -pattern.y;
		vec3 grain = texture(fiber_map, pattern * 6.8 + seam_local.y * vec2(1.1, 3.0)).rgb;
		float mottle = texture(fiber_map, pattern * 1.9).g;
		float dorsal = smoothstep(-0.007, 0.009, seam_local.y);
		// Charcoal hide, padded reinforcement on the palm, and rolled welting
		// on the fingertip caps. The thumb follows its own diagonal pattern.
		float thumb = smoothstep(0.045, 0.064, across);
		float lengthwise = mix(along, 0.6 * along + 0.8 * across, thumb);
		float tip = 0.163 - 0.30 * max(-across,0.0) - 0.36 * abs(across - 0.006);
		tip += 0.007 * smoothstep(-0.036,-0.022,across);
		tip = mix(tip, 0.094, thumb);
		float cap = smoothstep(tip-0.001,tip+0.001,lengthwise);
		float piping = 1.0 - smoothstep(0.0008,0.0021,abs(lengthwise-tip));
		float binding = 1.0 - smoothstep(0.0015,0.003,abs(lengthwise-tip-0.007));
		float upper = smoothstep(0.091,0.101,lengthwise);
		vec3 hide_tint = mix(vec3(0.133,0.151,0.158),vec3(0.25,0.283,0.280),dorsal);
		hide_tint = mix(hide_tint,vec3(0.205,0.220,0.222),0.42 * upper);
		hide_tint = mix(hide_tint,vec3(0.090,0.102,0.115),0.89*cap);
		float grain_height = (grain.g-0.5)*0.65 + (mottle-0.5)*0.54;
		hide_tint *= 1.0+grain_height;
		float wave = sin(lengthwise*455.0+sin(across*183.0)*0.79+mottle*2.0);
		float flex = pow(max(0.0,wave),4.0) * upper;
		hide_tint *= 1.0-0.34*flex;
		float dash = smoothstep(-0.58,-0.18,sin(1100.0*(across-0.20*lengthwise)));
		hide_tint = mix(hide_tint,vec3(0.050,0.062,0.062),piping*0.92);
		hide_tint = mix(hide_tint,vec3(0.38,0.36,0.32),0.28*binding*dash);
		// Raised seams fan out from the wrist toward the knuckles.
		float marks = 0.0;
		float seam = 0.0;
		float t = clamp((along - 0.032) / 0.065,0.0,1.0);
		for(int i=-1;i<=1;i++){
			float x = float(i) * (0.008+0.010*t) - 0.005*(1.0-t);
			float dx = abs(across-x);
			float span = smoothstep(0.025,0.034,along)*(1.0-smoothstep(0.085,0.099-float(abs(i))*0.003,along));
			seam += (1.0-smoothstep(0.0008,0.0027,dx))*span;
			marks += (1.0-smoothstep(0.00045,0.0012,abs(dx-0.0021))) * span *
				smoothstep(-0.25,0.55,sin(along*1075.0 + float(i)*2.6));
		}
		float welt = abs(along-(0.024-across*0.16));
		float band = 1.0-smoothstep(0.001,0.0024,welt);
		hide_tint *= 1.0 - dorsal*(seam*0.46+band*0.27);
		hide_tint = mix(hide_tint,vec3(0.36,0.36,0.31),0.28*band*dash);
		hide_tint = mix(hide_tint,vec3(0.64,0.62,0.54),clamp(marks*dorsal*0.65,0.,1.));
		float edge = 1.0-clamp(dot(NORMAL,VIEW),0.,1.);
		ALBEDO = OUTPUT_IS_SRGB ? hide_tint : pow(hide_tint,vec3(2.2));
		EMISSION = ALBEDO*(0.13+edge*edge*0.25);
		ROUGHNESS = clamp(0.67-grain.g*0.14+marks*0.10+flex*0.15,0.37,0.89);
		SPECULAR = 0.43;
	} else {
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
}
