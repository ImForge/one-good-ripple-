shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A snowflake in a gale. It is stretched along the way it flies, as the eye sees it.

uniform vec3 light : source_color = vec3(0.9, 0.94, 1.0);
uniform vec3 gale = vec3(9.0, -2.4, 4.0);
uniform float size = 0.019;
uniform float stretch = 0.016;

varying float near;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 long_way = normalize(gale);
	vec3 wide_way = normalize(cross(long_way, to_eye));
	vec3 corner = middle + wide_way * VERTEX.x * size + long_way * VERTEX.y * (size + length(gale) * stretch);
	float far = distance(CAMERA_POSITION_WORLD, middle);
	near = smoothstep(1.2, 4.0, far) * COLOR.a;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(corner, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = light;
	ALPHA = smoothstep(1.0, 0.1, dot(p, p)) * 0.8 * near;
}
