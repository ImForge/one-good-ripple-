shader_type spatial;
render_mode cull_back;
// The pictures of assets/textures/decals.png: signs, posters, manholes and graffiti.
//
// detail_shapes.gd stores in every corner:
//   COLOR.r  how bright    COLOR.g  how much the wind moves it    COLOR.b  its glow at night

uniform sampler2D pictures : source_color, filter_linear_mipmap_anisotropic;
global uniform float night;
global uniform float wind;
global uniform float wet;

varying float lies_flat;

void vertex() {
	lies_flat = step(0.9, NORMAL.y);
	if (COLOR.g > 0.0) {
		vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float force = COLOR.g * COLOR.g * (0.05 + 0.09 * wind);
		VERTEX.x += sin(TIME * 2.3 + place.x * 0.7 + place.y * 3.0 + place.z * 1.7) * force;
		VERTEX.z += cos(TIME * 1.7 + place.z * 0.7 + place.y * 2.2) * force * 0.6;
	}
}

void fragment() {
	vec4 picture = texture(pictures, UV);
	float soaked = wet * lies_flat;
	ALBEDO = picture.rgb * COLOR.r * mix(1.0, 0.55, soaked);
	ALPHA = picture.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = mix(0.75, 0.25, soaked);
	EMISSION = picture.rgb * COLOR.b * mix(0.25, 1.4, night);
}
