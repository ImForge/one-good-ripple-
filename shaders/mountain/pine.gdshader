shader_type spatial;
render_mode cull_disabled;
// One pine, drawn 9,000 times. Every tree gets its place from the graphics card's own
// list (GPU instancing), and its color and its sway from where it stands.

uniform float fresh = 0.0;
uniform float lift = 1.0;              // The plain renderer shows dark greens too dark.
global uniform float wind;

varying float height;
varying float own;
varying vec3 twig;

float speck(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(speck(p), speck(p + vec2(1.0, 0.0)), f.x), mix(speck(p + vec2(0.0, 1.0)), speck(p + vec2(1.0)), f.x), f.y);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	own = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	height = VERTEX.y;
	twig = VERTEX;
	float push = sin(TIME * (1.1 + own * 0.5) + root.x * 0.06 + root.z * 0.04) * 0.5 + 0.35;
	float bend = push * wind * 0.0028 * height * height;
	vec3 world_wind = vec3(0.86, 0.0, 0.5) * bend;
	VERTEX += (world_wind * mat3(MODEL_MATRIX)) / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.01);
	// Branches shiver on their own. COLOR.a says how far out on a branch this is.
	VERTEX.y += sin(TIME * 3.3 + own * 40.0 + VERTEX.x * 3.0) * 0.02 * wind * COLOR.a;
}

void fragment() {
	// Needles: thin streaks that run outward along every branch.
	float turn = atan(twig.z, twig.x);
	float around = turn * 14.0;
	float far = length(twig.xz);
	float close = smoothstep(70.0, 15.0, -VERTEX.z);
	float streak = mix(0.5, speck(vec2(around * 3.0, far * 7.0 + twig.y * 3.0)) * 0.6 + speck(vec2(around * 7.0, far * 15.0)) * 0.4, close);
	// Every branch is a feather: a stem with needles that slant away to both sides.
	float branch = turn * 2.864 + floor(twig.y * 0.95) * 0.37;
	float side = abs(fract(branch) - 0.5) * 2.0;
	float feather = soft(vec2(floor(branch) * 7.0 + side * 1.5, (far * 1.3 - twig.y * 0.6 - side * 0.55) * 11.0));
	streak = mix(streak, mix(feather, streak, 0.35) * mix(1.15, 0.45, side * side), close);
	vec3 color = pow(COLOR.rgb, vec3(2.2)) * mix(0.72, 1.25, own) * mix(0.45, 1.55, streak) * lift;
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// Snow rests on the top of each ring of branches, in clumps, more toward the tips.
	float clump = soft(vec2(around * 0.35 + own * 50.0, twig.y * 1.6)) * 0.6 + soft(vec2(around * 1.3, twig.y * 4.5 + own * 30.0)) * 0.4;
	float snow = smoothstep(0.50 - fresh * 0.30, 0.78 - fresh * 0.30, up.y * 0.55 + COLOR.a * 0.30 + clump * 0.42 - 0.16);
	snow *= smoothstep(0.10, 0.45, COLOR.a) * (FRONT_FACING ? 1.0 : 0.1) * mix(0.72, 1.0, streak);
	ALBEDO = mix(color, vec3(0.78, 0.82, 0.88), snow);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	AO = mix(0.45, 1.0, COLOR.a);
	AO_LIGHT_AFFECT = 0.5;
}
