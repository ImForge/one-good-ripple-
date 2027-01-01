shader_type spatial;
// A mountain road in winter: two dark tracks where tires go, packed snow between them.
// UV.x runs from one edge (0) to the other (1), and UV.y counts meters along the road.

uniform sampler2D asphalt_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float fresh = 0.0;

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void fragment() {
	float across = UV.x * 8.0 - 4.0;
	float lane = abs(abs(across) - 1.95);          // Distance from the middle of a lane.
	float wander = (grain(vec2(UV.y * 0.07, 1.0)) - 0.5) * 0.5;
	float track = smoothstep(0.52, 0.18, abs(lane - 0.78 + wander * 0.4)); // Left and right tires.
	float clumps = grain(vec2(across * 2.2, UV.y * 0.8)) * 0.6 + grain(vec2(across * 7.0, UV.y * 3.1)) * 0.4;
	float patches = grain(vec2(across * 0.5 + 9.0, UV.y * 0.11));
	float snow = clamp(0.98 - track * (0.55 + patches * 0.65) + (clumps - 0.5) * 1.1 + fresh * 0.55, 0.0, 1.0);
	snow = max(smoothstep(0.25, 0.75, snow) * 0.94, smoothstep(3.2, 3.9, abs(across)));
	vec2 wrap = vec2(across, UV.y) / 4.0;
	vec3 road = texture(asphalt_color, wrap).rgb * 0.62;
	// The yellow line down the middle, where you can still see it.
	float line = smoothstep(0.09, 0.07, abs(across)) * step(0.35, fract(UV.y / 9.0));
	road = mix(road, vec3(0.62, 0.42, 0.06), line * 0.85);
	vec3 white = mix(vec3(0.50, 0.52, 0.56), vec3(0.80, 0.83, 0.87), clumps);
	ALBEDO = mix(road, white, snow);
	// Meltwater in the tracks shines.
	ROUGHNESS = mix(0.34 + 0.35 * clumps, 0.72, snow);
	NORMAL_MAP = texture(asphalt_normal, wrap).rgb;
	NORMAL_MAP_DEPTH = mix(0.7, 1.6, snow);
}
