shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform bool view_model = false;
uniform float flare : hint_range(0.0, 1.0) = 0.0;
uniform float ready_glow : hint_range(0.0, 1.0) = 0.0;
varying vec3 casting;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 floor_p = floor(p);
	vec3 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(floor_p), hash(floor_p + vec3(1,0,0)), f.x),
		mix(hash(floor_p + vec3(0,1,0)), hash(floor_p + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(floor_p + vec3(0,0,1)), hash(floor_p + vec3(1,0,1)), f.x),
		mix(hash(floor_p + vec3(0,1,1)), hash(floor_p + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	casting = VERTEX;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (view_model) {
		POSITION.z = mix(POSITION.z, POSITION.w * 0.995, 0.985);
	}
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		tint = mix(tint * 12.92, 1.055 * pow(tint, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), tint));
	}
	float patches = grain(casting * 90.0);
	float finish = UV2.x;
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = tint * (0.80 + patches * 0.32);
	ROUGHNESS = 0.40 + 0.21 * patches;
	METALLIC = 0.38;
	SPECULAR = 0.53;
	EMISSION = ALBEDO * (view_model ? 0.21 : 0.07);
	if (finish > 2.5) {
		float lip = pow(rim, 2.3);
		float ring = 0.64 + 0.36 * cos(casting.y * 710.0 + 0.8);
		float hotspot = 1.0 - smoothstep(0.012, 0.09, abs(casting.y + 0.009));
		ALBEDO = mix(vec3(0.24, 0.072, 0.021), vec3(0.93, 0.47, 0.12), ring * hotspot) + lip * 0.14;
		ROUGHNESS = 0.17;
		METALLIC = 0.06;
		EMISSION = vec3(1.0, 0.32, 0.036) * (0.12 + ready_glow * 0.30) * (ring + 0.2);
		EMISSION += vec3(1.0, 0.67, 0.24) * flare * (1.10 + ring * 2.70);
	} else if (finish > 1.5) {
		float pore = grain(casting * 630.0);
		ALBEDO *= 0.80 + pore * 0.33;
		ROUGHNESS = 0.68 + pore * 0.17;
		METALLIC = 0.0;
	} else if (finish > 0.5) {
		float aged = smoothstep(0.52, 0.84, patches);
		ALBEDO = mix(ALBEDO, vec3(0.184, 0.242, 0.182), aged * 0.44);
		ROUGHNESS = 0.30 + patches * 0.30;
		METALLIC = 0.66;
		EMISSION += tint * rim * 0.074;
	} else {
		// Blued casing shows fine bare-metal scuffs near the stamped edges.
		float grain_line = grain(vec3(casting.x * 320.0, casting.y * 1650.0, casting.z * 280.0));
		float scuff = smoothstep(0.68, 0.90, grain_line) * smoothstep(0.54, 0.82, patches);
		ALBEDO = mix(ALBEDO, vec3(0.40, 0.36, 0.28), scuff * 0.72);
		ROUGHNESS += scuff * 0.25;
	}
}
