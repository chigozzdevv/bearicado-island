// The last contact stays with its joint as the coat turns or folds.
uniform float soaked = 0.0;
uniform vec4 mark = vec4(0.0);
varying vec3 coat_position;
float clumping(float fibre) {
	vec3 d = coat_position - mark.xyz;
	// The darkened fibres trail down one side, with a broken rim along the grain.
	d.xz += d.y * vec2(.15,-.17);
	d.y *= d.y < 0.0 ? .64 : .93;
	float edge = max(.01,mark.w * (.56 + .81*fibre));
	return (1.0 - smoothstep(edge*.17,edge,length(d))) * step(.01,mark.w);
}
vec3 damp(vec3 fur, float weight) {
	float waterline = 1.-smoothstep(soaked-.178,soaked+.131,coat_position.y);
	fur *= 1.-.44*waterline*step(.01,soaked);
	return mix(fur,fur * vec3(0.43,0.15,0.12) + vec3(.082,.005,.003),weight);
}

// The brow coordinates are part of the skinned mesh. The lines separate,
// then taper into shorter patches of thin fur at the temple.
uniform float scars = 0.0;
vec3 brow(vec3 hide, vec4 skin, float grain) {
	if (scars < 0.5 || skin.g < .23 || skin.g > .82 || skin.a < .99) return hide;
	float along = (skin.g - .25) * 2.;
	float bend = along * (1.-along) * .17;
	float strip = (skin.b-.374-bend) * (8.4+1.85*along) + grain*.65;
	float row = clamp(floor(strip+.5),0.,scars-1.);
	float wear = smoothstep(.01,.20,along-row*.047)*(1.-smoothstep(.72,1.02,along+row*.046));
	float width = max(.001, wear*(.64+.54*grain));
	float cut = abs(strip-row)/width;
	float rim = (1.-smoothstep(0.,.68,cut))*wear;
	float ridge = (1.-smoothstep(.07,.31,cut))*wear;
	vec3 exposed = mix(hide*.40, vec3(.26,.163,.114)+grain*.083, ridge);
	return mix(hide,exposed,rim);
}

float leather(vec4 skin) {
	return (1.-smoothstep(.001,.012,skin.g))*skin.b*skin.a;
}

vec3 sheen(vec3 hide, vec3 n, vec3 eye, float nose, float grain) {
	float highlight = clamp(dot(n,normalize(eye+vec3(-.25,.78,.26))),0.,1.);
	float line = highlight*highlight;
	line*=line;
	line*=line;
	float light = (line*line*.11 + .019*highlight)*(1.+grain*1.96);
	return hide+vec3(.69,.85,.98)*nose*light;
}
