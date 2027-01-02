shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/car_coat.gdshaderinc"
// Carbon fiber: black threads woven over and under each other, below clear lacquer.

uniform float threads = 110.0;         // Per meter.
varying vec2 weave;
varying vec3 spot;

void vertex() {
	vec3 n = abs(NORMAL);
	weave = n.y > max(n.x, n.z) ? VERTEX.xz : n.x > n.z ? VERTEX.zy : VERTEX.xy;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = weave * threads;
	vec2 cell = floor(p);
	vec2 at = fract(p) - 0.5;
	float over = mod(cell.x + cell.y * 1.0, 4.0) < 2.0 ? 1.0 : 0.0; // A twill goes over two, under two.
	float bend = over > 0.5 ? at.x : at.y;
	float fine = clamp(1.0 - (fwidth(p.x) + fwidth(p.y)) * 0.8, 0.0, 1.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 way = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float light = mix(0.5, over * 0.75 + 0.12 - bend * bend * 0.9, fine);
	ALBEDO = vec3(0.012) + vec3(0.050, 0.052, 0.056) * light;
	SPECULAR = 0.22;
	ROUGHNESS = 0.38;
	EMISSION = mirrored_street(way, spot) * (0.03 + 0.5 * pow(1.0 - facing, 5.0));
}
