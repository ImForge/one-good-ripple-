shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://shaders/car_coat.gdshaderinc"
// Car windows: clear when you look straight through, and a mirror when you look along them.

uniform vec3 tint : source_color = vec3(0.03, 0.045, 0.05);
uniform float darkness = 0.22;
varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine = 0.05 + 0.95 * pow(1.0 - facing, 5.0);
	// From the driver's seat you want to see the road, not your own dashboard.
	shine *= FRONT_FACING ? 1.0 : 0.12;
	vec3 way = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float dark = FRONT_FACING ? darkness : darkness * 0.35;
	ALBEDO = tint;
	ROUGHNESS = 0.05;
	SPECULAR = 0.4;
	EMISSION = mirrored_street(way, spot) * shine / max(mix(dark, 1.0, shine), 0.05);
	ALPHA = mix(dark, 1.0, shine);
}
