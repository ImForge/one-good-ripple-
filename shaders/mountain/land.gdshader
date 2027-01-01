shader_type spatial;
render_mode cull_back;
// The mountains. The mesh that comes in is completely flat. vertex() looks up how high
// the ground is and pushes every corner up to that height: that is displacement.
// fragment() then decides what covers each spot. Snow only stays where the slope is
// gentle enough to hold it, and bare rock shows on the steep walls: slope masking.

uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform sampler2D look_map : filter_linear, repeat_disable; // Lean x, lean z, near a road, open sky.
uniform sampler2D stone_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float fresh = 0.0;             // Snow that fell in the last blizzard.
uniform float rest_from = 0.62;        // Steeper than this (1 is flat), no snow can rest...
uniform float rest_fully = 0.80;       // ...and flatter than this, it covers everything.
uniform bool is_simple = false;        // Phones skip the small bumps.

const float HALF = 512.0;
const float STEP = 2.0;
const float SIDE = 513.0;

varying vec3 spot;

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void vertex() {
	vec2 flat_spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 cell = clamp(ivec2(round((flat_spot + HALF) / STEP)), ivec2(0), ivec2(int(SIDE) - 1));
	float height = texelFetch(height_map, cell, 0).r;
	// Corners marked with UV.y hang down a little, and hide the cracks between two
	// pieces of land drawn with different detail.
	VERTEX.y = height - UV.y * 9.0;
	spot = vec3(flat_spot.x, height, flat_spot.y);
}

void fragment() {
	vec2 uv = ((spot.xz + HALF) / STEP + 0.5) / SIDE;
	vec4 look = texture(look_map, uv);
	vec2 lean = look.rg * 2.0 - 1.0;
	vec3 normal = normalize(vec3(lean.x, sqrt(max(1.0 - dot(lean, lean), 0.02)), lean.y));

	// Rock, wrapped around the walls from two sides.
	vec3 share = pow(abs(normal), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec2 from_x = spot.zy / 17.0;
	vec2 from_z = spot.xy / 17.0;
	vec2 from_y = spot.xz / 17.0;
	vec3 rock = texture(stone_color, from_x).rgb * share.x + texture(stone_color, from_z).rgb * share.z + texture(stone_color, from_y).rgb * share.y;
	float broad = grain(spot.xz * 0.05 + spot.y * 0.03);
	// Layers in the stone, slightly tilted.
	float warp = grain(spot.xz * 0.11 + spot.y * 0.07) * 5.0;
	float layer = grain(vec2(spot.y * 0.16 + spot.x * 0.03 + warp * 0.5, 3.0)) * 0.7 + grain(vec2(spot.y * 0.7 + warp * 1.3, spot.x * 0.05 + spot.z * 0.05)) * 0.3;
	rock *= mix(vec3(0.26, 0.27, 0.32), vec3(0.62, 0.58, 0.55), layer) * mix(0.65, 1.15, broad);

	vec3 bumps = vec3(0.0);
	float gone = smoothstep(150.0, 40.0, -VERTEX.z);
	if (!is_simple) {
		vec2 bump_x = texture(stone_normal, from_x * 1.9).rg * 2.0 - 1.0;
		vec2 bump_z = texture(stone_normal, from_z * 1.9).rg * 2.0 - 1.0;
		bumps = vec3(bump_z.x * share.z, -(bump_x.y * share.x + bump_z.y * share.z), bump_x.x * share.x) * 1.4;
	}

	// Slope masking: how flat it is here, with a ragged edge.
	float edge = (grain(spot.xz * 0.45 + spot.y * 0.2) - 0.5) * 0.20 + (grain(spot.xz * 2.3) - 0.5) * 0.10 * gone;
	float flatness = normal.y + edge + bumps.y * 0.05;
	float snow = smoothstep(rest_from - fresh * 0.10, rest_fully - fresh * 0.10, flatness);

	// Wind draws soft waves into the snow.
	float waves = sin(spot.x * 0.9 + spot.z * 0.5 + grain(spot.xz * 0.22) * 7.0) * 0.5 + 0.5;
	vec3 white = mix(vec3(0.70, 0.77, 0.88), vec3(0.84, 0.86, 0.89), 0.45 + 0.55 * waves);
	white *= 0.86 + 0.14 * broad;
	// Close to the road it is grayer.
	white = mix(white, vec3(0.66, 0.67, 0.69), look.b * 0.42 * grain(spot.xz * 0.8));
	vec2 drift = vec2(grain(spot.xz * 1.6 + 0.4) - grain(spot.xz * 1.6), grain(spot.xz * 1.6 + vec2(0.0, 0.4)) - grain(spot.xz * 1.6)) * gone;

	vec3 tilted = normalize(normal + bumps * (1.0 - snow) + vec3(drift.x, 0.0, drift.y) * 0.42 * snow);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilted, 0.0)).xyz);
	ALBEDO = mix(rock, white, snow);
	ROUGHNESS = mix(0.86, 0.62, snow);
	SPECULAR = mix(0.35, 0.45, snow);
	// Single crystals that catch the sun.
	if (!is_simple) {
		float crystal = fract(sin(dot(floor(spot.xz * 34.0), vec2(12.9898, 78.233))) * 43758.5453);
		ROUGHNESS = mix(ROUGHNESS, 0.16, snow * step(0.985, crystal) * smoothstep(26.0, 6.0, -VERTEX.z));
	}
	AO = look.a;
	AO_LIGHT_AFFECT = 0.35;
}
