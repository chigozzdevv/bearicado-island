shader_type spatial;
render_mode cull_back, diffuse_lambert, vertex_lighting;

uniform sampler2D snow_scan : source_color, repeat_enable, filter_linear_mipmap;
uniform bool brine = false;
uniform float heat = 0.0;
uniform float flow : hint_range(0.0, 1.0) = 0.0;
varying vec2 river;
varying vec2 local;

void vertex() {
	river = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	local = river - MODEL_MATRIX[3].xz;
}

void fragment() {
	float rime = texture(snow_scan,river * vec2(0.73,0.41)).r;
	float drifts = texture(snow_scan,river * 0.11 + vec2(0.21,0.38)).r;
	float bank = smoothstep(1.6,3.61,abs(river.x - 17.8));
	float frost = smoothstep(0.32,0.82,rime*0.47 + drifts*0.51 + bank*0.23);
	float seam = 1.0-smoothstep(0.008,0.026,abs(fract(river.y*0.33 + river.x*0.084 + 0.07*drifts)-0.5));
	ALBEDO = mix(mix(vec3(0.11,0.18,0.205),vec3(0.30,0.39,0.42),drifts),vec3(0.60,0.66,0.68),frost*0.96 + seam*(1.0-frost)*0.18);
	ROUGHNESS = mix(0.29,0.81,frost);
	SPECULAR = 0.30;
	if (brine) {
		float moving = texture(snow_scan, river * vec2(0.4,0.65) - vec2(.02,.22)*TIME).r;
		float wave = length(local + vec2(0.,1.66));
		float fringe = max(abs(local.x)*.93,abs(local.y)*.442);
		float edge = smoothstep(.56,1.,fringe + .28*(rime-.5));
		float rings = .5+.5*cos(wave*22. - TIME*7. + moving*2.7);
		float spray = rings*(1.0-smoothstep(.04,1.18,wave));
		float wet = smoothstep(.02,.66,flow-(edge+rime*.28)*.39);
		vec3 spring = mix(vec3(.016,.14,.157),vec3(.045,.46,.39),moving) + vec3(.32,.43,.42)*spray;
		float hot = heat * (1.-.86*edge) * (.58+.33*rings+.21*moving);
		spring = mix(spring,vec3(.73,.88,.69),hot);
		wet = max(wet,hot);
		ALBEDO = mix(ALBEDO, spring, wet);
		EMISSION = spring * wet * (.22+.23*spray);
		ROUGHNESS = mix(ROUGHNESS, .12, wet);
	}
}
