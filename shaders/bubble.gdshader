shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// Soap is thinner than light is long, so every thickness shows another color. You see
// those colors best at the edge, and right through the middle.

varying flat float start;              // So no two bubbles wobble together.

void vertex() {
	start = dot(NODE_POSITION_WORLD, vec3(1.7, 0.9, 2.3));
	float t = TIME * 2.3 + start;
	VERTEX *= 1.0 + 0.045 * sin(t + VERTEX.y * 2.6) + 0.030 * sin(t * 1.4 + VERTEX.x * 3.1);
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float film = edge * 2.4 + UV.y * 2.0 + 0.25 * sin(UV.x * 12.566 + TIME * 0.7 + start);
	vec3 rainbow = 0.5 + 0.5 * cos(6.2832 * (film + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(0.95), rainbow, 0.65);
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	ALPHA = 0.05 + 0.60 * edge;
}
