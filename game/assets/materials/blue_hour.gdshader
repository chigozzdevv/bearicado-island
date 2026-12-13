shader_type sky;
uniform sampler2D landscape : source_color, filter_linear_mipmap, repeat_enable;

uniform vec4 mist : source_color = vec4(0.40,0.46,0.55,1.0);
uniform float dawn : hint_range(0.,1.) = 0.0;

void sky() {
	vec3 alpine = texture(landscape, SKY_COORDS).rgb;
	float value = dot(alpine, vec3(0.213, 0.715, 0.072));
	float dusk = exp(-8.0 * abs(EYEDIR.y - 0.11));
	float open_sky = smoothstep(0.25, 1.3, value);
	vec3 cold = mix(alpine, vec3(value), 0.32) * vec3(0.18, 0.225, 0.34);
	vec3 afterglow = vec3(0.26, 0.108, 0.073) * dusk * open_sky;
	float east = 0.35 + 0.65 * smoothstep(-0.55,0.9,dot(EYEDIR,normalize(vec3(-0.56,0.11,0.81))));
	vec3 morning = alpine * vec3(0.52,0.48,0.49) + vec3(0.47,0.21,0.10)*dusk*open_sky*east;
	COLOR = mix(cold + afterglow,morning,dawn);
	// Keep the actual foothills visible behind the low, blue valley haze.
	float height = EYEDIR.y + sin(EYEDIR.x*24.0 + EYEDIR.z*4.0)*.011;
	float canopy = smoothstep(-0.012,0.19,height);
	float horizon = smoothstep(-0.008,0.061,height);
	vec3 haze = mist.rgb * (0.81 + 0.12 * east);
	COLOR = mix(haze, COLOR,0.36*horizon+0.64*canopy);
}
