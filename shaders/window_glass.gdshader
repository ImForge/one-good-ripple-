shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/rooms.gdshaderinc"
// Glass on the buildings you can enter, while nobody is near enough for the real
// rooms to be loaded. UV is the place in the window, UV2 the window's size.
// COLOR.b is which curtains hang there, or 0 for none, and COLOR.a how far they are
// drawn. See pick() in curtains.gd.

global uniform float night;
global uniform float dark_rooms;
uniform vec3 cloths[6] : source_color;    // The same colors as the real curtains.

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
	int which = int(round(COLOR.b * 255.0));
	if (which > 0) {
		// The same size as the cloth in curtain.gdshader.
		float wide = UV2.x + 0.3;
		float from_side = wide * 0.5 - abs(UV.x - 0.5) * UV2.x;
		float cover = wide * mix(0.19, 0.51, COLOR.a);
		float low = 1.0 - UV.y;
		cover += sin(TIME * 1.9 - low * 4.0 + id.x + id.y) * 0.015 * low * low;
		float fold = 0.86 + 0.14 * sin(from_side / cover * 37.7);
		inside = mix(inside, cloths[which - 1] * fold * 0.6, step(from_side, cover));
	}
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.04;
	SPECULAR = 0.75;
	bool is_lit = room_random(id + 23.0) > dark_rooms;
	EMISSION = inside * (is_lit ? mix(0.4, 0.85, night) : mix(0.4, 0.01, night));
}
