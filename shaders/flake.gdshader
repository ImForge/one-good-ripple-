shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// One snowflake: a soft dot. Right in front of your eyes they are left out, and so are
// those inside the car you sit in.

uniform float clear_radius = 0.5;
global uniform float night;

varying float distance_to_eye;

void vertex() {
	distance_to_eye = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float dot_shape = smoothstep(0.5, 0.15, length(UV - 0.5));
	ALBEDO = mix(vec3(0.93, 0.95, 0.98), vec3(0.42, 0.45, 0.54), night);
	ALPHA = dot_shape * COLOR.a * 0.9 * smoothstep(clear_radius, clear_radius + 0.8, distance_to_eye) * smoothstep(22.0, 13.0, distance_to_eye);
}
