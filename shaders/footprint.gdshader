shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// A shoe pressed into the snow. It slowly fills up again.

uniform float now = 0.0;
uniform float lasts = 90.0;
global uniform float snow_cover;

varying flat float fresh;

void vertex() {
	fresh = clamp(1.0 - (now - INSTANCE_CUSTOM.x) / lasts, 0.0, 1.0) * smoothstep(0.35, 0.7, snow_cover);
}

void fragment() {
	// A sole and a heel.
	vec2 p = UV * 2.0 - 1.0;
	float sole = length((p - vec2(0.0, -0.32)) * vec2(1.15, 1.65));
	float heel = length((p - vec2(0.0, 0.58)) * vec2(1.45, 2.7));
	float shape = smoothstep(1.0, 0.72, min(sole, heel));
	ALBEDO = vec3(0.30, 0.35, 0.44);
	ROUGHNESS = 0.9;
	ALPHA = shape * fresh * 0.62;
}
