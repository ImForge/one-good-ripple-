shader_type spatial;
// Orange leather with the black lines every basketball has.

varying vec3 spot;

void vertex() {
	spot = normalize(VERTEX);
}

void fragment() {
	float lines = min(abs(spot.x), abs(spot.y));
	// Two curves that bend away from each other.
	float bend = abs(length(vec2(spot.x - 1.0, spot.y)) - 0.86);
	lines = min(lines, min(bend, abs(length(vec2(spot.x + 1.0, spot.y)) - 0.86)));
	float soft = fwidth(lines);
	float black = 1.0 - smoothstep(0.022, 0.030 + soft, lines);
	ALBEDO = mix(vec3(0.62, 0.17, 0.035), vec3(0.02), black);
	ROUGHNESS = 0.62;
}
