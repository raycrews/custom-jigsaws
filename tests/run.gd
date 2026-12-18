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
	_rules()
	_scale()
	_play()
	_recovery()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	print("Custom Puzzles checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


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


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = down
	root.push_input(e, true)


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


func _play() -> void:
	var path := folder.path_join("input.png")
	var image := Image.create(480, 320, false, Image.FORMAT_RGB8)
	image.fill(Color("ca7241"))
	image.set_pixel(7, 13, Color.WHITE)
	check(image.save_png(path) == OK, "photo fixture")
	_open()
	check(game.page == "setup", "new player starts at setup")
	game._files_dropped(PackedStringArray([path]))
	game.setup.seed_value = 437
	game.setup._refresh()
	var start: Vector2 = game.setup.start_button.get_global_rect().get_center()
	_mouse(start, true)
	_mouse(start, false)
	check(game.page == "table", "start from UI")
	if game.model == null:
		game.free()
		return
	var p: Puzzle = game.model
	check(p.cuts.horizontal == game.setup.preview.cuts.horizontal, "preview matches pieces")
	var half := p.cuts.cell / 2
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
	game.board.dragged = p.membership[0]
	game.board.finish_drag()
	check(game.page == "done" and p.solved(), "game recognizes completion")
	stopped = p.elapsed
	game.return_to_game()
	game.last_tick -= 5000000
	game._tick()
	check(p.elapsed == stopped, "completion stops clock")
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
