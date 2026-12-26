shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// One falling drop, seen as a thin pale streak. Drops right in front of your eyes
// are left out, and so are those inside the car you sit in.

uniform float clear_radius = 0.5;
global uniform float night;

varying float distance_to_eye;

void vertex() {
	distance_to_eye = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float ends = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = mix(vec3(0.80, 0.85, 0.90), vec3(0.36, 0.40, 0.50), night);
	ALPHA = middle * ends * 0.62 * smoothstep(clear_radius, clear_radius + 0.8, distance_to_eye) * smoothstep(24.0, 12.0, distance_to_eye);
}
