shader_type spatial;
render_mode diffuse_lambert, vertex_lighting, specular_disabled;

uniform sampler2D fiber_map : repeat_enable, filter_linear_mipmap;
#define BAKED_WARDROBE
uniform sampler2D swatches : repeat_disable, filter_nearest;
uniform int fabric_row = -1;
#include "res://characters/visuals/fit.gdshaderinc"

void fragment() {
	vec3 tint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		tint = mix(tint * 12.92, 1.055 * pow(tint, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), tint));
	}
	vec2 uv = garment_position.xy + garment_position.z * vec2(0.52, 0.75);
	vec3 yarn = texture(fiber_map, uv * 5.7).rgb;
	float texture_weight = dot(yarn - vec3(0.52), vec3(UV.x, UV.y, UV2.x));
	float metal = max(UV2.y, 0.0);
	float fabric = max(UV.x, UV2.x);
	float up = (mat3(MODEL_MATRIX) * garment_normal).y;
	float wear = smoothstep(0.48, 0.9, yarn.r) * smoothstep(0.4, 0.92, up);
	// Larger patches of matted wool survive the small-screen mip levels.
	vec2 nap = texture(fiber_map,uv*1.04).rg;
	vec3 cloth = tint * (1.0 + texture_weight * 0.76 + dot(nap-vec2(.5),vec2(.54,.18))*fabric);
	cloth *= mix(1.0, 0.89 + 0.14 * up + 0.16 * abs(NORMAL.z), fabric);
	ALBEDO = mix(cloth, vec3(0.76, 0.83, 0.90), 0.114 * wear * fabric);
	EMISSION = ALBEDO * (0.123 - 0.07 * metal - 0.062 * step(0.03, -UV2.y));
	ROUGHNESS = 0.89 - UV.y * 0.31 - metal * 0.38;
}
