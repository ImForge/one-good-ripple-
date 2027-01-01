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

// What stands along the walls of a shop. "p" is the place on the wall in meters, and
// "kind" is what they sell, in the same order as SHOPS in facade_details.gd.
vec3 shop_wall(vec2 p, vec2 id, int kind) {
	vec3 wall = kind == 4 ? vec3(0.72, 0.78, 0.80) : kind == 6 ? vec3(0.34, 0.15, 0.10) : kind == 0 ? vec3(0.66, 0.55, 0.40) : vec3(0.50, 0.44, 0.36);
	if (kind == 6) {
		// A place to eat: lamps, pictures, and tables with people's plates.
		vec2 cell = vec2(floor(p.x / 1.3), 0.0);
		vec2 q = vec2(fract(p.x / 1.3), p.y);
		float pick = room_random(cell + id);
		vec2 frame = abs(q - vec2(0.5, 1.75)) - vec2(0.17, 0.24);
		wall = mix(wall, vec3(0.55, 0.42, 0.25) * (0.5 + pick), step(max(frame.x, frame.y), 0.0));
		wall += vec3(1.0, 0.62, 0.28) * smoothstep(0.42, 0.0, distance(q * vec2(1.3, 1.0), vec2(0.65, 2.35))) * 0.8;
		wall = mix(wall, vec3(0.86, 0.82, 0.74), step(abs(q.x - 0.5), 0.34) * step(abs(p.y - 0.78), 0.035));
		return mix(wall, vec3(0.10, 0.06, 0.04), step(p.y, 0.74) * step(abs(abs(q.x - 0.5) - 0.22), 0.07));
	}
	if (kind == 2) {
		// Clothes on two rails.
		float row = floor(p.y / 1.12);
		vec2 q = vec2(fract(p.x / 0.11), fract(p.y / 1.12));
		float pick = room_random(vec2(floor(p.x / 0.11), row) + id);
		vec3 cloth = mix(vec3(0.10, 0.11, 0.16), 0.40 + 0.30 * cos(6.283 * (vec3(0.05, 0.40, 0.70) + pick * 1.7)), step(0.35, pick));
		float hangs = step(0.95 - 0.55 - 0.25 * room_random(vec2(pick, row)), q.y) * step(q.y, 0.90) * step(0.08, q.x) * step(p.y, 2.24);
		wall = mix(wall, cloth * (0.7 + 0.5 * q.x), hangs);
		return mix(wall, vec3(0.75), step(abs(q.y - 0.92), 0.012) * step(p.y, 2.24));
	}
	if (kind == 5) {
		// Buckets full of flowers, on steps.
		vec2 size = vec2(0.24, 0.40);
		vec2 cell = floor(p / size);
		vec2 q = fract(p / size);
		float pick = room_random(cell + id);
		vec3 bloom = pick < 0.25 ? vec3(0.70, 0.10, 0.12) : pick < 0.50 ? vec3(0.88, 0.52, 0.60) : pick < 0.70 ? vec3(0.90, 0.72, 0.18) : pick < 0.86 ? vec3(0.90, 0.88, 0.82) : vec3(0.46, 0.30, 0.62);
		vec3 color = mix(wall, vec3(0.10, 0.24, 0.08), step(q.y, 0.72));
		vec2 dots = fract(q * vec2(3.0, 4.0)) - 0.5;
		color = mix(color, bloom, step(length(dots), 0.42) * step(0.40, q.y));
		color = mix(color, vec3(0.30, 0.33, 0.35), step(q.y, 0.30) * step(abs(q.x - 0.5), 0.40));
		return p.y < 2.0 ? color : wall;
	}
	// The others have shelves, with very different things on them.
	vec2 size = kind == 0 ? vec2(0.27, 0.40) : kind == 3 ? vec2(0.36, 0.36) : kind == 4 ? vec2(0.12, 0.30) : vec2(0.07, 0.36);
	vec2 cell = floor(p / size);
	vec2 q = fract(p / size);
	float pick = room_random(cell + id);
	vec3 wood = kind == 4 ? vec3(0.88, 0.90, 0.92) : kind == 0 ? vec3(0.56, 0.40, 0.25) : vec3(0.34, 0.24, 0.16);
	vec3 color = kind == 4 ? vec3(0.60, 0.66, 0.70) : vec3(0.15, 0.12, 0.09);
	vec3 goods;
	float here;
	if (kind == 0) { // Bread and cakes.
		goods = mix(vec3(0.62, 0.36, 0.14), vec3(0.88, 0.70, 0.44), pick);
		goods = mix(goods, vec3(0.92, 0.66, 0.70), step(0.86, pick));
		here = step(length((q - vec2(0.5, 0.18)) * vec2(1.0, 1.35)), 0.40) * step(0.05, q.y);
	} else if (kind == 3) { // Crates of fruit, sorted by color.
		goods = pick < 0.22 ? vec3(0.62, 0.09, 0.06) : pick < 0.42 ? vec3(0.86, 0.42, 0.07) : pick < 0.60 ? vec3(0.84, 0.70, 0.16) : pick < 0.82 ? vec3(0.30, 0.46, 0.12) : vec3(0.30, 0.13, 0.26);
		vec2 dots = fract(q * vec2(4.0, 4.0)) - 0.5;
		here = step(length(dots), 0.48) * step(q.y, 0.62);
	} else if (kind == 4) { // Small boxes and bottles.
		goods = mix(vec3(0.92, 0.94, 0.96), 0.5 + 0.4 * cos(6.283 * (vec3(0.55, 0.40, 0.25) + pick)), step(0.45, pick));
		here = step(0.14, q.x) * step(q.x, 0.86) * step(q.y, 0.35 + 0.4 * room_random(cell + 3.0));
	} else { // The backs of books and records.
		goods = 0.27 + 0.17 * cos(6.283 * (vec3(0.0, 0.25, 0.55) + pick * 1.3));
		here = step(0.08, q.x) * step(q.y, 0.62 + 0.26 * room_random(cell + id + 4.0)) * step(0.06, pick);
	}
	color = mix(color, goods, here);
	color = mix(color, wood, step(0.93, q.y));
	return p.y < 2.3 ? color : wall;
}

// Like room_color, but a shop with things for sale.
vec3 shop_color(vec2 spot, vec2 room_size, vec3 sight, vec2 id, int kind) {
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
		color = shop_wall(p, id, kind);
	}
	return color * mix(0.95, 0.45, clamp(hit.z / depth, 0.0, 1.0));
}

// Some windows have their blind pulled down, some have curtains, some neither.
// The curtains sway a little, more at the bottom than at the top.
vec4 curtains(vec2 pane, vec2 id, float time) {
	float kind = room_random(id + 11.3);
	vec3 cloth = mix(vec3(0.80, 0.77, 0.70), vec3(0.45, 0.32, 0.28), step(0.75, room_random(id + 13.0)));
	float low = 1.0 - pane.y;
	float sway = sin(time * 1.5 - low * 3.0 + (id.x + id.y) * 1.7) * low * low;
	float folds = 0.82 + 0.18 * sin(pane.x * 60.0 + sway * 0.8);
	if (kind < 0.35) {
		return vec4(cloth * 0.95, step(1.0 - 0.75 * room_random(id + 17.0), pane.y));
	}
	if (kind < 0.65) {
		return vec4(cloth * folds, step(0.27 + 0.018 * sway, abs(pane.x - 0.5)));
	}
	return vec4(0.0);
}
