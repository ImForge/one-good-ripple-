shader_type spatial;
render_mode unshaded, shadows_disabled;
// Draws nothing. All corners land on one spot outside the picture, so no dot is ever
// colored. garments.gd uses it for the jacket you are not wearing right now.

void vertex() {
	POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
}
