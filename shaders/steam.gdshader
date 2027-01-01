shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Steam that rises from a manhole. New York heats its houses with it.

global uniform float night;
global uniform float wind;

varying float start;

float lump(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void vertex() {
	// Always turned toward you, but never tilted.
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 look = normalize((CAMERA_POSITION_WORLD - middle) * vec3(1.0, 0.0, 1.0) + vec3(0.0001, 0.0, 0.0));
	vec3 side = vec3(look.z, 0.0, -look.x);
	float high = 1.0 - UV.y;
	float gust = (sin(TIME * 0.5 + middle.x) * 0.5 + 0.7) * wind;
	VERTEX = side * VERTEX.x * mix(0.35, 1.0, high) + vec3(gust * 0.9, 0.0, gust * 0.5) * high * high + vec3(0.0, VERTEX.y, 0.0);
	start = fract(middle.x * 0.37 + middle.z * 0.71) * 50.0;
}

void fragment() {
	float high = 1.0 - UV.y;
	vec2 p = vec2(UV.x * 2.2, UV.y * 3.0 + TIME * 0.55 + start);
	float cloud = lump(p * 1.5) * 0.55 + lump(p * 3.3 + 7.0) * 0.30 + lump(p * 7.1) * 0.15;
	float edge = 1.0 - smoothstep(0.15, 0.95, abs(UV.x * 2.0 - 1.0));
	float body = smoothstep(0.30, 0.75, cloud) * edge * smoothstep(0.0, 0.10, high) * (1.0 - smoothstep(0.25, 1.0, high));
	ALBEDO = mix(vec3(0.92, 0.94, 0.96), vec3(0.36, 0.35, 0.36), night);
	// Thinner when you walk through it.
	ALPHA = body * 0.55 * smoothstep(0.6, 3.0, -VERTEX.z);
}
