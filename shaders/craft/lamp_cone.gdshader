shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The light of a street lamp in damp air, for graphics without volumetric fog.

uniform vec3 light : source_color = vec3(1.0, 0.76, 0.50);
uniform float strength = 0.1;

varying float far;

void vertex() {
	far = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	// At its edge you look through less light, so a cone is soft there.
	float facing = abs(dot(normalize(NORMAL), normalize(VERTEX)));
	float down = pow(1.0 - UV.y, 1.6);
	ALBEDO = light;
	ALPHA = smoothstep(0.1, 0.95, facing) * down * smoothstep(0.8, 3.5, far) * strength;
}
