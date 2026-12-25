shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// An arc of water. UV.y is the time since the water left the nozzle, in seconds,
// so sliding the pattern along UV.y moves it exactly as fast as real water falls.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float now = 0.0;

varying float breaking; // 0 at the nozzle, 1 where it lands.

void vertex() {
	breaking = COLOR.r;
	// The further it flies, the more it wobbles.
	float t = now - UV.y;
	VERTEX += NORMAL * (sin(t * 23.0 + UV.x * 6.28) * 0.5 + sin(t * 37.0) * 0.5) * 0.035 * breaking;
}

void fragment() {
	float t = UV.y - now;
	float strands = texture(noise, vec2(UV.x * 1.0 + COLOR.g, t * 0.9)).r;
	float drops = texture(noise, vec2(UV.x * 2.0 + COLOR.g * 3.0, t * 2.6)).r;
	float body = mix(strands, drops, 0.35 + 0.4 * breaking);
	// Smooth and whole at first, then it tears into strands and drops.
	float solid = smoothstep(mix(0.05, 0.52, breaking), mix(0.45, 0.74, breaking), body);
	float round_edge = smoothstep(0.0, 0.55, abs(dot(normalize(NORMAL), VIEW)));
	ALBEDO = vec3(0.88, 0.94, 0.97);
	ALPHA = solid * mix(0.55, 0.50, breaking) * round_edge;
	ROUGHNESS = 0.15;
	SPECULAR = 0.8;
	// Light passes through water, so its dark side is never really dark.
	BACKLIGHT = vec3(0.6);
}
