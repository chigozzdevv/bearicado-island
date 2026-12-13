shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D underfur : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool flowing_uv = true;
uniform bool bare_skin = false;
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec2 field = UV;
	if (!flowing_uv) {
		vec3 n = normalize(local_normal);
		field = vec2(abs(n.x) > abs(n.z) ? local_point.z : local_point.x, -local_point.y + 0.26 * local_point.z) * 1.85;
	}
	vec3 wool = texture(underfur, field).rgb;
	vec3 color = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		color = mix(color * 12.92, 1.055 * pow(color, vec3(1.0/2.4)) - 0.055, step(vec3(0.0031308), color));
	}
	float strand = bare_skin ? 0.52 : wool.r * 0.80 + wool.g * 0.20;
	ALBEDO = color * (0.58 + 0.89 * strand) + vec3(0.075, 0.073, 0.068) * smoothstep(0.52, 0.86, strand);
	ROUGHNESS = bare_skin ? 0.57 : 0.82 - 0.16 * strand;
	SPECULAR = 0.25;
	RIM = 0.12;
	RIM_TINT = 0.68;
	EMISSION = ALBEDO * 0.052;
}
