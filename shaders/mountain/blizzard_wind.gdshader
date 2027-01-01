shader_type particles;
// Moves every snowflake on the graphics card. A flake that leaves the box of air around
// the camera comes back in on the other side, so there is always the same number in
// view, no matter how fast you drive.

uniform vec3 eye = vec3(0.0);
uniform vec3 box = vec3(28.0, 16.0, 28.0);
uniform vec3 gale = vec3(9.0, -2.4, 4.0);
uniform float swirl = 1.0;

float pick(uint number, uint what) {
	uint h = number * 1597334677u + what * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	return float(h >> 8u) / 16777216.0;
}

void start() {
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = eye + (vec3(pick(NUMBER, 1u), pick(NUMBER, 2u), pick(NUMBER, 3u)) - 0.5) * box;
	CUSTOM.x = pick(NUMBER, 4u);
}

void process() {
	float own = CUSTOM.x;
	vec3 p = TRANSFORM[3].xyz;
	vec3 turn = vec3(sin(p.y * 0.6 + TIME * 1.7 + own * 30.0), sin(p.x * 0.5 + TIME * 1.3) * 0.5, cos(p.y * 0.5 - TIME * 1.9 + own * 20.0));
	VELOCITY = gale * mix(0.75, 1.3, own) + turn * swirl;
	p += VELOCITY * DELTA;
	// Modulo, so it also works after you were moved far away at once.
	p = eye + mod(p - eye + box * 0.5, box) - box * 0.5;
	TRANSFORM[3].xyz = p;
	COLOR.a = smoothstep(0.5, 0.36, abs((p.x - eye.x) / box.x)) * smoothstep(0.5, 0.36, abs((p.z - eye.z) / box.z));
}
