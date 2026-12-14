shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 reference : source_color = vec4(1.);
uniform bool individual = false;
uniform float tension : hint_range(0.0, 1.0) = 0.0;
uniform float notice : hint_range(0.0, 1.0) = 0.0;
uniform float alarm : hint_range(0.0, 1.0) = 0.0;
uniform float air : hint_range(0.0, 1.0) = 0.0;
uniform float reflection = 0.16;
uniform vec4 undertone : source_color = vec4(1.);
uniform vec4 weathering = vec4(.2,.5,0.,.3);
varying vec3 point;
varying vec3 lateral;
varying vec3 vertical;

void vertex() {
	point = VERTEX;
	lateral = MODELVIEW_NORMAL_MATRIX[0];
	vertical = MODELVIEW_NORMAL_MATRIX[1];
	vec3 face = vec3(abs(VERTEX.x), VERTEX.y, -VERTEX.z);
	float front = smoothstep(0.045,0.086,face.z);
	vec2 cheek = (face.xy-vec2(0.036,0.076))/vec2(0.029,0.018);
	vec2 brow = (face.xy-vec2(0.021,0.12))/vec2(0.026,0.014);
	vec2 lip = (face.xy-vec2(0.020,0.031))/vec2(0.014,0.014);
	float lifted = (tension*.0024 + notice*.0021 - alarm*.0017)*exp(-dot(cheek,cheek));
	float arch = (notice*.0019 - tension*.0024 + alarm*.0043)*exp(-dot(brow,brow));
	float corner = (notice*(.0028+VERTEX.x*.031)-tension*.0022-alarm*.0012)*exp(-dot(lip,lip));
	// Articulated lip loops and the chin share a hinge baked on each rig.
	float jaw = individual ? UV2.x : (1.-smoothstep(.024,.041,face.y))*front;
	float part = jaw*(air*.0082 - .00094);
	VERTEX.y += front*(lifted+arch+corner) - part;
	VERTEX.z += part*.29 - front * lifted*.76;
	VERTEX.x += sign(VERTEX.x)*front*corner*.64;
}

void fragment() {
	vec3 color = texture(skin,UV).rgb;
	vec2 profile = vec2(abs(point.x),point.y);
	float front = smoothstep(.034,.072,-point.z);
	vec2 eye = (profile-vec2(.032,.102))/vec2(.022,.011);
	vec2 lip = (profile-vec2(.0,.035))/vec2(.025,.010);
	float lips = exp(-dot(lip,lip))*front;
	float shade = 1.-.39*smoothstep(.114,.157,point.y)-.15*exp(-dot(eye,eye));
	shade *= .53+.47*smoothstep(-.024,.037,point.y);
	float gloss = smoothstep(.088,.115,-point.z);
	float roughness = .68;
	if (individual) {
		// The patch stays in bind space through facial motion. Preserve the
		// eyelid, nostril and lip contours on the original MakeHuman UVs.
		vec2 patch_uv = vec2(point.x+.09,.159-point.y)/.18;
		vec3 tone = texture(pigment,patch_uv).rgb;
		vec3 map = texture(relief,patch_uv).rgb;
		vec3 contour = color / max(vec3(.01),reference.rgb);
		vec3 layered = tone * mix(vec3(1.),clamp(contour,vec3(.025),vec3(2.2)),.74+.21*lips);
		layered *= mix(vec3(1.),undertone.rgb,.42) * .88;
		color = mix(color,layered,.93*front);
		vec2 slope = (map.rg-.5)*front;
		NORMAL = normalize(NORMAL + .31*(normalize(lateral)*slope.x+normalize(vertical)*slope.y));
		roughness = mix(roughness,map.b,front);
		float crease = 1.-UV2.y;
		// Red light scatters furthest through folded skin.
		color *= 1.-vec3(.69,.86,.96)*crease;
		roughness += .15*crease;
	}
	color *= 1.+lips*vec3(.065,-.14,-.077);
	color *= 1.+weathering.y*tension*front*vec3(.047,-.028,-.019);
	ALBEDO = color*shade;
	ROUGHNESS = clamp(roughness - .027*gloss - .085*lips,.43,.84);
	SPECULAR = .176+.034*gloss+.067*lips;
	RIM = .04*front;
	RIM_TINT = .79;
	EMISSION = ALBEDO * reflection * vec3(.89,.955,1.);
}
