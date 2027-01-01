shader_type spatial;
render_mode cull_disabled;
// Curtain cloth that hangs in folds and moves a little in the draft.
//
// One flat grid is shared by every window in the city. This shader folds it, draws it
// aside and lets it sway, so the processor has nothing to do for it.
//   UV.x     0 at the side of the window, 1 at the edge that meets the other half
//   UV.y     0 at the rod, 1 at the bottom
//   COLOR.r  0 for the left half, 1 for the right half
// +Z points into the room. The cloth only ever blows that way, never through the glass.

uniform sampler2D weave : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float wind;                          // 0.2 in fog and 3 in a storm.

instance uniform vec2 size = vec2(1.4, 1.9);        // In meters.
instance uniform vec3 cloth : source_color = vec3(0.8);
instance uniform float drawn = 0.0;                 // 0 is open and 1 is closed.
instance uniform float swing = 0.0;                 // How far the bottom lags behind a pull.

const float FOLDS = 6.0;

varying float fold;                                 // -1 deep in a fold, 1 on top of one.

vec3 hang(vec2 at, float side, float phase, float time) {
	float loose = at.y * at.y;                      // Held at the rod, free at the bottom.
	float strength = 0.70 + 0.35 * min(wind, 3.0);
	// A slow breath of air, with quicker ripples running down the cloth.
	float breath = 0.5 + 0.5 * sin(time * 0.8 + phase + side * 1.3);
	float gust = 0.55 + 0.45 * sin(time * 0.31 + phase * 1.7);
	float ripple = sin(time * 1.9 - at.y * 4.0 + at.x * 3.0 + phase);

	float wide = size.x * mix(0.19, 0.51, drawn);
	float from_side = at.x * wide;
	from_side += loose * (swing + 0.045 * strength * ripple * at.x);
	float x = (side * 2.0 - 1.0) * (size.x * 0.5 - from_side);

	float deep = mix(0.034, 0.018, drawn) * (0.55 + 0.45 * at.y);
	float z = deep * sin(at.x * FOLDS * TAU + phase + at.y * 0.7 + 0.35 * ripple * at.y);
	z += loose * strength * gust * (0.14 * breath + 0.018 * (1.0 + ripple)) * mix(0.45, 1.0, at.x);
	return vec3(x, -at.y * size.y, z);
}

void vertex() {
	vec3 place = MODEL_MATRIX[3].xyz;
	float phase = fract(dot(place, vec3(0.37, 0.73, 0.59))) * TAU;
	float side = COLOR.r;
	vec3 here = hang(UV, side, phase, TIME);
	vec3 across = hang(UV + vec2(0.01, 0.0), side, phase, TIME) - here;
	vec3 down = hang(UV + vec2(0.0, 0.01), side, phase, TIME) - here;
	VERTEX = here;
	vec3 out_of_cloth = cross(down, across);
	NORMAL = normalize(out_of_cloth * (out_of_cloth.z < 0.0 ? -1.0 : 1.0));
	TANGENT = normalize(across);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	fold = sin(UV.x * FOLDS * TAU + phase + UV.y * 0.7);
}

void fragment() {
	// A seam at the bottom, and less light deep in the folds.
	float seam = smoothstep(0.955, 0.96, UV.y) * smoothstep(0.972, 0.967, UV.y);
	ALBEDO = cloth * mix(0.72, 1.0, fold * 0.5 + 0.5) * (1.0 - 0.18 * seam);
	NORMAL_MAP = texture(weave, UV * size * vec2(1.0, 2.5)).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// Daylight behind the cloth shines through it.
	BACKLIGHT = cloth * 0.45;
}
