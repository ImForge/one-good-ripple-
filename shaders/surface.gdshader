shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/street_wear.gdshaderinc"
// Wraps a repeating texture around anything flat-sided, measured in real meters.
// No hand-made texture coordinates needed: it looks at which way each face points.

uniform sampler2D color_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float meters = 2.0;           // How wide one copy of the texture is.
uniform float bumps = 1.0;
uniform float dullness = 1.0;         // Multiplies the roughness.
uniform float metal = 0.0;
uniform float texture_color = 1.0;     // 0 keeps only the light and dark of the picture.
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_strength = 0.0;
uniform float night_glow = 1.0;         // Multiplies the glow at night: lamps go up, paint goes dark.
global uniform float night;
uniform bool use_vertex_color = true;
uniform float floor_turn = 0.0;       // Turns floor patterns to line up with the streets.
uniform float large_variation = 0.0;  // Hides the repeating on big areas.

uniform float wear = 0.0;              // 1 for roads and 2 for sidewalks. See street_wear.gdshaderinc.

uniform float gets_wet = 0.0;          // 1 for the streets, 0 for everything under a roof.
global uniform float wet;
global uniform float rain;
uniform float gets_snow = 0.0;         // 1 lies deep in winter, and 0.5 is half cleared by cars or shovels.
uniform float gets_leaves = 0.0;       // How many fallen leaves lie here in autumn.
uniform float is_grass = 0.0;          // Grass has other colors in every season.
global uniform float snow_cover;       // All four are set by seasons.gd.
global uniform float autumn;
global uniform float bare;
global uniform float blossom;

varying vec2 surface_uv;
varying float faces_up;                // 1 is a floor, 0 a wall and -1 a ceiling.
varying vec3 ground;                   // Where this is in the world, and how flat it lies.

float spot_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)),
		dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

// Fallen leaves: color, and how much of the ground they hide here. Each small square
// holds one leaf or none. Far away only their average color is left.
vec4 fallen_leaves(vec2 p, float amount) {
	float heaps = smoothstep(0.05, 0.75, spot_noise(p * 0.35)) * amount;
	vec2 square = floor(p * 5.5);
	vec3 pick = fract(sin(vec3(dot(square, vec2(127.1, 311.7)), dot(square, vec2(269.5, 183.3)), dot(square, vec2(419.2, 371.9)))) * 43758.5453);
	vec2 spot = fract(p * 5.5) - 0.5 - (pick.xy - 0.5) * 0.4;
	float turn = pick.z * 6.283;
	spot = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * spot;
	float leaf = smoothstep(0.30, 0.24, length(spot * vec2(1.0, 1.9)));
	float is_far = smoothstep(0.15, 0.6, fwidth(p.x * 5.5) + fwidth(p.y * 5.5));
	vec3 color = mix(mix(vec3(0.42, 0.20, 0.03), vec3(0.30, 0.07, 0.02), pick.x), vec3(0.20, 0.11, 0.05), pick.y * 0.7);
	color = mix(color, vec3(0.30, 0.13, 0.03), is_far);
	return vec4(color, mix(leaf * step(pick.z, heaps), heaps * 0.45, is_far));
}

// Rings where drops fall into a puddle, as a tilt of the water.
vec2 rings(vec2 p, float time) {
	vec2 cell = floor(p);
	float start = fract(sin(dot(cell, vec2(41.3, 289.1))) * 43758.5453);
	float age = fract(time + start);
	vec2 middle = 0.3 + 0.4 * fract(sin(vec2(start, start + 0.37) * 917.3 + floor(time + start)) * 4375.85);
	vec2 offset = fract(p) - middle;
	float far = length(offset);
	float ring = sin((far - age * 0.45) * 46.0) * smoothstep(0.10, 0.0, abs(far - age * 0.45)) * (1.0 - age);
	return offset / max(far, 0.001) * ring;
}

void vertex() {
	if (abs(NORMAL.y) > 0.7) {
		float c = cos(floor_turn);
		float s = sin(floor_turn);
		surface_uv = mat2(vec2(c, -s), vec2(s, c)) * VERTEX.xz;
		TANGENT = vec3(c, 0.0, s);
		BINORMAL = vec3(s, 0.0, -c);
	} else {
		TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		BINORMAL = normalize(cross(NORMAL, TANGENT));
		surface_uv = vec2(dot(VERTEX, TANGENT), -VERTEX.y);
	}
	surface_uv /= meters;
	faces_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
	ground = vec3((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, abs(NORMAL.y));
}

void fragment() {
	vec4 surface = texture(color_map, surface_uv);
	surface.rgb = mix(vec3(dot(surface.rgb, vec3(0.4, 0.45, 0.15))), surface.rgb, texture_color);
	vec3 color = surface.rgb * tint;
	if (use_vertex_color) {
		// The phone renderer mixes colors the way they are written, without converting
		// them to real amounts of light first. Converting here anyway made them far too dark.
		color *= OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	}
	if (large_variation > 0.0) {
		vec3 broad = texture(color_map, surface_uv * 0.083 + 0.37).rgb;
		vec3 usual = textureLod(color_map, surface_uv, 9.0).rgb;
		color *= mix(vec3(1.0), clamp(broad / max(usual, vec3(0.01)), 0.5, 1.6), large_variation);
	}
	if (wear > 0.5 && ground.z > 0.7) {
		vec2 blur = fwidth(ground.xy);
		// A sidewalk picture has two by two squares on it.
		color *= wear > 1.5 ? sidewalk_wear(surface_uv * 2.0, ground.xy, blur) : vec3(road_wear(ground.xy, blur));
	}
	if (is_grass > 0.0) {
		color *= mix(vec3(1.0), vec3(1.05, 1.18, 0.85), blossom);
		color = mix(color, dot(color, vec3(0.3, 0.6, 0.1)) * vec3(1.45, 1.05, 0.50), autumn * 0.45);
		color = mix(color, dot(color, vec3(0.3, 0.6, 0.1)) * vec3(1.30, 1.10, 0.72), bare * 0.7);
	}
	if (gets_leaves * autumn > 0.001 && ground.z > 0.7) {
		vec4 leaves = fallen_leaves(ground.xy, gets_leaves * autumn);
		color = mix(color, leaves.rgb, leaves.a);
	}
	ALBEDO = color;
	ROUGHNESS = clamp(surface.a * dullness, 0.03, 1.0);
	METALLIC = metal;
#ifdef LACQUER
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.06;
#endif
	NORMAL_MAP = texture(normal_map, surface_uv).rgb;
	NORMAL_MAP_DEPTH = bumps;
	if (gets_wet * wet > 0.001 && ground.z > 0.7) {
		// Wet ground is darker and shinier, and water collects in the low spots.
		float soaked = gets_wet * wet;
		float low = spot_noise(ground.xy * 0.42) * 0.62 + spot_noise(ground.xy * 1.7) * 0.38;
		float puddle = smoothstep(0.60, 0.74, low) * smoothstep(0.35, 0.9, soaked);
		ALBEDO *= mix(1.0, 0.56, soaked * 0.85);
		ALBEDO *= mix(1.0, 0.72, puddle);
		ROUGHNESS = mix(mix(ROUGHNESS, ROUGHNESS * 0.45 + 0.08, soaked), 0.03, puddle);
		SPECULAR = mix(0.5, 0.75, puddle);
		vec2 tilt = rain > 0.02 ? (rings(ground.xy * 3.1, TIME * 1.5) + rings(ground.xy * 4.3 + 17.0, TIME * 1.8)) * 0.14 * rain : vec2(0.0);
		NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5 + tilt, 1.0), puddle);
		NORMAL_MAP_DEPTH = mix(bumps, 1.0, puddle);
	}
	float snowy = 0.0;
	if (gets_snow * snow_cover > 0.001 && faces_up > 0.45) {
		// It starts in patches, which grow together until everything is white.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		float patches = spot_noise(ground.xy * 1.3) * 0.7 + surface.g * 0.3; // Phones do with less.
#else
		float patches = spot_noise(ground.xy * 0.9) * 0.55 + spot_noise(ground.xy * 4.3) * 0.30 + spot_noise(ground.xy * 17.0) * 0.15;
#endif
		snowy = smoothstep(patches, patches + 0.25, gets_snow * snow_cover * 1.3) * smoothstep(0.45, 0.75, faces_up);
		// Where it is thin, it turns into gray slush.
		vec3 white = mix(vec3(0.42, 0.43, 0.45), vec3(0.78, 0.82, 0.88), smoothstep(0.3, 0.95, snowy * (0.45 + 0.55 * gets_snow)));
		ALBEDO = mix(ALBEDO, white * mix(0.93, 1.04, patches), snowy);
		ROUGHNESS = mix(ROUGHNESS, 0.85, snowy);
		METALLIC *= 1.0 - snowy;
		SPECULAR = mix(SPECULAR, 0.35, snowy);
		NORMAL_MAP_DEPTH *= 1.0 - snowy * 0.75;
	}
	EMISSION = (1.0 - snowy) * glow * glow_strength * mix(1.0, night_glow, night);
}
