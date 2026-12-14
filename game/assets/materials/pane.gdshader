shader_type spatial;
render_mode unshaded;

uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform float sky_yaw;
uniform float room_light;
uniform float drapes;

void fragment() {
	vec3 view_dir = normalize(VIEW);
	vec2 falloff = min(UV, vec2(1.0) - UV);
	float frame = smoothstep(0.001, 0.075, min(falloff.x, falloff.y));
	float warp = sin(UV.y * 13.0 + UV.x * 3.0) * 0.016 + sin(UV.x * 22.0) * 0.008;
	vec3 old_glass = normalize(NORMAL + TANGENT * warp + BINORMAL * warp * 0.70);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-view_dir, old_glass);
	float azimuth = (atan(ray.x, ray.z) - sky_yaw) / TAU + 0.5;
	float elevation = ray.y;
	vec2 panorama = vec2(azimuth, acos(clamp(max(0.045, ray.y), -1.0, 1.0)) / PI);
	vec3 environment = textureLod(sky_panorama, panorama, 1.3).rgb;
	float clouds = dot(environment, vec3(0.2126, 0.7152, 0.0722));
	clouds = clouds / (0.55 + clouds);
	float ridge = -0.095 + sin(azimuth * TAU * 4.0) * 0.044 + sin(azimuth * TAU * 7.0) * 0.018;
	float sky = smoothstep(ridge - 0.032, ridge + 0.052, elevation);
	vec3 sky_color = vec3(0.13, 0.23, 0.34) + vec3(0.34, 0.39, 0.43) * clouds;
	vec3 reflection = mix(vec3(0.031, 0.055, 0.082), sky_color, sky);
	float fresnel = 0.20 + 0.57 * pow(1.0 - clamp(dot(old_glass, view_dir), 0.0, 1.0), 2.2);

	// The fabric and room sit behind the glass, so their apparent position shifts with the view.
	vec2 room_uv = UV - vec2(dot(view_dir, TANGENT), dot(view_dir, BINORMAL)) * 0.20;
	float side = min(room_uv.x + 0.026, 0.96 - room_uv.x);
	float drape_fold = (room_uv.y - 0.40) * 4.8;
	float curtain_edge = 0.207 - 0.091 * exp(-drape_fold * drape_fold);
	float fabric = (1.0 - smoothstep(curtain_edge - 0.011, curtain_edge + 0.015, side)) * drapes;
	float crease = sin(room_uv.x * 122.0 + room_uv.y * 7.0);
	float fold = 0.45 + 0.55 * crease * crease;
	vec2 lamp_offset = (room_uv - vec2(0.67, 0.35)) * vec2(3.4, 4.3);
	float lamp = exp(-dot(lamp_offset, lamp_offset));
	float shelf_shadow = 0.47 + 0.53 * smoothstep(0.075, 0.22, room_uv.y);
	vec3 interior = vec3(0.020, 0.026, 0.032) + vec3(0.32, 0.15, 0.055) * lamp * room_light * shelf_shadow;
	vec3 linen = vec3(0.15, 0.130, 0.113) * (fold + 0.37 * lamp * room_light);
	interior = mix(interior, linen, fabric * 0.69);

	float cold_edge = min(falloff.x * 1.5, falloff.y);
	float fern = sin(UV.y*89.0 + sin(UV.x*47.0))*sin(UV.x*69.0 - UV.y*13.0);
	vec3 ice = vec3(0.16, 0.222, 0.28) * (1.0 - smoothstep(0.0,0.09+0.052*fern,cold_edge));
	interior += vec3(1.91,0.74,0.16) * room_light * (0.48 + lamp) * (1.0 - 0.70 * fabric) * shelf_shadow;
	ALBEDO = (mix(interior, reflection, fresnel) + ice) * mix(0.54, 1.0, frame);
}
