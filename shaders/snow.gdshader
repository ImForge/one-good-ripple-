shader_type spatial;
render_mode cull_disabled;
// Thick snow: heaps in the corners, snowballs and snowmen. Heaps grow and shrink with
// how much has fallen, which costs nothing because the graphics card does it.

uniform float grows = 0.0;             // 1 for heaps, and 0 for what people made.
global uniform float snow_cover;       // Set by seasons.gd.

varying vec3 place;

float lump(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	vec4 a = fract(sin(vec4(dot(i, vec3(127.1, 311.7, 74.7)), dot(i + vec3(1, 0, 0), vec3(127.1, 311.7, 74.7)),
		dot(i + vec3(0, 1, 0), vec3(127.1, 311.7, 74.7)), dot(i + vec3(1, 1, 0), vec3(127.1, 311.7, 74.7)))) * 43758.5453);
	i.z += 1.0;
	vec4 b = fract(sin(vec4(dot(i, vec3(127.1, 311.7, 74.7)), dot(i + vec3(1, 0, 0), vec3(127.1, 311.7, 74.7)),
		dot(i + vec3(0, 1, 0), vec3(127.1, 311.7, 74.7)), dot(i + vec3(1, 1, 0), vec3(127.1, 311.7, 74.7)))) * 43758.5453);
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	float size = mix(1.0, smoothstep(0.15, 1.0, snow_cover), grows);
	VERTEX.y *= size;
	// Heaps are measured in the world, so neighbors look different. Balls take it along.
	place = mix(VERTEX, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, grows);
}

void fragment() {
	// Heaps in left and right corners are mirrored, which turns their light upside down.
	if (grows > 0.5 && (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y < 0.0) {
		NORMAL = -NORMAL;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float lumps = lump(place * 14.0);
#else
	float lumps = lump(place * 9.0) * 0.6 + lump(place * 31.0) * 0.4;
#endif
	ALBEDO = vec3(0.78, 0.82, 0.88) * mix(0.88, 1.06, lumps);
	ROUGHNESS = 0.88;
	SPECULAR = 0.35;
	// Light goes into snow a little, and comes out blue.
	BACKLIGHT = vec3(0.10, 0.13, 0.17);
}
