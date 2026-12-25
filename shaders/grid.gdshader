shader_type spatial;
// Paints a 1 meter grid on any surface, so you can judge speed and distance.

uniform vec3 base_color : source_color = vec3(0.6);
uniform float line_width = 0.02;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float grid(vec2 p) {
	// Distance to the nearest whole-meter line, softened by the pixel size.
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 soft = fwidth(p);
	vec2 line = 1.0 - smoothstep(vec2(line_width), vec2(line_width) + soft * 1.5, d);
	// Fade out far away, where lines would shimmer.
	return max(line.x, line.y) * (1.0 - smoothstep(0.2, 0.6, max(soft.x, soft.y)));
}

void fragment() {
	// Look at the surface from whichever side it faces most.
	vec3 n = abs(world_normal);
	vec2 p = world_position.xz;
	if (n.x > n.y && n.x > n.z) {
		p = world_position.zy;
	} else if (n.z > n.y) {
		p = world_position.xy;
	}
	ALBEDO = mix(base_color, base_color * 0.6, grid(p));
	ROUGHNESS = 0.9;
}
