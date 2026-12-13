uniform vec2 sled;
uniform vec2 boots;
uniform float tow_speed;
uniform float stride;
uniform float ice_cover = 0.0;
uniform bool tow_path = false;
varying vec2 bank;

void vertex(){
	// The loading inlet widens upstream of the village bridge. Bend the
	// east edge out to meet the physical ice shelf under the towpath.
	if (tow_path && VERTEX.x > 20.0) {
		float inlet = smoothstep(-14.5, -9.1, VERTEX.z) * (1.0 - smoothstep(-3.95, 0.75, VERTEX.z));
		VERTEX.x += 4.92 * inlet;
	}
	bank = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float shelf = tow_path ? (1.0 - smoothstep(2.12, 2.54, abs(bank.y + 6.2))) : 0.0;
	VERTEX.y += 0.084 + 0.009 * (1.0 - max(ice_cover, shelf)) * sin(bank.y * 2.7 - TIME * 1.8);
}
