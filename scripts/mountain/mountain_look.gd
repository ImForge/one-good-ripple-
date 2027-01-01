class_name MountainLook
## Every material on the mountain, and whether this is a phone.
##
## Each one is made once and shared. All of them know how much fresh snow there is, so a
## blizzard turns everything white together.

const IRON := preload("res://shaders/mountain/iron.gdshader")
const TEXTURES := "res://assets/textures/"

## name: settings for shaders/mountain/iron.gdshader. "grain" picks the image pair.
const SETTINGS := {
	"bare_iron": {grain = "asphalt", metal = 0.95, roughness = 0.42, rust = 0.16, bumps = 0.30},
	"cast_iron": {grain = "asphalt", metal = 0.85, roughness = 0.62, rust = 0.10, bumps = 0.7, grain_meters = 0.5},
	"old_iron": {grain = "asphalt", metal = 0.8, roughness = 0.6, rust = 0.46, bumps = 0.5},
	"girder": {grain = "plaster", metal = 0.35, roughness = 0.5, rust = 0.30, bumps = 0.35, grime = 0.0},
	"bright_steel": {grain = "asphalt", metal = 1.0, roughness = 0.20, rust = 0.0, bumps = 0.10, grime = 0.15},
	"brass": {grain = "asphalt", metal = 1.0, roughness = 0.24, bumps = 0.10, grime = 0.0},
	"lacquer": {grain = "plaster", metal = 0.30, roughness = 0.38, coat = 1.0, flakes = 0.35, bumps = 0.05, grain_meters = 2.0, grime = 0.55},
	"enamel": {grain = "plaster", metal = 0.10, roughness = 0.34, coat = 0.5, bumps = 0.08, grime = 0.3},
	"tire": {grain = "asphalt", metal = 0.0, roughness = 0.90, bumps = 0.5, grain_meters = 0.4, grime = 0.0, gets_snow = 0.0},
	"canvas": {grain = "plaster", metal = 0.0, roughness = 0.95, bumps = 2.0, grain_meters = 0.35, grime = 0.1},
	"timber": {grain = "wood", metal = 0.0, roughness = 0.80, bumps = 1.2, picture = 0.8, grain_meters = 1.4, grime = 0.0},
	"masonry": {grain = "stone", metal = 0.0, roughness = 0.90, bumps = 1.3, picture = 0.9, grain_meters = 3.0, grime = 0.0},
	"gravel": {grain = "rock", metal = 0.0, roughness = 0.95, bumps = 2.5, picture = 0.9, grain_meters = 0.8, grime = 0.0},
	"concrete": {grain = "asphalt", metal = 0.0, roughness = 0.9, bumps = 0.8, picture = 0.7, grain_meters = 3.0, grime = 0.0},
	"coal": {grain = "rock", metal = 0.05, roughness = 0.55, bumps = 2.5, grain_meters = 0.5, gets_snow = 0.3},
}

static var _ready_keys := {}
static var _all: Array[ShaderMaterial] = []
static var _fresh := 0.0


## Same answer as Handheld, for the version of the game that doesn't have it yet.
static func is_phone() -> bool:
	return OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()


## The plain renderer that phones use. It has no volumetric fog, for example.
static func is_simple() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Call this before building anything with MeshKit. The city only needs a few of them.
static func prepare(keys: Array = SETTINGS.keys()) -> void:
	for key: String in keys:
		if _ready_keys.has(key):
			continue
		_ready_keys[key] = true
		var settings: Dictionary = SETTINGS[key]
		var material := ShaderMaterial.new()
		material.shader = IRON
		material.set_shader_parameter("lift", 1.4 if is_simple() else 1.0)
		for setting: String in settings:
			if setting == "grain":
				material.set_shader_parameter("grain_color", load(TEXTURES + settings.grain + "_color.png"))
				material.set_shader_parameter("grain_normal", load(TEXTURES + settings.grain + "_normal.png"))
			else:
				material.set_shader_parameter(setting, settings[setting])
		material.set_shader_parameter("fresh", _fresh)
		Surfaces.add(key, material)
		_all.append(material)


## Another material that should turn white in a blizzard.
static func follow(material: ShaderMaterial) -> void:
	_all.append(material)
	material.set_shader_parameter("fresh", _fresh)


static func forget(material: ShaderMaterial) -> void:
	_all.erase(material)


static func set_fresh(amount: float) -> void:
	if absf(amount - _fresh) < 0.004:
		return
	_fresh = amount
	for material in _all:
		material.set_shader_parameter("fresh", amount)
