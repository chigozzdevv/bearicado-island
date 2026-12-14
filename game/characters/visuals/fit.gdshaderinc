uniform bool view_model = false;
// The thigh shell is fitted in moving coat space so it stays under the
// front and rear hem even when the bent knee leads the stride.
uniform bool inside_coat = false;
uniform float knee_y = -0.426;
uniform float knee_angle = 0.0;
uniform bool loose_hem = false;
uniform float hem_pitch = 0.0;
uniform vec2 hem_drive = vec2(0.);
uniform float hem_height = -0.235;
uniform mat4 thigh_to_coat;
uniform vec3 coat_scale_squared = vec3(1.0);
uniform bool winter_finish = false;
uniform bool plaits = false;
uniform mat3 drape = mat3(1.);
uniform vec3 plait_pull = vec3(0.);
varying vec3 garment_position;
varying vec3 garment_normal;

// Lift the leading side of the skirt over the thigh. Use the same fold
// for the outer fabric, trim, pockets and the inside of the lining.
float front_fold(vec3 point) {
	float side = smoothstep(-.15, .15, point.x);
	float drive = mix(hem_drive.x, hem_drive.y, side);
	drive = mix(drive, max(hem_drive.x, hem_drive.y), .23);
	return 1.14 * drive * (1. - smoothstep(-.16, .09, point.z));
}

// Give the lower side panels and back vent room over the trailing leg.
// The waist and pockets stay attached to the jacket.
vec2 hem_ease(float y) {
	return vec2(1.) + vec2(.058, .14) * (1. - smoothstep(-.205, .04, y));
}

void vertex() {
#ifdef BAKED_WARDROBE
	if (fabric_row >= 0 && COLOR.a < 0.5) {
		ivec2 slot = ivec2(round(COLOR.rg * 255.0));
		COLOR = texelFetch(swatches, slot + ivec2(0, fabric_row), 0);
	}
#endif
	garment_position = VERTEX;
	garment_normal = NORMAL;
	if (plaits) {
		float loose = 1.0-smoothstep(-.008,.112,VERTEX.y);
		float ends = smoothstep(.045,.275,-VERTEX.y);
		VERTEX = mix(VERTEX,drape*VERTEX,loose) + plait_pull*ends;
		NORMAL = normalize(mix(NORMAL,drape*NORMAL,loose));
	}
	if (loose_hem) {
		vec2 ease = hem_ease(VERTEX.y);
		VERTEX.x *= ease.x;
		if (VERTEX.z > .0) VERTEX.z *= ease.y;
		float theta = (hem_pitch + front_fold(VERTEX)) * (1.0 - smoothstep(-0.13, 0.123, VERTEX.y));
		mat2 fold = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)));
		VERTEX.yz = fold * VERTEX.yz;
		NORMAL.yz = fold * NORMAL.yz;
	}
	if (inside_coat) {
		vec3 q = (thigh_to_coat * vec4(VERTEX, 1.0)).xyz;
		float drive = front_fold(q);
		float pitch = hem_pitch + drive;
		mat2 fold = mat2(vec2(cos(pitch),sin(pitch)),vec2(-sin(pitch),cos(pitch)));
		q.yz = transpose(fold) * q.yz;
		// Only the covered part of a raised thigh follows the lining.
		// Spread the fit along the panel so it never forms a ridge at the hem.
		float cover = smoothstep(.09, .41, drive);
		float overlap = smoothstep(hem_height - .174, hem_height - .008, q.y);
		overlap *= smoothstep(-.455 + .255*cover, -.282 + .19*cover, VERTEX.y);
		vec2 ease = hem_ease(q.y);
		vec2 fitted = mix(vec2(.181,.145), vec2(.197,.169), smoothstep(.03,.19,-q.y));
		fitted.x *= ease.x;
		if (q.z > .008) fitted.y *= ease.y;
		vec2 offset = q.xz - vec2(0.0, 0.008);
		float extent = length(offset / fitted);
		float excess = 1.0 - 1.0 / max(1.0, extent);
		// A side seam should stay straight until it enters the jacket.
		float side_fit = smoothstep(hem_height - .035, hem_height + .007, q.y);
		overlap = max(overlap, smoothstep(hem_height - .029, hem_height + .010, q.y));
		// In a crouch the straight rest mesh projects the calf through the
		// parka. Only the upper panel should ever move with the lining.
		overlap *= smoothstep(knee_y - .035, knee_y + .094, VERTEX.y);
		q.xz -= offset * excess * overlap * vec2(side_fit, 1.);
		q.yz = fold * q.yz;
		VERTEX = transpose(mat3(thigh_to_coat)) * ((q - thigh_to_coat[3].xyz) * coat_scale_squared);

		// Sweep the fabric along an arc tangent to both parts of the leg.
		// The inside of the bend needs a longer section as the knee folds.
		vec2 knee = vec2(knee_y, 0.);
		vec2 cut = VERTEX.yz - knee;
		float turn = abs(knee_angle);
		float tangent = max(.001, tan(.5 * turn));
		float span = min(.208, .043 + max(0., cut.y) * tangent);
		float t = clamp(.5 - .5 * cut.x / span, 0., 1.);
		float theta = knee_angle * t;
		mat2 bend = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)));
		if (abs(cut.x) < span && turn > .002) {
			float radius = span / tangent;
			VERTEX.yz = knee + vec2(span, radius) + bend * vec2(0., cut.y - radius);
			NORMAL.y /= max(.24, turn * (radius - cut.y) / (2. * span));
		} else {
			VERTEX.yz = knee + bend * cut;
		}
		NORMAL.yz = bend * NORMAL.yz;
		NORMAL = normalize(NORMAL);
		garment_normal = NORMAL;
	}
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (view_model) {
		// Reserve a close depth range for the sleeves without changing their silhouette.
		POSITION.z = mix(POSITION.z, POSITION.w * 0.995, 0.985);
	}
}
