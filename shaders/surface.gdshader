shader_type spatial;
render_mode cull_disabled;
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

varying vec2 surface_uv;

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
}

void fragment() {
	vec4 surface = texture(color_map, surface_uv);
	surface.rgb = mix(vec3(dot(surface.rgb, vec3(0.4, 0.45, 0.15))), surface.rgb, texture_color);
	vec3 color = surface.rgb * tint;
	if (use_vertex_color) {
		color *= pow(COLOR.rgb, vec3(2.2));
	}
	if (large_variation > 0.0) {
		vec3 broad = texture(color_map, surface_uv * 0.083 + 0.37).rgb;
		vec3 usual = textureLod(color_map, surface_uv, 9.0).rgb;
		color *= mix(vec3(1.0), clamp(broad / max(usual, vec3(0.01)), 0.5, 1.6), large_variation);
	}
	ALBEDO = color;
	ROUGHNESS = clamp(surface.a * dullness, 0.03, 1.0);
	METALLIC = metal;
	NORMAL_MAP = texture(normal_map, surface_uv).rgb;
	NORMAL_MAP_DEPTH = bumps;
	EMISSION = glow * glow_strength * mix(1.0, night_glow, night);
}
