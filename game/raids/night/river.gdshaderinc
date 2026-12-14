uniform sampler2D rime : repeat_enable, filter_linear_mipmap;
uniform bool fishing = false;
uniform vec2 sled;
uniform vec2 boots;
uniform float tow_speed;
uniform float stride;
uniform float ice_cover = 0.0;
uniform bool tow_path = false;
varying vec2 bank;

float floe(float z) {
	return fishing ? smoothstep(-21.0,-17.5,z)*(1.0-smoothstep(-3.3,1.3,z)) : 0.0;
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
	float shelf = tow_path ? (1.0 - smoothstep(2.12, 2.54, abs(bank.y + 6.2))) : 0.0;
	VERTEX.y += 0.084 + 0.009 * (1.0 - max(ice_cover, max(shelf, floe(bank.y)))) * sin(bank.y * 2.7 - TIME * 1.8);
}
