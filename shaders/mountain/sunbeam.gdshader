shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The phone's version of light in the air of the gorge: soft sheets that lean toward the
// sun. Computers fill the gorge with real volumetric fog instead (gorge_air.gd).

uniform vec3 light : source_color = vec3(1.0, 0.9, 0.7);
uniform float strength = 0.10;

varying vec3 from_eye;

void vertex() {
	from_eye = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	float side = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);
	float long_way = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.35, UV.y);
	// Seen from its edge a sheet would be a line, so it disappears there.
	float facing = abs(dot(normalize(NORMAL), normalize(VERTEX)));
	float drift = 0.75 + 0.25 * sin(UV.x * 21.0 + TIME * 0.35) * sin(UV.x * 9.0 - TIME * 0.22);
	ALBEDO = light;
	ALPHA = side * long_way * drift * smoothstep(0.05, 0.55, facing) * smoothstep(6.0, 30.0, length(from_eye)) * strength;
}
