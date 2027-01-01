shader_type spatial;
render_mode cull_back;
// A canvas that fills up with brush strokes. brush.gdshader has simplified the picture.

uniform sampler2D picture : source_color, filter_linear, hint_default_white;
uniform float share = 0.0;             // How much is painted, from 0 to 1.

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void fragment() {
	// Strokes lean to the right, and every one pulls the color along a little.
	vec2 lean = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * UV;
	float stroke = noise(lean * vec2(14.0, 90.0));
	float patch = noise(lean * vec2(5.0, 11.0) + 7.0) * 0.6 + noise(lean * vec2(16.0, 40.0)) * 0.4;
	vec3 color = (texture(picture, UV + (stroke - 0.5) * vec2(0.012, -0.009)).rgb);
	color = mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))), color, 1.25) * (0.90 + 0.22 * stroke);
	// First loose patches, from top to bottom, and then the gaps between them.
	float when = patch * 0.55 + UV.y * 0.40;
	float done = smoothstep(when, when + 0.03, share * 1.02);
	float edge = step(0.03, UV.x) * step(UV.x, 0.97) * step(0.025, UV.y) * step(UV.y, 0.975);
	vec3 paper = vec3(0.86, 0.83, 0.75) * (0.95 + 0.05 * noise(UV * 220.0));
	ALBEDO = mix(paper, color, done * edge);
	ROUGHNESS = mix(0.95, 0.55, done);
}
