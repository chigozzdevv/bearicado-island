shader_type spatial;
render_mode unshaded;
uniform float glint = 0.0;
varying vec3 direction;

void vertex() {
	direction = NORMAL;
}

void fragment() {
	vec3 n = normalize(direction);
	vec2 p = n.xy;
	float radius = length(p);
	float iris = smoothstep(0.34, 0.41, radius) * (1.0-smoothstep(0.63, 0.80, radius));
	float reflection = pow(max(0.0, dot(n, normalize(vec3(-0.24,0.32,-1.0)))), 100.0);
	vec3 amber = vec3(0.19,0.081,0.025) * iris;
	ALBEDO = vec3(0.007,0.005,0.004) + amber + vec3(0.84,0.86,0.91)*reflection
		+ glint * (1.0-smoothstep(0.20,0.74,radius)) * vec3(0.76,0.48,0.18);
}
