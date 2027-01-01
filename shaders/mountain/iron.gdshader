shader_type spatial;
render_mode cull_disabled;
// Physically based metal, paint, rubber and wood for everything that was built by hand
// on the mountain: the car, the bridge and the train. The numbers below are what makes
// iron look like iron: metal says whether light bounces off colored like a mirror of
// steel, and roughness says how blurry that mirror is.

uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float grain_meters = 0.9;
uniform float bumps = 0.35;
uniform float picture = 0.0;           // How much of the picture's own color shows.
uniform float metal : hint_range(0.0, 1.0) = 0.9;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform float coat = 0.0;              // A clear layer of lacquer on top.
uniform float flakes = 0.0;            // Tiny metal flakes inside car paint.
uniform float rust = 0.0;
uniform float grime = 0.25;            // Road dirt that sticks to the lower parts.
uniform float gets_snow = 1.0;
uniform float fresh = 0.0;
uniform float lift = 1.0;              // The plain renderer shows dark paint too dark.

varying vec3 place;                    // On the object itself, so nothing swims when it moves.
varying vec2 wrap;

float lump(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	vec4 low = vec4(dot(i, vec3(127.1, 311.7, 74.7))) + vec4(0.0, 127.1, 311.7, 438.8);
	vec4 a = fract(sin(low) * 43758.5453);
	vec4 b = fract(sin(low + 74.7) * 43758.5453);
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y);
}

void vertex() {
	place = VERTEX;
	vec3 out_way = abs(NORMAL);
	if (out_way.y > 0.7) {
		wrap = VERTEX.xz;
		TANGENT = vec3(1.0, 0.0, 0.0);
		BINORMAL = vec3(0.0, 0.0, -1.0);
	} else {
		TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		BINORMAL = normalize(cross(NORMAL, TANGENT));
		wrap = vec2(dot(VERTEX, TANGENT), -VERTEX.y);
	}
	wrap /= grain_meters;
}

void fragment() {
	vec3 color = min(pow(COLOR.rgb, vec3(2.2)) * lift, vec3(0.9));
	vec4 image = texture(grain_color, wrap);
	color *= mix(vec3(1.0), image.rgb * 2.0, picture);
	float shine = metal;
	float rough = roughness;
	float wear = lump(place * 3.1) * 0.6 + lump(place * 11.0) * 0.4;

	// Rust eats its way in from the worn places. It is not a metal anymore.
	float rusty = smoothstep(1.0 - rust, 1.18 - rust, wear + 0.12 * lump(place * 40.0));
	color = mix(color, mix(vec3(0.17, 0.055, 0.020), vec3(0.36, 0.145, 0.045), lump(place * 23.0)), rusty);
	shine = mix(shine, 0.12, rusty);
	rough = mix(rough, 0.92, rusty);

	rough = clamp(rough + (wear - 0.5) * 0.16, 0.04, 1.0);
	float dirty = grime * smoothstep(1.15, 0.35, place.y) * smoothstep(0.25, 0.75, wear);
	color = mix(color, vec3(0.30, 0.29, 0.28), dirty * 0.75);
	rough = mix(rough, 0.95, dirty);
	shine *= 1.0 - dirty;

	// The same rule as on the mountain: snow rests only on what faces up.
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float lies = smoothstep(0.80, 0.95, up.y + (wear - 0.5) * 0.30) * gets_snow * clamp(0.25 + fresh, 0.0, 1.0);
	vec3 turned = mat3(vec3(0.8, 0.36, -0.48), vec3(0.0, 0.8, 0.6), vec3(0.6, -0.48, 0.64)) * place; // So no pattern lines up with the edges.
	lies *= smoothstep(0.62 - fresh * 0.55, 0.75 - fresh * 0.45, lump(turned * 1.7 + 7.0) * 0.45 + lump(turned.zxy * 4.9) * 0.3 + lump(turned * 17.0) * 0.25);
	color = mix(color, vec3(0.88, 0.91, 0.95), lies);
	shine *= 1.0 - lies;
	rough = mix(rough, 0.75, lies);

	ALBEDO = color;
	METALLIC = shine;
	ROUGHNESS = rough;
	NORMAL_MAP = texture(grain_normal, wrap).rgb;
	NORMAL_MAP_DEPTH = bumps * (1.0 - lies * 0.5);
	if (flakes > 0.0) {
		float glint = fract(sin(dot(floor(place * 420.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		ALBEDO *= 1.0 + flakes * (glint - 0.4) * smoothstep(9.0, 2.0, -VERTEX.z);
	}
	CLEARCOAT = coat * (1.0 - max(max(lies, rusty), dirty));
	CLEARCOAT_ROUGHNESS = 0.06;
}
