shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// A soft dark patch on the ground. contact_shade.gd lays one under everything that stands.

global uniform float night;
global uniform float snow_cover;

varying float far;

void vertex() {
	far = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
}

void fragment() {
	// Like a pillow: dark under the middle, and gone at the edge.
	vec2 p = abs(UV * 2.0 - 1.0);
	float away = pow(pow(p.x, 3.0) + pow(p.y, 3.0), 1.0 / 3.0);
	float shade = smoothstep(1.0, 0.25, away);
	ALBEDO = mix(vec3(0.0), vec3(0.05, 0.08, 0.14), snow_cover);
	ALPHA = shade * shade * mix(0.62, 0.45, night) * smoothstep(56.0, 30.0, far);
}
