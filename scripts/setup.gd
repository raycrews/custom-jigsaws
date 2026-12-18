extends Control

signal play(image: Image, title: String, grid: Vector2i, seed_value: int, random_rotation: bool)
signal cancel
signal help
signal alert(message: String)

const Style = preload("res://scripts/skin.gd")
const Puzzle = preload("res://scripts/puzzle.gd")
const Preview = preload("res://scripts/preview.gd")
const SAMPLE = preload("res://assets/alpine.png")
const MAX_SIZE := 4096

var ui := Style.new()
var preview := Preview.new()
var photo_label: Label
var cut_button: Button
var change_button: Button
var count_label: Label
var back_button: Button
var rotate_pieces := CheckBox.new()
var start_button: Button
var note: Label
var pick := FileDialog.new()
var form := Control.new()
var caption := Control.new()
var grid := Vector2i(3, 2)
var steppers := []
var seed_value: int
var title := ""
var picture: Image
var texture: Texture2D


func _ready() -> void:
	add_child(form)
	add_child(preview)
	add_child(caption)
	preview.frame = ui.box(Style.CREAM, 7, Color.TRANSPARENT, 21)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var badge := TextureRect.new()
	caption.add_child(badge)
	badge.texture = ui.icon("sun")
	badge.modulate = Style.GOLD
	Style.place(badge, 0, 11, 20, 20)
	photo_label = ui.label(caption, "", 17, Style.CREAM, 600)
	photo_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cut_button = ui.button(caption, "Hide cuts", "grid", _toggle_cuts, "quiet")
	Style.place(ui.label(form, "New puzzle", 50, Style.CREAM, 600, true), 0, -4, 380, 66)
	Style.place(ui.button(form, "Choose a photo", "image", _browse), 0, 88, 362, 54)
	Style.place(ui.label(form, "or drop a JPG, PNG or WebP here", 16, Style.MUTED, 450,
			false, HORIZONTAL_ALIGNMENT_CENTER), 0, 150, 362, 26)
	change_button = ui.button(form, "Use sample", "restart", _sample, "link")
	Style.place(change_button, 94, 521, 174, 40)
	Style.place(ui.panel(form, ui.box(Style.BORDER, 0)), 0, 200, 362, 1)
	Style.place(ui.label(form, "Puzzle size", 21, Style.CREAM, 650), 0, 220, 190, 35)
	count_label = ui.label(form, "", 18, Style.GOLD, 600, false, HORIZONTAL_ALIGNMENT_RIGHT)
	Style.place(count_label, 190, 220, 172, 35)
	_stepper(0, "Columns", 0)
	_stepper(1, "Rows", 190)
	form.add_child(rotate_pieces)
	rotate_pieces.text = "Randomly rotate pieces"
	rotate_pieces.tooltip_text = "Uncheck to start with every piece upright. You can still turn pieces while playing."
	rotate_pieces.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rotate_pieces.add_theme_font_override("font", ui.font(550))
	rotate_pieces.add_theme_font_size_override("font_size", 17)
	rotate_pieces.add_theme_color_override("font_color", Style.CREAM)
	rotate_pieces.add_theme_color_override("font_pressed_color", Style.CREAM)
	rotate_pieces.add_theme_color_override("checkbox_checked_color", Style.GOLD)
	rotate_pieces.add_theme_color_override("checkbox_unchecked_color", Style.MUTED)
	rotate_pieces.add_theme_constant_override("h_separation", 11)
	rotate_pieces.add_theme_icon_override("checked", ui.icon("checked"))
	rotate_pieces.add_theme_icon_override("unchecked", ui.icon("unchecked"))
	rotate_pieces.add_theme_stylebox_override("focus", ui.box(Color.TRANSPARENT, 9, Style.GOLD))
	Style.place(rotate_pieces, 0, 364, 362, 44)
	start_button = ui.button(form, "Start puzzle", "arrow", _start, "gold")
	Style.place(start_button, 0, 420, 362, 60)
	note = ui.label(form, "Starting replaces your saved puzzle.", 15, Style.MUTED, 450,
			false, HORIZONTAL_ALIGNMENT_CENTER)
	Style.place(note, 0, 488, 362, 26)
	back_button = ui.button(self, "Back to puzzle", "back", cancel.emit, "quiet")
	var help_button := ui.button(self, "How to play", "help", help.emit, "quiet")
	help_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	help_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	help_button.offset_left = -210
	help_button.offset_right = -42
	help_button.offset_top = 26
	help_button.offset_bottom = 72
	add_child(pick)
	pick.title = "Choose a puzzle photo"
	pick.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	pick.access = FileDialog.ACCESS_FILESYSTEM
	pick.use_native_dialog = true
	pick.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Pictures"])
	pick.file_selected.connect(load_photo)
	resized.connect(layout)


func _stepper(axis: int, caption_text: String, x: int) -> void:
	Style.place(ui.label(form, caption_text, 16, Style.MUTED), x, 269, 170, 26)
	var panel := ui.panel(form, ui.box(Color("071e202d"), 12, Style.BORDER))
	Style.place(panel, x, 302, 172, 52)
	var minus := ui.button(panel, "", "minus", _adjust.bind(axis, -1), "quiet", "Fewer " + caption_text.to_lower())
	var plus := ui.button(panel, "", "plus", _adjust.bind(axis, 1), "quiet", "More " + caption_text.to_lower())
	var value := ui.label(panel, "", 21, Style.CREAM, 650, false, HORIZONTAL_ALIGNMENT_CENTER)
	Style.place(minus, 2, 2, 48, 48)
	Style.place(value, 50, 0, 72, 52)
	Style.place(plus, 122, 2, 48, 48)
	steppers.append([minus, value, plus])


func show_setup(can_cancel: bool, random_rotation: bool) -> void:
	show()
	rotate_pieces.button_pressed = random_rotation
	back_button.visible = can_cancel
	note.visible = can_cancel
	if not picture:
		_sample()
	seed_value = randi()
	_refresh()


func _sample() -> void:
	_set_photo(SAMPLE.get_image(), "Alpine Lake", true)


func _set_photo(image: Image, name_text: String, sample: bool) -> void:
	picture = image
	title = name_text
	photo_label.text = title
	change_button.visible = not sample
	if image.is_compressed():
		image.decompress()
	if image.has_mipmaps():
		image.clear_mipmaps()
	var copy := image.duplicate() as Image
	copy.generate_mipmaps()
	texture = ImageTexture.create_from_image(copy)
	_refresh()


func _adjust(axis: int, amount: int) -> void:
	grid[axis] = clampi(grid[axis] + amount, 1, Puzzle.LIMIT)
	_refresh()


func _refresh() -> void:
	for axis in 2:
		steppers[axis][0].disabled = grid[axis] <= 1
		steppers[axis][1].text = str(grid[axis])
		steppers[axis][2].disabled = grid[axis] >= Puzzle.LIMIT
	var count := grid.x * grid.y
	count_label.text = "%d pieces" % count if count > 1 else "Pick at least 2"
	start_button.disabled = count < 2
	preview.change(texture, grid, seed_value)
	layout()


func layout() -> void:
	if not texture:
		return
	var width := minf(size.x - 144, 1240)
	var left := (size.x - width) * 0.5
	var middle := size.y * 0.5 + 28
	var art_width := width - 362 - clampf(width * 0.085, 72, 110)
	var art_height := minf(size.y - 245, 560)
	var ratio := texture.get_size().aspect()
	var shown := minf(art_height, art_width / ratio)
	Style.place(form, left + width - 362, middle - 240, 362, 561)
	Style.place(preview, left, middle - art_height * 0.5 - 15, art_width, art_height)
	var caption_width := clampf(shown * ratio + 18, 370, art_width + 18)
	Style.place(caption, left + (art_width - caption_width) / 2, middle + shown * 0.5 + 4, caption_width, 42)
	Style.place(photo_label, 30, 0, caption_width - 185, 42)
	Style.place(cut_button, caption_width - 148, 0, 158, 42)
	Style.place(back_button, size.x - 408, 26, 190, 46)


func _browse() -> void:
	pick.popup_centered_ratio(0.72)


func load_photo(path: String) -> void:
	var image := Image.new()
	if path.get_extension().to_lower() not in ["jpg", "jpeg", "png", "webp"] or image.load(path) != OK:
		alert.emit("That picture couldn't be opened. Try a JPG, PNG or WebP file.")
		return
	var longest := maxi(image.get_width(), image.get_height())
	if longest > MAX_SIZE:
		var ratio := float(MAX_SIZE) / longest
		image.resize(maxi(1, roundi(image.get_width() * ratio)), maxi(1, roundi(image.get_height() * ratio)),
				Image.INTERPOLATE_LANCZOS)
	_set_photo(image, path.get_file().get_basename(), false)


func _toggle_cuts() -> void:
	preview.show_cuts = not preview.show_cuts
	preview.queue_redraw()
	cut_button.text = "Hide cuts" if preview.show_cuts else "Show cuts"


func _start() -> void:
	if not start_button.disabled:
		play.emit(picture, title, grid, seed_value, rotate_pieces.button_pressed)
