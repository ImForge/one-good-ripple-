shader_type sky;
// The sky: soft clouds that drift slowly, thin high ones above them, the sun, the moon
// and the stars. day_time.gd moves it twice a second. Redrawing every reflection each
// frame would be too slow, and nobody can see such small steps.

uniform vec3 top_color : source_color = vec3(0.16, 0.36, 0.70);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.79, 0.89);
uniform vec3 ground_color : source_color = vec3(0.50, 0.52, 0.53);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.67, 0.75);
uniform vec3 sun_color : source_color = vec3(1.0, 0.85, 0.6);
uniform float sun_size = 1.0;          // The moon is a smaller, softer light.
uniform float stars = 0.0;
uniform float cloudiness : hint_range(0.0, 1.0) = 0.48;

uniform vec2 drift = vec2(0.0);         // How far the wind has moved the clouds.
uniform float gloom = 0.0;             // 1 is one gray blanket from side to side.
uniform float haze = 0.0;              // Fog hides the sky too.
uniform float flash = 0.0;             // Lightning.

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random(i), random(i + vec2(1.0, 0.0)), f.x),
		mix(random(i + vec2(0.0, 1.0)), random(i + vec2(1.0, 1.0)), f.x), f.y);
}

float clouds(vec2 p) {
	float total = 0.0;
	float size = 0.5;
	for (int i = 0; i < 6; i++) {
		total += noise(p) * size;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p;
		size *= 0.5;
	}
	return total;
}

void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.5));
	color = mix(color, ground_color, smoothstep(0.0, -0.12, up));
	if (stars > 0.0 && up > 0.0) {
		// A star sits somewhere in a few of the many small squares of the sky.
		vec2 field = EYEDIR.xz / (up + 0.6) * 90.0;
		vec2 square = floor(field);
		vec2 place = vec2(random(square), random(square + 7.0)) * 0.7 + 0.15;
		float bright = step(0.93, random(square + 3.0)) * random(square + 5.0);
		color += vec3(0.8, 0.88, 1.0) * bright * smoothstep(0.10, 0.02, distance(fract(field), place)) * stars * smoothstep(0.02, 0.3, up);
	}
	float sun = LIGHT0_ENABLED ? max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0) : 0.0;
	float sun_disc = 1.0;
	if (up > 0.01) {
		vec2 p = EYEDIR.xz / (up + 0.12) * 1.3 + drift;
		// High, thin and stretched by the wind.
		vec2 q = mat2(vec2(0.86, 0.5), vec2(-0.5, 0.86)) * (EYEDIR.xz / (up + 0.25) + drift * 0.4);
		float thin = smoothstep(0.42, 0.95, clouds(q * vec2(0.9, 4.2) + 31.0)) * smoothstep(0.05, 0.4, up) * (1.0 - gloom);
		color = mix(color, cloud_light, thin * 0.42);
		float thick = clouds(p + 4.0);
		float cover = smoothstep(1.0 - cloudiness - 0.02, 1.0 - cloudiness + 0.28, thick) * smoothstep(0.01, 0.22, up);
		// Clouds are darker where there is more cloud toward the sun.
		float shade = clouds(p + 4.0 + LIGHT0_DIRECTION.xz * 0.18);
		vec3 cloud = mix(cloud_light, cloud_shade, smoothstep(0.35, 0.85, shade));
		// Light shines through the thin edges close to the sun.
		cloud += sun_color * pow(sun, 10.0) * (1.0 - cover) * 0.55 * sun_size;
		// Under a gray blanket only the big shapes are left.
		cloud = mix(cloud, mix(cloud_shade, cloud_light, clouds(p * 0.6 + 9.0)), gloom * 0.7);
		cover = max(cover, gloom * smoothstep(0.0, 0.15, up) * 0.96);
		color = mix(color, cloud, cover * 0.94);
		color += vec3(0.72, 0.78, 1.0) * flash * (0.35 + 0.8 * clouds(p * 1.4));
		sun *= 1.0 - cover * 0.9;
		sun_disc = pow(1.0 - cover, 3.0);
	}
	color += sun_color * (pow(sun, 900.0 / sun_size) * 12.0 * sun_size * sun_disc + pow(sun, 24.0) * 0.18 * sun_size * (1.0 - gloom * 0.8)
		+ pow(sun, 5.0) * 0.07 * sun_size * (1.0 - gloom));
	color = mix(color, horizon_color, haze * smoothstep(0.9, 0.0, up));
	COLOR = color;
}
