shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap;
uniform float clock_time;
uniform bool boots = false;
varying flat vec4 stamp;
varying flat float visibility;

void vertex() {
	float kind = INSTANCE_CUSTOM.x;
	float age = max(0.0,clock_time-INSTANCE_CUSTOM.y);
	float weight = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;
	float duration = kind<0.5 ? 3.7 : (kind<1.5 ? 0.35 : mix(0.94,0.48,clamp(weight/4.0,0.0,1.0)));
	float t = min(1.0,age/duration);
	stamp = vec4(kind,t,weight,seed);
	visibility = 1.0;
	if (boots) {
		stamp = vec4(-1.,0.,0.,0.);
	} else if (t>=1.0) {
		VERTEX = vec3(0.0);
	} else if (kind<0.5) {
		VERTEX.xz *= vec2(0.267,0.29+seed*0.076);
	} else {
		float size = length(MODEL_MATRIX[0].xyz);
		vec3 center = MODEL_MATRIX[3].xyz;
		vec2 span;
		if (kind<1.5) {
			// Kicked backwards and outwards, then pulled back down by gravity.
			center += (MODEL_MATRIX[2].xyz*0.47 + MODEL_MATRIX[0].xyz*seed*0.53)*t*weight;
			center.y += size*(0.012+0.54*t*(1.0-t)*weight);
			span = vec2(0.27+0.56*t,0.16+0.35*t)*weight;
		} else {
			// A warm jet leaves the moving muzzle, cools and curls in the wind.
			center -= normalize(MODEL_MATRIX[2].xyz)*(weight*age*(1.0-0.21*t)+(0.52+0.21*seed)*t*size);
			center.x += 0.24*t*t;
			center.y += size*(0.28*t*t-0.42*t-0.045);
			span = vec2(0.19+0.81*t,0.13+0.54*t)*(1.0+seed*0.18);
			visibility = smoothstep(0.52,1.15,distance(CAMERA_POSITION_WORLD,center));
		}
		MODELVIEW_MATRIX = VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],vec4(center,1.0));
		VERTEX = vec3(VERTEX.x*span.x,-VERTEX.z*span.y,0.0)*size;
	}
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float t = stamp.y;
	if (stamp.x<-.5) {
		float toe = length((p - vec2(0.0,-0.32)) / vec2(0.76, 0.58));
		float heel = length((p - vec2(0.0,0.54)) / vec2(0.64,0.33));
		float d = min(toe, heel);
		float ridge = smoothstep(0.55,0.95,d);
		float tread = smoothstep(0.4,0.85,sin((p.y + 0.16*abs(p.x))*33.0));
		ALBEDO = mix(vec3(0.066,0.096,0.134), vec3(0.48,0.57,0.67), ridge*0.68);
		ALPHA = (0.26 - 0.08*tread) * (1.0-smoothstep(0.78,1.0,d));
	} else if (stamp.x<0.5) {
		// Palm, five rounded toes and a rim of compressed crust.
		float toe = clamp(round(p.x*3.0),-2.0,2.0);
		vec2 pad = vec2(p.x,(p.y-0.23+0.14*p.x*p.x)/(1.0+stamp.w*0.25));
		vec2 digit = p-vec2(toe*0.325,-0.59+toe*toe*0.047);
		float d = min(length(pad/vec2(0.70,0.47)),length(digit/vec2(0.139,0.209)));
		float crust = texture(snow,UV*0.24).r;
		d += (crust-0.48)*0.53;
		float rim = smoothstep(0.73,1.13,d);
		ALBEDO = mix(vec3(0.048,0.081,0.117),vec3(0.39,0.51,0.64),rim);
		ALPHA = (0.30+0.16*stamp.z)*(1.0-smoothstep(0.86,1.23,d))*(1.0-smoothstep(0.38,1.0,t));
	} else {
		float grit = texture(snow,UV*0.29 + vec2(0.076*t,-0.13*t)).r;
		float edge = 1.0-smoothstep(0.08,1.0,length(p)+0.51*(grit-0.48));
		float density = smoothstep(0.0,0.13,t)*(1.0-smoothstep(0.21,1.0,t));
		ALBEDO = vec3(0.76,0.84,0.93);
		if (stamp.x<1.5) {
			// A few larger grains fan out ahead of the finer powder.
			vec2 fan = vec2(p.x,p.y+0.19*t*(1.0-t));
			vec2 spread = vec2(0.44+0.50*t,0.43+0.32*t);
			float clump = texture(snow,fan/spread*0.19+vec2(stamp.w*0.37,0.38)).r;
			float flecks = smoothstep(0.71,0.82,clump)*(1.0-smoothstep(0.74,1.0,length(p)));
			ALPHA = density*max(flecks,edge*(0.35+0.54*smoothstep(0.48,0.68,grit)));
		} else {
			float curl = texture(snow,UV*0.093+vec2(0.35,0.11*t)).r;
			ALPHA = visibility*edge*density*(0.19+stamp.w*0.048+0.21*curl);
		}
	}
}
