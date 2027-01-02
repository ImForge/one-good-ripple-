// Every place where something hit this car. damage.gd fills these in, in meters and as
// seen from the car: the front is +Z and the ground is 0.
#define MOST_MARKS 10
uniform vec4 mark_at[MOST_MARKS];      // Where, and how far it reaches.
uniform vec4 mark_way[MOST_MARKS];     // Which way the thing slid along, and how bad it is (0 to 1).
uniform vec4 mark_paint[MOST_MARKS];   // The other car's paint, and how much of it stuck.
uniform int mark_count = 0;
uniform mat4 to_car = mat4(1.0);       // Doors and lids have their own middle.

float mark_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}
