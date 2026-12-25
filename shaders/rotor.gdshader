shader_type spatial;
// The faint, flickering disc of a fast rotor.
render_mode unshaded, cull_disabled, shadows_disabled;

varying vec2 spot;

void vertex() {
	spot = VERTEX.xz;
}

void fragment() {
	float angle = atan(spot.y, spot.x);
	float streaks = pow(0.5 + 0.5 * sin(angle * 3.0 + TIME * 23.0), 6.0);
	float edge = smoothstep(4.70, 4.55, length(spot)) * smoothstep(0.1, 0.8, length(spot));
	float tip = smoothstep(4.25, 4.35, length(spot));
	ALBEDO = mix(vec3(0.10), vec3(0.85, 0.68, 0.18), tip);
	ALPHA = edge * (0.10 + 0.20 * streaks + 0.10 * tip);
}
