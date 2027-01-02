// What a shiny car mirrors in a street: sky above, a row of houses around it, and the
// dark road below. Real reflections would mean drawing the city six more times. These are
// made up, but they slide over the metal as the car moves, and they work on a phone.

global uniform vec4 sky_top : source_color;
global uniform vec4 sky_horizon : source_color;
global uniform float night;

float coat_random(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// "way" is where the mirrored light comes from and "spot" where we are, both in the world.
vec3 mirrored_street(vec3 way, vec3 spot) {
	vec3 sky = mix(sky_horizon.rgb, sky_top.rgb, pow(clamp(way.y, 0.0, 1.0), 0.55));
	// Two walls, 11 meters to each side of whatever street this is.
	float turn = atan(way.x, way.z) * 5.0 + dot(spot.xz, vec2(0.10, 0.07));
	float house = floor(turn);
	float gap = fract(turn);
	float tall = 0.20 + 0.34 * coat_random(house);
	tall *= smoothstep(0.0, 0.03, gap) * smoothstep(1.0, 0.97, gap);
	vec3 wall = mix(vec3(0.30, 0.20, 0.16), vec3(0.36, 0.34, 0.31), coat_random(house + 7.0)) * sky_horizon.rgb;
	// Rows of windows: dark by day, and some of them lit at night.
	vec2 pane = vec2(gap * 6.0, way.y * 26.0);
	float window = step(0.3, fract(pane.x)) * step(fract(pane.x), 0.75) * step(0.35, fract(pane.y));
	float lit = step(0.62, coat_random(house * 13.0 + floor(pane.x) * 3.7 + floor(pane.y) * 9.1));
	// On strongly bent metal the windows get too small to see.
	window *= clamp(1.0 - (fwidth(pane.x) + fwidth(pane.y)) * 1.2, 0.0, 1.0);
	wall = mix(wall, mix(wall * 0.55, vec3(0.75, 0.48, 0.20) * lit, night), window);
	float soft = fwidth(way.y) + 0.012;
	vec3 color = mix(sky, wall, smoothstep(tall + soft, tall - soft, way.y));
	vec3 road = sky_horizon.rgb * 0.10 + vec3(0.008);
	return mix(color, road, smoothstep(soft, -soft * 2.0, way.y));
}
