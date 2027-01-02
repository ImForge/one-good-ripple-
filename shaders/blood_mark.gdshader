shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// A few drops on the ground after a hit. They dry, turn brown and fade. Rain washes them away.

uniform float now = 0.0;
uniform float lasts = 90.0;

varying flat vec2 seed;
varying flat float age;

void vertex() {
	age = clamp((now - INSTANCE_CUSTOM.x) / lasts, 0.0, 1.0);
	seed = INSTANCE_CUSTOM.yz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float drop = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 pick = fract(sin(vec2(float(i) + seed.x * 31.0, float(i) * 1.7 + seed.y * 47.0)) * 43758.5453);
		float size = mix(0.06, 0.24, pick.x * pick.y) * (i == 0 ? 1.7 : 1.0);
		vec2 from = p - (pick - 0.5) * 1.35;
		float around = atan(from.y, from.x);
		size *= 1.0 + 0.16 * sin(around * 3.0 + pick.x * 20.0) + 0.10 * sin(around * 7.0 + pick.y * 30.0); // Never quite round.
		drop = max(drop, smoothstep(size, size * 0.8, length(from)));
	}
	vec3 color = mix(vec3(0.055, 0.002, 0.002), vec3(0.028, 0.009, 0.005), smoothstep(0.0, 0.4, age));
	// The phone renderer mixes colors the way they are stored in a picture.
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
	ROUGHNESS = mix(0.3, 0.85, smoothstep(0.0, 0.3, age));
	SPECULAR = 0.2; // More would mirror the blue sky and look purple.
	ALPHA = drop * 0.92 * smoothstep(1.0, 0.7, age);
}
