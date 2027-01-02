shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/crash/marks.gdshaderinc"
// The windows of a damaged car. Cracks run away from every hard hit like the legs of a
// spider, with rings between them. Very hard hits leave a hole with a ragged edge.

uniform vec4 glass : source_color = vec4(0.55, 0.65, 0.68, 0.16);
uniform float dullness = 0.04;

varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (to_car * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(mat3(to_car) * NORMAL);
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
	ALBEDO = mix(glass.rgb, vec3(0.86, 0.92, 0.93), max(crack, milky));
	ALPHA = max(glass.a, max(crack * 0.85, milky));
	ROUGHNESS = mix(dullness, 0.5, max(crack, milky));
	SPECULAR = 0.8;
}
