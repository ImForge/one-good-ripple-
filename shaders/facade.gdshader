shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/rooms.gdshaderinc"
#include "res://shaders/facade_wear.gdshaderinc"
// Draws the walls of buildings: brick or stone, windows with rooms behind them,
// front doors and shopfronts.
//
// city_builder.gd stores what this needs in every wall:
//   COLOR.rgb  the wall color          COLOR.a  a random number for this building
//   UV.x       which window column     UV.y     which floor
//   UV2.x      column width in meters
//   UV2.y      number of floors: negative = no windows, plus 0.25 = faces a street

uniform sampler2D color_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float meters = 1.8;
global uniform float night;            // 0 by day, 1 at night. Set by day_time.gd.
global uniform float dark_rooms;       // The share of rooms without a light on.

varying vec3 world_position;
varying vec3 world_normal;

float rect(vec2 p, vec2 low, vec2 high, vec2 soft) {
	vec2 a = smoothstep(low - soft, low + soft, p);
	vec2 b = 1.0 - smoothstep(high - soft, high + soft, p);
	return a.x * a.y * b.x * b.y;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	// Rounded, because the graphics card blends values across a wall and tiny
	// errors would turn every "random" choice below into speckles.
	float seed = round(COLOR.a * 255.0) / 255.0;
	float code = round(abs(UV2.y) * 4.0) / 4.0;
	float floors = floor(code);
	bool street = fract(code) > 0.1;
	float column_width = round(UV2.x * 100.0) / 100.0;
	float story = floor(UV.y);
	vec2 id = vec2(floor(UV.x) + seed * 113.0 + round(dot(world_normal.xz, vec2(7.0, 3.0))), story);
	vec2 p = fract(UV);
	vec2 soft = clamp(fwidth(UV), vec2(0.0005), vec2(0.5));

	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), world_normal));
	vec2 wall_uv = vec2(dot(world_position, right), -world_position.y) / meters;
	vec4 surface = texture(color_map, wall_uv);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	// Grime runs down from the top and gathers near the ground.
	float grime = textureLod(color_map, wall_uv * vec2(0.21, 0.03), 4.0).r;
	float height = world_position.y;
	// Red bricks on a red wall would be far too red, so most of the picture's own
	// color is taken out and only its light and dark are kept.
	surface.rgb = mix(vec3(dot(surface.rgb, vec3(0.4, 0.45, 0.15))), surface.rgb, 0.30);
	tint = mix(vec3(dot(tint, vec3(0.3, 0.5, 0.2))), tint, 0.62);
	vec3 wall = surface.rgb * tint * 2.3 * mix(0.80, 1.12, smoothstep(0.3, 0.7, grime));
	wall *= mix(0.72, 1.0, smoothstep(0.0, 1.6, height));

	wall = facade_wear(wall, vec2(wall_uv.x, -wall_uv.y) * meters, p, floors - UV.y, seed, UV2.y > 0.0 && UV.y < floors);

	vec3 color = wall;
	float rough = surface.a;
	float glassy = 0.0;
	vec3 inside = vec3(0.0);

	if (UV2.y > 0.0 && UV.y < floors) {
		float story_height = 3.5;
		vec3 trim = mix(vec3(0.62, 0.58, 0.50), vec3(0.05, 0.05, 0.055), step(0.62, seed));
		bool shop = street && story < 0.5 && seed > 0.45;
		vec2 low = vec2(0.31, 0.26);
		vec2 high = vec2(0.69, 0.77);
		float frame;
		float door = 0.0;
		if (shop) {
			low = vec2(0.06, 0.16);
			high = vec2(0.94, 0.72);
			frame = rect(p, vec2(0.02, 0.0), vec2(0.98, 0.76), soft);
			trim = vec3(0.04) + 0.10 * vec3(room_random(vec2(seed, 1.0)), room_random(vec2(seed, 2.0)), room_random(vec2(seed, 3.0)));
			// The band where the shop's name would go.
			float band = rect(p, vec2(-1.0, 0.76), vec2(2.0, 0.93), soft);
			color = mix(color, trim * 1.6, band);
		} else if (street && story < 0.5 && int(floor(UV.x)) % 4 == int(round(COLOR.a * 255.0)) % 3) {
			// A front door, with a small window above it. Nobody can go in here, but you can
			// knock: painted_doors.gd does the same sum to know where they are.
			frame = rect(p, vec2(0.24, -1.0), vec2(0.76, 0.82), soft);
			low = vec2(0.31, 0.67);
			high = vec2(0.69, 0.77);
			door = rect(p, vec2(0.30, -1.0), vec2(0.70, 0.63), soft);
		} else {
			frame = rect(p, vec2(0.285, 0.235), vec2(0.715, 0.795), soft);
		}
		color = mix(color, trim, frame);
		rough = mix(rough, 0.6, frame);

		vec2 pane = (p - low) / (high - low);
		// The bar across the middle, and up the middle of wide shop windows.
		float glass = rect(p, low, high, soft);
		if (!shop && door == 0.0 && high.y - low.y > 0.3) {
			glass *= 1.0 - rect(p, vec2(0.0, 0.505), vec2(1.0, 0.53), soft);
		}
		if (glass > 0.0) {
			vec3 look = normalize(world_position - CAMERA_POSITION_WORLD);
			vec3 sight = vec3(dot(look, right), look.y, -dot(look, world_normal));
			vec2 room = vec2(column_width, story_height);
			// Two windows make one shop. facade_details.gd does the same sum for the signs.
			int kind = (int(round(COLOR.a * 255.0)) * 5 + int(floor(UV.x)) / 2 * 3) % 7;
			inside = shop ? shop_color(p * room, room, sight, id, kind) : room_color(p * room, room, sight, id);
			vec4 cloth = curtains(pane, id, TIME);
			if (!shop) {
				inside = mix(inside, cloth.rgb * 0.8, cloth.a);
			} else {
				inside *= 0.85;
			}
			// A few rooms have their lights on.
			// By night the rest is dark.
			bool is_lit = room_random(id + 23.0) > dark_rooms || shop;
			inside *= is_lit ? vec3(1.5, 1.25, 0.95) * mix(1.0, 1.25, night) : vec3(mix(0.42, 0.015, night));
		}
		color = mix(color, vec3(0.02), glass);
		glassy = glass;
		vec3 door_color = mix(vec3(0.02, 0.05, 0.04), vec3(0.16, 0.02, 0.02), room_random(id + 53.0));
		float panel = rect(fract(vec2((p.x - 0.30) / 0.2, p.y / 0.21)), vec2(0.15), vec2(0.85), soft * 5.0);
		color = mix(color, door_color * mix(0.7, 1.15, panel), door);
		rough = mix(rough, 0.35, door);
	}

	ALBEDO = color;
	ROUGHNESS = mix(rough, 0.04, glassy);
	SPECULAR = mix(0.4, 0.75, glassy);
	EMISSION = inside * glassy * 0.55;
	NORMAL_MAP = mix(texture(normal_map, wall_uv).rgb, vec3(0.5, 0.5, 1.0), glassy);
}
