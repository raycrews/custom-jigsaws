extends RefCounted

const Puzzle = preload("res://scripts/puzzle.gd")
const VERSION := 2
const CURRENT := "current.dat"
const PREVIOUS := "previous.dat"

var folder: String
var photo := 0
var title := ""
var recovered := false


func _init(path: String = "") -> void:
	folder = table_folder(OS.get_user_data_dir()) if path.is_empty() else ProjectSettings.globalize_path(path)


static func table_folder(data_dir: String) -> String:
	# Godot derives user:// from the game title. Reuse existing tables in
	# place so upgrades preserve both checkpoints and the player's photos.
	var current := data_dir.path_join("table")
	var legacy := data_dir.get_base_dir().path_join("Custom Puzzles/table")
	if not DirAccess.dir_exists_absolute(current) and DirAccess.dir_exists_absolute(legacy):
		return legacy
	return current


func _path(file: String) -> String:
	return folder.path_join(file)


func _photo_path(slot: int) -> String:
	return _path("photo-%d.png" % slot)


func begin(puzzle: Puzzle, picture: Image, name: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	# Leave the old photo untouched until the new checkpoint is committed.
	var next := 1 - photo
	if picture.save_png(_photo_path(next)) != OK:
		return false
	if not _commit(puzzle, next, name):
		return false
	photo = next
	title = name
	return true


func checkpoint(puzzle: Puzzle) -> bool:
	return _commit(puzzle, photo, title)


func _commit(puzzle: Puzzle, slot: int, name: String) -> bool:
	var state := puzzle.snapshot()
	state.merge({"version": VERSION, "photo": slot, "name": name})
	var bytes := var_to_bytes(state)
	var temp := _path("writing.tmp")
	var handle := FileAccess.open(temp, FileAccess.WRITE)
	if not handle:
		return false
	handle.store_buffer(_digest(bytes))
	handle.store_buffer(bytes)
	handle.flush()
	var written := handle.get_error() == OK and handle.get_length() == bytes.size() + 32
	handle.close()
	if not written:
		return false
	if recovered:
		# The backup is the last known good checkpoint. Don't replace it with a bad one.
		if FileAccess.file_exists(_path(CURRENT)) and DirAccess.remove_absolute(_path(CURRENT)) != OK:
			return false
	elif FileAccess.file_exists(_path(CURRENT)):
		if DirAccess.rename_absolute(_path(CURRENT), _path(PREVIOUS)) != OK:
			return false
	if DirAccess.rename_absolute(temp, _path(CURRENT)) != OK:
		return false
	recovered = false
	return true


func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()


func has_save() -> bool:
	return FileAccess.file_exists(_path(CURRENT)) or FileAccess.file_exists(_path(PREVIOUS))


func resume() -> Dictionary:
	for file in [CURRENT, PREVIOUS]:
		var result := _read(_path(file))
		if not result.is_empty():
			recovered = file == PREVIOUS
			return result
	return {}


func _read(path: String) -> Dictionary:
	var handle := FileAccess.open(path, FileAccess.READ)
	if not handle or handle.get_length() <= 32 or handle.get_length() > 1024 * 1024:
		return {}
	var hash := handle.get_buffer(32)
	var body := handle.get_buffer(handle.get_length() - 32)
	if hash != _digest(body):
		return {}
	var state = bytes_to_var(body)
	if not state is Dictionary or state.get("version") not in [1, VERSION]:
		return {}
	if state.version == 1:
		# Existing games were all upright. Preserve their exact translations.
		if not state.get("offsets") is Dictionary:
			return {}
		state.turns = {}
		for group in state.offsets:
			state.turns[group] = 0
	if not state.get("grid") is Vector2i or not state.get("name") is String:
		return {}
	if not state.get("photo") is int or state.photo not in [0, 1]:
		return {}
	var grid: Vector2i = state.grid
	if grid.x < 1 or grid.y < 1 or grid.x > Puzzle.LIMIT or grid.y > Puzzle.LIMIT or grid.x * grid.y < 2:
		return {}
	var image := Image.new()
	if not FileAccess.file_exists(_photo_path(state.photo)) or image.load(_photo_path(state.photo)) != OK:
		return {}
	var puzzle := Puzzle.new(grid, image.get_size())
	if not puzzle.restore(state):
		return {}
	photo = state.photo
	title = state.name
	return {"puzzle": puzzle, "image": image}
