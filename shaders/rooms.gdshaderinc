// Fakes a furnished room behind a window without building one.
//
// For every pixel of glass, it works out where your line of sight would hit the
// back wall, side walls, floor or ceiling of an imaginary box, and colors that.

float room_random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// "spot" is where you look, in meters from the room's lower left corner.
// "sight" is the direction you look: x right, y up, z into the room.
vec3 room_color(vec2 spot, vec2 room_size, vec3 sight, vec2 id) {
	float depth = 3.0 + 2.5 * room_random(id + 3.1);
	vec3 size = vec3(room_size, depth);
	vec3 start = vec3(spot, 0.0);
	sight.z = max(sight.z, 0.02);
	vec3 away = mix(-start, size - start, step(0.0, sight)) / (sight + vec3(1e-5) * sign(sight + 1e-6));
	float reach = min(min(away.x, away.y), away.z);
	vec3 hit = start + sight * reach;

	float pick = room_random(id + 7.7);
	vec3 paint = mix(vec3(0.62, 0.56, 0.46), vec3(0.42, 0.50, 0.52), pick);
	paint = mix(paint, vec3(0.62, 0.40, 0.30), step(0.8, pick));
	vec3 color = paint;
	if (reach == away.z) {
		// The back wall gets a picture and a dark piece of furniture.
		vec2 p = hit.xy / room_size;
		vec2 picture = abs(p - vec2(0.3 + 0.4 * pick, 0.6)) - vec2(0.12, 0.10);
		color = mix(color, vec3(room_random(id), room_random(id + 1.0), room_random(id + 2.0)) * 0.5, step(max(picture.x, picture.y), 0.0));
		color = mix(color, vec3(0.16, 0.10, 0.07), step(p.y, 0.16 + 0.22 * room_random(id + 5.0)) * step(0.35, room_random(vec2(floor(p.x * 3.0), id.x + id.y))));
	} else if (reach == away.y) {
		color = sight.y > 0.0 ? vec3(0.75) : vec3(0.26, 0.16, 0.10);
	} else {
		color *= 0.8;
	}
	// Daylight fades toward the back of the room.
	return color * mix(1.0, 0.25, clamp(hit.z / depth, 0.0, 1.0));
}

// Like room_color, but with rows of shelves full of things for sale.
vec3 shop_color(vec2 spot, vec2 room_size, vec3 sight, vec2 id) {
	float depth = 4.5;
	vec3 size = vec3(room_size, depth);
	vec3 start = vec3(spot, 0.0);
	sight.z = max(sight.z, 0.02);
	vec3 away = mix(-start, size - start, step(0.0, sight)) / (sight + vec3(1e-5) * sign(sight + 1e-6));
	float reach = min(min(away.x, away.y), away.z);
	vec3 hit = start + sight * reach;
	vec3 color;
	if (reach == away.y) {
		color = sight.y > 0.0 ? vec3(0.80) : vec3(0.30, 0.24, 0.18);
	} else {
		// Side walls and the back wall all carry shelves.
		vec2 p = vec2(reach == away.z ? hit.x : hit.z, hit.y);
		vec2 cell = vec2(floor(p.x / 0.17), floor(p.y / 0.42));
		vec2 q = vec2(fract(p.x / 0.17), fract(p.y / 0.42));
		float pick = room_random(cell + id);
		color = vec3(0.50, 0.44, 0.36);
		if (p.y < 2.35) {
			vec3 goods = 0.45 + 0.35 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + pick));
			goods = mix(goods, vec3(0.75, 0.70, 0.60), 0.35);
			float here = step(0.10, q.x) * step(q.x, 0.92) * step(q.y, 0.45 + 0.40 * room_random(cell + id + 4.0)) * step(0.12, pick);
			color = mix(vec3(0.14, 0.11, 0.09), goods, here);
			color = mix(color, vec3(0.42, 0.31, 0.21), step(0.92, q.y));
		}
	}
	return color * mix(0.95, 0.45, clamp(hit.z / depth, 0.0, 1.0));
}

// Some windows have their blind pulled down, some have curtains, some neither.
vec4 curtains(vec2 pane, vec2 id) {
	float kind = room_random(id + 11.3);
	vec3 cloth = mix(vec3(0.80, 0.77, 0.70), vec3(0.45, 0.32, 0.28), step(0.75, room_random(id + 13.0)));
	float folds = 0.82 + 0.18 * sin(pane.x * 60.0);
	if (kind < 0.35) {
		return vec4(cloth * 0.95, step(1.0 - 0.75 * room_random(id + 17.0), pane.y));
	}
	if (kind < 0.65) {
		return vec4(cloth * folds, step(0.27, abs(pane.x - 0.5)));
	}
	return vec4(0.0);
}
