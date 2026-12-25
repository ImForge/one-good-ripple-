shader_type spatial;
render_mode cull_back;
// The water in the fountain. It is a flat disk: all the waves are in the light.
//
// Every wave has a slope, and the slopes simply add up:
//   a breeze        five long waves in different directions
//   the jets        rings that keep spreading from where the water lands
//   you             rings that start wherever someone steps (see fountain.gd)
// The total slope then bends both the reflection and the view of the bottom.

const int MOST_RIPPLES = 24;
const float FULL_CIRCLE = 6.2831853;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depths : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 ripples[MOST_RIPPLES]; // x, z, when it started, how strong it is.
uniform float now = 0.0;
uniform float radius = 11.0;
uniform float landing = 6.9;        // How far from the middle the small jets land.
uniform float jets = 12.0;
uniform vec3 deep_color : source_color = vec3(0.10, 0.27, 0.28);

varying vec2 place; // Meters from the middle.

void vertex() {
	place = VERTEX.xz;
}

vec2 add_wave(vec2 direction, float length_m, float steep, float speed) {
	float k = FULL_CIRCLE / length_m;
	return direction * steep * cos(k * (dot(place, direction) - speed * now));
}

// Rings that never stop, around a spot where water keeps falling in.
vec2 add_source(vec2 center, float steep, float fade) {
	vec2 offset = place - center;
	float far = max(length(offset), 0.02);
	float wobble = texture(noise, place * 0.13 + now * 0.03).r * 3.0;
	return offset / far * steep * exp(-far * fade) * cos(far * 15.0 - now * 13.0 + wobble);
}

float get_light_pattern(vec2 p) {
	// Bright wandering lines, like the ones on the bottom of a pool.
	vec2 a = p * 0.55 + vec2(now * 0.045, now * 0.03);
	vec2 b = p * 0.47 - vec2(now * 0.035, -now * 0.04);
	float lines = abs(texture(noise, a * 0.6).r - texture(noise, b * 0.6 + 0.4).r);
	return pow(1.0 - clamp(lines * 3.2, 0.0, 1.0), 5.0);
}

void fragment() {
	vec2 slope = vec2(0.0);
	slope += add_wave(vec2(0.80, 0.60), 2.10, 0.022, 0.62);
	slope += add_wave(vec2(-0.45, 0.89), 1.35, 0.026, 0.55);
	slope += add_wave(vec2(0.97, -0.24), 0.83, 0.030, 0.48);
	slope += add_wave(vec2(-0.87, -0.50), 0.49, 0.032, 0.40);
	slope += add_wave(vec2(0.17, -0.98), 0.31, 0.030, 0.34);
	// Small uneven chop, so the long waves never look like stripes.
	vec2 chop = vec2(texture(noise, place * 0.31 + now * 0.05).r, texture(noise, place * 0.31 + 0.5 - now * 0.045).r) - 0.5;
	slope += chop * 0.22;

	// The middle jet, and the three small jets nearest to this spot.
	slope += add_source(vec2(0.0), 0.30, 0.42);
	float slice = FULL_CIRCLE / jets;
	float nearest = round(atan(place.x, place.y) / slice);
	float splash = 1.0 - smoothstep(0.7, 2.3, length(place));
	for (float i = -1.0; i <= 1.0; i++) {
		float angle = (nearest + i) * slice;
		vec2 center = vec2(sin(angle), cos(angle)) * landing;
		slope += add_source(center, 0.34, 0.95);
		splash = max(splash, 1.0 - smoothstep(0.0, 1.05, length(place - center)));
	}

	float stir = 0.0;
	for (int i = 0; i < MOST_RIPPLES; i++) {
		float age = now - ripples[i].z;
		if (ripples[i].w <= 0.0 || age < 0.0 || age > 4.0) continue;
		vec2 offset = place - ripples[i].xy;
		float far = max(length(offset), 0.02);
		// A bump of waves that travels outward and dies down.
		float from_front = far - 0.15 - age * 1.15;
		float strength = exp(-from_front * from_front * 5.0) * exp(-age * 1.0) * ripples[i].w;
		slope += offset / far * strength * 0.75 * cos(from_front * 13.0);
		stir += strength * exp(-age * 1.5);
	}

	vec3 up_here = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(up_here, 0.0)).xyz);

	// Look at the bottom through the bent surface. If something stands in front of
	// the water there, look straight down instead, or it would smear.
	vec2 bent = SCREEN_UV + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy * vec2(1.0, -1.0) * 0.16 / max(-VERTEX.z, 1.0);
	float depth = texture(depths, bent).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(bent * 2.0 - 1.0, depth, 1.0);
	if (behind.z / behind.w > VERTEX.z) bent = SCREEN_UV;
	vec3 bottom = textureLod(screen, bent, 0.0).rgb;
	bottom *= 0.85 + 1.1 * get_light_pattern(place + slope * 0.8);

	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirror = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	// Looking along the water, you see through more of it, so it turns greener.
	vec3 inside = mix(bottom * vec3(0.72, 0.93, 0.90), deep_color * (0.4 + dot(bottom, vec3(0.5))), mix(0.55, 0.22, facing));

	// Foam where water falls in, where someone stirs it, and a little at the edge.
	float bubbles = texture(noise, place * 0.9 + vec2(now * 0.10, -now * 0.07)).r * 0.55
			+ texture(noise, place * 2.3 - vec2(now * 0.13, now * 0.09)).r * 0.45;
	float edge = smoothstep(radius - 0.35, radius, length(place));
	float churn = clamp(splash + stir * 0.7 + edge * 0.42, 0.0, 1.0);
	float foam = smoothstep(0.02, 0.42, churn * 1.05 - bubbles) * 0.85;

	ALBEDO = vec3(0.92, 0.96, 0.97) * foam;
	EMISSION = inside * (1.0 - mirror) * (1.0 - foam);
	ROUGHNESS = mix(0.05, 0.7, foam);
	SPECULAR = 0.5;
}
