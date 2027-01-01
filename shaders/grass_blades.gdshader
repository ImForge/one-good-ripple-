shader_type spatial;
render_mode cull_disabled;
// Blades of grass that bend in the wind and shrink into the ground far away, so you
// never see them pop up.

uniform float grown_until = 14.0;      // Meters. Farther away they get shorter.
uniform float gone_at = 30.0;
global uniform float wind;
global uniform float wet;
global uniform float snow_cover;

varying float high;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	high = UV.y;
	float size = 1.0 - smoothstep(grown_until, gone_at, distance(root.xz, CAMERA_POSITION_WORLD.xz));
	VERTEX.y *= size * (1.0 - snow_cover * 0.45); // Snow presses it down.
	float gust = sin(TIME * 1.1 + root.x * 0.35 + root.z * 0.22) * 0.5 + 0.5;
	float bend = high * high * (0.015 + 0.045 * wind * gust) * size;
	VERTEX.x += bend + sin(TIME * 3.1 + root.x * 5.0 + root.z * 3.0) * bend * 0.4;
	VERTEX.z += bend * 0.5;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.25));
}

void fragment() {
	// Dark at the root, where the other blades take the light.
	ALBEDO = COLOR.rgb * mix(0.55, 1.35, high) * mix(1.0, 0.75, wet) * mix(vec3(1.0), vec3(2.6, 1.9, 1.9), snow_cover); // Dry in winter.
	ROUGHNESS = mix(0.85, 0.45, wet);
	SPECULAR = 0.25;
	BACKLIGHT = COLOR.rgb * 0.35 * high;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
