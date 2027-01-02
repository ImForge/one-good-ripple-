shader_type spatial;
#ifdef SEE_THROUGH
render_mode cull_disabled;
#endif
// Skin, hair and clothes of everybody, with snow, water, mud and blood on top.
//
// A body bends all the time, so a stain can't use "where is this point now?". It would
// swim over the jacket. garments.gd stores where every point was while the person stood
// still with arms out, and stains use that place. So they stick to the cloth.

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform sampler2D spots : repeat_enable, filter_linear_mipmap; // Soft random spots.
uniform sampler2D rest_map : filter_nearest, repeat_disable;   // Two dots for every corner.
#ifdef GRAIN
uniform sampler2D grain_map : filter_linear_mipmap, hint_default_white; // Green is how rough, blue how much metal.
uniform float metal = 0.0;
#endif
#ifdef RIM_LIGHT
uniform vec2 rim = vec2(0.0);          // A soft edge of light: how strong, and how much of the cloth's color.
#endif
uniform bool is_ready = false;         // rest_map comes a moment later. Until then nothing can stick.
uniform vec3 tint : source_color = vec3(1.0);
uniform float dullness = 0.85;
uniform float cutoff = 0.45;
uniform bool is_head = false;

// Clothes come from other people, and so do the hands that stick out of them. These
// give those hands the player's own skin. Both are amounts of light, not screen colors.
uniform float bare = 0.0;              // 0 nobody else's skin, 1 only hands, 2 arms, 3 arms and legs.
uniform vec3 skin_from = vec3(0.5, 0.25, 0.16);
uniform vec3 skin_to = vec3(0.5, 0.25, 0.16);

// Everybody has their own amounts, from 0 to 1.
instance uniform vec4 stains = vec4(0.0);  // snow, water, mud, blood on the clothes
instance uniform vec4 marks = vec4(0.0);   // snow on the legs, bruises, blood on the fists, blood on the face
instance uniform float luck = 0.0;         // So no two people have the same spots.

varying vec3 rest;
varying vec3 rest_normal;
varying float hand;
varying float limb;                    // 1 is an arm, -1 a leg.
varying float faces_up;

// The phone renderer mixes colors the way they are written, without turning them into real
// amounts of light first. These two go back and forth.
vec3 to_light(vec3 color, bool is_written) {
	return is_written ? pow(max(color, vec3(0.0)), vec3(2.2)) : color;
}

vec3 from_light(vec3 light, bool is_written) {
	return is_written ? pow(max(light, vec3(0.0)), vec3(1.0 / 2.2)) : light;
}

void vertex() {
	ivec2 at = ivec2((VERTEX_ID % 64) * 2, VERTEX_ID / 64);
	vec4 one = texelFetch(rest_map, at, 0);
	vec4 two = texelFetch(rest_map, at + ivec2(1, 0), 0);
	rest = one.xyz;
	hand = one.w;
	rest_normal = two.xyz;
	limb = two.w;
	faces_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	// Snow is thick, so it stands out a little from the shoulders and the cap.
	VERTEX += NORMAL * 0.007 * smoothstep(0.35, 1.0, stains.x) * smoothstep(0.4, 0.9, faces_up) * (1.0 - hand);
}

void fragment() {
	vec4 picture = texture(color_map, UV);
#ifdef SEE_THROUGH
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
#endif
	vec3 color = picture.rgb * tint;
	if (bare > 0.5) {
		// Skin has its own mix of red, green and blue, however bright it is.
		vec3 light = to_light(color, OUTPUT_IS_SRGB);
		vec3 mixed = light / (light.r + light.g + light.b + 0.001);
		vec3 usual = skin_from / (skin_from.r + skin_from.g + skin_from.b);
		float looks_like_skin = smoothstep(0.17, 0.09, distance(mixed, usual));
		float place = bare > 2.5 ? abs(limb) : bare > 1.5 ? max(limb, 0.0) : 0.0;
		float skin = max(smoothstep(0.02, 0.25, hand), smoothstep(0.1, 0.4, place)) * looks_like_skin;
		skin = max(skin, smoothstep(0.85, 0.98, hand));
		color = from_light(light * mix(vec3(1.0), skin_to / skin_from, skin), OUTPUT_IS_SRGB);
	}
	float rough = dullness;
	float bumps = 1.0;
	float covered = 0.0;                // By snow or mud. Neither shines like a zipper.
#ifdef GRAIN
	vec4 grain_here = texture(grain_map, UV);
	rough *= grain_here.g;
#endif
	float shine = 0.5;

	if (is_ready && stains.x + stains.y + stains.z + stains.w + dot(marks, vec4(1.0)) > 0.01) {
		// Seen from above on the shoulders, and from the front everywhere else.
		vec2 p = (rest_normal.y > 0.35 ? rest.xz * vec2(1.0, 1.15) : rest.xy + rest.z * vec2(0.79, 0.93)) + luck;
		float broad = texture(spots, p * 1.9).r;
		float fine = texture(spots, p * 7.3 + 0.31).r;
		float powder = texture(spots, p * 23.0 + 0.77).r;
		float patches = broad * 0.6 + fine * 0.4;

		color *= mix(1.0, is_head ? 0.82 : 0.52, stains.y);
		rough = mix(rough, is_head ? 0.30 : 0.42, stains.y * (0.6 + 0.4 * broad));

		// Mud splashes up from the ground: first the shoes, then the knees, then the rest.
		if (stains.z > 0.01) {
			float reach = stains.z * (is_head ? 1.05 : 1.35) - rest.y * 0.95;
			float muddy = smoothstep(0.0, 0.30, reach + (patches - 0.55) * 0.9) * min(stains.z * 5.0, 1.0);
			// And single splashes, higher up.
			muddy = max(muddy, smoothstep(0.62, 0.68, fine * 0.7 + powder * 0.3 + stains.z * 0.12) * smoothstep(0.1, 0.6, stains.z) * smoothstep(1.3, 0.3, rest.y));
			color = mix(color, from_light(mix(vec3(0.040, 0.026, 0.015), vec3(0.105, 0.072, 0.044), fine * 0.6 + powder * 0.4), OUTPUT_IS_SRGB), muddy * (0.72 + 0.25 * broad));
			rough = mix(rough, 0.95, muddy);
			covered = muddy;
		}

		float front = smoothstep(0.05, 0.55, rest_normal.z);
		float bloody = 0.0;
		if (is_head) {
			// A black eye and a swollen cheek.
			vec2 eye = (rest.xy - vec2(0.034, 1.683)) * vec2(1.0, 1.25);
			vec2 cheek = (rest.xy - vec2(-0.042, 1.632)) * vec2(1.0, 0.9);
			float sore = max(smoothstep(0.036, 0.008, length(eye)), smoothstep(0.034, 0.006, length(cheek)) * 0.75) * front;
			color = mix(color, color * from_light(vec3(0.50, 0.22, 0.34), OUTPUT_IS_SRGB), sore * marks.y);
			// From the nose over the mouth to the chin, and from a cut in the eyebrow.
			float wave = (fine - 0.5) * 0.022;
			float nose = smoothstep(0.018, 0.010, abs(rest.x - 0.005 + wave)) * smoothstep(1.650, 1.643, rest.y) * smoothstep(1.650 - 0.115 * marks.w, 1.664 - 0.115 * marks.w, rest.y);
			float brow = smoothstep(0.007, 0.003, abs(rest.x - 0.040 + wave * 0.6)) * smoothstep(1.716, 1.710, rest.y) * smoothstep(1.716 - 0.12 * max(marks.w - 0.35, 0.0), 1.724 - 0.12 * max(marks.w - 0.35, 0.0), rest.y);
			float smear = smoothstep(0.70 - 0.13 * marks.w, 0.74 - 0.13 * marks.w, fine * 0.65 + powder * 0.35) * smoothstep(0.25, 0.9, marks.w) * smoothstep(1.70, 1.66, rest.y);
			bloody = max(max(nose, brow), smear) * front * smoothstep(0.02, 0.12, marks.w);
		} else {
			float chest = smoothstep(0.70, 1.40, rest.y) * front * (1.0 - min(abs(limb), 1.0) * 0.45);
			float amount = max(stains.w * chest, marks.z * hand * 0.95);
			// It runs down, so the spots are taller than wide.
			float runs = texture(spots, p * vec2(8.5, 3.6) + 0.13).r;
			bloody = smoothstep(0.0, 0.07, runs * 0.55 + broad * 0.20 + powder * 0.25 - mix(0.78, 0.47, amount)) * smoothstep(0.01, 0.08, amount);
		}
		color = mix(color, from_light(mix(vec3(0.15, 0.004, 0.004), vec3(0.055, 0.003, 0.003), powder), OUTPUT_IS_SRGB), bloody * (is_head ? 0.82 : 0.90));
		rough = mix(rough, 0.48, bloody);

		// Snow lies where the cloth faces up, and sticks a little everywhere else.
		// The first flakes already show.
		vec2 fallen = 1.0 - pow(1.0 - clamp(vec2(stains.x, marks.x), 0.0, 1.0), vec2(1.6));
		float lies = fallen.x * (0.20 + 0.95 * smoothstep(-0.1, 0.75, faces_up));
		if (is_head) {
			lies *= mix(1.0, 0.15, smoothstep(-0.7, -0.3, rest_normal.z) * smoothstep(1.765, 1.750, rest.y)); // A face is warm.
		}
		lies *= 1.0 - hand * 0.8;
		lies = max(lies, fallen.y * smoothstep(0.62, 0.12, rest.y + (broad - 0.5) * 0.3) * 1.1);
		float grain = patches * 0.62 + powder * 0.38;
		float snowy = smoothstep(grain - 0.04, grain + 0.24, lies);
		vec3 white = from_light(vec3(0.66, 0.71, 0.80) * mix(0.72, 1.12, powder * 0.6 + fine * 0.4), OUTPUT_IS_SRGB);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		white *= 0.92; // This renderer cuts off everything brighter than white.
#endif
		color = mix(color, white, snowy * 0.96);
		rough = mix(rough, 0.9, snowy);
		shine = mix(shine, 0.3, snowy);
		bumps = 1.0 - snowy * 0.7;
		covered = max(covered, snowy);
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = shine;
#ifdef GRAIN
	METALLIC = metal * grain_here.b * (1.0 - covered);
#endif
#ifdef RIM_LIGHT
	RIM = rim.x * (1.0 - covered);
	RIM_TINT = rim.y;
#endif
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = bumps;
}
