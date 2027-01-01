shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Tree leaves: flat cards that sway in the wind and let some sunlight through.

uniform sampler2D leaf_map : source_color, filter_linear_mipmap;
uniform float sway = 0.07;
global uniform float wind;             // 0.2 in fog and 3 in a storm.
global uniform float blossom;          // Spring. All of these are set by seasons.gd.
global uniform float autumn;
global uniform float bare;             // The share of leaves that have fallen.
global uniform float snow_cover;

varying vec3 round_normal;
varying vec3 leaf_tint;
varying flat vec2 tree;                // Two random numbers, the same for the whole tree.

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tree = fract(sin(vec2(dot(MODEL_MATRIX[3].xz, vec2(12.9, 78.2)), dot(MODEL_MATRIX[3].xz, vec2(39.3, 11.1)))) * 4375.85);
	// Every card of leaves is six corners. Fallen cards shrink to nothing, and some
	// trees lose them earlier than others.
	float card = fract(sin(float(VERTEX_ID / 6) * 91.7 + tree.x * 50.0) * 4375.85);
	if (card * 0.7 + tree.y * 0.3 < bare * 1.01) {
		VERTEX = vec3(0.0);
	}
	float force = sway * (0.6 + wind * 0.75);
	float gust = sin(TIME * 0.7 + place.x * 0.12 + place.z * 0.09) * 0.6 + 0.4;
	VERTEX.x += sin(TIME * 1.7 + place.x + place.y) * force * gust;
	VERTEX.z += cos(TIME * 1.3 + place.z + place.y * 1.3) * force * gust;
	// Lit as if the whole tree were one soft ball, not many flat cards.
	round_normal = NORMAL;
	leaf_tint = COLOR.rgb;
}

void fragment() {
	vec4 leaf = texture(leaf_map, UV);
	vec3 color = leaf.rgb * leaf_tint;
	if (autumn > 0.0) {
		vec3 gold = mix(vec3(1.0, 0.52, 0.06), vec3(1.0, 0.24, 0.03), smoothstep(0.2, 0.7, tree.x));
		gold = mix(gold, vec3(0.75, 0.07, 0.03), smoothstep(0.75, 0.9, tree.x));
		// Not all trees turn at the same time.
		color = mix(color, dot(color, vec3(0.5, 1.6, 0.4)) * gold, smoothstep(tree.y * 0.5, tree.y * 0.5 + 0.5, autumn) * 0.92);
	}
	if (blossom > 0.0) {
		vec3 petals = mix(vec3(1.0, 0.50, 0.64), vec3(1.0, 0.86, 0.88), step(0.5, tree.y));
		float light = clamp(dot(color, vec3(1.0, 3.2, 1.0)), 0.25, 0.9);
		color = mix(color * mix(vec3(1.0), vec3(1.25, 1.25, 0.8), blossom), petals * light, step(tree.x, 0.34) * blossom * 0.92);
	}
	ALBEDO = color;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(round_normal, 0.0)).xyz);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = color * 0.7;
}
