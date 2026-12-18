extends Control

const Puzzle = preload("res://scripts/puzzle.gd")
const Board = preload("res://scripts/board.gd")
const Setup = preload("res://scripts/setup.gd")
const Store = preload("res://scripts/save_store.gd")
const Style = preload("res://scripts/skin.gd")

var ui := Style.new()
var store := Store.new()
var model: Puzzle
var board := Board.new()
var setup := Setup.new()
var toolbar := Control.new()
var timer_label: Label
var progress_label: Label
var zoom_label: Label
var pause_button: Button
var rotate_hint: Label
var reference := Panel.new()
var thumbnail := TextureRect.new()
var modal := ColorRect.new()
var dialog := Panel.new()
var message: Label
var return_state := ""
var page := ""
var last_tick := 0
var last_save := 0
var backgrounded := false
var ready_to_save := false
var time_text := ""
var stored := true


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(880, 575)
	var felt := ColorRect.new()
	felt.material = ShaderMaterial.new()
	felt.material.shader = preload("res://assets/felt.gdshader")
	add_child(felt)
	Style.fill(felt)
	add_child(board)
	board.dropped.connect(_dropped)
	board.view_changed.connect(_view_changed)
	_make_header()
	_make_toolbar()
	add_child(setup)
	Style.fill(setup)
	setup.play.connect(start)
	setup.cancel.connect(return_to_game)
	setup.alert.connect(_notify)
	setup.help.connect(help)
	_make_reference()
	add_child(modal)
	Style.fill(modal)
	modal.color = Color("041819c5")
	modal.add_child(dialog)
	dialog.add_theme_stylebox_override("panel", ui.box(Color("17443f"), 22, Style.BORDER, 30))
	message = ui.label(self, "", 17, Style.CREAM, 600, false, HORIZONTAL_ALIGNMENT_CENTER)
	message.add_theme_stylebox_override("normal", ui.box(Style.DARK, 12, Style.BORDER, 6))
	message.hide()
	get_window().files_dropped.connect(_files_dropped)
	resized.connect(_layout)
	_layout()
	var saved := store.resume()
	if saved.is_empty():
		new_puzzle()
		if store.has_save():
			_notify("The saved puzzle couldn't be read. Start a new one to replace it.")
	else:
		model = saved.puzzle
		setup.grid = model.grid
		setup._set_photo(saved.image, store.title, false)
		board.setup(model, setup.texture, false)
		thumbnail.texture = setup.texture
		return_to_game()
		if store.recovered:
			_notify("Recovered the previous save.")
	ready_to_save = true
	last_tick = Time.get_ticks_usec()
	last_save = last_tick


func _make_header() -> void:
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	Style.place(logo, 41, 23, 48, 48)
	var title := ProjectSettings.get_setting("application/config/name") as String
	Style.place(ui.label(self, title, 28, Style.CREAM, 600, true), 100, 22, 270, 50)


func _make_toolbar() -> void:
	add_child(toolbar)
	Style.fill(toolbar)
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status := Control.new()
	toolbar.add_child(status)
	status.set_anchors_preset(Control.PRESET_CENTER_TOP)
	Style.place(status, size.x / 2 - 170, 23, 340, 48)
	progress_label = ui.label(status, "", 17, Style.MUTED, 550, false, HORIZONTAL_ALIGNMENT_RIGHT)
	Style.place(progress_label, -55, 0, 191, 48)
	Style.place(ui.panel(status, ui.box(Style.BORDER, 0)), 156, 11, 1, 26)
	var clock := TextureRect.new()
	clock.texture = ui.icon("clock")
	clock.modulate = Style.GOLD
	status.add_child(clock)
	Style.place(clock, 178, 14, 20, 20)
	timer_label = ui.label(status, "00:00", 20, Style.CREAM, 600)
	Style.place(timer_label, 208, 0, 102, 48)
	pause_button = ui.button(status, "", "pause", pause, "outline", "Pause (P)")
	Style.place(pause_button, 313, 3, 42, 42)
	var actions := Control.new()
	toolbar.add_child(actions)
	actions.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	Style.place(actions, size.x - 380, 24, 340, 46)
	Style.place(ui.button(actions, "Reference", "image", toggle_reference, "outline", "Reference (V)"), 0, 0, 158, 46)
	Style.place(ui.button(actions, "New puzzle", "plus", new_puzzle, "small"), 171, 0, 169, 46)
	var tools := ui.panel(toolbar, ui.box(Color("0a292be8"), 17, Style.BORDER, 8))
	tools.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	Style.place(tools, size.x / 2 - 127, size.y - 78, 254, 54)
	Style.place(ui.button(tools, "", "minus", _zoom.bind(1.0 / 1.22), "quiet", "Zoom out (−)"), 5, 5, 46, 44)
	zoom_label = ui.label(tools, "", 17, Style.CREAM, 600, false, HORIZONTAL_ALIGNMENT_CENTER)
	Style.place(zoom_label, 51, 0, 85, 54)
	Style.place(ui.button(tools, "", "plus", _zoom.bind(1.22), "quiet", "Zoom in (+)"), 136, 5, 46, 44)
	Style.place(ui.panel(tools, ui.box(Style.BORDER, 0)), 189, 13, 1, 28)
	Style.place(ui.button(tools, "", "fit", board.fit, "quiet", "Fit all pieces (F)"), 198, 5, 50, 44)
	var hints := ui.button(toolbar, "How to play", "help", help, "quiet")
	hints.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	Style.place(hints, 26, size.y - 74, 167, 46)
	rotate_hint = ui.label(toolbar, "Right-click or R to rotate", 16, Style.MUTED, 550,
			false, HORIZONTAL_ALIGNMENT_RIGHT)
	rotate_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	Style.place(rotate_hint, size.x - 336, size.y - 74, 292, 46)


func _make_reference() -> void:
	add_child(reference)
	reference.add_theme_stylebox_override("panel", ui.box(Style.DARK, 14, Style.BORDER, 10))
	reference.add_child(thumbnail)
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.place(ui.label(reference, "Reference", 17), 15, 0, 112, 46)
	Style.place(ui.button(reference, "", "x", toggle_reference, "quiet", "Close reference"), 259, 3, 38, 38)
	reference.hide()


func _layout() -> void:
	Style.place(board, 0, 87, size.x, size.y - 170)
	Style.place(reference, size.x - 338, 96, 300, 242)
	Style.place(thumbnail, 12, 46, 276, 184)
	Style.place(message, (size.x - 660) * 0.5, size.y - 143, 660, 50)
	dialog.position = ((size - dialog.size) * 0.5).round()


func _files_dropped(files: PackedStringArray) -> void:
	if files.is_empty() or modal.visible:
		return
	if page != "setup":
		new_puzzle()
	setup.load_photo(files[0])


func _switch(next: String) -> void:
	_tick()
	page = next
	setup.visible = page == "setup" or (page == "help" and return_state == "setup")
	board.visible = not setup.visible
	board.active = page == "table"
	toolbar.visible = board.visible
	modal.visible = page in ["pause", "help", "done"]
	if page != "table":
		reference.hide()
	var focused := get_viewport().gui_get_focus_owner()
	if focused:
		focused.release_focus()


func new_puzzle() -> void:
	board.finish_drag()
	_switch("setup")
	save()
	setup.show_setup(model != null, model.random_rotation if model else true)


func start(image: Image, title: String, grid: Vector2i, seed_value: int, random_rotation: bool) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var next := Puzzle.new(grid, image.get_size())
	next.deal(random, board.size.aspect(), random_rotation)
	var previous := model
	var old_texture := thumbnail.texture
	model = next
	board.setup(next, setup.texture, true)
	if not store.begin(next, image, title):
		model = previous
		if previous:
			board.setup(previous, old_texture, false)
		_notify("Can't save the photo. Free up some disk space and try again.")
		return
	thumbnail.texture = setup.texture
	stored = true
	last_save = Time.get_ticks_usec()
	return_to_game()


func return_to_game() -> void:
	_switch("table")
	_update_status()
	_view_changed()


func _dropped(joined: bool) -> void:
	_tick(true)
	if joined:
		_update_status()
		if model.solved():
			board.fit()
			_switch("done")
			_show_dialog("Puzzle complete", "%d pieces   ·   %s" % [model.count, time_text],
					"View picture", "New puzzle")
	save()


func _update_status() -> void:
	pause_button.visible = not model.solved()
	rotate_hint.visible = not model.solved()
	progress_label.text = "Complete" if model.solved() else "%d pieces" % model.count
	_show_time()


func _view_changed() -> void:
	if model:
		zoom_label.text = "%d%%" % maxi(1, roundi(model.zoom * 100))


func _zoom(factor: float) -> void:
	board.zoom_by(factor, board.size / 2)


func toggle_reference() -> void:
	reference.visible = not reference.visible


func pause() -> void:
	board.finish_drag()
	if model.solved():
		return
	_switch("pause")
	save()
	_show_dialog("Paused", "%d pieces   ·   %s" % [model.count, time_text], "Resume", "New puzzle")


func help() -> void:
	board.finish_drag()
	if modal.visible:
		return
	return_state = page
	_switch("help")
	save()
	_show_dialog("How to play",
			"Right-click or press R over a piece to turn it 90°.\nHold Shift to turn the other way.\nDrag matching neighbors together to join them.\nDrag the table to pan. Scroll or pinch to zoom.\nPress F to fit all pieces and V for the reference.\nPress P to pause. Progress saves automatically.",
			"Got it", "")


func _show_dialog(heading: String, text: String, primary: String, secondary: String) -> void:
	for child in dialog.get_children():
		child.free()
	var tall := secondary.is_empty()
	var width := 560 if tall else 446
	var height := 372 if tall else 306
	Style.place(dialog, (size.x - width) / 2, (size.y - height) / 2, width, height)
	Style.place(ui.label(dialog, heading, 37, Style.CREAM, 600, true, HORIZONTAL_ALIGNMENT_CENTER),
			8, 30, width - 16, 52)
	var body := ui.label(dialog, text, 18, Style.MUTED, 500, false, HORIZONTAL_ALIGNMENT_CENTER)
	body.add_theme_constant_override("line_spacing", 6)
	Style.place(body, 20, 92, width - 40, 165 if tall else 35)
	Style.place(ui.button(dialog, primary, "", _close_dialog, "gold"), (width - 324) / 2,
			286 if tall else 154, 324, 54)
	if not tall:
		Style.place(ui.button(dialog, secondary, "", new_puzzle, "quiet"), (width - 324) / 2, 220, 324, 48)


func _close_dialog() -> void:
	if page == "help" and return_state == "setup":
		_switch("setup")
	else:
		return_to_game()


func _notify(text: String) -> void:
	message.text = text
	message.show()
	get_tree().create_timer(5).timeout.connect(func(): message.hide())


func _show_time() -> void:
	var seconds := floori(model.elapsed)
	var display := "%02d:%02d" % [floori(seconds / 60.0) % 60, seconds % 60]
	if seconds >= 3600:
		display = "%d:" % floori(seconds / 3600.0) + display
	if time_text != display:
		time_text = display
		timer_label.text = display


func _tick(include_last := false) -> void:
	var now := Time.get_ticks_usec()
	if page == "table" and not backgrounded and model and (include_last or not model.solved()):
		model.elapsed += (now - last_tick) / 1000000.0
		_show_time()
	last_tick = now


func _process(_delta: float) -> void:
	var inactive := get_window().mode == Window.MODE_MINIMIZED or not get_window().has_focus()
	_set_background(inactive)
	_tick()
	if page == "table" and not backgrounded and model and not model.solved() and last_tick - last_save >= 15000000:
		save()


func _set_background(value: bool) -> void:
	if value == backgrounded:
		return
	_tick()
	backgrounded = value
	if value:
		board.finish_drag()
		save()


func save() -> void:
	if not model or not ready_to_save:
		return
	last_save = Time.get_ticks_usec()
	stored = store.checkpoint(model)
	if not stored:
		_notify("Save failed. Check your disk space and try again.")


func _notification(what: int) -> void:
	if not ready_to_save:
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_set_background(true)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_tick()
		board.finish_drag()
		save()
		get_tree().quit()


func _exit_tree() -> void:
	if ready_to_save:
		_tick()
		save()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or setup.pick.visible:
		return
	if event.keycode == KEY_ESCAPE:
		if modal.visible:
			_close_dialog()
		elif reference.visible:
			toggle_reference()
		elif page == "setup" and model:
			return_to_game()
		elif page == "table":
			pause()
	elif event.keycode == KEY_P and page in ["table", "pause"]:
		if page == "pause":
			return_to_game()
		else:
			pause()
	elif page == "table" and event.keycode == KEY_R:
		if board.dragged >= 0 or get_viewport().gui_get_hovered_control() == board:
			board.rotate_at(board.get_local_mouse_position(), event.shift_pressed)
	elif page == "table" and board.dragged < 0:
		match event.keycode:
			KEY_F: board.fit()
			KEY_V: toggle_reference()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: _zoom(1.22)
			KEY_MINUS, KEY_KP_SUBTRACT: _zoom(1.0 / 1.22)
			KEY_N: new_puzzle()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()
