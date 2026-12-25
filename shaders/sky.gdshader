shader_type sky;
// A blue sky with soft clouds. The clouds stand still: a moving sky would have to
// be redrawn into every reflection, every frame.

uniform vec3 top_color : source_color = vec3(0.16, 0.36, 0.70);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.79, 0.89);
uniform vec3 ground_color : source_color = vec3(0.50, 0.52, 0.53);
uniform float cloudiness : hint_range(0.0, 1.0) = 0.48;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random(i), random(i + vec2(1.0, 0.0)), f.x),
		mix(random(i + vec2(0.0, 1.0)), random(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	float total = 0.0;
	float size = 0.5;
	for (int i = 0; i < 6; i++) {
		total += noise(p) * size;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		size *= 0.5;
	}
	return total;
}

void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.5));
	color = mix(color, ground_color, smoothstep(0.0, -0.12, up));
	float sun = LIGHT0_ENABLED ? max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0) : 0.0;
	if (up > 0.01) {
		vec2 p = EYEDIR.xz / (up + 0.12) * 1.3;
		float thick = clouds(p + 4.0);
		float cover = smoothstep(1.0 - cloudiness - 0.02, 1.0 - cloudiness + 0.28, thick) * smoothstep(0.01, 0.22, up);
		// Clouds are darker where there is more cloud toward the sun.
		float shade = clouds(p + 4.0 + LIGHT0_DIRECTION.xz * 0.18);
		vec3 cloud = mix(vec3(1.0, 0.98, 0.95), vec3(0.62, 0.67, 0.75), smoothstep(0.35, 0.85, shade));
		color = mix(color, cloud, cover * 0.92);
		sun *= 1.0 - cover * 0.9;
	}
	color += vec3(1.0, 0.85, 0.6) * (pow(sun, 900.0) * 12.0 + pow(sun, 24.0) * 0.18);
	COLOR = color;
}
