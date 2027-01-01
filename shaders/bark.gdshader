shader_type spatial;
// Trunks and branches. In winter, snow lies along the top of every branch.

uniform sampler2D color_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float snow_cover;       // Set by seasons.gd.

varying float faces_up;

void vertex() {
	faces_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	float snowy = smoothstep(0.35, 0.65, faces_up) * smoothstep(0.1, 0.8, snow_cover);
	ALBEDO = mix(texture(color_map, UV).rgb, vec3(0.78, 0.82, 0.88), snowy);
	ROUGHNESS = 0.95;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 - snowy * 0.7;
}
