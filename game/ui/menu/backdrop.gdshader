shader_type canvas_item;
render_mode unshaded;

uniform float veil : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV * 0.98 + vec2(0.007 + 0.005 * sin(TIME * 0.07), 0.01);
	vec3 scene = texture(TEXTURE, uv).rgb;
	float lum = dot(scene, vec3(0.2126, 0.7152, 0.0722));
	scene = mix(vec3(lum), scene, 0.79);
	scene = scene * vec3(0.87, 0.98, 1.08) + vec3(0.012, 0.019, 0.026);
	float left = 1.0 - smoothstep(0.0, 0.76, UV.x);
	float lower = smoothstep(0.62, 1.07, UV.y);
	float edge = smoothstep(0.28, 0.88, length((UV - 0.5) * vec2(0.94, 1.26)));
	float shade = clamp(left * 0.92 + lower * 0.31 + edge * 0.18 + veil * 0.4, 0.0, 0.94);
	COLOR = vec4(mix(scene, vec3(0.015, 0.035, 0.043), shade), 1.0);
}
