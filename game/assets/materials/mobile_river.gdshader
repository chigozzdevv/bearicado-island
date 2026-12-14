shader_type spatial;
render_mode diffuse_lambert, specular_disabled, vertex_lighting;

uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
#include "res://raids/night/river.gdshaderinc"

void fragment() {
	float grain = texture(snow, bank * 0.28).r;
	float flow = texture(snow, bank * vec2(0.44,0.19) - vec2(0.0,TIME*0.07)).r;
	float inlet = tow_path ? smoothstep(-14.5,-9.1,bank.y)*(1.0-smoothstep(-3.95,0.75,bank.y)) : 0.0;
	float shore = abs(bank.x-17.72-0.54*sin(bank.y*0.2)-inlet*2.46)/(1.0+inlet*0.724);
	float edge = 4.3 - 4.85*ice_cover + (grain-0.5)*1.74;
	float shelf = tow_path ? (1.0-smoothstep(2.15,2.57,abs(bank.y+6.2)+(grain-0.5)*0.68)) : 0.0;
	float cover = max(shelf,max(smoothstep(edge-0.4,edge+0.24,shore),smoothstep(2.4,3.6,shore+grain-0.5)));
	float layer = floe(bank.y);
	cover = max(cover,layer);
	float salt = spillway(layer,cover,grain);
	vec2 d = bank-sled;
	float groove = abs(abs(d.y)-0.44);
	float trail = (1.0-smoothstep(0.03,0.08,groove))*smoothstep(0.0,0.38,d.x)*shelf;
	vec2 ground = max(abs(d)-vec2(1.24,0.44),vec2(0.0));
	vec2 feet = d+vec2(1.95,0.0);
	float shade = 0.47*(1.0-smoothstep(0.0,0.68,dot(ground,ground))) + 0.32*(1.0-smoothstep(0.0,0.33,dot(feet,feet)));
	vec3 snowpack = mix(vec3(0.17,0.27,0.33),vec3(0.64,0.75,0.8),grain);
	vec3 water = mix(vec3(0.035,0.11,0.17),vec3(0.23,0.37,0.42),flow);
	vec3 detail = texture(rime,bank*vec2(.127,.081)+vec2(.01,-.032)).rgb;
	snowpack = cold_surface(snowpack,detail,layer);
	water = running_water(water,cover,salt);
	ALBEDO = mix(water,snowpack,cover) * (1.0 - shade - trail*0.26);
	ROUGHNESS = mix(0.26,0.81,cover);
}
