shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D hair : filter_linear_mipmap, repeat_disable;
uniform sampler2D coat : source_color, filter_linear_mipmap, repeat_disable;

void vertex() {
	// Lower the curved guides into the undercoat. Only the short exposed
	// ends should catch the light along the outline.
	VERTEX -= NORMAL * (0.002 + 0.010 * UV.y);
}

void fragment() {
	float t = UV.y;
	if (t > 0.43) discard;

	float seed = fract(sin(dot(UV2,vec2(41.23,97.17))) * 15731.73);
	float lane = UV.x * 6.0 + (0.16 + seed * 0.41) * t + seed;
	float lane_id = floor(lane);
	float length = 0.21 + 0.22 * fract(sin(lane_id*29.73 + seed*15.41)*437.53);
	float progress = clamp(t/length,0.0,1.0);
	float radius = mix(0.12,0.018,progress);
	float distance_to_strand = abs(fract(lane)-0.5);
	float antialias = clamp(fwidth(lane)*0.5,0.018,0.5);
	float strand = 1.0-smoothstep(radius-antialias,radius+antialias,distance_to_strand);
	float side = smoothstep(0.0,0.19,min(UV.x,1.0-UV.x));
	float tip = 1.0-smoothstep(0.65,1.0,progress);
	float grazing = 1.0-smoothstep(0.09,0.55,abs(dot(normalize(NORMAL),normalize(VIEW))));
	vec4 texture_fiber = texture(hair,vec2(UV.x,progress));
	ALPHA = 0.79 * strand * side * tip * smoothstep(0.015,0.09,t) * grazing * texture_fiber.a;
	ALBEDO = texture(coat,UV2).rgb * tint * (0.85 + 0.27*texture_fiber.r + 0.27*progress);
	ROUGHNESS = 0.94;
	SPECULAR = 0.14;
}
