shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert;
// A flower of chalk. Every ring of petals has its own color, and the pavement's rough
// grain shows through, because chalk only sticks to the high parts.

uniform float petals = 8.0;
uniform float hue = 0.0;
uniform float share = 1.0;             // How much is drawn, from 0 to 1.
uniform float strength = 1.0;          // Rain takes this down to 0.

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

vec3 pastel(float h) {
	return 0.62 + 0.36 * cos(6.2832 * (h + vec3(0.0, 0.33, 0.67)));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p += (vec2(noise(UV * 9.0), noise(UV * 9.0 + 40.0)) - 0.5) * 0.035; // Nobody draws a perfect line.
	float far = length(p);
	float angle = atan(p.y, p.x);
	vec3 color = vec3(0.0);
	float chalk = 0.0;
	// From the outside in, so the inner petals lie on top.
	for (int i = 3; i >= 0; i--) {
		float ring = float(i);
		float reach = 0.26 + ring * 0.23;
		float turn = angle * petals * 0.5 + ring * 1.5708;
		float petal = reach * (0.52 + 0.48 * pow(abs(cos(turn)), 0.65));
		float inside = smoothstep(petal + 0.008, petal - 0.008, far);
		float line = smoothstep(0.022, 0.008, abs(far - petal));
		float vein = smoothstep(0.10, 0.03, abs(sin(turn))) * inside * step(reach * 0.35, far) * 0.6;
		float drawn = smoothstep(ring * 0.24, ring * 0.24 + 0.24, share + 0.05 * sin(angle * 3.0));
		vec3 tint = pastel(hue + ring * 0.19) * (0.82 + 0.25 * far / reach);
		tint = mix(tint, vec3(0.97), max(line, vein));
		float amount = max(inside * 0.82, line) * drawn;
		color = mix(color, tint, amount);
		chalk = max(chalk, amount);
	}
	float middle = smoothstep(0.115, 0.095, far);
	color = mix(color, vec3(0.98, 0.86, 0.35), middle);
	chalk = max(chalk, middle * step(0.01, share));
	float grain = smoothstep(0.18, 0.62, noise(UV * 190.0) * 0.6 + noise(UV * 70.0 * vec2(1.0, 0.35)) * 0.4);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	ALPHA = chalk * (0.35 + 0.60 * grain) * strength;
}
