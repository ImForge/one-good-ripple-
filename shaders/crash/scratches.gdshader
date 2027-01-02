shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://shaders/crash/marks.gdshaderinc"
// Drawn on top of a damaged car's own paint, as a second layer ("next pass"). It is see-through
// everywhere except in the scratches, so it works on every kind of paint.

uniform float is_lamp = 0.0;           // Broken lamps are black holes instead.

varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (to_car * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(mat3(to_car) * NORMAL);
	// A hair closer to you than the paint, so the two never flicker.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX += normalize(eye - VERTEX) * 0.002;
}

void fragment() {
	float deep = 0.0;                  // Down to the bare metal.
	float light = 0.0;                 // Only the shiny layer is gone.
	float stuck = 0.0;
	vec3 stuck_paint = vec3(0.0);
	float hole = 0.0;
	vec3 face = normalize(out_way);
	for (int i = 0; i < mark_count; i++) {
		vec3 away = at - mark_at[i].xyz;
		float far = length(away) / mark_at[i].w;
		if (far > 1.0) {
			continue;
		}
		float bad = mark_way[i].w;
		float near = 1.0 - smoothstep(0.25, 1.0, far);
		// Scratches run along the way the other thing slid.
		vec3 along = mark_way[i].xyz - face * dot(mark_way[i].xyz, face);
		along = normalize(along + vec3(0.0003, 0.0002, 0.0001));
		vec3 across = cross(face, along);
		vec2 p = vec2(dot(away, along), dot(away, across));
		float seed = float(i) * 7.3;
		float bend = p.y + 0.012 * sin(p.x * 9.0 + seed);
		float thin = mark_noise(vec2(p.x * 2.2 + seed, bend * 150.0));
		float wide = mark_noise(vec2(p.x * 1.6 - seed, bend * 42.0));
		float chips = mark_noise(p * 34.0 + seed) * 0.6 + mark_noise(p * 95.0) * 0.4;
		float limit = 1.0 - 0.66 * sqrt(near) * (0.55 + 0.45 * bad);
		light = max(light, smoothstep(limit, limit + 0.10, thin) * near);
		deep = max(deep, smoothstep(limit + 0.05, limit + 0.13, wide) * near * bad);
		deep = max(deep, smoothstep(limit + 0.09, limit + 0.14, chips) * near * bad);
		float rub = smoothstep(limit - 0.06, limit + 0.10, mark_noise(vec2(p.x * 1.2 + 3.0, bend * 21.0 + seed))) * near * mark_paint[i].a;
		if (rub > stuck) {
			stuck = rub;
			stuck_paint = mark_paint[i].rgb;
		}
		hole = max(hole, (1.0 - smoothstep(0.35, 0.75, far)) * step(0.3, bad));
	}
	if (max(max(light, deep), max(stuck, hole * is_lamp)) < 0.02) {
		discard;
	}
	float grain = mark_noise(at.zy * 210.0 + at.x * 170.0);
	vec3 primer = vec3(0.52, 0.52, 0.50);
	vec3 metal_color = mix(vec3(0.13, 0.13, 0.14), vec3(0.36, 0.36, 0.38), grain);
	vec3 color = mix(primer, metal_color, deep);
	float alpha = max(light * 0.62, deep * 0.96);
	color = mix(color, stuck_paint, stuck * (1.0 - deep * 0.7));
	alpha = max(alpha, stuck * 0.85);
	if (is_lamp > 0.5) {
		color = mix(color, vec3(0.012) + grain * 0.03, hole);
		alpha = max(alpha, hole * 0.94);
	}
	ALBEDO = color;
	METALLIC = deep * 0.6 * (1.0 - stuck);
	ROUGHNESS = mix(0.75, 0.48, deep);
	ALPHA = alpha;
}
