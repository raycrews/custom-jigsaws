extends RefCounted

const SANS = preload("res://assets/fonts/DMSans.ttf")
const SERIF = preload("res://assets/fonts/Fraunces.ttf")
const CREAM := Color("fff9e9")
const MUTED := Color("bcd1cb")
const GOLD := Color("ffcb72")
const DARK := Color("102f30")
const FIELD := Color("ffffff0f")
const BORDER := Color("e1fff333")

const PATHS := {
	"folder": "M3 6q0-2 2-2h5l2 3h7q2 0 2 2v1H5l-2 9z M3 19l3-9h16l-3 10H4z",
	"image": "M5 3h14q2 0 2 2v14q0 2-2 2H5q-2 0-2-2V5q0-2 2-2z M3 17l5-5 4 4 3-3 6 6 M16 7a1.5 1.5 0 1 0 .01 0",
	"help": "M12 2a10 10 0 1 0 .01 0 M9 9a3 3 0 1 1 4 2.83q-1 .4-1 1.7 M12 17v.12",
	"arrow": "M4 12h16 M13 5l7 7-7 7",
	"back": "M20 12H4 M11 5l-7 7 7 7",
	"plus": "M5 12h14 M12 5v14",
	"minus": "M5 12h14",
	"x": "M5 5l14 14 M5 19L19 5",
	"fit": "M9 4H4v5 M15 4h5v5 M20 15v5h-5 M4 15v5h5 M9 9h6v6H9z",
	"pause": "M7 5h2v14H7z M15 5h2v14h-2z",
	"clock": "M12 2a10 10 0 1 0 .01 0 M12 6v6l4 2",
	"grid": "M4 4h16v16H4z M12 4v16 M4 12h16",
	"sun": "M3 19l6-10 4 7 3-5 5 8z M16 4a2.3 2.3 0 1 0 .01 0",
	"checked": "M5 2h14q3 0 3 3v14q0 3-3 3H5q-3 0-3-3V5q0-3 3-3z M6.5 12l4 4 7-8",
	"unchecked": "M5 2h14q3 0 3 3v14q0 3-3 3H5q-3 0-3-3V5q0-3 3-3z",
	"play": "M6 4l14 8-14 8z",
	"restart": "M4 10a8 8 0 1 1 1 7 M4 4v6h6",
	"move": "M3 12h18 M12 3v18 M6 9l-3 3 3 3 M9 6l3-3 3 3 M18 9l3 3-3 3 M9 18l3 3 3-3",
}

var fonts := {}
var icons := {}


func font(weight: int, serif := false) -> FontVariation:
	var key := -weight if serif else weight
	if not fonts.has(key):
		var face := FontVariation.new()
		face.base_font = SERIF if serif else SANS
		# Use numeric OpenType tags for weight (wght) and optical size (opsz).
		face.variation_opentype = {0x77676874: weight, 0x6f70737a: 42 if serif else 16}
		fonts[key] = face
	return fonts[key]


func icon(key: String) -> Texture2D:
	if not icons.has(key):
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24"><path fill="none" stroke="white" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round" d="%s"/></svg>'
		image.load_svg_from_string(svg % PATHS[key], 3)
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(Vector2i(20, 20))
		icons[key] = texture
	return icons[key]


func box(color: Color, radius := 12, border := Color.TRANSPARENT, shadow := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0 else 0)
	if shadow > 0:
		style.shadow_size = shadow
		style.shadow_offset = Vector2(0, shadow * 0.55)
		style.shadow_color = Color(0, 0.05, 0.05, 0.27)
	return style


func panel(parent: Node, style: StyleBoxFlat) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


func label(parent: Node, message: String, points := 17, tint := CREAM,
		weight := 550, serif := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var node := Label.new()
	node.text = message
	node.add_theme_font_override("font", font(weight, serif))
	node.add_theme_font_size_override("font_size", points)
	node.add_theme_color_override("font_color", tint)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.horizontal_alignment = align
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.clip_text = true
	parent.add_child(node)
	return node


func button(parent: Node, message: String, key: String, action: Callable,
		kind := "outline", hint := "") -> Button:
	var node := Button.new()
	node.text = message
	node.tooltip_text = hint
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_font_override("font", font(650))
	node.add_theme_font_size_override("font_size", 19 if kind == "gold" else 17)
	node.add_theme_constant_override("h_separation", 10)
	if not key.is_empty():
		node.icon = icon(key)
		if message.is_empty():
			node.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		elif key == "arrow":
			node.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not message.is_empty() and not key.is_empty():
		node.expand_icon = false
		node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bg := FIELD
	var stroke := BORDER
	var ink := CREAM
	match kind:
		"gold":
			bg = GOLD
			ink = DARK
			stroke = Color.TRANSPARENT
		"quiet":
			bg = Color.TRANSPARENT
			stroke = bg
		"small":
			bg = GOLD
			ink = DARK
			stroke = Color.TRANSPARENT
		"link":
			bg = Color.TRANSPARENT
			stroke = bg
			ink = GOLD
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fill := bg
		var color := ink
		if state == "hover" or state == "hover_pressed":
			fill = Color("ffe0a2") if ink == DARK else Color("ffffff1c")
		elif state == "pressed":
			fill = Color("edb458") if ink == DARK else Color("00000021")
		elif state == "disabled":
			color.a = 0.35
		var style := box(fill, 12, stroke, 5 if kind == "gold" else 0)
		style.content_margin_left = 16 if not message.is_empty() else 0
		style.content_margin_right = style.content_margin_left
		node.add_theme_stylebox_override(state, style)
		node.add_theme_color_override("font_" + state + "_color", color)
		node.add_theme_color_override("icon_" + state + "_color", color)
	node.add_theme_color_override("font_color", ink)
	node.add_theme_color_override("font_focus_color", ink)
	node.add_theme_color_override("icon_normal_color", ink)
	node.add_theme_color_override("icon_focus_color", ink)
	node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 12, Color("fff4c799")))
	node.pressed.connect(action)
	parent.add_child(node)
	return node


static func place(node: Control, x: float, y: float, width: float, height: float) -> void:
	node.position = Vector2(x, y).round()
	node.size = Vector2(width, height).round()


static func fill(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
