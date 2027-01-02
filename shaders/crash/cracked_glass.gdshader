shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://shaders/car_coat.gdshaderinc"
#include "res://shaders/crash/marks.gdshaderinc"
// The windows of a damaged car. Cracks run away from every hard hit like the legs of a
// spider, with rings between them. Very hard hits leave a hole with a ragged edge.

// Where nothing is broken it looks exactly like shaders/cars/window.gdshader.

uniform vec3 tint : source_color = vec3(0.03, 0.045, 0.05);
uniform float darkness = 0.22;

varying vec3 spot;
varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (to_car * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(mat3(to_car) * NORMAL);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 face = normalize(out_way);
	float crack = 0.0;
	float milky = 0.0;
	for (int i = 0; i < mark_count; i++) {
		float bad = mark_way[i].w;
		float reach = mark_at[i].w * 1.7;
		vec3 away = at - mark_at[i].xyz;
		if (bad < 0.28 || length(away) > reach) {
			continue;
		}
		vec3 right = normalize(cross(vec3(0.13, 1.0, 0.07), face));
		vec2 p = vec2(dot(away, right), dot(away, cross(face, right)));
		float far = length(p);
		float seed = float(i) * 5.1;
		float turn = atan(p.y, p.x);
		// Ragged: every slice of the circle has its own size.
		float slice = turn * 2.2 + seed + sin(far * 11.0 + seed) * 0.22;
		float ragged = 0.55 + 0.75 * mark_noise(vec2(floor(slice * 1.6) * 3.7 + seed, 1.0));
		if (bad > 0.62 && length(away) < reach * 0.50 * (bad - 0.30) * ragged) {
			discard;
		}
		float fade = (1.0 - smoothstep(0.45, 1.0, length(away) / reach)) * bad;
		float line = 0.0025 / max(far, 0.05);
		float legs = 1.0 - smoothstep(line, line * 2.6, abs(fract(slice) - 0.5));
		float step_out = log(far + 0.03) * 2.6 + mark_noise(vec2(floor(slice), seed)) * 0.9;
		float rings = (1.0 - smoothstep(0.02, 0.06, abs(fract(step_out) - 0.5))) * step(0.35, mark_noise(vec2(floor(slice) * 2.3, floor(step_out) * 5.9)));
		crack = max(crack, max(legs, rings * 0.8) * fade);
		milky = max(milky, fade * fade * 0.35);
	}
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float shine = (0.05 + 0.95 * pow(1.0 - facing, 5.0)) * (FRONT_FACING ? 1.0 : 0.12);
	vec3 way = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float dark = FRONT_FACING ? darkness : darkness * 0.35;
	float clear = mix(dark, 1.0, shine);
	float broken = max(crack, milky);
	ALBEDO = mix(tint, vec3(0.86, 0.92, 0.93), broken);
	EMISSION = mirrored_street(way, spot) * shine / max(clear, 0.05) * (1.0 - broken);
	ALPHA = max(clear, max(crack * 0.85, milky));
	ROUGHNESS = mix(0.05, 0.5, broken);
	SPECULAR = 0.4;
}
