extends Control

signal dropped(joined: bool)
signal view_changed

const Puzzle = preload("res://scripts/puzzle.gd")
const Piece = preload("res://scripts/piece.gd")

var model: Puzzle
var pieces: Array[Piece] = []
var table := Node2D.new()
var dragged := -1
var grabbed := Vector2.ZERO
var panning := false
var pan_origin := Vector2.ZERO
var pan_button := 0
var active := false
var complete: Sprite2D


func _ready() -> void:
	clip_contents = true
	add_child(table)
	table.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_update_view)


func setup(game: Puzzle, texture: Texture2D, new_game: bool) -> void:
	dragged = -1
	panning = false
	model = game
	for child in table.get_children():
		child.free()
	pieces.clear()
	complete = Sprite2D.new()
	complete.texture = texture
	complete.centered = false
	complete.scale = game.size / texture.get_size()
	table.add_child(complete)
	for id in game.count:
		var piece := Piece.new()
		piece.setup(game.cuts.polygon(id), texture, game.size, unit())
		table.add_child(piece)
		pieces.append(piece)
	_sync()
	if new_game:
		fit()
	else:
		_update_view()


func unit() -> float:
	return minf(model.cuts.cell.x, model.cuts.cell.y)


func _sync() -> void:
	for id in model.order:
		pieces[id].position = model.offset(id)
		pieces[id].visible = not model.solved()
		pieces[id].move_to_front()
	complete.visible = model.solved()
	complete.position = model.offset(0)


func _update_view() -> void:
	if not model:
		return
	table.scale = Vector2.ONE * model.zoom
	table.position = size * 0.5 - model.center * model.zoom
	view_changed.emit()


func fit() -> void:
	var box := Rect2()
	for piece in pieces:
		var bounds := Rect2(piece.position + piece.bounds.position, piece.bounds.size)
		box = box.merge(bounds) if box.has_area() else bounds
	var room := size - Vector2(96, 76)
	model.zoom = minf(room.x / box.size.x, room.y / box.size.y)
	model.center = box.get_center()
	_update_view()


func zoom_by(factor: float, anchor: Vector2) -> void:
	var before := world(anchor)
	model.zoom = clampf(model.zoom * factor, 0.005, maxf(6.0, 320.0 / unit()))
	model.center += before - world(anchor)
	_update_view()


func world(screen: Vector2) -> Vector2:
	return model.center + (screen - size * 0.5) / model.zoom


func pick(point: Vector2) -> int:
	if model.solved():
		return -1
	for i in range(model.count - 1, -1, -1):
		var id := model.order[i]
		if pieces[id].hit(point):
			return model.membership[id]
	return -1


func _lift(value: bool) -> void:
	for id in model.count:
		if model.membership[id] == dragged:
			pieces[id].lifted = value
			pieces[id].queue_redraw()


func _move(point: Vector2) -> void:
	model.offsets[dragged] = point - grabbed
	for id in model.count:
		if model.membership[id] == dragged:
			pieces[id].position = model.offset(id)


func finish_drag() -> void:
	panning = false
	mouse_default_cursor_shape = CURSOR_ARROW
	if dragged < 0:
		return
	_lift(false)
	var radius := clampf(22.0 / model.zoom, unit() * 0.09, unit() * 0.30)
	var joined := model.drop(dragged, radius)
	dragged = -1
	_sync()
	dropped.emit(joined)


func _gui_input(event: InputEvent) -> void:
	if not active or not model:
		return
	if event is InputEventMagnifyGesture and dragged < 0:
		zoom_by(event.factor, event.position)
	elif event is InputEventPanGesture and dragged < 0:
		model.center += event.delta * 20.0 / model.zoom
		_update_view()
	elif event is InputEventMouseButton:
		_button(event)
	elif event is InputEventMouseMotion:
		if dragged >= 0:
			_move(world(event.position))
		elif panning:
			model.center = pan_origin - (event.position - size * 0.5) / model.zoom
			_update_view()
		else:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if pick(world(event.position)) >= 0 else CURSOR_MOVE
	accept_event()


func _button(event: InputEventMouseButton) -> void:
	var key := event.button_index
	var at := event.position
	if not event.pressed:
		if dragged >= 0 and key == MOUSE_BUTTON_LEFT:
			_move(world(at))
			finish_drag()
		elif panning and key == pan_button:
			finish_drag()
		return
	if dragged >= 0 or panning:
		return
	if key in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(1.16 if key == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.16, at)
		return
	if key not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		return
	if key == MOUSE_BUTTON_LEFT and not Input.is_key_pressed(KEY_SPACE):
		dragged = pick(world(at))
	if dragged < 0:
		panning = true
		pan_origin = world(at)
		pan_button = key
	else:
		grabbed = world(at) - model.offset(dragged)
		model.raise_group(dragged)
		_sync()
		_lift(true)
	mouse_default_cursor_shape = CURSOR_DRAG
