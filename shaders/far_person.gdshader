shader_type spatial;
render_mode cull_disabled;
// People in the distance. tools/people/bake_far_people.gd wrote down where every corner
// of a person is in every moment of a walk, and this shader only looks it up. It also
// moves them along their way, so the processor has nothing to do between two corners.

uniform highp sampler2D moments : filter_nearest, repeat_disable;
uniform float stride = 1.3;             // Meters in one round of the walk, two steps.
global uniform highp float crowd_clock; // Seconds, and back to 0 after every ROUND.

const float ROUND = 64.0;              // The same as in far_crowd.gd.
const int ROWS = 32;

// INSTANCE_CUSTOM: when they left the last corner, how fast they go (in their own
// size), and which movement plus where in it they started. COLOR is already their own paint.

varying vec3 paint;

void vertex() {
	float age = mod(crowd_clock - INSTANCE_CUSTOM.x + ROUND, ROUND);
	float speed = INSTANCE_CUSTOM.y;
	int move = int(INSTANCE_CUSTOM.z);
	float part = fract(INSTANCE_CUSTOM.z);
	int first = 0;
	int count = 12;
	float turns = speed / stride;
	if (move == 1) { first = 12; turns = 0.11; }
	if (move == 2) { first = 24; count = 4; turns = 0.07; }
	if (move == 3) { first = 28; count = 4; turns = 0.05; }
	float moment = fract(part + age * turns) * float(count);
	int a = int(moment) % count;
	int b = (a + 1) % count;
	int corner = int(UV.x + 0.5);
	float blend = fract(moment);
	VERTEX = mix(texelFetch(moments, ivec2(corner, first + a), 0).xyz, texelFetch(moments, ivec2(corner, first + b), 0).xyz, blend);
	NORMAL = normalize(texelFetch(moments, ivec2(corner, ROWS + first + a), 0).xyz);
	VERTEX.z -= speed * age;
	paint = COLOR.rgb;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint, vec3(2.2)); // Phones count colors differently.
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
