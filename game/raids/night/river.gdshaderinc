uniform sampler2D rime : repeat_enable, filter_linear_mipmap;
uniform sampler2D wind_map : repeat_enable, filter_linear_mipmap;
uniform bool fishing = false;
uniform float brine_front = -1.0;
uniform vec2 sled;
uniform vec2 boots;
uniform float tow_speed;
uniform float stride;
uniform float ice_cover = 0.0;
uniform bool tow_path = false;
varying vec2 bank;
varying vec3 to_eye;

float floe(float z) {
	return fishing ? smoothstep(-21.0,-17.5,z)*(1.0-smoothstep(-3.3,1.3,z)) : 0.0;
}

// Salt Flats only. Keep the centre line and travel in step with Tide.depth.
float spillway(inout float layer, inout float ice, float noise_value) {
	if (brine_front < 0.0) return 0.0;
	float band = smoothstep(9.0,13.0,bank.y)*(1.0-smoothstep(20.5,23.0,bank.y));
	float shore = abs(bank.x-17.72-0.54*sin(bank.y*0.2));
	float line = 12.74 + 10.0*brine_front + cos((bank.y-17.46)*.43)*.67 + (noise_value-.5)*.8;
	float melted = (1.0-smoothstep(2.42,3.31,shore))*smoothstep(bank.x-.71,bank.x+.64,line);
	layer = max(layer,band);
	ice = mix(ice,1.0-melted,band);
	float white = smoothstep(.33,.51,melted)*(1.0-smoothstep(.57,.98,melted));
	return band*(.036*melted + white*.43);
}

vec3 running_water(vec3 stream, float ice, float foam) {
	if (ice>.995) return stream;
	vec2 current = vec2(.021,.048)*TIME;
	vec3 long_wave = texture(wind_map,bank*vec2(.093,.134)-current).rgb;
	vec3 small = texture(wind_map,bank.yx*vec2(.169,.268)+current.yx*.73).rgb;
	vec2 normal = (long_wave.rg-.5)*vec2(.46,.395) + (small.gr-.5)*vec2(.24,.33);
	vec3 eye = normalize(to_eye);
	float glancing = abs(eye.y+dot(normal,eye.xz));
	float light = 1.-smoothstep(.0,.47,glancing);
	float lip = 1.-smoothstep(.005,.2,glancing);
	vec3 deep = mix(stream,vec3(.034,.102,.136),.51);
	vec3 reflected = mix(vec3(.114,.205,.251),vec3(.428,.538,.585),light);
	vec3 liquid = mix(deep,reflected,clamp(.17+light*.69,0.,1.));
	float sparks = smoothstep(.405,1.03,long_wave.b+.63*small.b);
	float froth = min(1.,foam*(.41+1.67*sparks) + sparks*(.061+.37*lip));
	return mix(liquid,vec3(.73,.827,.845),froth);
}

vec3 cold_surface(vec3 snowpack, vec3 detail, float layer) {
	vec3 deep = mix(vec3(.245,.342,.379),vec3(.392,.483,.525),detail.g);
	float cloud = smoothstep(.24,.84,detail.g*.52+detail.b*.215+ice_cover*.31);
	vec3 powder = mix(vec3(.618,.653,.685),snowpack,.28);
	vec3 plate = mix(deep,powder*(.894+detail.b*.301),cloud);
	float line = smoothstep(.045,.76,detail.r);
	plate += vec3(.414,.469,.487)*line + vec3(.126,.175,.181)*smoothstep(.59,.89,detail.b);
	return mix(snowpack*(.76+detail.g*.48)+vec3(.26*line),plate,layer);
}

void vertex(){
	// The loading inlet widens upstream of the village bridge. Bend the
	// east edge out to meet the physical ice shelf under the towpath.
	if (tow_path && VERTEX.x > 20.0) {
		float inlet = smoothstep(-14.5, -9.1, VERTEX.z) * (1.0 - smoothstep(-3.95, 0.75, VERTEX.z));
		VERTEX.x += 4.92 * inlet;
	}
	bank = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	to_eye = CAMERA_POSITION_WORLD - vec3(bank.x,0.0,bank.y);
	float shelf = tow_path ? (1.0 - smoothstep(2.12, 2.54, abs(bank.y + 6.2))) : 0.0;
	VERTEX.y += 0.084 + 0.009 * (1.0 - max(ice_cover, max(shelf, floe(bank.y)))) * sin(bank.y * 2.7 - TIME * 1.8);
}
