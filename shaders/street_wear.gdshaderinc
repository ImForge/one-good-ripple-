// What years of cars, weather and repairs do to a street. Used by surface.gdshader.
// Phones use the Compatibility renderer, and get the cheap half: patches and pale slabs,
// but no cracks and stains.

float wear_random(vec2 p) {
	return fract(sin(dot(p, vec2(41.37, 289.13))) * 43758.5453);
}

float wear_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(wear_random(i), wear_random(i + vec2(1.0, 0.0)), f.x),
		mix(wear_random(i + vec2(0.0, 1.0)), wear_random(i + vec2(1.0)), f.x), f.y);
}

// "place" is in meters. Returns how light or dark the asphalt is there.
float road_wear(vec2 place, vec2 blur) {
	float tone = 1.0;
	// Patches where somebody dug up the road and closed it again, with tar around them.
	vec2 turned = mat2(vec2(0.875, 0.484), vec2(-0.484, 0.875)) * place;
	vec2 cell = floor(turned / 9.0);
	float pick = wear_random(cell);
	if (pick < 0.55) {
		vec2 half_size = vec2(0.5 + 1.6 * wear_random(cell + 3.1), 0.4 + 1.0 * wear_random(cell + 5.7));
		vec2 middle = (cell + 0.5) * 9.0 + (vec2(wear_random(cell + 7.9), wear_random(cell + 9.3)) - 0.5) * 4.0;
		vec2 edge = abs(turned - middle) - half_size;
		float outside = max(edge.x, edge.y);
		float soft = max(max(blur.x, blur.y), 0.01);
		tone *= mix(1.0, pick < 0.3 ? 0.66 : 1.30, smoothstep(soft, -soft, outside));
		tone *= mix(1.0, 0.45, smoothstep(0.045 + soft, 0.045, abs(outside)) * smoothstep(0.25, 0.02, max(blur.x, blur.y)));
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Cracks filled with black tar: thin lines that wander about.
	float fade = smoothstep(0.12, 0.01, max(blur.x, blur.y));
	if (fade > 0.0) {
		float field = wear_noise(place * 0.30) + 0.30 * wear_noise(place * 1.3) + 0.08 * wear_noise(place * 6.0);
		float here = smoothstep(0.50, 0.62, wear_noise(place * 0.11 + 31.0));
		tone *= 1.0 - 0.62 * fade * here * smoothstep(0.016, 0.006, abs(field - 0.69));
	}
	// Drops of oil, and the gray dust between them.
	float oil = smoothstep(0.74, 0.90, wear_noise(place * 1.1 + 11.0) * 0.75 + wear_noise(place * 4.3) * 0.25);
	tone *= mix(1.0, 0.55, oil) * mix(0.90, 1.10, wear_noise(place * 0.07));
#endif
	return tone;
}

// "slab" counts the sidewalk's squares. Returns how light or dark the concrete is.
vec3 sidewalk_wear(vec2 slab, vec2 place, vec2 blur) {
	vec2 number = floor(slab);
	vec2 p = fract(slab);
	float pick = wear_random(number);
	// Squares that were replaced are paler, old ones darker.
	float tone = mix(0.84, 1.10, pick) * (pick > 0.93 ? 1.14 : 1.0);
	vec3 color = mix(vec3(1.0, 0.985, 0.95), vec3(0.96, 0.99, 1.02), wear_random(number + 4.0));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	float fade = smoothstep(0.10, 0.008, max(blur.x, blur.y));
	if (wear_random(number + 8.0) < 0.16 && fade > 0.0) {
		// One crack from edge to edge.
		float turn = wear_random(number + 2.0) * 6.283;
		vec2 along = vec2(cos(turn), sin(turn));
		float off = dot(p - 0.5, vec2(-along.y, along.x)) + (wear_noise(place * 2.6) - 0.5) * 0.24 + (wear_noise(place * 13.0) - 0.5) * 0.05;
		tone *= 1.0 - 0.60 * fade * smoothstep(0.011, 0.003, abs(off));
	}
	// Spilled coffee, rain water and the rest.
	float stain = smoothstep(0.66, 0.84, wear_noise(place * 0.85 + 5.0) * 0.7 + wear_noise(place * 3.7) * 0.3);
	tone *= mix(1.0, 0.74, stain);
#endif
	return color * tone;
}
