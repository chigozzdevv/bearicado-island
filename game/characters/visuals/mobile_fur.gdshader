shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform float rime : hint_range(0.0,1.0) = 0.2;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D base : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_coat : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D strands : filter_linear_mipmap, repeat_enable;

#include "res://characters/visuals/nap.gdshaderinc"
varying float light_catch;

void vertex() {
	coat_position = VERTEX;
	light_catch = smoothstep(-0.2,0.87,(mat3(MODEL_MATRIX)*NORMAL).y);
}

void fragment() {
	vec3 hide = texture(base, UV).rgb;
	vec3 fibers = texture(strands, UV2 * vec2(0.77,0.53)).rgb;
	float depth = COLOR.r;
	vec2 warp = vec2(0.34,0.12) * (fibers.b - 0.5);
	vec3 curls = texture(strands,UV2.yx*vec2(0.67,1.04)+warp).rgb;
	float nap = dot(fibers, vec3(0.79,0.46,0.018)) - 0.467;
	nap = 0.84*nap+0.28*(curls.r-0.35);
	float edge = 1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0);
	float frost = light_catch * rime * smoothstep(0.08,0.33,nap);
	vec3 mantle = hide * vec3(0.97,0.85,0.76) * (0.89 + nap * 1.25 + 0.15*light_catch);
	mantle += (0.023 + nap*0.082) * edge * edge;
	mantle = mix(mantle, vec3(0.67,0.73,0.81),frost*0.41);
	vec3 fur = mix(hide, mantle, depth) * tint;
	vec3 n = texture(normal_coat,UV).rgb;
	n.xy += (fibers.rg - vec2(0.35,0.40)) * vec2(0.48,0.29) * depth;
	ALBEDO = mix(COLOR.rgb,fur,COLOR.a);
	NORMAL_MAP = mix(vec3(0.5,0.5,1.0),n,COLOR.a);
	NORMAL_MAP_DEPTH = 0.83;
	float wet = clumping(nap) * COLOR.a;
	ALBEDO = brow(ALBEDO,COLOR,nap);
	ALBEDO = sheen(damp(ALBEDO,wet),NORMAL,VIEW,leather(COLOR),nap);
	ROUGHNESS = .88 - wet*.46;
}
