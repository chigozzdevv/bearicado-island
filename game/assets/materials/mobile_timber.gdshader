shader_type spatial;
render_mode diffuse_lambert, specular_disabled, vertex_lighting;

uniform vec4 base_color : source_color;
uniform bool assembled = false;
uniform float heat = 0.0;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D masonry : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D weave : repeat_enable, filter_linear_mipmap;
uniform sampler2D slate : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rime : repeat_enable, filter_linear_mipmap;
uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;

varying flat float finish;
varying vec3 stain;
varying float shelter;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	finish = assembled ? UV2.x : 1.0;
	stain = assembled ? COLOR.rgb : base_color.rgb;
	float up = assembled ? UV2.y : normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	shelter = (0.62 + 0.38*smoothstep(-0.15,0.57,world.y)) * (0.89 + 0.11*up);
	if (finish > 5.5 && finish < 6.5 && COLOR.a < .75) {
		float beat = sin(8.4*TIME+UV.y);
		VERTEX.y += UV.x*.086*beat;
		stain *= 1.0+.043*beat;
	} else if (finish < 1.5) {
		UV = UV * vec2(0.84,0.59) + MODEL_MATRIX[3].xz * vec2(0.216,0.317);
	} else if (finish < 2.5) {
		vec3 n = abs(normalize(mat3(MODEL_MATRIX)*NORMAL));
		UV = (n.y > 0.65 ? world.xz : (n.z > n.x ? world.xy : world.zy)) * 0.62;
	} else if (finish < 3.5) {
		UV *= 0.48;
	} else if (finish < 4.5) {
		UV = world.xz * 0.61;
	} else if (finish>8.5) {
		UV = (VERTEX.xy+VERTEX.z*vec2(.43,.64))*.88;
	} else if (finish>7.5) {
		UV = VERTEX.xz;
	} else if (finish>6.5) {
		UV = (VERTEX.xy+VERTEX.z*vec2(.19,.81))*5.7;
	} else {
		UV = UV * vec2(.236,.14);
	}
}

void fragment() {
	vec3 color = stain;
	if (finish > 0.5 && finish < 1.5) {
		vec3 wood = texture(grain,UV).rgb;
		float wear = dot(wood,vec3(0.299,0.587,0.114));
		color = mix(stain * (0.24 + wear*1.35),wood,0.10 + smoothstep(0.51,0.81,wear)*0.28);
	} else if (finish > 1.5 && finish < 2.5) {
		color *= texture(masonry,UV).rgb;
	} else if (finish > 2.5 && finish < 3.5) {
		color *= texture(slate,UV).rgb;
	} else if (finish > 3.5 && finish < 5.5) {
		float frost = texture(snow_scan,UV).r;
		color *= 0.72 + 0.44*frost;
		if (finish > 4.5) {
			vec3 glaze = texture(rime,UV).rgb;
			float sheet = smoothstep(.22,.78,.62*glaze.g+.38*frost);
			float edge = smoothstep(.026,.62,glaze.r);
			color *= .37+.81*sheet+.67*edge+.23*glaze.b;
			EMISSION = stain*vec3(.072,.111,.156)*(.21+.68*sheet+.61*edge);
		}
	} else if (finish>8.5) {
		float scale = texture(slate,UV).r;
		float wear = texture(rime,UV*.62).r;
		color = mix(color,vec3(.39,.212,.118),.52*smoothstep(.43,.68,wear));
		color *= .46+1.23*scale;
	} else if (finish>7.5) {
		float scale = texture(slate,UV*2.7).r;
		float oxide = texture(rime,UV*vec2(.673,1.3)+vec2(.176,.03)).g;
		float edge = min(.713-abs(UV.x),.212-abs(UV.y));
		float crust = smoothstep(.002,.119,edge+.074*(scale-.39));
		float hot = heat*(.18+.54*crust+.21*oxide+.26*scale);
		vec3 ember = mix(vec3(.81,.133,.035),vec3(1.06,.617,.204),smoothstep(.41,1.,hot));
		color = mix(stain*(.57+scale),vec3(.20,.059,.02),heat);
		EMISSION = ember*hot;
	} else if (finish>6.5) {
		vec3 yarn = texture(weave,UV).rgb;
		color *= .57+.86*yarn.r+.19*(yarn.g-.5);
	} else if (finish > 5.5) {
		EMISSION = stain*1.56;
	}
	ALBEDO = color * shelter;
	ROUGHNESS = 0.85;
}
