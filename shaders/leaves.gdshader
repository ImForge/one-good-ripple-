shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Tree leaves: flat cards that sway in the wind and let some sunlight through.

uniform sampler2D leaf_map : source_color, filter_linear_mipmap;
uniform float sway = 0.07;
global uniform float wind;             // 0.2 in fog and 3 in a storm.

varying vec3 round_normal;
varying vec3 leaf_tint;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	ALBEDO = leaf.rgb * leaf_tint;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(round_normal, 0.0)).xyz);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = leaf.rgb * leaf_tint * 0.7;
}
