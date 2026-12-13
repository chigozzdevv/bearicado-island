shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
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

void fragment(){
	vec2 stream = vec2(bank.x * 0.5, bank.y * 0.19 - TIME * 0.066);
	float ripple = texture(snow, stream).r;
	float crust = texture(snow, bank * 0.28).r;
	float flow = texture(snow, stream * 2.7 + vec2(0.0, TIME * 0.11)).b;
	float bend = 17.72 + 0.54 * sin(bank.y * 0.2);
	float inlet = tow_path ? smoothstep(-14.5, -9.1, bank.y) * (1.0 - smoothstep(-3.95, 0.75, bank.y)) : 0.0;
	float shore = abs(bank.x - bend - inlet*2.46) * 3.4 / (3.4 + inlet*2.46);
	float slush = smoothstep(2.4, 3.6, shore + 1.8 * (crust - 0.48));
	float pools = smoothstep(0.50, 0.63, crust * 0.87 + flow * 0.13);
	float frozen = max(slush, pools * 0.55);
	// A continuous shelf grows inward from both banks. Liquid gaps break up
	// against the snow crust rather than turning the whole river white at once.
	float edge = 4.3 - 4.85 * ice_cover + (crust - 0.5) * 1.74;
	float solid = smoothstep(edge - 0.4,edge + 0.24,shore);
	// The jammed sled rests on the last shelf of ice even during a thaw.
	float line = abs(bank.y + 6.2) + (crust - 0.5) * 0.68;
	float shelf = tow_path ? 1.0 - smoothstep(2.15, 2.57, line) : 0.0;
	solid = max(solid,shelf);
	frozen = mix(frozen * (0.38 + ice_cover),0.84 + 0.16 * crust, solid);
	vec2 tracks = bank - sled;
	float wake = smoothstep(0.0, 0.75, tracks.x) * (1.0 - smoothstep(0.7, 3.6, tracks.x));
	wake *= exp(-12.0 * abs(abs(tracks.y) - 0.44 - tracks.x * 0.085)) * tow_speed;
	float distance_to_boot = length(bank - boots);
	float ring = (1.0 - smoothstep(0.21, 1.13, distance_to_boot)) * stride;
	float waves = sin(distance_to_boot * 28.0 - TIME * 8.5) * ring;
	vec2 chop = vec2(ripple - 0.48, flow - 0.5) * 0.26;
	chop += (waves * 0.085 + wake * 0.13) * normalize(bank - boots + vec2(0.001));
	chop *= 1.0 - 0.9*solid;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(chop.x, 0.0, chop.y));
	float gloss = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 water = mix(vec3(0.045, 0.11, 0.135), vec3(0.28, 0.38, 0.46), gloss + 0.16 * ripple);
	float dry = texture(snow,bank * 0.95).b;
	vec3 frost = vec3(0.63,0.74,0.79) * (crust + 0.23 + dry*0.18);
	float shear = abs(sin(3.8*bank.x + bank.y*1.3 + 0.82*sin(bank.y*2.12) + crust*0.8));
	float seam = 1.0 - smoothstep(0.02,0.07+fwidth(shear),shear);
	frost *= 1.0 - 0.23*seam*smoothstep(0.27,0.56,dry);
	float groove = abs(abs(tracks.y)-0.44);
	float trail = (1.0-smoothstep(0.027,0.068,groove))*smoothstep(0.0,0.35,tracks.x)*shelf;
	frost *= 1.0-0.32*trail;
	// Stress fractures branch out from the moving skids. A compressed
	// groove stays behind after the fresh splinters have settled.
	float section = floor((bank.x + 0.4) * 0.72);
	float fracture = abs(fract((bank.x + 0.4)*0.72) - 0.48 + abs(tracks.y)*0.17*sin(section*6.63) + dry*0.098 + sin(tracks.y*9.0+section)*0.023);
	float fracture_edge = 1.0-smoothstep(0.003,0.012+fwidth(fracture),fracture);
	float under_load = smoothstep(-0.58,0.7,tracks.x) * (1.0-smoothstep(0.38,2.6,abs(tracks.y)));
	frost *= 1.0 - 0.41*fracture_edge*under_load*shelf;
	frost += vec3(0.10,0.14,0.16) * exp(-13.0*abs(groove-0.09))*smoothstep(0.0,0.55,tracks.x)*shelf;
	ALBEDO = mix(water, frost, clamp(frozen + wake * 0.8 + ring * flow * 0.4, 0.0, 1.0));
	// Ground the runner and the sled on the ice even when directional shadows fade.
	vec2 gap = max(abs(tracks) - vec2(1.24, 0.44), vec2(0.0));
	float contact = exp(-3.5 * dot(gap, gap));
	vec2 runner = tracks + vec2(1.95, 0.0);
	ALBEDO *= 1.0 - 0.47 * contact - 0.34 * exp(-7.5 * dot(runner, runner));
	ROUGHNESS = mix(0.24, 0.75, frozen);
	SPECULAR = 0.45;
}
