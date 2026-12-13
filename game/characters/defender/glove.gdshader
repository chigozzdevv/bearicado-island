shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// UV carries the unposed hand in metres, keeping the cut hide and sewn
// details attached to the same pattern as the fingers close around the lens.
uniform float world_contact = 0.0;
uniform sampler2D fiber_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 hide;

void vertex() {
	hide = vec3(UV.x, UV2.x, UV.y);
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = mix(POSITION.z, POSITION.w * 0.995, 0.985*(1.0-world_contact));
}

void fragment() {
	vec2 pattern = hide.xz;
	float across = pattern.x;
	float along = -pattern.y;
	vec3 grain = texture(fiber_map, pattern * 6.8 + hide.y * vec2(1.1, 3.0)).rgb;
	float mottle = texture(fiber_map, pattern * 1.9).g;
	float dorsal = smoothstep(-0.007, 0.009, hide.y);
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
}
