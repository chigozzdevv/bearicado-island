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
