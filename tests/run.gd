extends SceneTree

const Puzzle = preload("res://scripts/puzzle.gd")
const Store = preload("res://scripts/save_store.gd")
const MAIN = preload("res://main.tscn")

var failures := 0
var checks := 0
var folder: String
var game


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _run() -> void:
	var base := OS.get_environment("PUZZLE_TEST_DIR")
	if base.is_empty():
		base = ProjectSettings.globalize_path("user://")
	folder = base.path_join("test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	check(DirAccess.make_dir_recursive_absolute(folder) == OK, "create isolated save folder")
	_branding()
	_rules()
	_rotations()
	_scale()
	_play()
	_recovery()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Custom Jigsaws checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


func _branding() -> void:
	check(ProjectSettings.get_setting("application/config/name") == "Custom Jigsaws", "new game title")
	var data := folder.path_join("Custom Jigsaws")
	var current := data.path_join("table")
	var legacy := folder.path_join("Custom Puzzles/table")
	check(Store.table_folder(data) == current, "new installations use the new game name")
	check(DirAccess.make_dir_recursive_absolute(legacy) == OK, "create legacy save fixture")
	check(Store.table_folder(data) == legacy, "upgrades use the original table")
	check(DirAccess.make_dir_recursive_absolute(current) == OK, "create current save fixture")
	check(Store.table_folder(data) == current, "current table takes priority")
	for path in [current, data, legacy, legacy.get_base_dir()]:
		DirAccess.remove_absolute(path)


func _make(grid: Vector2i, pixels: Vector2i) -> Puzzle:
	var model := Puzzle.new(grid, pixels)
	var rng := RandomNumberGenerator.new()
	rng.seed = 685
	model.deal(rng, 1.8)
	return model


func _rules() -> void:
	var p := _make(Vector2i(3, 2), Vector2i(900, 600))
	check(p.count == 6 and p.offsets.size() == 6, "six independent pieces")
	for id in 6:
		p.turns[id] = 0
		p.offsets[id] = Vector2(1000 * id, 500)
	p.offsets[2] = p.offsets[3]
	check(not p.drop(2, 40), "end of one row does not join start of next")
	p.offsets[0] = p.offsets[1] + Vector2(0, 51)
	check(not p.drop(0, 50), "out of range")
	var anchor := p.offset(1)
	p.offsets[0] = anchor + Vector2(-21, 6)
	check(p.drop(0, 50) and p.offset(0) == anchor and p.offset(1) == anchor, "snap offset")
	p.offsets[4] = anchor + Vector2(10, 10)
	p.offsets[5] = anchor - Vector2(3, 4)
	check(p.drop(0, 50) and p.offsets.size() == 3, "one drop joins multiple neighboring groups")
	check(not p.solved(), "disconnected pieces aren't a win")
	p.offsets[2] = p.offset(0)
	p.offsets[3] = p.offset(0)
	check(p.drop(0, 3) and p.solved(), "win anywhere")
	print("Checked grid adjacency, wrong neighbor, group joins and completion")


func _rotations() -> void:
	for n in [2, 3, 6, 11]:
		var dealt := _make(Vector2i(n, 1), Vector2i(1200, 360))
		var distinct := {}
		for id in n:
			check(dealt.pose(id).determinant() == 1.0, "front faces up, no reflection")
			distinct[dealt.turns[id]] = true
		check(distinct.size() == mini(n, 4), "mixed directions on every deal")
	var p := _make(Vector2i(3, 2), Vector2i(900, 600))
	for id in p.count:
		p.turns[id] = 0
		p.offsets[id] = Vector2(1500 * id, 200)
	p.offsets[0] = p.offsets[1]
	p.turns[0] = 1
	check(not p.drop(0, 42), "different orientations cannot join at equal offsets")
	p.turns[1] = 1
	check(p.drop(0, 42), "a sideways pair can join")
	var pivot := p.pose(1) * p.piece_center(1)
	var relative := p.pose(0) * p.piece_center(0) - pivot
	var original := p.pose(0)
	for i in 4:
		p.rotate_group(p.membership[1], pivot, 1)
		relative = Vector2(-relative.y, relative.x)
		check((p.pose(1) * p.piece_center(1)).is_equal_approx(pivot), "pivot remains in place")
		check((p.pose(0) * p.piece_center(0)).is_equal_approx(pivot + relative), "pair stays rigid")
	check(p.pose(0).is_equal_approx(original), "four rotations return to start")
	var broken := p.snapshot().duplicate(true)
	broken.turns[p.membership[1]] = 4
	check(not Puzzle.new(p.grid, Vector2i(900, 600)).restore(broken), "invalid turns rejected")
	print("Checked mixed turns, sideways joins, group pivots and face-up rendering")


func _scale() -> void:
	for example in [
		[Vector2i(8, 3), Vector2i(2700, 440)],
		[Vector2i(3, 9), Vector2i(400, 3200)],
		[Vector2i(30, 30), Vector2i(4000, 3000)],
		[Vector2i(1, 5), Vector2i(600, 1200)],
		[Vector2i(6, 1), Vector2i(800, 200)]
	]:
		var p := _make(example[0], example[1])
		var area := 0.0
		for i in p.count:
			var polygon := p.cuts.polygon(i)
			var triangles := Geometry2D.triangulate_polygon(polygon)
			check(not triangles.is_empty(), "piece %d triangulates" % i)
			for k in range(0, triangles.size(), 3):
				var a := polygon[triangles[k]]
				var b := polygon[triangles[k + 1]]
				var c := polygon[triangles[k + 2]]
				area += absf((b - a).cross(c - a)) / 2
		check(is_equal_approx(area, p.size.x * p.size.y), "cuts tile rectangle")
		var copy := Puzzle.new(example[0], example[1])
		check(copy.restore(bytes_to_var(var_to_bytes(p.snapshot()))), "reload full grid")
		check(copy.snapshot() == p.snapshot(), "grid round trip")
		print("Checked ", example[0], " puzzle on ", example[1], " image")


func _open() -> void:
	game = MAIN.instantiate()
	game.store = Store.new(folder)
	root.add_child(game)
	game.set_process(false)


func _mouse(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT, reverse := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.shift_pressed = reverse
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func _right_click(at: Vector2, reverse := false) -> void:
	_mouse(at, true, MOUSE_BUTTON_RIGHT, reverse)
	_mouse(at, false, MOUSE_BUTTON_RIGHT, reverse)


func _drag(start: Vector2, end: Vector2) -> void:
	_mouse(start, true)
	var motion := InputEventMouseMotion.new()
	motion.position = end
	motion.relative = end - start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	_mouse(end, false)


func _screen(point: Vector2) -> Vector2:
	return game.board.table.to_global(point)


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_mouse(at, true)
	_mouse(at, false)


func _test_rotation_choice() -> void:
	var checkbox: CheckBox = game.setup.rotate_pieces
	check(checkbox.button_pressed, "random rotation starts checked")
	_click(checkbox)
	check(not checkbox.button_pressed, "clicking the label turns off random rotation")
	game.setup._adjust(0, 1)
	check(not checkbox.button_pressed, "adjusting columns preserves choice")
	_click(game.setup.start_button)
	var puzzle: Puzzle = game.model
	check(puzzle.count == 8 and puzzle.turns.values().count(0) == puzzle.count,
			"unchecked deal starts every piece upright")
	check(puzzle.offsets.size() == puzzle.count, "upright pieces still arrive scattered")
	var at := _screen(puzzle.pose(0) * puzzle.piece_center(0))
	_right_click(at)
	check(puzzle.turns[0] == 1, "right-click still rotates after an upright deal")
	_mouse(at, true)
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	root.push_input(key, true)
	_mouse(at, false)
	check(puzzle.turns[0] == 2, "R still rotates after an upright deal")
	check(Store.new(folder).resume().puzzle.turns == puzzle.turns, "upright deal saves manual turns")
	game.new_puzzle()
	check(not checkbox.button_pressed, "next puzzle remembers upright start despite manual turns")
	_click(checkbox)
	_click(game.setup.back_button)
	game.new_puzzle()
	check(not checkbox.button_pressed, "canceling setup keeps the last started choice")
	game.free()
	_open()
	game.new_puzzle()
	checkbox = game.setup.rotate_pieces
	check(not checkbox.button_pressed, "unchecked choice survives restart")
	_click(checkbox)
	game.setup._adjust(0, -1)
	print("Checked rotation option, upright deal and both manual controls")


func _play() -> void:
	var path := folder.path_join("input.png")
	var image := Image.create(480, 320, false, Image.FORMAT_RGB8)
	image.fill(Color("ca7241"))
	image.set_pixel(7, 13, Color.WHITE)
	check(image.save_png(path) == OK, "photo fixture")
	_open()
	check(game.page == "setup", "new player starts at setup")
	game._files_dropped(PackedStringArray([path]))
	_test_rotation_choice()
	game.setup.seed_value = 437
	game.setup._refresh()
	_click(game.setup.start_button)
	check(game.page == "table", "start from UI")
	if game.model == null:
		game.free()
		return
	var p: Puzzle = game.model
	check(p.turns.values().count(0) < p.count, "checked deal mixes orientations")
	check(p.cuts.horizontal == game.setup.preview.cuts.horizontal, "preview matches pieces")
	var half := p.cuts.cell / 2
	for id in [0, 1]:
		var at := _screen(p.pose(id) * p.piece_center(id))
		var initial: int = p.turns[id]
		_right_click(at)
		check(p.turns[id] == (initial + 1) % 4, "right-click rotates clockwise")
		_right_click(at, true)
		check(p.turns[id] == initial, "shift reverses turn")
		for k in posmod(-initial, 4):
			_right_click(at)
		check(p.turns[id] == 0, "piece can be turned upright")
	var first := _screen(p.offset(0) + half)
	var near_one := _screen(p.offset(1) + half + Vector2(7, 8))
	_drag(first, near_one)
	check(p.membership[0] == p.membership[1] and p.offsets.size() == 5, "drag to join a pair")
	var autosave := Store.new(folder).resume()
	check(autosave.puzzle.membership == p.membership, "drop automatically saves")
	var before := p.offset(0)
	var second := _screen(p.offset(1) + p.origin(1) + half)
	var shift := Vector2(-19, 11)
	_drag(second, second + shift)
	check((p.offset(0) - before).is_equal_approx(shift / p.zoom) and p.offset(0) == p.offset(1),
			"grab second member to drag whole pair")
	var contact := p.piece_center(1) + Vector2(-27, 39)
	var pointer := _screen(p.pose(1) * contact)
	_mouse(pointer, true)
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	root.push_input(key, true)
	_mouse(pointer, false)
	check(p.turns[p.membership[0]] == 1, "R rotates dragged pair")
	check(_screen(p.pose(1) * contact).is_equal_approx(pointer), "drag keeps contact under pointer")
	check(Store.new(folder).resume().puzzle.turns == p.turns, "orientation autosaved")
	var center := p.center
	var pan := Vector2(24, -5)
	var empty: Vector2 = game.board.global_position + Vector2(16, 25)
	_drag(empty, empty + pan)
	check(p.center.is_equal_approx(center - pan / p.zoom), "pan from table")
	var focus := Vector2(301, 181)
	var anchor: Vector2 = game.board.world(focus)
	game.board.zoom_by(1.2, focus)
	check(anchor.is_equal_approx(game.board.world(focus)), "zoom about cursor")
	game._set_background(false)
	game.last_tick -= 2000000
	game.pause()
	var paused := p.elapsed
	check(paused >= 2, "active time counted")
	game.last_tick -= 3000000
	game._tick()
	check(p.elapsed == paused, "paused time ignored")
	game.return_to_game()
	game._set_background(true)
	var away := p.elapsed
	game.last_tick -= 6000000
	game._tick()
	check(p.elapsed == away, "minimized / inactive time ignored")
	game._set_background(false)
	game.last_tick -= 1000000
	game.free()
	var stopped := p.elapsed
	check(stopped >= away + 1, "close saves last interval")
	check(DirAccess.rename_absolute(path, folder.path_join("moved.png")) == OK, "move source")
	OS.delay_msec(80)
	_open()
	check(game.page == "table", "resume on reopen")
	check(game.model.snapshot() == p.snapshot(), "resume identical positions, cuts, groups, view and time")
	check(game.model.elapsed == stopped, "no closed time added")
	check(game.setup.picture.get_data() == image.get_data(), "photo recovered without original")
	p = game.model
	for id in p.offsets:
		p.offsets[id] = Vector2(54, -80)
		p.turns[id] = 3
	game.board.dragged = p.membership[0]
	game.board.finish_drag()
	check(game.page == "done" and p.solved(), "game recognizes completion")
	check(p.turns[p.membership[0]] == 0, "final image appears upright")
	stopped = p.elapsed
	game.return_to_game()
	game.last_tick -= 5000000
	game._tick()
	check(p.elapsed == stopped, "completion stops clock")
	game.free()
	_open()
	game.new_puzzle()
	check(game.setup.rotate_pieces.button_pressed, "rechecking survives completion and restart")
	game.free()
	print("Checked pointer input, timer, close, moved photo, reopen, and completed game")


func _recovery() -> void:
	var store := Store.new(folder)
	var save := store.resume()
	check(not save.is_empty(), "load completed puzzle")
	var handle := FileAccess.open(folder.path_join("current.dat"), FileAccess.WRITE)
	handle.store_string("truncated")
	handle.close()
	var recovered := store.resume()
	check(store.recovered and not recovered.is_empty(), "fallback from truncated checkpoint")
	check(store.checkpoint(recovered.puzzle), "save after recovery")
	check(not Store.new(folder).resume().is_empty(), "replacement is readable")
	var old := recovered.puzzle.snapshot() as Dictionary
	old.erase("random_rotation")
	old.erase("turns")
	old.merge({"version": 1, "name": store.title, "photo": store.photo})
	var bytes := var_to_bytes(old)
	handle = FileAccess.open(folder.path_join("current.dat"), FileAccess.WRITE)
	handle.store_buffer(store._digest(bytes))
	handle.store_buffer(bytes)
	handle.close()
	var migrated := store.resume()
	check(not store.recovered and migrated.puzzle.snapshot() == recovered.puzzle.snapshot(),
			"legacy games retain their positions and upright orientation")
