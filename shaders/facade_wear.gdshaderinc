// What rain, soot and bricklayers do to a wall. Used by facade.gdshader. Phones use the
// Compatibility renderer, and only get the streaks under the roof.

float wall_random(vec2 p) {
	return fract(sin(dot(p, vec2(27.17, 91.71))) * 43758.5453);
}

float wall_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(wall_random(i), wall_random(i + vec2(1.0, 0.0)), f.x),
		mix(wall_random(i + vec2(0.0, 1.0)), wall_random(i + vec2(1.0)), f.x), f.y);
}

// "place" is meters along the wall and up. "p" is the place inside one window's part of
// the wall, from 0 to 1. "top" is how many floors are still above.
vec3 facade_wear(vec3 wall, vec2 place, vec2 p, float top, float seed, bool has_windows) {
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Repairs in bricks that never quite match.
	vec2 cell = floor(place / vec2(3.7, 2.9) + seed * 37.0);
	float repair = smoothstep(0.52, 0.56, wall_noise(place * 0.55 + seed * 90.0)) * step(0.72, wall_random(cell));
	wall = mix(wall, wall * vec3(1.22, 1.14, 1.06), repair * 0.55);
	// Whole walls are a little lighter here and darker there.
	wall *= mix(0.88, 1.10, wall_noise(place * 0.16 + seed * 50.0));
#endif
	// Dark streaks under the parapet, where rain runs over the edge.
	float streaks = wall_noise(vec2(place.x * 2.4, place.y * 0.11));
	wall *= 1.0 - 0.42 * smoothstep(0.35, 0.85, streaks) * smoothstep(1.4, -0.25, top);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (has_windows) {
		// Rain drips off both ends of every window sill.
		float drop = smoothstep(0.235, 0.20, p.y) * smoothstep(-0.12, 0.20, p.y);
		float ends = smoothstep(0.075, 0.0, abs(abs(p.x - 0.5) - 0.20));
		wall *= 1.0 - 0.34 * drop * ends * (0.35 + 0.65 * wall_noise(vec2(place.x * 9.0, place.y * 0.6)));
	}
#endif
	return wall;
}
