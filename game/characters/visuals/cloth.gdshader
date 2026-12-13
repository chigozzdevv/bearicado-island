shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fiber_map : repeat_enable, filter_linear_mipmap_anisotropic;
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
	garment_position = VERTEX;
	garment_normal = NORMAL;
	if (plaits) {
		float loose = 1.0-smoothstep(-.008,.112,VERTEX.y);
		VERTEX = mix(VERTEX,drape*VERTEX,loose);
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

void fragment() {
	vec3 direction = abs(normalize(garment_normal));
	vec3 projection = direction * direction * direction;
	projection /= max(dot(projection, vec3(1.0)), 0.001);
	vec3 weave = texture(fiber_map, garment_position.zy * 5.7).rgb * projection.x;
	weave += texture(fiber_map, garment_position.xz * 5.7).rgb * projection.y;
	weave += texture(fiber_map, garment_position.xy * 5.7).rgb * projection.z;
	float metal = max(UV2.y,0.0);
	float fibers = dot(weave - vec3(0.52), vec3(UV.x, UV.y, UV2.x));
	vec3 tint = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		tint = mix(tint * 12.92, 1.055 * pow(tint, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), tint));
	}
	ALBEDO = tint * (1.0 + fibers * 0.59);
	if (winter_finish) {
		float fabric = max(UV.x, UV2.x);
		float nap = texture(fiber_map, garment_position.xy * 1.85 + garment_position.z * 0.7).r;
		float cuff_wear = smoothstep(0.55, 0.92, nap);
		ALBEDO *= 0.89 + 0.29 * nap;
		float up = normalize(mat3(MODEL_MATRIX) * garment_normal).y;
		ALBEDO *= mix(1.0, 0.86 + 0.14 * up + 0.16 * abs(NORMAL.z), fabric);
		float powder = smoothstep(0.48, 0.9, nap) * smoothstep(0.4, 0.92, up);
		ALBEDO = mix(ALBEDO, vec3(0.76, 0.83, 0.90), 0.114 * powder * fabric);
		// Thick rib-knit retains a readable weave in the cap and collar at walking distance.
		float angle = atan(garment_position.z + 0.0001, garment_position.x + 0.0001);
		// The seams are marked in the baked lining geometry. Keep the
		// thread and shell locked together all the way through a stride.
		float lining = smoothstep(0.03,0.10,-UV2.y);
		float seam = smoothstep(0.72,0.99,-UV2.y);
		float stitches = angle * 122.0;
		float thread = smoothstep(-0.4,0.1,cos(stitches))*(1.0-smoothstep(1.4,3.0,fwidth(stitches)));
		// Creases follow the weave and fade with distance before they alias.
		float fold_phase = angle*11.0 + garment_position.y*23.0 + nap*2.2;
		float fold = cos(fold_phase)*lining*(1.0-smoothstep(0.35,1.8,fwidth(fold_phase)));
		ALBEDO *= 1.0 + 0.069*fold - 0.18*seam;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(-sin(angle),0.0,cos(angle))*fold*0.084);
		ALBEDO += seam*thread*vec3(0.087,0.079,0.066);
		// Faded upper ridges and darker moisture trapped along the hem.
		float rain = texture(fiber_map, garment_position.xz*2.8 + garment_position.y * vec2(0.19,0.37)).g;
		float exposed = smoothstep(0.09,0.80,up);
		float damp = (1.-smoothstep(-.205,-.101,garment_position.y + rain*.071));
		ALBEDO *= 1.0 + ((nap-.5)*.24 + (rain-.5)*.21 - .25*damp)*lining;
		ALBEDO += vec3(.037,.034,.032)*lining*exposed*rain;
		vec3 pile = weave-vec3(0.5);
		pile -= garment_normal*dot(garment_normal,pile);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX*MODEL_MATRIX)*pile*0.18*fabric);
		if (inside_coat) {
			float h = garment_position.y - knee_y;
			float z = garment_position.z;
			float seam_at = abs(z - .006 * smoothstep(.0, .30, h));
			float pixel = max(.0001, fwidth(seam_at));
			float seam_fade = 1. - smoothstep(.002, .008, pixel);
			float stitch = 1. - smoothstep(.0007, .0016 + pixel, seam_at);
			float welt = 1. - smoothstep(.0018, .004 + pixel, seam_at);
			// The wool compresses behind a bent knee and gathers at the
			// boot collar. Keep the folds in the weave, off the silhouette.
			float bend = smoothstep(.38, 1.95, -knee_angle);
			float back = smoothstep(-.043, .056, z);
			float wrinkle = h + .18*garment_position.x + .004*(nap-.5);
			float hollow = 1. - smoothstep(.005, .036, abs(wrinkle));
			float pleat = 1. - smoothstep(.002, .013, abs(wrinkle + .067 - .38*z));
			float cuff = 1. - smoothstep(.002, .012, abs(wrinkle + .168 + .14*z));
			float knee_cap = (1. - smoothstep(.01, .11, abs(h))) * smoothstep(.01,.075,-z);
			float gather = (.24*hollow + .12*pleat)*back*bend + .085*cuff;
			ALBEDO *= 1. + .14*knee_cap + (.205*stitch - .105*welt)*seam_fade - gather;
		}
		if (loose_hem) {
			float scarf = smoothstep(0.453,0.566,garment_position.y)*(1.-smoothstep(.052,.192,abs(garment_position.x)));
			ALBEDO *= 1.0-0.38*scarf;
		}
		float wale = angle * 83.0 + 0.68 * sin(garment_position.y * 650.0 + angle * 41.0);
		float knit_weight = UV2.x * (1.0 - smoothstep(0.7, 2.7, fwidth(wale)));
		ALBEDO *= 1.0 - knit_weight * (0.10 + 0.13 * cos(wale));
		vec3 cross_yarn = vec3(-sin(angle), 0.0, cos(angle));
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX * MODEL_MATRIX) * cross_yarn * (0.18 * sin(wale) * knit_weight));
		ALBEDO += vec3(0.044, 0.041, 0.032) * cuff_wear * fabric;
		float rim = pow(1.0 - max(0.0, dot(normalize(NORMAL), normalize(VIEW))), 3.0);
		ALBEDO += vec3(0.019, 0.024, 0.027) * rim * fabric;
	}
	EMISSION = ALBEDO * (0.16 - metal * 0.07 + (view_model ? 0.19 : 0.0) - 0.067*step(0.03,-UV2.y));
	ROUGHNESS = 0.89 - UV.y * 0.31 - metal * 0.38 + 0.044*step(0.03,-UV2.y);
	SPECULAR = 0.26 + metal * 0.18 - .14*step(.03,-UV2.y);
}
