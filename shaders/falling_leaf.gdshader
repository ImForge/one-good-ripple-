shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// A leaf in autumn or a petal in spring, turning over and over on its way down.

global uniform float blossom;

varying flat vec2 pick;
varying float shown;

void vertex() {
	pick = fract(sin(vec2(float(INSTANCE_ID) * 12.9, float(INSTANCE_ID) * 78.2)) * 4375.85);
	float a = TIME * (1.5 + 2.5 * pick.x) + pick.y * 6.283;
	float b = TIME * (0.8 + 1.5 * pick.y) + pick.x * 6.283;
	mat3 turn = mat3(vec3(cos(b), 0.0, -sin(b)), vec3(0.0, 1.0, 0.0), vec3(sin(b), 0.0, cos(b)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
	VERTEX = turn * VERTEX * mix(1.0, 0.45, blossom);
	NORMAL = turn * NORMAL;
	shown = COLOR.a;
}

void fragment() {
	vec2 p = UV - 0.5;
	if (length(p * vec2(1.0, 1.0 + 1.6 * abs(p.x) + 0.5)) > 0.45 || shown < 0.1) {
		discard;
	}
	vec3 leaf = mix(vec3(0.72, 0.33, 0.04), vec3(0.50, 0.09, 0.03), pick.x);
	ALBEDO = mix(leaf, vec3(1.0, 0.72, 0.79), blossom);
	BACKLIGHT = ALBEDO * 0.5;
	ROUGHNESS = 0.8;
}
