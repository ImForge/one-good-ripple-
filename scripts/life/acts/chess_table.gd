extends Act
## The chess tables of Washington Square. Sit down, and an old master shows you a
## position: white to move, and one move wins at once. That is yours to find.

## fen: the position, written the way chess players do, from the top row down.
## moves: the first one is checkmate and the others are not.
const PUZZLES: Array[Dictionary] = [
	{fen = "6k1/5ppp/8/8/8/8/5PPP/R5K1", moves = ["a1a8", "a1d1", "h2h4"], why = "His king has no way out of the back row."},
	{fen = "6rk/6pp/8/6N1/8/8/6PP/6K1", moves = ["g5f7", "g5h7", "g5e6"], why = "Smothered! His own pieces lock him in."},
	{fen = "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR", moves = ["h5f7", "h5e5", "c4f7"], why = "The scholar's mate. Every kid in this park knows it."},
	{fen = "7k/R7/1R6/8/8/8/8/6K1", moves = ["b6b8", "a7a8", "b6h6"], why = "Two rooks, like a staircase."},
	{fen = "7k/R7/5N2/8/8/8/8/6K1", moves = ["a7h7", "a7a8", "f6d7"], why = "The knight guards the rook. The Arabs knew this a thousand years ago."},
]
const NAMES := {"p": "Pawn", "n": "Knight", "b": "Bishop", "r": "Rook", "q": "Queen", "k": "King"}
const SQUARE := 0.066
const TOP := 0.745
const CALLS: Array[String] = ["You play? Sit, sit.", "White to move. One move wins.", "Five dollars if you see it!"]
const PRIZE := 5.0

var seat: Seat
var solved := 0

var _master: Person
var _pieces := {}              ## square, like "a1": the piece that stands there.
var _letters := {}             ## square: its letter in the FEN.
var _puzzle: Dictionary
var _order: Array[int] = []
var _moves: Array = []
var _look: CloseLook

static var _meshes := {}


func set_up() -> void:
	duration = 600.0
	var kit := MeshKit.new()
	var stone := Color(0.72, 0.71, 0.68)
	kit.bar("stone", Vector3.ZERO, Vector3(0, 0.68, 0), 0.17, 0.11, 12, stone)
	kit.block("stone", Vector3(0, 0.68, 0), Vector3(0.78, 0.06, 0.78), stone)
	for file in 8:
		for rank in 8:
			var tint := Color(0.88, 0.84, 0.74) if (file + rank) % 2 else Color(0.20, 0.27, 0.22)
			kit.box("painted_metal", _get_place(file, rank) + Vector3.DOWN * 0.002, Vector3(SQUARE, 0.004, SQUARE), tint)
	for z: float in [-0.78, 0.78]:
		kit.bar("stone", Vector3(0, 0, z), Vector3(0, 0.42, z), 0.13, 0.19, 12, stone)
	# The clock that nobody looks at today.
	kit.block("wood", Vector3(-0.33, 0.74, 0), Vector3(0.07, 0.08, 0.17), Color(0.40, 0.24, 0.14))
	for z: float in [-0.04, 0.04]:
		kit.bar("plain", Vector3(-0.294, 0.785, z), Vector3(-0.292, 0.785, z), 0.030, 0.030, 16, Color(0.95, 0.94, 0.90))
	add_mesh(kit, Vector3.ZERO, Vector3(0.78, 0.74, 0.78))
	_master = cast_sitting(["male_adult_03", "male_adult_05", "gardener_male_01"].pick_random(), Vector3(0, 0, 0.78), Vector3.ZERO, ["sit_table", "sit_think"])
	seat = ChessSeat.new()
	seat.position = Vector3(0, 0, -0.78)
	seat.rotation.y = PI
	seat.exit = Vector3(0.75, 0.05, 0.0)
	add_child(seat)
	seat.sat_down.connect(_start)
	seat.stood_up.connect(_stop)
	for i in PUZZLES.size():
		_order.append(i)
	_order.shuffle()
	set_puzzle(_order[0])


func beat(_number: int) -> float:
	if seat.player == null and get_player_distance() < 10.0:
		_master.say_silently(CALLS.pick_random())
	return randf_range(11.0, 20.0)


func get_prompt(_someone: Person) -> String:
	return "Play chess" if seat.player == null else ""


func use(_someone: Person, who: Player) -> void:
	if seat.player == null:
		seat.use(who)


func _start() -> void:
	must_stay = true
	_look = CloseLook.begin(self, Vector3(0, 1.26, -0.50), Vector3(0, TOP, 0.0))
	_ask()


func _stop() -> void:
	must_stay = false
	if is_instance_valid(_look):
		_look.end()
	var hud := Hud.find(self)
	if hud and hud.is_asking_about(_master):
		hud.stop_asking()


func _ask() -> void:
	var hud := Hud.find(self)
	if seat.player == null or hud == null:
		return
	if solved >= _order.size():
		_master.say_silently("You solved them all. Now go and teach somebody.")
		return
	_moves = _puzzle.moves.duplicate()
	_moves.shuffle()
	var words: Array[String] = []
	for move: String in _moves:
		var taken := _letters.has(move.substr(2, 2))
		words.append("%s %s %s" % [NAMES[_letters[move.substr(0, 2)].to_lower()], "takes on" if taken else "to", move.substr(2, 2)])
	_master.say_silently("You have white. Checkmate in one move.")
	hud.ask(words, func(number: int) -> void: answer(_moves[number]), _master)


## Plays the move on the board. "move" is where from and where to, like "a1a8".
func answer(move: String) -> void:
	var is_right: bool = move == _puzzle.moves[0]
	_slide(move)
	seat.player.get_model().hands.reach_once("right_hand", to_global(_find_place(move.substr(2, 2)) + Vector3.UP * 0.08), 0.9)
	var tween := create_tween()
	tween.tween_interval(0.9)
	if is_right:
		solved += 1
		tween.tween_callback(func() -> void:
			_master.say_silently("Checkmate! " + _puzzle.why)
			player.wallet.earn(PRIZE)
			Sounds.play("coins", self, to_global(Vector3.UP), -6.0, 12.0)
			if solved == 3:
				life.make_ripple("An old master found someone to pass it on to."))
		tween.tween_interval(4.2)
		tween.tween_callback(func() -> void: set_puzzle(_order[solved % _order.size()]))
	else:
		tween.tween_callback(func() -> void: _master.say_silently("He gets away. Look again. Where can the king go?"))
		tween.tween_interval(2.8)
		tween.tween_callback(set_puzzle.bind(PUZZLES.find(_puzzle)))
	tween.tween_callback(_ask)


func set_puzzle(number: int) -> void:
	for piece: Node3D in _pieces.values():
		piece.queue_free()
	_pieces.clear()
	_letters.clear()
	_puzzle = PUZZLES[number]
	var rows: PackedStringArray = _puzzle.fen.split("/")
	for i in 8:
		var file := 0
		for letter in rows[i]:
			if letter.is_valid_int():
				file += int(letter)
				continue
			var square := "%s%d" % ["abcdefgh"[file], 8 - i]
			var piece := MeshInstance3D.new()
			piece.mesh = _get_mesh(letter)
			piece.position = _get_place(file, 7 - i)
			piece.rotation.y = 0.0 if letter == letter.to_upper() else PI
			piece.scale = Vector3.ONE * 1.3
			piece.visibility_range_end = 25.0
			add_child(piece)
			_pieces[square] = piece
			_letters[square] = letter
			file += 1


func _slide(move: String) -> void:
	var from := move.substr(0, 2)
	var to := move.substr(2, 2)
	var piece: Node3D = _pieces[from]
	var start := piece.position
	var goal := _find_place(to)
	var loser: Node3D = _pieces.get(to)
	var tween := create_tween()
	tween.tween_method(func(share: float) -> void:
		piece.position = start.lerp(goal, share) + Vector3.UP * sin(share * PI) * 0.06, 0.0, 1.0, 0.6)
	tween.tween_callback(func() -> void:
		if loser:
			loser.visible = false
		Sounds.play("click", self, piece.global_position, -6.0, 10.0, 0.7))


func _find_place(square: String) -> Vector3:
	return _get_place("abcdefgh".find(square[0]), int(square[1]) - 1)


## White sits at -Z and looks at +Z, so the a-file, on the left, is at +X.
func _get_place(file: int, rank: int) -> Vector3:
	return Vector3((3.5 - file) * SQUARE, TOP, (rank - 3.5) * SQUARE)


static func _get_mesh(letter: String) -> ArrayMesh:
	if not _meshes.has(letter):
		var kit := MeshKit.new()
		_draw_piece(kit, letter.to_lower(), Color(0.93, 0.88, 0.76) if letter == letter.to_upper() else Color(0.11, 0.08, 0.07))
		_meshes[letter] = kit.make_mesh()
	return _meshes[letter]


static func _draw_piece(kit: MeshKit, kind: String, color: Color) -> void:
	var height: float = {"p": 0.030, "n": 0.034, "b": 0.046, "r": 0.036, "q": 0.056, "k": 0.060}[kind]
	var up := Vector3.UP
	var paint := "painted_metal"
	kit.bar(paint, Vector3.ZERO, up * 0.008, 0.021, 0.019, 14, color)
	kit.bar(paint, up * 0.008, up * height, 0.014, 0.008, 12, color)
	match kind:
		"p":
			_draw_ball(kit, up * (height + 0.007), 0.0115, color)
		"b":
			_draw_ball(kit, up * (height + 0.006), 0.0125, color)
			kit.bar(paint, up * (height + 0.012), up * (height + 0.026), 0.0095, 0.001, 12, color)
		"r":
			kit.bar(paint, up * height, up * (height + 0.014), 0.014, 0.015, 14, color)
			for i in 5:
				var out := Vector3.RIGHT.rotated(up, TAU * i / 5.0) * 0.0115
				kit.block(paint, out + up * (height + 0.014), Vector3(0.006, 0.006, 0.006), color)
		"n": # A neck that leans forward, a long head and two ears.
			kit.bar(paint, up * 0.018 + Vector3.FORWARD * 0.003, Vector3(0, height + 0.016, 0.004), 0.013, 0.009, 10, color)
			kit.bar(paint, Vector3(0, height + 0.016, -0.004), Vector3(0, height + 0.006, 0.021), 0.0095, 0.006, 10, color)
			for x: float in [-0.005, 0.005]:
				kit.bar(paint, Vector3(x, height + 0.020, -0.002), Vector3(x, height + 0.031, -0.004), 0.003, 0.001, 6, color)
		"q":
			kit.bar(paint, up * height, up * (height + 0.014), 0.009, 0.016, 14, color)
			for i in 7:
				_draw_ball(kit, Vector3.RIGHT.rotated(up, TAU * i / 7.0) * 0.0135 + up * (height + 0.016), 0.0035, color)
			_draw_ball(kit, up * (height + 0.018), 0.006, color)
		"k":
			kit.bar(paint, up * height, up * (height + 0.014), 0.009, 0.015, 14, color)
			kit.block(paint, up * (height + 0.014), Vector3(0.005, 0.020, 0.005), color)
			kit.box(paint, up * (height + 0.026), Vector3(0.015, 0.005, 0.005), color)


static func _draw_ball(kit: MeshKit, at: Vector3, size: float, color: Color) -> void:
	kit.skin("painted_metal", [[at + Vector3.FORWARD * size, 0.0, 0.0], [at + Vector3.FORWARD * size * 0.7, size * 0.7, size * 0.7], [at, size, size], [at + Vector3.BACK * size * 0.7, size * 0.7, size * 0.7], [at + Vector3.BACK * size, 0.0, 0.0]], 10, color)


## Sitting here means playing, so the clock on the screen stays away.
class ChessSeat extends Seat:
	func get_prompt() -> String:
		return "Stand up" if player else "Play chess"

	func get_status() -> String:
		return "Find the move that wins"
