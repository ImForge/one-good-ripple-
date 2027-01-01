shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Sunlight between trees on phones: one soft sheet that leans toward the sun. Computers
// have real volumetric fog instead (scripts/craft/city_air.gd).

uniform vec3 light : source_color = vec3(1.0, 0.9, 0.7);
uniform float strength = 0.12;

varying float far;

void vertex() {
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float side = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);
	float long_way = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.45, UV.y);
	float rays = 0.65 + 0.35 * sin(UV.x * 17.0 + TIME * 0.3) * sin(UV.x * 7.0 - TIME * 0.19);
	ALBEDO = light;
	ALPHA = side * long_way * rays * smoothstep(4.0, 12.0, far) * strength;
}
