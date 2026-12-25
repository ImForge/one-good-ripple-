shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/rooms.gdshaderinc"
// Glass on the buildings you can enter, while nobody is near enough for the real
// rooms to be loaded. UV is the place in the window, UV2 the window's size.

global uniform float night;
global uniform float dark_rooms;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), world_normal));
	vec3 look = normalize(world_position - CAMERA_POSITION_WORLD);
	vec3 sight = vec3(dot(look, right), look.y, -dot(look, world_normal));
	vec2 id = vec2(round(COLOR.r * 255.0), round(COLOR.g * 255.0));
	vec2 room = UV2 + vec2(1.2, 1.4);
	vec3 inside = room_color(UV * UV2 + vec2(0.6, 0.8), room, sight, id);
	vec4 cloth = curtains(UV, id);
	inside = mix(inside, cloth.rgb * 0.8, cloth.a);
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.04;
	SPECULAR = 0.75;
	bool is_lit = room_random(id + 23.0) > dark_rooms;
	EMISSION = inside * (is_lit ? mix(0.4, 0.85, night) : mix(0.4, 0.01, night));
}
