shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float rime : hint_range(0.0,1.0) = 0.2;
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_coat : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : filter_linear_mipmap, repeat_disable;
uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;

#include "res://characters/visuals/nap.gdshaderinc"

void vertex() {
	coat_position = VERTEX;
}

void fragment() {
	vec3 source = texture(base,UV).rgb;
	vec3 nap = texture(strands,UV2*vec2(0.77,0.53)).rgb;
	// The long underfur follows UV2. A second, narrower curl layer keeps
	// highlights broken up over the shoulder as the animal turns.
	vec3 curl = texture(strands,UV2*vec2(3.15,1.96) + 0.38).rgb;
	vec3 property = texture(orm,UV).rgb;
	float grain = (nap.r*0.58 + nap.g*0.22 + curl.r*0.20) - 0.36;
	float detail = COLOR.r;
	ALBEDO = source * tint * mix(vec3(1.0), vec3(0.96,0.87,0.76) * (0.99 + grain*1.85),detail) * mix(0.70, 1.0, property.r);
	NORMAL_MAP = texture(normal_coat,UV).rgb;
	NORMAL_MAP.xy += (curl.rg - vec2(0.45)) * vec2(0.23,0.12) * detail;
	NORMAL_MAP_DEPTH = 0.94;
	ROUGHNESS = mix(clamp(property.g,0.24,1.0),0.91,detail*0.80);
	SPECULAR = mix(0.39,0.19,detail);
	float edge = 1.0 - clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	float tuft = smoothstep(0.34,0.8,0.67*nap.r+0.33*curl.g);
	float up = smoothstep(0.18,0.95,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	ALBEDO *= 0.91+0.09*property.r + detail*up*0.12*tuft;
	ALBEDO += vec3(0.025,0.02,0.015)*tuft*detail*edge*edge;
	// Snow collects on upward-facing guard hairs. Keep the muzzle and eyes clear.
	float crust = up * detail * rime * smoothstep(0.47,0.8,nap.r*0.36+curl.g*0.64);
	ALBEDO = mix(ALBEDO,vec3(0.60,0.68,0.76),crust*0.43);
	ROUGHNESS = mix(ROUGHNESS,0.97,crust);
	RIM = (0.061+0.12*tuft+0.072*up)*detail;
	RIM_TINT = 0.62;
	ALBEDO = mix(COLOR.rgb,ALBEDO,COLOR.a);
	NORMAL_MAP = mix(vec3(0.5,0.5,1.0),NORMAL_MAP,COLOR.a);
	float wet = clumping(grain) * COLOR.a;
	ALBEDO = damp(brow(ALBEDO,COLOR,grain),wet);
	ROUGHNESS = mix(mix(0.54,ROUGHNESS,COLOR.a) - wet*.39,.41,leather(COLOR));
}
