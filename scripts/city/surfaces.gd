@tool
class_name Surfaces
extends Object
## Every material in the city, by name. Each one is made once and then shared.

const SURFACE_SHADER := preload("res://shaders/surface.gdshader")
## Materials with a shader of their own.
const CAR_SHADERS := {
	"car_window": preload("res://shaders/cars/window.gdshader"),
	"engine_glass": preload("res://shaders/cars/window.gdshader"),
	"carbon": preload("res://shaders/cars/carbon.gdshader"),
}
const TEXTURES := "res://assets/textures/"

## name: settings for shaders/surface.gdshader. "texture" picks the image pair.
const SETTINGS := {
	# Outside
	"road": {"wear": 1.0, "gets_snow": 0.50, "gets_leaves": 0.12, "gets_wet": 1.0, "texture": "asphalt", "meters": 4.0, "large_variation": 0.5},
	"pavement": {"wear": 2.0, "gets_snow": 0.72, "gets_leaves": 0.40, "gets_wet": 1.0, "texture": "pavement", "meters": 3.0, "floor_turn": -0.507, "large_variation": 0.35},
	"path": {"gets_snow": 0.70, "gets_leaves": 0.65, "gets_wet": 1.0, "texture": "pavers", "meters": 2.2, "large_variation": 0.35},
	"grass": {"gets_snow": 1.0, "gets_leaves": 1.0, "is_grass": 1.0, "gets_wet": 0.45, "texture": "grass", "meters": 3.0, "large_variation": 0.6},
	"lot": {"gets_snow": 0.85, "gets_leaves": 0.25, "gets_wet": 1.0, "texture": "pavement", "meters": 4.0, "floor_turn": -0.507, "tint": Color(0.8, 0.8, 0.8), "large_variation": 0.5},
	"roof": {"gets_moss": 0.5, "gets_snow": 1.0, "gets_wet": 1.0, "texture": "roof", "meters": 4.0, "large_variation": 0.5},
	"court": {"gets_snow": 0.18, "gets_leaves": 0.15, "texture": "asphalt", "meters": 3.0, "tint": Color(1.6, 1.6, 1.6), "texture_color": 0.0, "large_variation": 0.25, "gets_wet": 1.0},
	"court_line": {"texture": "asphalt", "meters": 3.0, "tint": Color(2.4, 2.4, 2.35), "texture_color": 0.0, "gets_wet": 0.8},
	"road_paint": {"gets_snow": 0.42, "gets_wet": 0.9, "texture": "asphalt", "meters": 4.0, "tint": Color(1.0, 1.0, 0.97), "glow": Color(0.5, 0.5, 0.48), "glow_strength": 0.6, "night_glow": 0.04},
	"yellow_paint": {"gets_snow": 0.42, "gets_wet": 0.9, "texture": "asphalt", "meters": 4.0, "tint": Color(1.0, 0.72, 0.16), "glow": Color(0.52, 0.34, 0.05), "glow_strength": 0.6, "night_glow": 0.04},
	"brick": {"gets_snow": 0.9, "texture": "brick", "meters": 1.8, "tint": Color(1.45, 1.45, 1.45), "texture_color": 0.30},
	"stone": {"gets_snow": 0.9, "gets_moss": 0.55, "texture": "stone", "meters": 3.2},
	"trim_stone": {"gets_snow": 0.9, "gets_moss": 0.35, "texture": "stone", "meters": 3.2, "tint": Color(1.45, 1.45, 1.45)},
	"awning": {"gets_snow": 0.9, "gets_wet": 0.5, "texture": "plaster", "meters": 0.4, "bumps": 2.0},
	"slats": {"gets_snow": 0.95, "gets_wet": 0.7, "texture": "wood", "meters": 1.6},
	# Real iron. "metal" makes light bounce off like a mirror of steel, "dullness" blurs that
	# mirror, and "rust" eats it. The grain of asphalt is the grain of cast iron, only smaller.
	"iron": {"gets_snow": 0.95, "rust": 0.20, "metal": 0.55, "dullness": 0.62, "texture": "plaster", "grain": "asphalt", "texture_color": 0.0, "tint": Color(1.08, 1.08, 1.08), "meters": 0.7, "bumps": 0.55},
	"enamel": {"gets_snow": 0.95, "rust": 0.13, "metal": 0.20, "dullness": 0.45, "texture": "plaster", "grain": "asphalt", "texture_color": 0.0, "tint": Color(1.08, 1.08, 1.08), "meters": 1.1, "bumps": 0.16},
	"steel": {"gets_snow": 0.95, "rust": 0.06, "metal": 0.95, "dullness": 0.36, "texture": "plaster", "grain": "asphalt", "texture_color": 0.0, "tint": Color(1.08, 1.08, 1.08), "meters": 0.5, "bumps": 0.15},
	# Inside
	"wood": {"texture": "wood", "meters": 1.6},
	"dry_stone": {"texture": "stone", "meters": 3.2},
	"plaster": {"texture": "plaster", "meters": 3.0},
	"rubber": {"texture": "asphalt", "meters": 1.4, "tint": Color(0.42, 0.42, 0.45), "large_variation": 0.1},
	"tile": {"texture": "tile", "meters": 1.6},
	# Plain colors, for props and furniture. The color comes from each shape.
	"plain": {"dullness": 0.75},
	"cloth": {"texture": "plaster", "meters": 0.4, "bumps": 2.0},
	"painted_metal": {"dullness": 0.4},
	"metal": {"dullness": 0.3, "metal": 0.9},
	"screen": {"dullness": 0.2, "glow": Color(0.35, 0.45, 0.5), "glow_strength": 0.5},
	"lamp_glow": {"glow": Color(1.0, 0.86, 0.66), "glow_strength": 1.6, "night_glow": 3.0},
	# Car parts. "car_paint" takes each car's own color; the others ignore it.
	"car_paint": {"gets_snow": 0.85, "dullness": 0.30, "metal": 0.42},
	"car_stripe": {"gets_snow": 0.85, "dullness": 0.30, "tint": Color(0.86, 0.86, 0.84), "use_vertex_color": false},
	"car_glass": {"tint": Color(0.025, 0.03, 0.035), "dullness": 0.10, "use_vertex_color": false},
	"car_dark": {"tint": Color(0.07, 0.07, 0.075), "dullness": 0.8, "use_vertex_color": false},
	"car_chrome": {"tint": Color(0.75, 0.75, 0.77), "dullness": 0.25, "metal": 0.9, "use_vertex_color": false},
	"headlight": {"tint": Color(0.17, 0.18, 0.20), "dullness": 0.05, "metal": 0.75, "use_vertex_color": false},
	"gunmetal": {"tint": Color(0.27, 0.28, 0.30), "dullness": 0.34, "metal": 0.85, "use_vertex_color": false},
	# The inside of cars. Leather has the grain of asphalt, only much smaller.
	"leather": {"texture": "plaster", "grain": "asphalt", "texture_color": 0.0, "tint": Color(1.05, 1.05, 1.05), "meters": 0.16, "bumps": 0.35, "dullness": 0.62},
	"suede": {"dullness": 1.0},
	"soft": {"texture": "plaster", "grain": "asphalt", "texture_color": 0.0, "tint": Color(1.05, 1.05, 1.05), "meters": 0.10, "bumps": 0.25, "dullness": 0.85},
	"fabric": {"texture": "plaster", "texture_color": 0.0, "meters": 0.22, "bumps": 1.4},
	"carpet": {"texture": "plaster", "texture_color": 0.0, "meters": 0.12, "bumps": 3.0},
	"lining": {"texture": "plaster", "texture_color": 0.0, "meters": 0.30, "bumps": 0.7},
	"gloss": {"dullness": 0.10},
	"varnish": {"texture": "wood", "meters": 0.45, "texture_color": 0.35, "tint": Color(1.9, 1.9, 1.9), "dullness": 0.25, "bumps": 0.25},
	"cabin_glow": {"glow_by_color": 1.0, "glow": Color(1.0, 1.0, 1.0), "glow_strength": 0.9, "night_glow": 1.6},
	"tail_glow": {"glow": Color(1.0, 0.04, 0.03), "glow_strength": 0.9, "night_glow": 1.5, "tint": Color(0.5, 0.02, 0.02), "use_vertex_color": false},
	"mirror": {"tint": Color(0.92, 0.94, 0.96), "dullness": 0.02, "metal": 1.0, "use_vertex_color": false},
	"pink_glow": {"glow": Color(1.0, 0.16, 0.42), "glow_strength": 2.4, "tint": Color(0.6, 0.08, 0.2), "use_vertex_color": false},
	"amber_glow": {"glow": Color(1.0, 0.52, 0.04), "glow_strength": 2.6, "tint": Color(0.6, 0.3, 0.03), "use_vertex_color": false},
	"green_glow": {"glow": Color(0.05, 1.0, 0.25), "glow_strength": 2.0, "tint": Color(0.03, 0.5, 0.12), "use_vertex_color": false},
	"strobe": {"glow": Color(1.0, 1.0, 1.0), "glow_strength": 6.0, "use_vertex_color": false},
	"brake_glow": {"glow": Color(1.0, 0.05, 0.03), "glow_strength": 3.0, "tint": Color(0.6, 0.03, 0.03)},
	"car_red": {"tint": Color(0.50, 0.015, 0.018), "dullness": 0.08, "use_vertex_color": false},
}

const LACQUERED: Array[String] = ["car_paint", "car_stripe", "car_glass", "car_red", "headlight"]

static var _lacquer: Shader
static var _made := {}
## FacadeDetails asks for materials from another processor core. With this lock only
## one core at a time can use the list, so nobody reads it while it is changing.
static var _lock := Mutex.new()


static func find(key: String) -> Material:
	_lock.lock()
	if not _made.has(key):
		_made[key] = _make(key)
	var material: Material = _made[key]
	_lock.unlock()
	return material


static func has(key: String) -> bool:
	return SETTINGS.has(key) or CAR_SHADERS.has(key) or _made.has(key) or key == "clear_glass"


## Lets another part of the game bring its own material, for MeshKit to use by name.
static func add(key: String, material: Material) -> void:
	_made[key] = material


static func _make(key: String) -> Material:
	if key == "clear_glass":
		return _make_glass()
	if CAR_SHADERS.has(key):
		var look := ShaderMaterial.new()
		look.shader = CAR_SHADERS[key]
		if key == "engine_glass": # Clear enough to see the engine.
			look.set_shader_parameter("darkness", 0.10)
		return look
	if key == "shard":
		var shard := _make_glass()
		shard.albedo_color = Color(0.70, 0.88, 0.86, 0.42)
		return shard
	var settings: Dictionary = SETTINGS[key]
	var material := ShaderMaterial.new()
	material.shader = _make_lacquer() if key in LACQUERED else SURFACE_SHADER
	for setting: String in settings:
		if setting == "texture":
			set_textures(material, settings.texture, settings.get("grain", settings.texture))
		elif setting == "grain":
			continue
		else:
			material.set_shader_parameter(setting, settings[setting])
	return material


## The same shader with a clear layer on top that mirrors the street, like real car paint.
static func _make_lacquer() -> Shader:
	if _lacquer:
		return _lacquer
	var shader := Shader.new()
	_lacquer = shader
	shader.code = SURFACE_SHADER.code.replace("shader_type spatial;", "shader_type spatial;\n#define LACQUER")
	return shader


## The same shader again, for lawns whose corners are moved up and down (lawns.gd).
static func make_lawn() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SURFACE_SHADER.code.replace("shader_type spatial;", "shader_type spatial;\n#define LAWN")
	var material := ShaderMaterial.new()
	material.shader = shader
	for setting: String in SETTINGS.grass:
		if setting != "texture":
			material.set_shader_parameter(setting, SETTINGS.grass[setting])
	set_textures(material, SETTINGS.grass.texture)
	material.set_shader_parameter("use_vertex_color", false) # It means something else here.
	return material


static func set_textures(material: ShaderMaterial, texture: String, grain := texture) -> void:
	material.set_shader_parameter("color_map", load(TEXTURES + texture + "_color.png"))
	material.set_shader_parameter("normal_map", load(TEXTURES + grain + "_normal.png"))


## Glass you can see through, for cars and helicopters you can sit in.
static func _make_glass() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.55, 0.65, 0.68, 0.16)
	glass.roughness = 0.04
	glass.metallic_specular = 0.8
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return glass
