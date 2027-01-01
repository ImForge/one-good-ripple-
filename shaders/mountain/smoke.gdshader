shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, shadows_disabled, fog_disabled;
// Smoke without a single ball or card. For every pixel, a ray walks through a box of air
// in small steps and adds up how thick the smoke is at each one. That is ray marching.
// At every step it also looks a little toward the sun, so the smoke shades itself.

uniform sampler3D noise : repeat_enable, filter_linear;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 half_size = vec3(4.0);    // The box reaches this far from its middle.
uniform vec3 mouth = vec3(0.0);        // Where the smoke comes out.
uniform vec3 flow = vec3(0.0, 0.0, 1.0); // Which way the wind takes it, sideways only.
uniform float reach = 20.0;            // How far it goes before it is gone.
uniform float rise = 1.6;
uniform float from_width = 0.25;
uniform float spread = 0.16;
uniform float thickness = 1.6;
uniform vec3 moved = vec3(0.0);        // How far the air has traveled.
uniform float noise_size = 3.2;
uniform bool is_cloud = false;         // A cloud of dust instead of a trail.
uniform int steps = 26;
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_light : source_color = vec3(1.0);
uniform vec3 sky_light : source_color = vec3(0.5, 0.6, 0.7);
uniform vec3 tint : source_color = vec3(0.9);

varying vec3 eye;
varying vec3 spot;
varying vec3 sun;

void vertex() {
	mat4 inside = inverse(MODEL_MATRIX);
	eye = (inside * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	sun = normalize((inside * vec4(sun_way, 0.0)).xyz);
	spot = VERTEX;
}

float how_thick(vec3 p) {
	float body;
	float age = 0.0;
	if (is_cloud) {
		vec3 q = p / half_size;
		body = 1.0 - dot(q, q);
	} else {
		vec3 from = p - mouth;
		float along = dot(from, flow);
		age = clamp(along / reach, 0.0, 1.0);
		if (along < -from_width) {
			return 0.0;
		}
		float width = from_width + spread * max(along, 0.0);
		vec3 middle = flow * along + vec3(0.0, rise * sqrt(max(along, 0.0)), 0.0);
		body = 1.0 - length(from - middle) / width;
	}
	if (body <= 0.0) {
		return 0.0;
	}
	vec3 q = (p - moved) / noise_size;
	float n = texture(noise, q).r * 0.66 + texture(noise, q * 2.7 + 0.3).r * 0.34;
	float here = body * 1.35 - (1.0 - n) * mix(0.75, 1.25, age);
	return clamp(here * 2.2, 0.0, 1.0) * thickness * (1.0 - age) * (1.0 - age * 0.5);
}

void fragment() {
	vec3 way = normalize(spot - eye);
	vec3 a = (-half_size - eye) / way;
	vec3 b = (half_size - eye) / way;
	vec3 low = min(a, b);
	vec3 high = max(a, b);
	float start = max(max(max(low.x, low.y), low.z), 0.0);
	float end = min(min(high.x, high.y), high.z);
	// Stop at whatever solid thing is in the way.
	float depth = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	end = min(end, length(seen.xyz / seen.w));
	if (end <= start) {
		discard;
	}
	float stride = (end - start) / float(steps);
	float at = start + stride * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float clear = 1.0;
	vec3 light = vec3(0.0);
	for (int i = 0; i < steps; i++) {
		vec3 p = eye + way * at;
		float thick = how_thick(p);
		if (thick > 0.003) {
			float shade = exp(-(how_thick(p + sun * noise_size * 0.20) * 1.0 + how_thick(p + sun * noise_size * 0.5) * 0.8) * noise_size * 0.5);
			float keeps = exp(-thick * stride);
			float glow = pow(max(dot(way, sun), 0.0), 6.0) * 0.8;
			light += clear * (1.0 - keeps) * (sky_light * 0.75 + sun_light * shade * (0.85 + glow));
			clear *= keeps;
			if (clear < 0.02) {
				break;
			}
		}
		at += stride;
	}
	ALBEDO = tint * light / max(1.0 - clear, 0.001);
	ALPHA = 1.0 - clear;
}
