class_name Suitcase
extends Interactable
## A suitcase. In your left hand it hangs upright and swings a little as you walk. Put it
## down and it stays where it is, with your clothes in it, until you pick it up again.
##
## Some of the neighbors carry one too.

const HAND := Vector3(-0.30, 0.80, 0.02) ## Where the handle hangs, seen from the one who carries it.
const SIZE := Vector3(0.17, 0.44, 0.58)
const COLORS: Array[Color] = [Color(0.30, 0.17, 0.09), Color(0.08, 0.08, 0.09), Color(0.12, 0.18, 0.30), Color(0.38, 0.08, 0.10), Color(0.35, 0.36, 0.38)]

static var _meshes := {}

var is_away := false

var _model: CharacterModel    ## Who carries it, or null while it stands on the ground.
var _person: Person
var _swing := 0.0
var _pace := 0.0


static func give_to(model: CharacterModel, color := Color.TRANSPARENT, person: Person = null) -> Suitcase:
	var suitcase := Suitcase.new()
	suitcase._model = model
	suitcase._person = person
	suitcase._draw(color if color.a > 0.0 else COLORS.pick_random())
	model.add_child(suitcase)
	suitcase.position = HAND
	return suitcase


## Now and then, and people in a suit much more often.
static func maybe_give_to(person: Person, look: Dictionary) -> void:
	if randf() < (0.6 if "business" in (look.file as String) else 0.05):
		give_to(person.get_model(), Color.TRANSPARENT, person)


func _ready() -> void:
	# The handle is at (0, 0, 0), so the middle hangs below it.
	focus = Vector3(0.0, 0.1, 0.0)
	if _model == null:
		super()


func is_carried() -> bool:
	return _model != null


func get_prompt() -> String:
	return "Your suitcase"


func can_use(player: Player) -> bool:
	return _model == null and player.fighter.carried == null


func use(player: Player) -> void:
	var hud := Hud.find(self)
	if hud == null:
		player.wardrobe.pick_up(self)
		return
	hud.ask(["Pick it up", "Change clothes", "Leave it here"] as Array[String], func(answer: int) -> void:
		if answer == 0:
			player.wardrobe.pick_up(self)
		elif answer == 1:
			player.wardrobe.open(), self)


## Stands it on the ground here. It becomes something you can use with E.
func stand_at(world: Node, place: Transform3D) -> void:
	_model.hands.let_go("left_hand")
	_model = null
	get_parent().remove_child(self)
	world.add_child(self)
	global_transform = place.translated_local(Vector3.UP * (SIZE.y + 0.06))
	visible = true
	add_to_group(GROUP)
	reset_physics_interpolation()


func _process(delta: float) -> void:
	if _model == null:
		return
	if _person:
		is_away = _person.state in [Person.State.SITTING, Person.State.TRAINING, Person.State.TROUBLE, Person.State.BUMPED]
	if visible == is_away:
		visible = not is_away
		if is_away:
			_model.hands.let_go("left_hand")
	if not visible:
		return
	var who := _model.get_parent()
	var speed := 0.0
	if who is Player:
		speed = (who as Player).get_ground_speed()
	elif _person:
		speed = _person.velocity.length()
	_swing = lerpf(_swing, clampf(speed * 0.055, 0.0, 0.26), 1.0 - exp(-5.0 * delta))
	_pace += delta * (4.2 + speed * 1.1)
	var turn := sin(_pace) * _swing
	rotation.x = turn
	position = HAND + Vector3(-0.03 * _swing, absf(sin(_pace)) * _swing * 0.10, sin(_pace) * _swing * 0.45)
	_model.hands.hold("left_hand", self, Vector3.ZERO)


func _exit_tree() -> void:
	if is_instance_valid(_model) and _model.hands:
		_model.hands.let_go("left_hand")


func _draw(color: Color) -> void:
	if not _meshes.has(color):
		var kit := MeshKit.new()
		draw(kit, color)
		_meshes[color] = kit.make_mesh()
	var body := MeshInstance3D.new()
	body.mesh = _meshes[color]
	body.layers = 1 | EnterableBuilding.INDOOR_LAYER
	body.visibility_range_end = 60.0
	add_child(body)


## The handle is at (0, 0, 0). The suitcase hangs below it and points forward.
static func draw(kit: MeshKit, color: Color) -> void:
	var middle := Vector3(0.0, -SIZE.y / 2.0 - 0.045, 0.0)
	var dark := color.darkened(0.45)
	var brass := Color(0.72, 0.56, 0.28)
	kit.box("cloth", middle, SIZE, color)
	# The two halves, the seam between them, and two straps around everything.
	kit.box("plain", middle, Vector3(0.012, SIZE.y + 0.008, SIZE.z + 0.008), dark)
	for z: float in [-0.17, 0.17]:
		kit.box("plain", middle + Vector3(0, 0, z), Vector3(SIZE.x + 0.010, SIZE.y + 0.010, 0.035), dark)
		for x: float in [-1.0, 1.0]:
			kit.box("metal", middle + Vector3(x * (SIZE.x / 2.0 + 0.007), 0.10, z), Vector3(0.006, 0.05, 0.05), brass)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]: # Leather corners.
				kit.box("plain", middle + Vector3(x * (SIZE.x / 2.0 - 0.018), y * (SIZE.y / 2.0 - 0.025), z * (SIZE.z / 2.0 - 0.025)), Vector3(0.046, 0.060, 0.060), dark)
	kit.bar("plain", Vector3(0, 0, -0.07), Vector3(0, 0, 0.07), 0.013, 0.013, 8, dark.darkened(0.3))
	for z: float in [-0.075, 0.075]:
		kit.bar("metal", Vector3(0, 0.002, z), Vector3(0, -0.05, z * 1.12), 0.007, 0.007, 6, brass)
